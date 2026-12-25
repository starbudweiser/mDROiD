import AppKit
import Foundation

@MainActor
final class ScrcpyLauncher {
    private var activeProcesses: [String: Process] = [:]

    func isRunning(packageName: String) -> Bool {
        activeProcesses[packageName]?.isRunning == true
    }

    var activePackageNames: Set<String> {
        Set(activeProcesses.filter { $0.value.isRunning }.keys)
    }

    func launchAppWindow(
        scrcpyPath: String,
        serial: String,
        app: AndroidApp,
        screenProfile: ScreenProfile,
        orientation: ScreenOrientation,
        enableAudio: Bool,
        enableClipboard: Bool,
        enableGamepads: Bool,
        onExit: @escaping @MainActor (String) -> Void
    ) throws {
        if let existing = activeProcesses[app.packageName], existing.isRunning {
            NSRunningApplication(processIdentifier: existing.processIdentifier)?.activate(options: [])
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpyPath)

        let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let winSize = screenProfile.windowSize(for: orientation, visibleFrame: visibleFrame)

        var args: [String] = [
            "-s", serial,
            "--window-title=\(app.name) — mDROÏD",
            "--new-display=\(screenProfile.scrcpySpec(for: orientation))",
            "--no-vd-system-decorations",
            "--no-mouse-hover",
            "--start-app=\(app.packageName)",
            "--no-vd-destroy-content",
            "--window-width=\(winSize.width)",
            "--window-height=\(winSize.height)"
        ]
        if !enableAudio { args.append("--no-audio") }
        if !enableClipboard { args.append("--no-clipboard-autosync") }
        if enableGamepads { args.append("--gamepad=uhid") }

        process.arguments = args
        let env = Self.scrcpyEnvironment()
        process.environment = env
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        // Sur Android 15/16 (LineageOS / Desktop Mode), un écran virtuel démarre parfois en mode
        // freeform (fenêtre réduite centrée + relance de l'activité au clic). Dès que scrcpy crée
        // l'écran virtuel `(id=N)`, on force son mode d'affichage en plein écran (1).
        let adbPath = env["ADB"]
        let appliedFullscreen = ManagedAtomicFlag()
        let handleChunk: @Sendable (Data) -> Void = { data in
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            guard let displayID = Self.extractVirtualDisplayID(from: text) else { return }
            guard appliedFullscreen.setIfFalse(), let adb = adbPath else { return }
            Task.detached {
                _ = await ProcessRunner.run(
                    executable: adb,
                    arguments: ["-s", serial, "shell", "wm", "set-display-windowing-mode", "-d", "\(displayID)", "1"],
                    timeout: 5
                )
            }
        }
        outPipe.fileHandleForReading.readabilityHandler = { handle in
            handleChunk(handle.availableData)
        }
        errPipe.fileHandleForReading.readabilityHandler = { handle in
            handleChunk(handle.availableData)
        }

        let pkg = app.packageName
        process.terminationHandler = { finished in
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            let identifier = ObjectIdentifier(finished)
            Task { @MainActor in
                // Après une relance, l'ancien processus ne doit pas effacer le suivi du nouveau.
                guard self.activeProcesses[pkg].map(ObjectIdentifier.init) == identifier else { return }
                self.activeProcesses.removeValue(forKey: pkg)
                onExit(pkg)
            }
        }

        try process.run()
        activeProcesses[pkg] = process
    }

    func launchFullMirror(
        scrcpyPath: String,
        serial: String,
        title: String,
        screenProfile: ScreenProfile,
        orientation: ScreenOrientation,
        enableAudio: Bool,
        enableClipboard: Bool,
        enableGamepads: Bool
    ) throws {
        let key = "__mirror__\(serial)"
        if let existing = activeProcesses[key], existing.isRunning {
            NSRunningApplication(processIdentifier: existing.processIdentifier)?.activate(options: [])
            return
        }

        let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let winSize = screenProfile.windowSize(for: orientation, visibleFrame: visibleFrame)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpyPath)
        var args = [
            "-s", serial,
            "--window-title=\(title) — mDROÏD",
            "--no-mouse-hover",
            "--window-width=\(winSize.width)",
            "--window-height=\(winSize.height)"
        ]
        if orientation == .landscape { args.append("--display-orientation=90") }
        if !enableAudio { args.append("--no-audio") }
        if !enableClipboard { args.append("--no-clipboard-autosync") }
        if enableGamepads { args.append("--gamepad=uhid") }
        process.arguments = args
        process.environment = Self.scrcpyEnvironment()
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        outPipe.fileHandleForReading.readabilityHandler = { _ = $0.availableData }
        errPipe.fileHandleForReading.readabilityHandler = { _ = $0.availableData }
        process.terminationHandler = { _ in
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            Task { @MainActor in
                self.activeProcesses.removeValue(forKey: key)
            }
        }
        try process.run()
        activeProcesses[key] = process
    }

    func relaunchAppWindow(
        scrcpyPath: String,
        serial: String,
        app: AndroidApp,
        screenProfile: ScreenProfile,
        orientation: ScreenOrientation,
        enableAudio: Bool,
        enableClipboard: Bool,
        enableGamepads: Bool,
        onExit: @escaping @MainActor (String) -> Void
    ) throws {
        if let existing = activeProcesses[app.packageName], existing.isRunning {
            existing.terminate()
            activeProcesses.removeValue(forKey: app.packageName)
        }
        try launchAppWindow(
            scrcpyPath: scrcpyPath,
            serial: serial,
            app: app,
            screenProfile: screenProfile,
            orientation: orientation,
            enableAudio: enableAudio,
            enableClipboard: enableClipboard,
            enableGamepads: enableGamepads,
            onExit: onExit
        )
    }

    func stopAll() {
        for (_, proc) in activeProcesses where proc.isRunning {
            proc.terminate()
        }
        activeProcesses.removeAll()
    }

    private static func scrcpyEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extraPaths = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/Library/Android/sdk/platform-tools"
        ]
        let existing = env["PATH"] ?? "/usr/bin:/bin"
        env["PATH"] = (extraPaths + [existing]).joined(separator: ":")
        if let adb = EnvironmentService.shared.locate("adb") {
            env["ADB"] = adb
        }
        return env
    }

    nonisolated private static func extractVirtualDisplayID(from text: String) -> Int? {
        // Format scrcpy : "[server] INFO: New display: 1080x2424/420 (id=7)"
        guard let range = text.range(of: "New display:") else { return nil }
        let suffix = text[range.upperBound...]
        guard let idRange = suffix.range(of: "(id=") else { return nil }
        let after = suffix[idRange.upperBound...]
        let digits = after.prefix(while: { $0.isNumber })
        return Int(digits)
    }
}

private final class ManagedAtomicFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func setIfFalse() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if value { return false }
        value = true
        return true
    }
}
