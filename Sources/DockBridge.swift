import AppKit
import Foundation

enum DockBridge {
    static func launcherURL(for appName: String) -> URL {
        let safe = appName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return Paths.dockLaunchersDirectory.appendingPathComponent("\(safe).app", isDirectory: true)
    }

    /// Deux APK du même nom (« app-debug ») ne doivent pas écraser le lanceur l'un de l'autre.
    private static func freeLauncherURL(for app: AndroidApp) -> URL {
        let url = launcherURL(for: app.name)
        guard let dict = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist")),
              dict["CFBundleIdentifier"] as? String != "fr.stephan.mdroid.launcher.\(app.packageName)" else {
            return url
        }
        return launcherURL(for: "\(app.name) (\(app.packageName))")
    }

    /// Argument protégé pour zsh : un nom de fichier APK ne doit jamais être interprété.
    private static func quoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func hasLauncher(packageName: String) -> Bool {
        guard let items = try? FileManager.default.contentsOfDirectory(at: Paths.dockLaunchersDirectory, includingPropertiesForKeys: nil) else {
            return false
        }
        let expectedID = "fr.stephan.mdroid.launcher.\(packageName)"
        for item in items where item.pathExtension == "app" {
            let plistURL = item.appendingPathComponent("Contents/Info.plist")
            if let dict = NSDictionary(contentsOf: plistURL),
               dict["CFBundleIdentifier"] as? String == expectedID {
                return true
            }
        }
        return false
    }

    /// Crée un lanceur natif macOS (.app) permettant d'épingler l'appli Android dans le Dock et Spotlight.
    static func createLauncher(
        for app: AndroidApp,
        serial: String,
        scrcpyPath: String,
        screenSpec: String,
        windowSize: (width: Int, height: Int),
        bridges: BridgeSettings
    ) throws -> URL {
        let fm = FileManager.default
        let appURL = freeLauncherURL(for: app)
        let macOSDir = appURL.appendingPathComponent("Contents/MacOS", isDirectory: true)
        let resDir = appURL.appendingPathComponent("Contents/Resources", isDirectory: true)

        if fm.fileExists(atPath: appURL.path) {
            try fm.removeItem(at: appURL)
        }
        try fm.createDirectory(at: macOSDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: resDir, withIntermediateDirectories: true)

        // Script lanceur
        let execURL = macOSDir.appendingPathComponent("launch")
        var options = ""
        if !bridges.audioMic { options += " --no-audio" }
        if !bridges.clipboard { options += " --no-clipboard-autosync" }
        if bridges.gamepads { options += " --gamepad=uhid" }
        let script = """
        #!/bin/zsh
        export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/Library/Android/sdk/platform-tools:/usr/bin:/bin:$PATH"
        \(quoted(scrcpyPath)) -s \(quoted(serial)) --new-display=\(quoted(screenSpec)) --no-vd-system-decorations --no-mouse-hover --start-app=\(quoted(app.packageName)) --window-title=\(quoted("\(app.name) — mDROÏD")) --window-width=\(windowSize.width) --window-height=\(windowSize.height) --no-vd-destroy-content\(options) 2>&1 | while IFS= read -r line; do
          if [[ "$line" == *"New display:"*"(id="* ]]; then
            disp_id="${line##*(id=}"
            disp_id="${disp_id%%)*}"
            adb -s \(quoted(serial)) shell wm set-display-windowing-mode -d "$disp_id" 1 >/dev/null 2>&1 &
          fi
        done
        """
        try script.write(to: execURL, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: execURL.path)

        // Info.plist
        let plist: [String: Any] = [
            "CFBundleExecutable": "launch",
            "CFBundleIdentifier": "fr.stephan.mdroid.launcher.\(app.packageName)",
            "CFBundleName": app.name,
            "CFBundleDisplayName": app.name,
            "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": app.versionName.isEmpty ? "1.0" : app.versionName,
            "CFBundleVersion": app.versionCode,
            "LSMinimumSystemVersion": "15.0",
            "NSHighResolutionCapable": true
        ]
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: plistURL)

        return appURL
    }
}
