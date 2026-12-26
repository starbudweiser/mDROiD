import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @ObservedObject var state: AppState
    let openSettings: () -> Void

    private let sidebarWidth: CGFloat = 300
    private var contentLeading: CGFloat { state.sidebarCollapsed ? 8 : sidebarWidth + 16 }
    private var capsulesLeading: CGFloat { state.sidebarCollapsed ? 86 : sidebarWidth + 16 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Theme.chat.ignoresSafeArea()

            // 1. Panneau latéral mat (300 px, posé à 8 px)
            if !state.sidebarCollapsed {
                sidebarView
                    .frame(width: sidebarWidth)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                    .padding(.leading, 8)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            // 2. Barre d'outils en capsules mates flottantes (sans fond)
            if !state.showOnboarding {
                topCapsulesBar
                    .padding(.top, 8)
                    .padding(.leading, capsulesLeading)
                    .padding(.trailing, 8)
            }

            // 3. Carte de contenu principale (rayon 12)
            Group {
                if state.showOnboarding {
                    OnboardingView(state: state)
                        .mat(radius: 12, fill: Theme.win)
                        .padding(.top, 8)
                        .padding(.leading, contentLeading)
                        .padding(.trailing, 8)
                        .padding(.bottom, 8)
                } else {
                    mainContentCard
                        .mat(radius: 12, fill: Theme.win)
                        .padding(.top, 60)
                        .padding(.leading, contentLeading)
                        .padding(.trailing, 8)
                        .padding(.bottom, 8)
                }
            }

            // 4. Feuille flottante Installer APK (rayon 26 + voile scrim)
            if state.showInstallSheet {
                InstallAPKSheet(state: state)
                    .zIndex(20)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 1.0), value: state.sidebarCollapsed)
        .onDrop(of: [UTType.fileURL], isTargeted: nil) { providers in
            handleAPKDrop(providers)
        }
    }

    // MARK: - Sidebar

    private var sidebarView: some View {
        VStack(spacing: 0) {
            // Rangée du haut (46 px) : laisse la place aux boutons de fenêtre à gauche (74 px)
            HStack(spacing: 8) {
                Spacer().frame(width: 72)
                BrandedText("mDROÏD", size: 14, weight: .bold)
                    .foregroundStyle(Theme.text)
                Spacer()
                Button {
                    state.sidebarCollapsed.toggle()
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Theme.text2)
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }
            .frame(height: 46)
            .padding(.horizontal, 10)

            if state.showOnboarding {
                Spacer()
                Text(L.t("onboard.sidebar_hint"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.text2)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.sep, style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                    )
                    .padding(.horizontal, 12)
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        targetsSection
                        vmResourcesSection
                        bridgesSection
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                }

                // Pied du panneau : bouton Installer APK + Réglages
                HStack(spacing: 8) {
                    Button {
                        state.pendingAPKPath = nil
                        state.showInstallSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.accent)
                            Text(L.t("btn.install_apk"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(Theme.text)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(Capsule().fill(Theme.fill))
                    }
                    .buttonStyle(.plain)

                    Button(action: openSettings) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Theme.text)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Theme.fill))
                    }
                    .buttonStyle(.plain)
                    .help(L.t("btn.settings"))
                }
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
        }
        .mat(radius: 13, fill: Theme.solid)
    }

    private var targetsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(L.t("sec.targets"))
                Spacer()
                Text("ADB")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.text2)
            .padding(.horizontal, 10)
            .padding(.top, 4)

            ForEach(state.targets) { target in
                let isSelected = target.id == state.selectedTargetID
                Button {
                    state.selectedTargetID = target.id
                    Task { await state.refreshApps() }
                } label: {
                    HStack(spacing: 10) {
                        Text(target.kind.shortBadge)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(targetTileColor(target.kind))
                            )
                        VStack(alignment: .leading, spacing: 1) {
                            Text(target.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Theme.text)
                                .lineLimit(1)
                            Text("\(target.osVersion) · \(target.serial)")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(Theme.text2)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Circle()
                            .fill(target.status.isOnline ? Theme.green : Theme.text3)
                            .frame(width: 7, height: 7)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Theme.fillPress : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var vmResourcesSection: some View {
        let profile = state.config.powerProfile
        let screen = state.effectiveScreenProfile
        let dims = screen.dimensions(for: state.config.orientation)
        let vm = state.targets.first(where: { $0.id == "qemu-mdroid" })
        let ramGB = Double(vm?.memoryUsedMB ?? 0) / 1024.0

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L.t("sec.vm_resources"))
                Spacer()
                Text("HVF")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.text2)
            .padding(.horizontal, 10)

            VStack(spacing: 6) {
                kvRow(L.t("vm.allocated"), "\(profile.vCPUs) vCPU · \(profile.memoryMB / 1024) \(L.t("unit.gb")) RAM")
                kvRow(L.t("vm.load"), String(format: "%.0f %% · %.1f %@", vm?.cpuPercent ?? 0, ramGB, L.t("unit.gb")))
                kvRow(L.t("vm.screen"), "\(dims.width)×\(dims.height) · \(screen.dpi) dpi")

                HStack(spacing: 2) {
                    orientationSegButton(.portrait, icon: "iphone", label: L.t("settings.orientation.portrait"))
                    orientationSegButton(.landscape, icon: "iphone.landscape", label: L.t("settings.orientation.landscape"))
                }
                .padding(2)
                .background(Capsule().fill(Theme.fill))

                HStack(spacing: 2) {
                    ForEach(PowerProfile.allCases) { p in
                        let active = state.config.powerProfile == p
                        Button {
                            state.setPowerProfile(p)
                        } label: {
                            Text(powerTitle(p))
                                .font(.system(size: 11, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? Theme.onAccent : Theme.text2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(active ? Theme.accent : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Capsule().fill(Theme.fill))
                .padding(.top, 2)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.fill))
        }
    }

    private var bridgesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L.t("sec.bridges"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.text2)
                .padding(.horizontal, 10)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                bridgePill(L.t("bridge.notifications"), active: state.config.bridges.notifications) {
                    state.config.bridges.notifications.toggle()
                    if state.config.bridges.notifications { state.macBridges.requestNotificationPermission() }
                    state.saveConfig()
                }
                bridgePill(L.t("bridge.clipboard"), active: state.config.bridges.clipboard) {
                    state.config.bridges.clipboard.toggle()
                    state.saveConfig()
                }
                let gpLabel = state.macBridges.connectedGamepadsCount > 0
                    ? "\(L.t("bridge.gamepads")) (\(state.macBridges.connectedGamepadsCount))"
                    : L.t("bridge.gamepads")
                bridgePill(gpLabel, active: state.config.bridges.gamepads) {
                    state.config.bridges.gamepads.toggle()
                    state.saveConfig()
                }
                bridgePill(L.t("bridge.audio"), active: state.config.bridges.audioMic) {
                    state.config.bridges.audioMic.toggle()
                    state.saveConfig()
                }
            }
        }
    }

    private func orientationSegButton(_ orientation: ScreenOrientation, icon: String, label: String) -> some View {
        let active = state.config.orientation == orientation
        return Button {
            state.setOrientation(orientation)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(label)
                    .font(.system(size: 11, weight: active ? .semibold : .medium))
            }
            .foregroundStyle(active ? Theme.onAccent : Theme.text2)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(Capsule().fill(active ? Theme.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func bridgePill(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(active ? Theme.green : Theme.text3)
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? Theme.text : Theme.text2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .background(Capsule().fill(active ? Theme.fillPress : Theme.fill))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Top Floating Capsules

    private var topCapsulesBar: some View {
        let target = state.selectedTarget
        let isOnline = target?.status.isOnline == true

        return HStack(spacing: 10) {
            if state.sidebarCollapsed {
                Button {
                    state.sidebarCollapsed = false
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.text)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.solid))
                        .overlay(Circle().strokeBorder(Theme.sep, lineWidth: 0.5))
                }
                .buttonStyle(.plain)
            }

            // Capsule d'identité (44 px)
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.79, blue: 0.44), Color(red: 0.075, green: 0.54, blue: 0.30)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Text("mD")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(target?.name ?? L.t("vm.default_name"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Text("\(statusLabel(target?.status ?? .stopped)) · \(target?.osVersion ?? "")\(isOnline ? " · 60 \(L.t("unit.fps"))" : "")")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.text2)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .frame(height: 44)
            .background(Capsule().fill(Theme.solid))
            .overlay(Capsule().strokeBorder(Theme.sep, lineWidth: 0.5))

            if isOnline {
                capsuleButton(L.t("btn.full_screen"), color: Theme.text) {
                    state.openFullDisplay()
                }
                if target?.kind == .qemuVM || target?.kind == .avd {
                    capsuleButton(L.t("btn.restart"), color: Theme.text) {
                        state.restartSelectedTarget()
                    }
                    capsuleButton(L.t("btn.stop"), color: Theme.red) {
                        state.stopSelectedTarget()
                    }
                }
            } else if target?.kind == .qemuVM || target?.kind == .avd {
                Button {
                    state.startSelectedTarget()
                } label: {
                    Text(L.t("btn.start"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 8)

            capsuleButton(L.t("btn.capture"), color: Theme.text) {
                state.captureScreenshot()
            }

            Button {
                state.toggleOrientation()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: state.config.orientation == .portrait ? "iphone" : "iphone.landscape")
                        .font(.system(size: 13, weight: .medium))
                    Text(state.config.orientation == .portrait ? L.t("settings.orientation.portrait") : L.t("settings.orientation.landscape"))
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(Capsule().fill(Theme.solid))
                .overlay(Capsule().strokeBorder(Theme.sep, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .help(L.t("btn.rotate"))
        }
        .frame(height: 44)
    }

    private func capsuleButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(color)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(Capsule().fill(Theme.solid))
                .overlay(Capsule().strokeBorder(Theme.sep, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Main Content Card

    private var mainContentCard: some View {
        VStack(spacing: 12) {
            // Barre recherche + filtres
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text2)
                    TextField(L.t("search.placeholder"), text: $state.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.text)
                }
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Capsule().fill(Theme.fill))

                HStack(spacing: 2) {
                    filterChip(.all, L.t("filter.all", state.apps.count))
                    filterChip(.dev, L.t("filter.dev", state.apps.filter(\.isDevApp).count))
                    filterChip(.active, L.t("filter.active", state.apps.filter(\.isRunningWindow).count))
                }
                .padding(2)
                .background(Capsule().fill(Theme.fill))
            }

            if let banner = state.statusBanner {
                HStack(spacing: 8) {
                    Image(systemName: state.statusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(state.statusIsError ? Theme.red : Theme.green)
                    Text(banner)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.fill))
            }

            // Liste d'applications
            if state.filteredApps.isEmpty {
                Spacer()
                Text(L.t("apps.empty"))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text2)
                    .multilineTextAlignment(.center)
                    .padding(24)
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 4) {
                        ForEach(state.filteredApps) { app in
                            appRow(app)
                        }
                    }
                }
            }

            // Console Logcat en direct
            logcatPanel
        }
        .padding(14)
    }

    private func filterChip(_ filter: AppFilter, _ label: String) -> some View {
        let on = state.appFilter == filter
        return Button {
            state.appFilter = filter
        } label: {
            Text(label)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? Theme.onAccent : Theme.text2)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Capsule().fill(on ? Theme.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func appRow(_ app: AndroidApp) -> some View {
        let selected = state.selectedAppPackage == app.packageName
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.colorFromHex(app.tileColorHex))
                .frame(width: 36, height: 36)
                .overlay(
                    Text(app.initials)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                        .layoutPriority(1)
                    if app.isRunningWindow {
                        pillBadge(L.t("badge.running"), bg: Theme.green.opacity(0.16), fg: Theme.green)
                    }
                    if app.isDevApp {
                        pillBadge(L.t("badge.dev"), bg: Theme.accent.opacity(0.18), fg: Theme.accentText)
                    }
                    if app.hasNewerBuild {
                        pillBadge(L.t("badge.new_build"), bg: Theme.orange.opacity(0.16), fg: Theme.orange)
                    }
                    if app.isSystemApp {
                        pillBadge(L.t("badge.system"), bg: Theme.fill, fg: Theme.text2)
                    }
                }
                Text(appSubtitle(app))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Theme.text2)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                Text(formatSize(app.sizeBytes, isSystem: app.isSystemApp))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(app.isSystemApp ? "Android" : L.t("badge.installed"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.text2)
            }
            .frame(width: 84, alignment: .trailing)

            HStack(spacing: 6) {
                Button {
                    state.openApp(app)
                } label: {
                    Text(app.isRunningWindow ? L.t("btn.show") : L.t("btn.open"))
                        .font(.system(size: 12, weight: app.isRunningWindow ? .semibold : .medium))
                        .foregroundStyle(app.isRunningWindow ? Theme.onAccent : Theme.text)
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Capsule().fill(app.isRunningWindow ? Theme.accent : Theme.fill))
                }
                .buttonStyle(.plain)

                if app.isDevApp {
                    Button {
                        state.reinstallApp(app)
                    } label: {
                        Text(L.t("btn.reinstall"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 11)
                            .frame(height: 26)
                            .background(Capsule().fill(Theme.fill))
                    }
                    .buttonStyle(.plain)
                } else {
                    Menu {
                        Button(L.t("btn.create_dock")) { state.createDockLauncher(for: app) }
                        Button(L.t("btn.clear_data")) { state.clearData(for: app) }
                        if !app.isSystemApp {
                            Divider()
                            Button(L.t("btn.uninstall"), role: .destructive) { state.uninstallApp(app) }
                        }
                    } label: {
                        Text("⋯")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.text)
                            .frame(width: 30, height: 26)
                            .background(Capsule().fill(Theme.fill))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 30)
                }
            }
            .frame(width: 174, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Theme.fillPress : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            state.selectedAppPackage = app.packageName
            state.restartLogcat()
        }
    }

    // MARK: - Logcat

    private var logcatPanel: some View {
        let warnCount = state.logEntries.filter { $0.level == .warning }.count
        let errCount = state.logEntries.filter { $0.level == .error }.count

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(L.t("logcat.title")) ·")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(state.selectedAppPackage ?? "*")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.accentText)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    logLevelPill(.verbose, "V")
                    logLevelPill(.debug, "D")
                    logLevelPill(.info, "I")
                    logLevelPill(.warning, "W (\(warnCount))")
                    logLevelPill(.error, "E (\(errCount))")
                }
                .padding(.leading, 4)

                Spacer()

                Button(L.t("btn.copy")) { state.copyLogs() }
                    .buttonStyle(SmallCapsuleButtonStyle())
                Button(L.t("btn.clear")) { state.clearLogs() }
                    .buttonStyle(SmallCapsuleButtonStyle())
            }

            if state.filteredLogs.isEmpty {
                Text(L.t("logcat.empty"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.text2)
                    .padding(.vertical, 4)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(state.filteredLogs.suffix(30)) { entry in
                            HStack(spacing: 8) {
                                Text(entry.timestamp)
                                    .foregroundStyle(Theme.text2)
                                Text("\(entry.level.rawValue)/\(entry.tag)")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(logColor(entry.level))
                                Text(entry.message)
                                    .foregroundStyle(Theme.text)
                                    .lineLimit(1)
                            }
                            .font(.system(size: 11, design: .monospaced))
                        }
                    }
                }
                .frame(height: 62)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.fill))
    }

    private func logLevelPill(_ level: LogLevel, _ label: String) -> some View {
        let on = state.minLogLevel == level
        let bg: Color = on ? Theme.accent : (level == .warning ? Theme.orange.opacity(0.16) : (level == .error ? Theme.red.opacity(0.16) : Theme.fill))
        let fg: Color = on ? Theme.onAccent : (level == .warning ? Theme.orange : (level == .error ? Theme.red : Theme.text2))
        return Button {
            state.minLogLevel = level
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(fg)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(bg))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func kvRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).foregroundStyle(Theme.text2)
            Spacer()
            Text(v).fontWeight(.semibold).foregroundStyle(Theme.text).monospacedDigit()
        }
        .font(.system(size: 11.5))
    }

    private func pillBadge(_ text: String, bg: Color, fg: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(bg))
    }

    private func targetTileColor(_ kind: TargetKind) -> Color {
        switch kind {
        case .qemuVM: return Color(red: 0.075, green: 0.54, blue: 0.30)
        case .avd: return Color(red: 0.37, green: 0.36, blue: 0.90)
        case .usbDevice: return Theme.accent
        case .wifiDevice: return Theme.orange
        }
    }

    private func powerTitle(_ p: PowerProfile) -> String {
        switch p {
        case .eco: return L.t("power.eco")
        case .balanced: return L.t("power.balanced")
        case .performance: return L.t("power.performance")
        }
    }

    private func statusLabel(_ status: TargetStatus) -> String {
        switch status {
        case .running: return L.t("vm.status.running")
        case .starting: return L.t("vm.status.starting")
        case .stopped: return L.t("vm.status.stopped")
        case .connected: return L.t("vm.status.connected")
        case .offline: return L.t("vm.status.offline")
        }
    }

    private func appSubtitle(_ app: AndroidApp) -> String {
        let ver = app.versionName.first?.isNumber == true ? "v\(app.versionName)" : app.versionName
        var parts = [app.packageName]
        if !ver.isEmpty { parts.append(ver) }
        if app.isWatchingAPK { parts.append(L.t("app.watch_active")) }
        else if app.hasDockLauncher { parts.append(L.t("app.dock_created")) }
        return parts.joined(separator: " · ")
    }

    private func formatSize(_ bytes: Int64, isSystem: Bool) -> String {
        if isSystem { return L.t("badge.system") }
        if bytes <= 0 { return "—" }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f %@", mb, L.t("unit.mb"))
    }

    private func logColor(_ level: LogLevel) -> Color {
        switch level {
        case .verbose, .debug: return Theme.text2
        case .info: return Theme.accentText
        case .warning: return Theme.orange
        case .error: return Theme.red
        }
    }

    private func handleAPKDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil),
                  url.pathExtension.lowercased() == "apk" else { return }
            Task { @MainActor in
                state.pendingAPKPath = url.path
                state.showInstallSheet = true
            }
        }
        return true
    }
}

struct SmallCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(Capsule().fill(configuration.isPressed ? Theme.fillPress : Theme.fill))
    }
}
