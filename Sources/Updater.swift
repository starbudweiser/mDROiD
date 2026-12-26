import Foundation
import SwiftUI

enum VersionCompare {
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = parse(candidate)
        let b = parse(current)
        let count = max(a.count, b.count)
        for i in 0..<count {
            let va = i < a.count ? a[i] : 0
            let vb = i < b.count ? b[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }

    private static func parse(_ s: String) -> [Int] {
        s.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            .split(separator: ".")
            .compactMap { Int($0) }
    }
}

@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String)
        case downloading
        case failed(String)
    }

    static let repo = "starbudweiser/mDROiD"
    static let teamID = "35KLMK53PN"
    private let interval: TimeInterval = 24 * 3600

    @Published private(set) var state: State = .idle
    @Published var autoUpdate: Bool {
        didSet { UserDefaults.standard.set(autoUpdate, forKey: "autoUpdate") }
    }

    private var assetURL: URL?
    private var checking = false

    private init() {
        self.autoUpdate = UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true
    }

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    func tick(busy: Bool) {
        guard !Paths.isDev else { return }
        let last = UserDefaults.standard.object(forKey: "updateLastCheck") as? Date ?? .distantPast
        if state == .idle || state == .upToDate, Date().timeIntervalSince(last) > interval, autoUpdate {
            Task { await check() }
        }
        if autoUpdate, !busy, case .available = state {
            Task { await install(busy: busy) }
        }
    }

    func check() async {
        guard !checking, state != .downloading else { return }
        checking = true
        state = .checking
        defer { checking = false }

        do {
            var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 20
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                throw UpdateError.noRelease
            }
            UserDefaults.standard.set(Date(), forKey: "updateLastCheck")
            let assets = json["assets"] as? [[String: Any]] ?? []
            let zip = assets.first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
            guard VersionCompare.isNewer(tag, than: currentVersion) else {
                state = .upToDate
                return
            }
            guard let s = zip?["browser_download_url"] as? String, let url = URL(string: s) else {
                throw UpdateError.noRelease
            }
            assetURL = url
            state = .available(version: tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func install(busy: Bool) async {
        guard !busy, case .available(let version) = state, let url = assetURL else { return }
        state = .downloading
        do {
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("mDROiD-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let (tmp, resp) = try await URLSession.shared.download(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: tmp, to: zip)
            let out = work.appendingPathComponent("out")
            let unzip = await ProcessRunner.run(executable: "/usr/bin/ditto", arguments: ["-x", "-k", zip.path, out.path], timeout: 60)
            guard unzip.succeeded else { throw UpdateError.download }

            let app = out.appendingPathComponent("mDROÏD.app")
            try await verify(app)
            try swapAndRelaunch(new: app, work: work)
        } catch {
            state = .failed(error.localizedDescription)
            _ = version
        }
    }

    private func verify(_ app: URL) async throws {
        let verifyRes = await ProcessRunner.run(executable: "/usr/bin/codesign", arguments: ["--verify", "--deep", "--strict", app.path], timeout: 20)
        guard verifyRes.succeeded else { throw UpdateError.badSignature }
        let info = await ProcessRunner.run(executable: "/usr/bin/codesign", arguments: ["-dv", "--verbose=2", app.path], timeout: 10)
        let combined = info.stdout + info.stderr
        guard combined.contains("TeamIdentifier=\(Self.teamID)") else { throw UpdateError.badSignature }
        guard let plist = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              plist["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let v = plist["CFBundleShortVersionString"] as? String,
              VersionCompare.isNewer(v, than: currentVersion) else {
            throw UpdateError.badVersion
        }
    }

    /// La nouvelle version est copiée à côté et vérifiée avant de toucher à l'appli en place ;
    /// l'ancienne n'est retirée qu'une fois la nouvelle installée, et revient en cas d'échec.
    nonisolated static func swapScript(pid: Int32, newApp: String, target: String, work: String,
                                       opener: String = "/usr/bin/open -g", cleanup: Bool = true) -> String {
        func quoted(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
        let parent = (target as NSString).deletingLastPathComponent
        let token = (work as NSString).lastPathComponent
        let staged = quoted("\(parent)/.mDROiD-new-\(token).app")
        let old = quoted("\(parent)/.mDROiD-old-\(token).app")
        let app = quoted(target)
        let drop = cleanup ? "rm -rf" : ":"
        return """
        #!/bin/sh
        while kill -0 \(pid) 2>/dev/null; do sleep 0.3; done
        fail() { \(drop) \(staged); \(opener) \(app); exit 1; }
        /usr/bin/ditto \(quoted(newApp)) \(staged) || fail
        /usr/bin/codesign --verify --deep --strict \(staged) || fail
        mv \(app) \(old) || fail
        if ! mv \(staged) \(app); then mv \(old) \(app); fail; fi
        \(opener) \(app)
        \(drop) \(old) \(quoted(work))
        """
    }

    private func swapAndRelaunch(new: URL, work: URL) throws {
        let script = work.appendingPathComponent("swap.sh")
        let body = Self.swapScript(pid: ProcessInfo.processInfo.processIdentifier, newApp: new.path,
                                   target: Bundle.main.bundlePath, work: work.path)
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path]
        try p.run()
        NSApp.terminate(nil)
    }

    enum UpdateError: LocalizedError {
        case noRelease, download, badSignature, badVersion
        var errorDescription: String? {
            switch self {
            case .noRelease: return L.t("upd.err.none")
            case .download: return L.t("upd.err.download")
            case .badSignature: return L.t("upd.err.signature")
            case .badVersion: return L.t("upd.err.version")
            }
        }
    }
}
