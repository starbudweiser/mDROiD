import Foundation

@MainActor
final class APKWatcher {
    private var watched: [String: (path: String, lastMod: Date)] = [:]
    private var timer: Timer?
    var onChange: ((_ packageName: String, _ apkPath: String) -> Void)?

    func watch(packageName: String, apkPath: String) {
        let mod = Self.modificationDate(of: apkPath) ?? Date()
        watched[packageName] = (apkPath, mod)
        ensureTimer()
    }

    func unwatch(packageName: String) {
        watched.removeValue(forKey: packageName)
        if watched.isEmpty {
            timer?.invalidate()
            timer = nil
        }
    }

    func stopAll() {
        watched.removeAll()
        timer?.invalidate()
        timer = nil
    }

    private func ensureTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    private func poll() {
        for (pkg, info) in watched {
            guard let currentMod = Self.modificationDate(of: info.path) else { continue }
            if currentMod > info.lastMod {
                watched[pkg] = (info.path, currentMod)
                onChange?(pkg, info.path)
            }
        }
    }

    private static func modificationDate(of path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}
