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

        var args: [String] = [
            "-s", serial,
            "--window-title=\(app.name) — mDROÏD",
            "--new-display=\(screenProfile.scrcpySpec(for: orientation))",
            "--start-app=\(app.packageName)",
            "--no-vd-destroy-content"
        ]
        if orientation == .landscape {
            args.append("--capture-orientation=90")
        }
        if !enableAudio { args.append("--no-audio") }
        if !enableClipboard { args.append("--no-clipboard-autosync") }
        if enableGamepads { args.append("--gamepad=uhid") }

        process.arguments = args
        process.environment = Self.scrcpyEnvironment()
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        let pkg = app.packageName
        process.terminationHandler = { _ in
            Task { @MainActor in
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
        orientation: ScreenOrientation,
        enableAudio: Bool,
        enableGamepads: Bool
    ) throws {
        let key = "__mirror__\(serial)"
        if let existing = activeProcesses[key], existing.isRunning {
            NSRunningApplication(processIdentifier: existing.processIdentifier)?.activate(options: [])
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpyPath)
        var args = ["-s", serial, "--window-title=\(title) — mDROÏD"]
        if orientation == .landscape { args.append("--display-orientation=90") }
        if !enableAudio { args.append("--no-audio") }
        if enableGamepads { args.append("--gamepad=uhid") }
        process.arguments = args
        process.environment = Self.scrcpyEnvironment()
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        process.terminationHandler = { _ in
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
}
