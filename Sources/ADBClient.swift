import Foundation

final class ADBClient {
    private var logcatProcess: Process?
    private let tilePalette = ["0a84ff", "5e5ce6", "30d158", "ff9f0a", "30b0c7", "bf5af2"]

    func connectLocalVM(adbPath: String, port: Int = 5555) async -> Bool {
        let res = await ProcessRunner.run(executable: adbPath, arguments: ["connect", "127.0.0.1:\(port)"], timeout: 8)
        return res.succeeded && (res.stdout.contains("connected") || res.stdout.contains("already connected"))
    }

    func listDevices(adbPath: String) async -> [(serial: String, state: String, model: String)] {
        let res = await ProcessRunner.run(executable: adbPath, arguments: ["devices", "-l"], timeout: 8)
        guard res.succeeded else { return [] }
        var out: [(String, String, String)] = []
        for rawLine in res.stdout.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("List of devices") || line.hasPrefix("*") { continue }
            let tokens = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard tokens.count >= 2 else { continue }
            let serial = tokens[0]
            let state = tokens[1]
            let modelToken = tokens.first(where: { $0.hasPrefix("model:") })
            let model = modelToken?.replacingOccurrences(of: "model:", with: "").replacingOccurrences(of: "_", with: " ") ?? serial
            out.append((serial, state, model))
        }
        return out
    }

    func avdName(adbPath: String, serial: String) async -> String? {
        let res = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "emu", "avd", "name"], timeout: 5)
        guard res.succeeded else { return nil }
        return res.stdout.components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespaces)
    }

    func androidVersion(adbPath: String, serial: String) async -> String {
        let res = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "shell", "getprop", "ro.build.version.release"], timeout: 5)
        let ver = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        return ver.isEmpty ? "Android" : "Android \(ver)"
    }

    /// Récupère la résolution et la densité natives de l'appareil (normalisées en portrait : largeur ≤ hauteur).
    func displayMetrics(adbPath: String, serial: String) async -> (width: Int, height: Int, dpi: Int)? {
        let sizeRes = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "shell", "wm", "size"], timeout: 5)
        guard sizeRes.succeeded else { return nil }
        var width: Int?
        var height: Int?
        for line in sizeRes.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.contains("size:") else { continue }
            if let valuePart = trimmed.split(separator: ":").last {
                let dims = valuePart.trimmingCharacters(in: .whitespaces).split(separator: "x")
                if dims.count == 2, let w = Int(dims[0]), let h = Int(dims[1]), w > 0, h > 0 {
                    // Override size apparaît après Physical size et prend priorité
                    width = w
                    height = h
                }
            }
        }
        guard let rawW = width, let rawH = height else { return nil }

        let dpiRes = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "shell", "wm", "density"], timeout: 5)
        var dpi = 420
        if dpiRes.succeeded {
            for line in dpiRes.stdout.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.contains("density:") else { continue }
                if let valuePart = trimmed.split(separator: ":").last,
                   let parsed = Int(valuePart.trimmingCharacters(in: .whitespaces)), parsed > 0 {
                    dpi = parsed
                }
            }
        }
        return (min(rawW, rawH), max(rawW, rawH), dpi)
    }

    func listPackages(adbPath: String, serial: String, trackedDevApps: [AndroidApp]) async -> [AndroidApp] {
        let thirdParty = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "shell", "pm", "list", "packages", "-3"], timeout: 10)
        guard thirdParty.succeeded else { return trackedDevApps }

        let trackedMap = Dictionary(uniqueKeysWithValues: trackedDevApps.map { ($0.packageName, $0) })
        var apps: [AndroidApp] = []
        var idx = 0

        for line in thirdParty.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("package:") else { continue }
            let pkg = String(trimmed.dropFirst("package:".count))
            if pkg.isEmpty { continue }

            if let existing = trackedMap[pkg] {
                apps.append(existing)
            } else {
                let displayName = pkg.split(separator: ".").last.map { String($0).capitalized } ?? pkg
                let color = tilePalette[idx % tilePalette.count]
                apps.append(AndroidApp(
                    name: displayName,
                    packageName: pkg,
                    versionName: "",
                    versionCode: "1",
                    apkPath: nil,
                    sizeBytes: 0,
                    isDevApp: pkg.contains("debug") || pkg.contains("dev"),
                    isSystemApp: false,
                    hasDockLauncher: DockBridge.hasLauncher(packageName: pkg),
                    tileColorHex: color
                ))
            }
            idx += 1
        }

        // Toujours inclure Paramètres Android comme outil système pratique
        apps.append(AndroidApp(
            name: L.t("app.android_settings"),
            packageName: "com.android.settings",
            versionName: "Android",
            versionCode: "1",
            apkPath: nil,
            sizeBytes: 0,
            isDevApp: false,
            isSystemApp: true,
            tileColorHex: "8e8e93"
        ))

        return apps
    }

    func installAPK(adbPath: String, serial: String, apkPath: String) async -> CommandResult {
        await ProcessRunner.run(
            executable: adbPath,
            arguments: ["-s", serial, "install", "-r", "-d", apkPath],
            timeout: 120
        )
    }

    func uninstallPackage(adbPath: String, serial: String, packageName: String) async -> CommandResult {
        await ProcessRunner.run(
            executable: adbPath,
            arguments: ["-s", serial, "uninstall", packageName],
            timeout: 30
        )
    }

    func clearAppData(adbPath: String, serial: String, packageName: String) async -> CommandResult {
        await ProcessRunner.run(
            executable: adbPath,
            arguments: ["-s", serial, "shell", "pm", "clear", packageName],
            timeout: 15
        )
    }

    func rotationSettings(adbPath: String, serial: String) async -> [String]? {
        var values: [String] = []
        for key in ["accelerometer_rotation", "user_rotation"] {
            let res = await ProcessRunner.run(executable: adbPath, arguments: ["-s", serial, "shell", "settings", "get", "system", key], timeout: 5)
            let value = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            guard res.succeeded, Int(value) != nil || value == "null" else { return nil }
            values.append(value)
        }
        return values
    }

    /// Synchrone et borné : appelé aussi à la fermeture de l'appli.
    nonisolated static func restoreRotation(adbPath: String, serial: String, values: [String]) -> Bool {
        guard values.count == 2 else { return false }
        // « null » : réglage jamais écrit, Android tourne alors automatiquement, en portrait.
        let settings = [("user_rotation", Int(values[1]) ?? 0), ("accelerometer_rotation", Int(values[0]) ?? 1)]
        for (key, value) in settings {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: adbPath)
            process.arguments = ["-s", serial, "shell", "settings", "put", "system", key, String(value)]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            let done = DispatchSemaphore(value: 0)
            process.terminationHandler = { _ in done.signal() }
            guard (try? process.run()) != nil else { return false }
            if done.wait(timeout: .now() + 3) == .timedOut {
                process.terminate()
                return false
            }
            if process.terminationStatus != 0 { return false }
        }
        return true
    }

    /// Applique l'orientation portrait (0) ou paysage (1) sur la cible Android via ADB.
    func setOrientation(adbPath: String, serial: String, orientation: ScreenOrientation) async -> Bool {
        let disableAuto = await ProcessRunner.run(
            executable: adbPath,
            arguments: ["-s", serial, "shell", "settings", "put", "system", "accelerometer_rotation", "0"],
            timeout: 8
        )
        let rotationValue = orientation == .portrait ? "0" : "1"
        let applyRot = await ProcessRunner.run(
            executable: adbPath,
            arguments: ["-s", serial, "shell", "settings", "put", "system", "user_rotation", rotationValue],
            timeout: 8
        )
        return disableAuto.succeeded && applyRot.succeeded
    }

    func takeScreenshot(adbPath: String, serial: String, outputURL: URL) async -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: adbPath)
        process.arguments = ["-s", serial, "exec-out", "screencap", "-p"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0, !data.isEmpty else { return false }
            try data.write(to: outputURL)
            return true
        } catch {
            return false
        }
    }

    func startLogcat(
        adbPath: String,
        serial: String,
        packageName: String?,
        onLine: @escaping @Sendable (LogEntry) -> Void
    ) {
        stopLogcat()

        let process = Process()
        process.executableURL = URL(fileURLWithPath: adbPath)
        process.arguments = ["-s", serial, "logcat", "-v", "time", "-T", "40"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        let filterHint = packageName?.split(separator: ".").last.map(String.init)?.lowercased()

        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            for raw in chunk.components(separatedBy: .newlines) {
                guard let entry = Self.parseLogcatLine(raw) else { continue }
                if let hint = filterHint, !hint.isEmpty {
                    let match = entry.tag.lowercased().contains(hint) || entry.message.lowercased().contains(hint)
                    if !match && entry.level.rank < LogLevel.warning.rank {
                        continue
                    }
                }
                onLine(entry)
            }
        }

        do {
            try process.run()
            logcatProcess = process
        } catch {
            logcatProcess = nil
        }
    }

    func stopLogcat() {
        if let proc = logcatProcess {
            (proc.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            if proc.isRunning { proc.terminate() }
        }
        logcatProcess = nil
    }

    static func parseLogcatLine(_ line: String) -> LogEntry? {
        // Format: "12-09 01:02:14.208 I/MainActivity( 1234): message"
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 22 else { return nil }
        let parts = trimmed.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        guard parts.count == 3 else { return nil }
        let timePart = String(parts[1])
        let rest = String(parts[2])

        guard rest.count >= 3, rest[rest.index(rest.startIndex, offsetBy: 1)] == "/" else { return nil }
        let lvlChar = String(rest.prefix(1))
        let level = LogLevel(rawValue: lvlChar) ?? .info
        let afterSlash = rest.dropFirst(2)
        guard let colonIdx = afterSlash.firstIndex(of: ":") else { return nil }
        var tag = String(afterSlash[..<colonIdx])
        if let paren = tag.firstIndex(of: "(") {
            tag = String(tag[..<paren]).trimmingCharacters(in: .whitespaces)
        }
        let message = String(afterSlash[afterSlash.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
        return LogEntry(timestamp: timePart, level: level, tag: tag, message: message)
    }
}
