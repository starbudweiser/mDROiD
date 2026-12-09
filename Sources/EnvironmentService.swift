import Foundation

final class EnvironmentService {
    static let shared = EnvironmentService()

    private let searchDirs: [String] = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/Library/Android/sdk/platform-tools",
            "\(home)/Library/Android/sdk/emulator",
            "\(home)/Library/Android/sdk/cmdline-tools/latest/bin",
            "/usr/bin"
        ]
    }()

    func locate(_ binary: String, customPath: String = "") -> String? {
        let fm = FileManager.default
        if !customPath.isEmpty, fm.isExecutableFile(atPath: customPath) {
            return customPath
        }
        for dir in searchDirs {
            let candidate = (dir as NSString).appendingPathComponent(binary)
            if fm.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    func inspectTools(config: PersistedConfig) -> [ToolCheck] {
        let qemu = locate("qemu-system-aarch64", customPath: config.customQemuPath)
        let adb = locate("adb", customPath: config.customAdbPath)
        let scrcpy = locate("scrcpy", customPath: config.customScrcpyPath)
        let img = resolveVMImage(customPath: config.vmImagePath)

        return [
            ToolCheck(id: "qemu", name: "QEMU (Apple HVF)", detail: L.t("dep.qemu.sub"), path: qemu, brewFormula: "qemu"),
            ToolCheck(id: "adb", name: "Android Platform Tools", detail: L.t("dep.adb.sub"), path: adb, brewFormula: "android-platform-tools"),
            ToolCheck(id: "scrcpy", name: "scrcpy", detail: L.t("dep.scrcpy.sub"), path: scrcpy, brewFormula: "scrcpy"),
            ToolCheck(id: "image", name: L.t("dep.image.title"), detail: L.t("dep.image.sub"), path: img, brewFormula: nil)
        ]
    }

    func resolveVMImage(customPath: String?) -> String? {
        let fm = FileManager.default
        if let customPath, !customPath.isEmpty, fm.fileExists(atPath: customPath) {
            return customPath
        }
        let exts = Set(["qcow2", "img", "raw"])
        guard let items = try? fm.contentsOfDirectory(at: Paths.imagesDirectory, includingPropertiesForKeys: nil) else {
            return nil
        }
        return items.first { exts.contains($0.pathExtension.lowercased()) }?.path
    }

    func discoverAVDs() -> [String] {
        let avdDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".android/avd", isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(at: avdDir, includingPropertiesForKeys: nil) else {
            return []
        }
        return items
            .filter { $0.pathExtension == "ini" }
            .map { $0.deletingPathExtension().lastPathComponent }
            .sorted()
    }

    func installMissingWithHomebrew(formulas: [String]) async -> CommandResult {
        guard let brew = locate("brew") else {
            return CommandResult(exitCode: -1, stdout: "", stderr: L.t("err.no_brew"))
        }
        guard !formulas.isEmpty else {
            return CommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        return await ProcessRunner.run(
            executable: brew,
            arguments: ["install"] + formulas,
            timeout: 600
        )
    }
}
