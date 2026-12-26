import AppKit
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

    static let deviceAutoID = "device"

    static let presets: [ScreenProfile] = [
        ScreenProfile(id: deviceAutoID, name: "device", width: 0, height: 0, dpi: 0),
        ScreenProfile(id: "pixel9", name: "Pixel 9", width: 1080, height: 2424, dpi: 420),
        ScreenProfile(id: "compact", name: "Compact", width: 720, height: 1600, dpi: 320),
        ScreenProfile(id: "tablet11", name: "Tablette 11\"", width: 1600, height: 2560, dpi: 320),
        ScreenProfile(id: "fold", name: "Pliable", width: 1840, height: 2208, dpi: 380)
    ]

    var isDeviceNative: Bool { id == Self.deviceAutoID }

    var displayName: String {
        switch id {
        case "tablet11": return L.t("screen.tablet")
        case "fold": return L.t("screen.fold")
        default: return name
        }
    }

    func resolved(for target: AndroidTarget?) -> ScreenProfile {
        guard isDeviceNative else { return self }
        if let w = target?.screenWidth, let h = target?.screenHeight, w > 0, h > 0 {
            let d = (target?.screenDPI ?? 0) > 0 ? target!.screenDPI! : 420
            return ScreenProfile(id: Self.deviceAutoID, name: target?.name ?? "Device", width: w, height: h, dpi: d)
        }
        return Self.presets[1]
    }

    func dimensions(for orientation: ScreenOrientation) -> (width: Int, height: Int) {
        let baseW = width > 0 ? width : 1080
        let baseH = height > 0 ? height : 2424
        return orientation == .portrait ? (baseW, baseH) : (baseH, baseW)
    }

    func scrcpySpec(for orientation: ScreenOrientation) -> String {
        let d = dimensions(for: orientation)
        let effectiveDPI = dpi > 0 ? dpi : 420
        return "\(d.width)x\(d.height)/\(effectiveDPI)"
    }

    /// Calcule la taille initiale de la fenêtre macOS (en points) adaptée à l'écran du device
    /// tout en respectant strictement son ratio et la zone visible de l'écran macOS.
    func windowSize(for orientation: ScreenOrientation, visibleFrame: NSRect) -> (width: Int, height: Int) {
        let d = dimensions(for: orientation)
        let effectiveDPI = Double(dpi > 0 ? dpi : 420)
        // Taille logique en dp (160 dpi = 1x) pour une taille visuelle réaliste sur macOS
        let scaleFromDPI = 160.0 / effectiveDPI
        var w = Double(d.width) * scaleFromDPI
        var h = Double(d.height) * scaleFromDPI

        let maxW = max(320.0, visibleFrame.width * 0.84)
        let maxH = max(320.0, (visibleFrame.height - 34.0) * 0.86)

        // Garantir une taille minimale confortable si la densité est très élevée
        let minLongEdge = 540.0
        let longEdge = max(w, h)
        if longEdge < minLongEdge {
            let upScale = minLongEdge / longEdge
            w *= upScale
            h *= upScale
        }

        // Adapter uniformément à l'écran macOS sans déformer le ratio
        let fitScale = min(1.0, maxW / w, maxH / h)
        w *= fitScale
        h *= fitScale

        return (max(240, Int(w.rounded())), max(240, Int(h.rounded())))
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
    var screenWidth: Int? = nil
    var screenHeight: Int? = nil
    var screenDPI: Int? = nil
    /// Nom de l'AVD ; `serial` devient « emulator-… » une fois l'émulateur visible par adb.
    var avdName: String? = nil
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
    /// Réglages de rotation d'avant mDROÏD, par numéro adb : [rotation automatique, rotation manuelle].
    var savedRotation: [String: [String]]? = nil
}
