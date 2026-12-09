import Foundation

enum Paths {
    static var isDev: Bool {
        Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true
    }

    static var appSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folderName = isDev ? "mDROÎD Dev" : "mDROÎD"
        let url = base.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var imagesDirectory: URL {
        let url = appSupportDirectory.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var screenshotsDirectory: URL {
        let url = appSupportDirectory.appendingPathComponent("Captures", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var dockLaunchersDirectory: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folderName = isDev ? "mDROÎD Dev Apps" : "mDROÎD Apps"
        let url = home
            .appendingPathComponent("Applications", isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static var stateFileURL: URL {
        appSupportDirectory.appendingPathComponent("state.json")
    }
}
