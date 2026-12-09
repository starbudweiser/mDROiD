import Foundation

enum AppThemeMode: String, CaseIterable, Codable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
}

enum PresenceMode: String, CaseIterable, Codable, Identifiable {
    case dockOnly, dockAndMenuBar, menuBarOnly
    var id: String { rawValue }
}

enum PowerProfile: String, CaseIterable, Codable, Identifiable {
    case eco, balanced, performance
    var id: String { rawValue }

    var vCPUs: Int {
        switch self {
        case .eco: return 2
        case .balanced: return 4
        case .performance: return 6
        }
    }

    var memoryMB: Int {
        switch self {
        case .eco: return 2048
        case .balanced: return 4096
        case .performance: return 6144
        }
    }
}

enum ScreenOrientation: String, CaseIterable, Codable {
    case portrait, landscape
}

struct ScreenProfile: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let width: Int
    let height: Int
    let dpi: Int

    static let presets: [ScreenProfile] = [
        ScreenProfile(id: "pixel9", name: "Pixel 9", width: 1080, height: 2424, dpi: 420),
        ScreenProfile(id: "compact", name: "Compact", width: 720, height: 1600, dpi: 320),
        ScreenProfile(id: "tablet11", name: "Tablette 11\"", width: 1600, height: 2560, dpi: 320),
        ScreenProfile(id: "fold", name: "Pliable", width: 1840, height: 2208, dpi: 380)
    ]

    func dimensions(for orientation: ScreenOrientation) -> (width: Int, height: Int) {
        orientation == .portrait ? (width, height) : (height, width)
    }

    func scrcpySpec(for orientation: ScreenOrientation) -> String {
        let d = dimensions(for: orientation)
        return "\(d.width)x\(d.height)/\(dpi)"
    }
}

enum TargetKind: String, Codable {
    case qemuVM
    case avd
    case usbDevice
    case wifiDevice

    var shortBadge: String {
        switch self {
        case .qemuVM: return "VM"
        case .avd: return "AV"
        case .usbDevice: return "US"
        case .wifiDevice: return "WF"
        }
    }
}

enum TargetStatus: String, Codable {
    case running
    case starting
    case stopped
    case connected
    case offline

    var isOnline: Bool {
        self == .running || self == .connected
    }
}

struct AndroidTarget: Identifiable, Equatable, Codable {
    let id: String
    var name: String
    var kind: TargetKind
    var serial: String
    var osVersion: String
    var status: TargetStatus
    var cpuPercent: Double = 0
    var memoryUsedMB: Int = 0
    var memoryTotalMB: Int = 4096
    var imagePath: String? = nil
}

struct AndroidApp: Identifiable, Equatable, Codable {
    var id: String { packageName }
    var name: String
    var packageName: String
    var versionName: String
    var versionCode: String
    var apkPath: String?
    var sizeBytes: Int64
    var isDevApp: Bool
    var isSystemApp: Bool
    var isRunningWindow: Bool = false
    var hasDockLauncher: Bool = false
    var isWatchingAPK: Bool = false
    var hasNewerBuild: Bool = false
    var lastModified: Date?
    var tileColorHex: String

    var initials: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2))
    }
}

struct BridgeSettings: Codable, Equatable {
    var notifications: Bool = true
    var clipboard: Bool = true
    var gamepads: Bool = false
    var audioMic: Bool = true
}

enum LogLevel: String, CaseIterable, Codable {
    case verbose = "V"
    case debug = "D"
    case info = "I"
    case warning = "W"
    case error = "E"

    var rank: Int {
        switch self {
        case .verbose: return 0
        case .debug: return 1
        case .info: return 2
        case .warning: return 3
        case .error: return 4
        }
    }
}

struct LogEntry: Identifiable, Equatable {
    let id = UUID()
    let timestamp: String
    let level: LogLevel
    let tag: String
    let message: String
}

enum AppFilter: String, CaseIterable, Identifiable {
    case all, dev, active
    var id: String { rawValue }
}

struct ToolCheck: Identifiable, Equatable {
    let id: String
    let name: String
    let detail: String
    var path: String?
    let brewFormula: String?

    var isInstalled: Bool { path != nil }
}

struct PersistedConfig: Codable {
    var theme: AppThemeMode = .dark
    var presence: PresenceMode = .dockAndMenuBar
    var powerProfile: PowerProfile = .balanced
    var screenProfileID: String = "pixel9"
    var orientation: ScreenOrientation = .portrait
    var bridges: BridgeSettings = BridgeSettings()
    var vmImagePath: String? = nil
    var customQemuPath: String = ""
    var customAdbPath: String = ""
    var customScrcpyPath: String = ""
    var watchedAPKs: [String: String] = [:] // packageName -> apkPath
    var trackedDevApps: [AndroidApp] = []
}
