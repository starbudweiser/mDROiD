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
        let candidates = items.filter { exts.contains($0.pathExtension.lowercased()) }
        if let vda = candidates.first(where: { $0.lastPathComponent.lowercased() == "vda.qcow2" }) {
            return vda.path
        }
        if let primary = candidates.first(where: { !$0.lastPathComponent.lowercased().hasPrefix("vdb.") }) {
            return primary.path
        }
        return candidates.first?.path
    }

    static let lineageImageURL = URL(string: "https://huggingface.co/datasets/Anassk/abox-android/resolve/main/abox-android-20261007.tar")!

    func downloadLineageImage(
        onProgress: @escaping @Sendable (Double, Bool) -> Void
    ) async throws -> String {
        let fm = FileManager.default
        try fm.createDirectory(at: Paths.imagesDirectory, withIntermediateDirectories: true)
        let tarURL = Paths.imagesDirectory.appendingPathComponent("abox-android.tar")
        try? fm.removeItem(at: tarURL)

        let delegate = ImageDownloadDelegate { fraction in
            onProgress(fraction, false)
        }
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        let tempURL: URL = try await withCheckedThrowingContinuation { cont in
            delegate.completion = { result in
                cont.resume(with: result)
            }
            let task = session.downloadTask(with: Self.lineageImageURL)
            task.resume()
        }

        try? fm.removeItem(at: tarURL)
        try fm.moveItem(at: tempURL, to: tarURL)

        onProgress(1.0, true)
        let extract = await extractImage(tarPath: tarURL.path, into: Paths.imagesDirectory)
        try? fm.removeItem(at: tarURL)

        guard extract.succeeded, let imagePath = resolveVMImage(customPath: nil) else {
            throw NSError(
                domain: "mDROID.ImageDownload",
                code: Int(extract.exitCode),
                userInfo: [NSLocalizedDescriptionKey: extract.stderr.isEmpty ? L.t("err.image_download") : extract.stderr]
            )
        }
        return imagePath
    }

    /// Un nouveau téléchargement ne remplace jamais le disque de données (applis et réglages Android).
    func extractImage(tarPath: String, into directory: URL) async -> CommandResult {
        var arguments = ["-xf", tarPath, "-C", directory.path]
        if FileManager.default.fileExists(atPath: directory.appendingPathComponent("vdb.qcow2").path) {
            arguments += ["--exclude", "vdb.qcow2"]
        }
        return await ProcessRunner.run(executable: "/usr/bin/tar", arguments: arguments, timeout: 300)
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

private final class ImageDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let onProgress: @Sendable (Double) -> Void
    var completion: ((Result<URL, Error>) -> Void)?
    private var completed = false

    init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        onProgress(fraction)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard !completed else { return }
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent("mdroid-\(UUID().uuidString).tar")
        do {
            try FileManager.default.copyItem(at: location, to: tempCopy)
            completed = true
            completion?(.success(tempCopy))
        } catch {
            completed = true
            completion?(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, !completed else { return }
        completed = true
        completion?(.failure(error))
    }
}
