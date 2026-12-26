import AppKit
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var config: PersistedConfig
    @Published var tools: [ToolCheck] = []
    @Published var targets: [AndroidTarget] = []
    @Published var selectedTargetID: String = "qemu-mdroid"
    @Published var apps: [AndroidApp] = []
    @Published var selectedAppPackage: String?
    @Published var searchQuery: String = ""
    @Published var appFilter: AppFilter = .all
    @Published var logEntries: [LogEntry] = []
    @Published var minLogLevel: LogLevel = .info
    @Published var sidebarCollapsed: Bool = false

    @Published var showOnboarding: Bool = false
    @Published var showInstallSheet: Bool = false
    @Published var pendingAPKPath: String?
    @Published var isInstallingBrew: Bool = false
    private var installsInProgress = 0
    private var rotationChanged: Set<String> = []
    @Published var isDownloadingImage: Bool = false
    @Published var isExtractingImage: Bool = false
    @Published var imageDownloadProgress: Double = 0
    @Published var statusBanner: String?
    @Published var statusIsError: Bool = false

    let vmManager = VMManager()
    let adbClient = ADBClient()
    let scrcpyLauncher = ScrcpyLauncher()
    let apkWatcher = APKWatcher()
    let macBridges = MacBridges()

    private var telemetryTimer: Timer?
    private let demoMode: Bool

    init(demoMode: Bool = false) {
        self.demoMode = demoMode
        self.config = Self.loadConfig()
        Theme.apply(config.theme)

        apkWatcher.onChange = { [weak self] pkg, path in
            Task { @MainActor in
                await self?.handleWatchedAPKChanged(packageName: pkg, apkPath: path)
            }
        }

        for (pkg, path) in config.watchedAPKs {
            apkWatcher.watch(packageName: pkg, apkPath: path)
        }

        if demoMode {
            loadDemoData()
        } else {
            refreshEnvironment()
        }

        startTelemetryLoop()
    }

    var selectedTarget: AndroidTarget? {
        targets.first(where: { $0.id == selectedTargetID }) ?? targets.first
    }

    var selectedScreenProfile: ScreenProfile {
        ScreenProfile.presets.first(where: { $0.id == config.screenProfileID }) ?? ScreenProfile.presets[1]
    }

    var effectiveScreenProfile: ScreenProfile {
        selectedScreenProfile.resolved(for: selectedTarget)
    }

    var filteredApps: [AndroidApp] {
        apps.filter { app in
            switch appFilter {
            case .all: break
            case .dev: if !app.isDevApp { return false }
            case .active: if !app.isRunningWindow { return false }
            }
            if searchQuery.trimmingCharacters(in: .whitespaces).isEmpty { return true }
            let q = searchQuery.lowercased()
            return app.name.lowercased().contains(q) || app.packageName.lowercased().contains(q)
        }
    }

    var filteredLogs: [LogEntry] {
        logEntries.filter { $0.level.rank >= minLogLevel.rank }
    }

    var activeWindowsCount: Int {
        apps.filter(\.isRunningWindow).count
    }

    var isBusy: Bool {
        isInstallingBrew || isDownloadingImage || installsInProgress > 0
            || vmManager.isQemuRunning || vmManager.hasRunningAVD || !scrcpyLauncher.activePackageNames.isEmpty
    }

    // MARK: - Persistence

    private static func loadConfig() -> PersistedConfig {
        guard let data = try? Data(contentsOf: Paths.stateFileURL),
              let decoded = try? JSONDecoder().decode(PersistedConfig.self, from: data) else {
            return PersistedConfig()
        }
        // Les versions ≤ 1.1.2 enregistraient un paquet inventé « dev.local.… » lors d'une réinstallation.
        var cleaned = decoded
        cleaned.trackedDevApps.removeAll { $0.packageName.hasPrefix("dev.local.") }
        cleaned.watchedAPKs = cleaned.watchedAPKs.filter { !$0.key.hasPrefix("dev.local.") }
        return cleaned
    }

    func saveConfig() {
        guard !demoMode else { return }
        if let data = try? JSONEncoder().encode(config) {
            try? data.write(to: Paths.stateFileURL, options: .atomic)
        }
    }

    func setTheme(_ mode: AppThemeMode) {
        config.theme = mode
        Theme.apply(mode)
        saveConfig()
    }

    func setPowerProfile(_ profile: PowerProfile) {
        config.powerProfile = profile
        if let idx = targets.firstIndex(where: { $0.id == "qemu-mdroid" }) {
            targets[idx].memoryTotalMB = profile.memoryMB
        }
        saveConfig()
    }

    func setOrientation(_ orientation: ScreenOrientation) {
        guard config.orientation != orientation else { return }
        config.orientation = orientation
        saveConfig()
        applyOrientationToActiveTarget()
    }

    func setScreenProfile(_ id: String) {
        guard config.screenProfileID != id else { return }
        config.screenProfileID = id
        saveConfig()
        relaunchActiveAppWindows()
    }

    func toggleOrientation() {
        setOrientation(config.orientation == .portrait ? .landscape : .portrait)
    }

    private func applyOrientationToActiveTarget() {
        guard !demoMode, let target = selectedTarget, target.status.isOnline else { return }
        let orientation = config.orientation
        Task { [weak self] in
            guard let self else { return }
            if let adb = EnvironmentService.shared.locate("adb", customPath: self.config.customAdbPath) {
                // La valeur d'origine est mémorisée avant la première modification, et gardée même après un arrêt brutal.
                if self.config.savedRotation?[target.serial] == nil,
                   let original = await self.adbClient.rotationSettings(adbPath: adb, serial: target.serial) {
                    self.config.savedRotation = (self.config.savedRotation ?? [:]).merging([target.serial: original]) { first, _ in first }
                    self.saveConfig()
                }
                self.rotationChanged.insert(target.serial)
                _ = await self.adbClient.setOrientation(adbPath: adb, serial: target.serial, orientation: orientation)
            }
            self.relaunchActiveAppWindows()
        }
    }

    /// Rend à l'appareil ses réglages de rotation. Un appareil absent reste en attente jusqu'à sa prochaine détection.
    private func restoreRotation(serials: [String]) {
        guard !demoMode, let saved = config.savedRotation,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else { return }
        for serial in serials {
            guard let values = saved[serial], ADBClient.restoreRotation(adbPath: adb, serial: serial, values: values) else { continue }
            config.savedRotation?.removeValue(forKey: serial)
            rotationChanged.remove(serial)
        }
        saveConfig()
    }

    private func relaunchActiveAppWindows() {
        guard !demoMode, let target = selectedTarget, target.status.isOnline else { return }
        guard let scrcpy = EnvironmentService.shared.locate("scrcpy", customPath: config.customScrcpyPath) else { return }
        let profile = effectiveScreenProfile
        let orientation = config.orientation
        let runningApps = apps.filter(\.isRunningWindow)
        for app in runningApps {
            try? scrcpyLauncher.relaunchAppWindow(
                scrcpyPath: scrcpy,
                serial: target.serial,
                app: app,
                screenProfile: profile,
                orientation: orientation,
                enableAudio: config.bridges.audioMic,
                enableClipboard: config.bridges.clipboard,
                enableGamepads: config.bridges.gamepads
            ) { [weak self] pkg in
                if let idx = self?.apps.firstIndex(where: { $0.packageName == pkg }) {
                    self?.apps[idx].isRunningWindow = false
                }
            }
        }
    }

    // MARK: - Environment & Discovery

    func refreshEnvironment() {
        tools = EnvironmentService.shared.inspectTools(config: config)
        let hasAnyCore = tools.first(where: { $0.id == "adb" })?.isInstalled == true
        showOnboarding = !hasAnyCore && !demoMode

        Task {
            await refreshTargets()
            await refreshApps()
        }
    }

    func refreshTargets() async {
        guard !demoMode else { return }

        var discovered: [AndroidTarget] = []
        let img = EnvironmentService.shared.resolveVMImage(customPath: config.vmImagePath)
        let vmStatus: TargetStatus = vmManager.isQemuRunning ? .running : .stopped
        discovered.append(AndroidTarget(
            id: "qemu-mdroid",
            name: L.t("vm.default_name"),
            kind: .qemuVM,
            serial: "127.0.0.1:5555",
            osVersion: img != nil ? "LineageOS 23.2 (ARM64)" : L.t("vm.no_image"),
            status: vmStatus,
            cpuPercent: 0,
            memoryUsedMB: 0,
            memoryTotalMB: config.powerProfile.memoryMB,
            imagePath: img
        ))

        // AVDs locaux
        for avd in EnvironmentService.shared.discoverAVDs() {
            discovered.append(AndroidTarget(
                id: "avd-\(avd)",
                name: "\(avd) (AVD)",
                kind: .avd,
                serial: avd,
                osVersion: "Android SDK",
                status: vmManager.isAVDRunning(avd) ? .starting : .stopped,
                avdName: avd
            ))
        }

        // Appareils ADB connectés (USB / Wi-Fi / émulateurs)
        if let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) {
            let devices = await adbClient.listDevices(adbPath: adb)
            for dev in devices {
                if dev.serial == "127.0.0.1:5555" {
                    if let idx = discovered.firstIndex(where: { $0.id == "qemu-mdroid" }) {
                        discovered[idx].status = dev.state == "device" ? .running : .offline
                        if dev.state == "device", let metrics = await adbClient.displayMetrics(adbPath: adb, serial: dev.serial) {
                            discovered[idx].screenWidth = metrics.width
                            discovered[idx].screenHeight = metrics.height
                            discovered[idx].screenDPI = metrics.dpi
                        }
                    }
                    continue
                }
                // Un émulateur démarré ici garde sa ligne et reçoit son numéro adb.
                if dev.serial.hasPrefix("emulator-"),
                   let name = await adbClient.avdName(adbPath: adb, serial: dev.serial),
                   vmManager.isAVDRunning(name),
                   let idx = discovered.firstIndex(where: { $0.avdName == name }) {
                    if dev.state == "device" {
                        discovered[idx].serial = dev.serial
                        discovered[idx].status = .running
                        discovered[idx].osVersion = await adbClient.androidVersion(adbPath: adb, serial: dev.serial)
                        if let metrics = await adbClient.displayMetrics(adbPath: adb, serial: dev.serial) {
                            discovered[idx].screenWidth = metrics.width
                            discovered[idx].screenHeight = metrics.height
                            discovered[idx].screenDPI = metrics.dpi
                        }
                    }
                    continue
                }
                let ver = dev.state == "device" ? await adbClient.androidVersion(adbPath: adb, serial: dev.serial) : dev.state
                let metrics = dev.state == "device" ? await adbClient.displayMetrics(adbPath: adb, serial: dev.serial) : nil
                let kind: TargetKind = dev.serial.contains(":") ? .wifiDevice : (dev.serial.hasPrefix("emulator-") ? .avd : .usbDevice)
                discovered.append(AndroidTarget(
                    id: "adb-\(dev.serial)",
                    name: dev.model,
                    kind: kind,
                    serial: dev.serial,
                    osVersion: ver,
                    status: dev.state == "device" ? .connected : .offline,
                    screenWidth: metrics?.width,
                    screenHeight: metrics?.height,
                    screenDPI: metrics?.dpi
                ))
            }
        }

        targets = discovered
        // Restes d'une session interrompue (plantage, appareil débranché avant la fermeture).
        let leftovers = discovered.filter { $0.status.isOnline && !rotationChanged.contains($0.serial) }.map(\.serial)
            .filter { config.savedRotation?[$0] != nil }
        if !leftovers.isEmpty { restoreRotation(serials: leftovers) }
        if !targets.contains(where: { $0.id == selectedTargetID }), let first = targets.first {
            selectedTargetID = first.id
        }
    }

    func refreshApps() async {
        guard !demoMode else { return }
        guard let target = selectedTarget, target.status.isOnline,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else {
            apps = config.trackedDevApps
            return
        }

        var loaded = await adbClient.listPackages(adbPath: adb, serial: target.serial, trackedDevApps: config.trackedDevApps)
        let running = scrcpyLauncher.activePackageNames
        for i in loaded.indices {
            loaded[i].isRunningWindow = running.contains(loaded[i].packageName)
            loaded[i].isWatchingAPK = config.watchedAPKs[loaded[i].packageName] != nil
        }
        let previous = apps
        apps = loaded
        if let selected = selectedAppPackage, !loaded.contains(where: { $0.packageName == selected }) {
            selectedAppPackage = neighborPackage(of: selected, in: previous, keeping: loaded)
        }
        if selectedAppPackage == nil {
            selectedAppPackage = apps.first?.packageName
        }
        restartLogcat()
    }

    /// Après la disparition d'une ligne : voisin du dessous, sinon celui du dessus, sinon rien.
    private func neighborPackage(of package: String, in previous: [AndroidApp], keeping current: [AndroidApp]) -> String? {
        guard let index = previous.firstIndex(where: { $0.packageName == package }) else { return nil }
        let alive = Set(current.map(\.packageName))
        let below = previous[(index + 1)...].first { alive.contains($0.packageName) }
        let above = previous[..<index].last { alive.contains($0.packageName) }
        return (below ?? above)?.packageName
    }

    // MARK: - VM Lifecycle

    func startSelectedTarget() {
        guard let target = selectedTarget else { return }
        if target.kind == .qemuVM {
            guard let qemu = EnvironmentService.shared.locate("qemu-system-aarch64", customPath: config.customQemuPath) else {
                showBanner(L.t("err.no_qemu"), isError: true)
                return
            }
            guard let img = EnvironmentService.shared.resolveVMImage(customPath: config.vmImagePath) else {
                showBanner(L.t("err.no_image"), isError: true)
                return
            }
            updateTargetStatus(id: target.id, status: .starting)
            do {
                try vmManager.startQemu(qemuPath: qemu, imagePath: img, profile: config.powerProfile) { [weak self] _ in
                    self?.updateTargetStatus(id: target.id, status: .stopped)
                }
                Task {
                    if let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) {
                        var connected = false
                        for _ in 0..<30 {
                            guard vmManager.isQemuRunning else { return }
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            _ = await adbClient.connectLocalVM(adbPath: adb)
                            let devs = await adbClient.listDevices(adbPath: adb)
                            if devs.contains(where: { $0.serial == "127.0.0.1:5555" && $0.state == "device" }) {
                                connected = true
                                break
                            }
                        }
                        if connected {
                            updateTargetStatus(id: target.id, status: .running)
                            await refreshApps()
                        } else if vmManager.isQemuRunning {
                            updateTargetStatus(id: target.id, status: .running)
                        }
                    } else {
                        updateTargetStatus(id: target.id, status: .running)
                    }
                }
            } catch {
                updateTargetStatus(id: target.id, status: .stopped)
                showBanner(error.localizedDescription, isError: true)
            }
        } else if target.kind == .avd {
            guard let emulator = EnvironmentService.shared.locate("emulator") else {
                showBanner(L.t("err.no_adb"), isError: true)
                return
            }
            updateTargetStatus(id: target.id, status: .starting)
            do {
                let avd = target.avdName ?? target.serial
                try vmManager.startAVD(emulatorPath: emulator, avdName: avd) { [weak self] _ in
                    self?.updateTargetStatus(id: target.id, status: .stopped)
                    Task { await self?.refreshTargets() }
                }
                Task {
                    // Le démarrage d'un émulateur prend de quelques secondes à plusieurs minutes.
                    for _ in 0..<90 {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        guard vmManager.isAVDRunning(avd) else { return }
                        await refreshTargets()
                        if targets.first(where: { $0.id == target.id })?.status == .running {
                            await refreshApps()
                            return
                        }
                    }
                }
            } catch {
                updateTargetStatus(id: target.id, status: .stopped)
                showBanner(error.localizedDescription, isError: true)
            }
        }
    }

    func stopSelectedTarget() {
        guard let target = selectedTarget else { return }
        if target.kind == .qemuVM {
            restoreRotation(serials: [target.serial])
            vmManager.stopQemu()
            updateTargetStatus(id: target.id, status: .stopped)
        } else if target.kind == .avd {
            restoreRotation(serials: [target.serial])
            vmManager.stopAVD(target.avdName ?? target.serial)
            updateTargetStatus(id: target.id, status: .stopped)
        }
        adbClient.stopLogcat()
    }

    func restartSelectedTarget() {
        stopSelectedTarget()
        Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            startSelectedTarget()
        }
    }

    private func updateTargetStatus(id: String, status: TargetStatus) {
        if let idx = targets.firstIndex(where: { $0.id == id }) {
            targets[idx].status = status
        }
    }

    // MARK: - App Actions (APK, scrcpy, DockBridge, Logcat)

    func openApp(_ app: AndroidApp) {
        guard let target = selectedTarget else { return }
        guard let scrcpy = EnvironmentService.shared.locate("scrcpy", customPath: config.customScrcpyPath) else {
            showBanner(L.t("err.no_scrcpy"), isError: true)
            return
        }
        do {
            try scrcpyLauncher.launchAppWindow(
                scrcpyPath: scrcpy,
                serial: target.serial,
                app: app,
                screenProfile: effectiveScreenProfile,
                orientation: config.orientation,
                enableAudio: config.bridges.audioMic,
                enableClipboard: config.bridges.clipboard,
                enableGamepads: config.bridges.gamepads
            ) { [weak self] pkg in
                if let idx = self?.apps.firstIndex(where: { $0.packageName == pkg }) {
                    self?.apps[idx].isRunningWindow = false
                }
            }
            if let idx = apps.firstIndex(where: { $0.packageName == app.packageName }) {
                apps[idx].isRunningWindow = true
            }
            selectedAppPackage = app.packageName
            restartLogcat()
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func openFullDisplay() {
        guard let target = selectedTarget else { return }
        guard let scrcpy = EnvironmentService.shared.locate("scrcpy", customPath: config.customScrcpyPath) else {
            showBanner(L.t("err.no_scrcpy"), isError: true)
            return
        }
        do {
            try scrcpyLauncher.launchFullMirror(
                scrcpyPath: scrcpy,
                serial: target.serial,
                title: target.name,
                screenProfile: effectiveScreenProfile,
                orientation: config.orientation,
                enableAudio: config.bridges.audioMic,
                enableClipboard: config.bridges.clipboard,
                enableGamepads: config.bridges.gamepads
            )
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func installAPK(
        path: String,
        createDockLauncher: Bool,
        watchAPK: Bool,
        openLogcat: Bool
    ) async {
        guard let target = selectedTarget else { return }
        guard let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else {
            showBanner(L.t("err.no_adb"), isError: true)
            return
        }
        let fileName = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        installsInProgress += 1
        defer { installsInProgress -= 1 }
        let manifestPkg = APKManifest.packageName(apkPath: path)
        let beforePkgs = Set((await adbClient.listPackages(adbPath: adb, serial: target.serial, trackedDevApps: [])).map(\.packageName))
        let res = await adbClient.installAPK(adbPath: adb, serial: target.serial, apkPath: path)
        if !res.succeeded {
            showBanner(res.stderr.isEmpty ? res.stdout : res.stderr, isError: true)
            return
        }

        let afterPkgs = await adbClient.listPackages(adbPath: adb, serial: target.serial, trackedDevApps: [])
        let detectedPkg = manifestPkg
            ?? afterPkgs.first(where: { !beforePkgs.contains($0.packageName) })?.packageName
            ?? config.trackedDevApps.first(where: { $0.apkPath == path })?.packageName
        let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int64) ?? 0

        // Sans identifiant de paquet certain, on n'enregistre ni suivi, ni surveillance, ni lanceur.
        if let pkg = detectedPkg {
            let previous = config.trackedDevApps.first(where: { $0.packageName == pkg })
            var devApp = AndroidApp(
                name: previous?.name ?? fileName,
                packageName: pkg,
                versionName: "debug",
                versionCode: "1",
                apkPath: path,
                sizeBytes: size,
                isDevApp: true,
                isSystemApp: false,
                hasDockLauncher: DockBridge.hasLauncher(packageName: pkg),
                isWatchingAPK: watchAPK,
                lastModified: Date(),
                tileColorHex: "0a84ff"
            )

            if createDockLauncher, let scrcpy = EnvironmentService.shared.locate("scrcpy", customPath: config.customScrcpyPath) {
                let profile = effectiveScreenProfile
                let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                let winSize = profile.windowSize(for: config.orientation, visibleFrame: visibleFrame)
                let launcher = try? DockBridge.createLauncher(
                    for: devApp,
                    serial: target.serial,
                    scrcpyPath: scrcpy,
                    screenSpec: profile.scrcpySpec(for: config.orientation),
                    windowSize: winSize,
                    bridges: config.bridges
                )
                if launcher != nil { devApp.hasDockLauncher = true }
            }

            if watchAPK {
                config.watchedAPKs[pkg] = path
                apkWatcher.watch(packageName: pkg, apkPath: path)
            } else {
                config.watchedAPKs.removeValue(forKey: pkg)
                apkWatcher.unwatch(packageName: pkg)
            }

            config.trackedDevApps.removeAll(where: { $0.packageName == pkg })
            config.trackedDevApps.insert(devApp, at: 0)
            saveConfig()
        }

        showBanner(L.t("status.apk_installed", fileName), isError: false)
        if config.bridges.notifications {
            macBridges.postNotification(title: "mDROÏD", body: L.t("status.apk_installed", fileName))
        }
        await refreshApps()
        if openLogcat, let pkg = detectedPkg {
            selectedAppPackage = pkg
            restartLogcat()
        }
    }

    func reinstallApp(_ app: AndroidApp) {
        guard let apkPath = app.apkPath, FileManager.default.fileExists(atPath: apkPath) else {
            pendingAPKPath = nil
            showInstallSheet = true
            return
        }
        Task {
            await installAPK(
                path: apkPath,
                createDockLauncher: app.hasDockLauncher,
                watchAPK: app.isWatchingAPK,
                openLogcat: false
            )
            if let idx = apps.firstIndex(where: { $0.packageName == app.packageName }) {
                apps[idx].hasNewerBuild = false
            }
        }
    }

    func createDockLauncher(for app: AndroidApp) {
        guard let target = selectedTarget,
              let scrcpy = EnvironmentService.shared.locate("scrcpy", customPath: config.customScrcpyPath) else {
            showBanner(L.t("err.no_scrcpy"), isError: true)
            return
        }
        do {
            let profile = effectiveScreenProfile
            let visibleFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let winSize = profile.windowSize(for: config.orientation, visibleFrame: visibleFrame)
            _ = try DockBridge.createLauncher(
                for: app,
                serial: target.serial,
                scrcpyPath: scrcpy,
                screenSpec: profile.scrcpySpec(for: config.orientation),
                windowSize: winSize,
                bridges: config.bridges
            )
            if let idx = apps.firstIndex(where: { $0.packageName == app.packageName }) {
                apps[idx].hasDockLauncher = true
            }
            showBanner(L.t("status.dock_created"), isError: false)
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func clearData(for app: AndroidApp) {
        guard let target = selectedTarget,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else { return }
        Task {
            let res = await adbClient.clearAppData(adbPath: adb, serial: target.serial, packageName: app.packageName)
            if !res.succeeded || !res.stdout.contains("Success") { showFailure(res) }
        }
    }

    func uninstallApp(_ app: AndroidApp) {
        guard let target = selectedTarget,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else { return }
        Task {
            let res = await adbClient.uninstallPackage(adbPath: adb, serial: target.serial, packageName: app.packageName)
            guard res.succeeded, res.stdout.contains("Success") else {
                showFailure(res)
                return
            }
            DockBridge.removeLaunchers(packageName: app.packageName)
            apkWatcher.unwatch(packageName: app.packageName)
            config.watchedAPKs.removeValue(forKey: app.packageName)
            config.trackedDevApps.removeAll(where: { $0.packageName == app.packageName })
            saveConfig()
            await refreshApps()
        }
    }

    func captureScreenshot() {
        guard let target = selectedTarget,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else {
            showBanner(L.t("err.no_adb"), isError: true)
            return
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "mDROiD-\(formatter.string(from: Date())).png"
        let outURL = Paths.screenshotsDirectory.appendingPathComponent(name)
        Task {
            let ok = await adbClient.takeScreenshot(adbPath: adb, serial: target.serial, outputURL: outURL)
            if ok {
                showBanner(L.t("status.screenshot_saved", name), isError: false)
                NSWorkspace.shared.activateFileViewerSelecting([outURL])
            } else {
                showBanner(L.t("err.screenshot"), isError: true)
            }
        }
    }

    func installHomebrewDependencies() {
        let missing = tools.filter { !$0.isInstalled }.compactMap(\.brewFormula)
        guard !missing.isEmpty else {
            showOnboarding = false
            return
        }
        isInstallingBrew = true
        Task {
            let res = await EnvironmentService.shared.installMissingWithHomebrew(formulas: missing)
            isInstallingBrew = false
            if res.succeeded {
                refreshEnvironment()
            } else {
                showBanner(res.stderr.isEmpty ? L.t("err.no_brew") : res.stderr, isError: true)
            }
        }
    }

    func downloadLineageImage() {
        guard !isDownloadingImage else { return }
        guard !vmManager.isQemuRunning else {
            showBanner(L.t("err.vm_running"), isError: true)
            return
        }
        isDownloadingImage = true
        isExtractingImage = false
        imageDownloadProgress = 0
        Task { [weak self] in
            do {
                let imgPath = try await EnvironmentService.shared.downloadLineageImage { fraction, extracting in
                    Task { @MainActor in
                        self?.imageDownloadProgress = fraction
                        self?.isExtractingImage = extracting
                    }
                }
                guard let self else { return }
                self.config.vmImagePath = imgPath
                self.saveConfig()
                self.isDownloadingImage = false
                self.isExtractingImage = false
                self.refreshEnvironment()
                self.showBanner(L.t("status.image_ready"), isError: false)
            } catch {
                guard let self else { return }
                self.isDownloadingImage = false
                self.isExtractingImage = false
                self.showBanner(error.localizedDescription, isError: true)
            }
        }
    }

    func restartLogcat() {
        guard !demoMode else { return }
        guard let target = selectedTarget, target.status.isOnline,
              let adb = EnvironmentService.shared.locate("adb", customPath: config.customAdbPath) else {
            adbClient.stopLogcat()
            return
        }
        adbClient.startLogcat(adbPath: adb, serial: target.serial, packageName: selectedAppPackage) { [weak self] entry in
            Task { @MainActor in
                guard let self else { return }
                self.logEntries.append(entry)
                if self.logEntries.count > 200 {
                    self.logEntries.removeFirst(self.logEntries.count - 200)
                }
            }
        }
    }

    func copyLogs() {
        let text = filteredLogs.map { "\($0.timestamp) \($0.level.rawValue)/\($0.tag): \($0.message)" }.joined(separator: "\n")
        macBridges.copyToClipboard(text)
    }

    func clearLogs() {
        logEntries.removeAll()
    }

    func shutdown() {
        telemetryTimer?.invalidate()
        adbClient.stopLogcat()
        restoreRotation(serials: Array((config.savedRotation ?? [:]).keys))
        apkWatcher.stopAll()
        scrcpyLauncher.stopAll()
        vmManager.stopAll()
    }

    // MARK: - Private

    private func handleWatchedAPKChanged(packageName: String, apkPath: String) async {
        if let idx = apps.firstIndex(where: { $0.packageName == packageName }) {
            apps[idx].hasNewerBuild = true
        }
        await installAPK(path: apkPath, createDockLauncher: false, watchAPK: true, openLogcat: false)
    }

    private func startTelemetryLoop() {
        telemetryTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.demoMode else { return }
                if self.vmManager.isQemuRunning {
                    let usage = await self.vmManager.sampleQemuUsage()
                    if let idx = self.targets.firstIndex(where: { $0.id == "qemu-mdroid" }) {
                        self.targets[idx].cpuPercent = usage.cpu
                        self.targets[idx].memoryUsedMB = usage.memoryMB
                    }
                }
                Updater.shared.tick(busy: self.isBusy)
            }
        }
    }

    private func showFailure(_ res: CommandResult) {
        let detail = (res.stderr.isEmpty ? res.stdout : res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        showBanner(L.t("err.action", detail), isError: true)
    }

    private func showBanner(_ message: String, isError: Bool) {
        statusBanner = message
        statusIsError = isError
        Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if statusBanner == message {
                statusBanner = nil
            }
        }
    }

    // MARK: - Demo data (uniquement avec --demo pour validation visuelle en .dev)

    private func loadDemoData() {
        showOnboarding = false
        targets = [
            AndroidTarget(id: "qemu-mdroid", name: L.t("vm.default_name"), kind: .qemuVM, serial: "127.0.0.1:5555", osVersion: "LineageOS 23.2 (ARM64)", status: .running, cpuPercent: 11, memoryUsedMB: 1430, memoryTotalMB: 4096),
            AndroidTarget(id: "avd-pixel9", name: "Pixel 9 API 35 (AVD)", kind: .avd, serial: "Pixel_9_API_35", osVersion: "Android SDK", status: .stopped),
            AndroidTarget(id: "usb-pixel8", name: "Pixel 8 Pro (USB)", kind: .usbDevice, serial: "38121FDH300", osVersion: "Android 15", status: .connected)
        ]
        selectedTargetID = "qemu-mdroid"
        apps = [
            AndroidApp(name: "mNOTES Debug", packageName: "com.example.mnotes.debug", versionName: "0.4.2", versionCode: "42", apkPath: "/tmp/app-debug.apk", sizeBytes: 29_779_558, isDevApp: true, isSystemApp: false, isRunningWindow: true, hasDockLauncher: true, isWatchingAPK: true, lastModified: Date().addingTimeInterval(-240), tileColorHex: "0a84ff"),
            AndroidApp(name: "SkyCompanion", packageName: "com.example.skycompanion", versionName: "1.1.0-rc2", versionCode: "110", apkPath: "/tmp/sky.apk", sizeBytes: 43_201_331, isDevApp: true, isSystemApp: false, isRunningWindow: false, hasDockLauncher: true, isWatchingAPK: false, lastModified: Date().addingTimeInterval(-86400), tileColorHex: "5e5ce6"),
            AndroidApp(name: "ChronoLab", packageName: "com.example.chronolab.debug", versionName: "0.9.1", versionCode: "91", apkPath: "/tmp/chrono.apk", sizeBytes: 17_616_076, isDevApp: true, isSystemApp: false, isRunningWindow: false, hasDockLauncher: false, isWatchingAPK: false, hasNewerBuild: true, lastModified: Date().addingTimeInterval(-720), tileColorHex: "30d158"),
            AndroidApp(name: "F-Droid", packageName: "org.fdroid.fdroid", versionName: "1.21.1", versionCode: "1021", apkPath: nil, sizeBytes: 12_687_769, isDevApp: false, isSystemApp: false, tileColorHex: "ff9f0a"),
            AndroidApp(name: L.t("app.android_settings"), packageName: "com.android.settings", versionName: "Android 15", versionCode: "35", apkPath: nil, sizeBytes: 0, isDevApp: false, isSystemApp: true, tileColorHex: "8e8e93")
        ]
        selectedAppPackage = "com.example.mnotes.debug"
        logEntries = [
            LogEntry(timestamp: "01:02:14.208", level: .info, tag: "MainActivity", message: "onCreate: restored 14 notes from Room DB in 18ms"),
            LogEntry(timestamp: "01:02:14.412", level: .info, tag: "VirtDisplay", message: "scrcpy stream attached · displayId=2 · 1080x2424@60Hz"),
            LogEntry(timestamp: "01:02:15.004", level: .warning, tag: "SyncWorker", message: "Offline mode enabled (no Play Services) — using local queue")
        ]
    }
}
