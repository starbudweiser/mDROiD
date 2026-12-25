import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, subsystem, bridges, updates
    var id: String { rawValue }
}

struct SettingsView: View {
    @ObservedObject var state: AppState
    @ObservedObject var updater = Updater.shared
    let onPresenceChanged: (PresenceMode) -> Void

    @State private var tab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            // Barre d'onglets (78 px, décalée à gauche pour les boutons de fenêtre)
            HStack(spacing: 4) {
                Spacer().frame(width: 82)
                tabButton(.general, icon: "gearshape", title: L.t("settings.tab.general"))
                tabButton(.subsystem, icon: "cpu", title: L.t("settings.tab.subsystem"))
                tabButton(.bridges, icon: "arrow.left.arrow.right", title: L.t("settings.tab.bridges"))
                tabButton(.updates, icon: "arrow.clockwise", title: L.t("settings.tab.updates"))
                Spacer()
            }
            .frame(height: 78)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.sep).frame(height: 0.5)
            }

            // Corps
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    switch tab {
                    case .general: generalTab
                    case .subsystem: subsystemTab
                    case .bridges: bridgesTab
                    case .updates: updatesTab
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
        }
        .frame(width: 620)
        .frame(minHeight: 380, maxHeight: 460)
        .background(Theme.chat)
    }

    private func tabButton(_ target: SettingsTab, icon: String, title: String) -> some View {
        let active = tab == target
        return Button {
            tab = target
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .regular))
                Text(title)
                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(active ? Theme.text : Theme.text2)
            .frame(width: 88, height: 52)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(active ? Theme.fillPress : Color.clear))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tabs

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsGroup(L.t("settings.grp.appearance")) {
                settingsRow(L.t("settings.theme")) {
                    segmented3(
                        items: [
                            (AppThemeMode.light, L.t("settings.theme.light")),
                            (AppThemeMode.dark, L.t("settings.theme.dark")),
                            (AppThemeMode.system, L.t("settings.theme.system"))
                        ],
                        selection: state.config.theme
                    ) { state.setTheme($0) }
                }
                Divider().background(Theme.sep)
                settingsRow(L.t("settings.presence")) {
                    segmented3(
                        items: [
                            (PresenceMode.dockOnly, L.t("settings.presence.dock")),
                            (PresenceMode.dockAndMenuBar, L.t("settings.presence.both")),
                            (PresenceMode.menuBarOnly, L.t("settings.presence.menubar"))
                        ],
                        selection: state.config.presence
                    ) { mode in
                        state.config.presence = mode
                        state.saveConfig()
                        onPresenceChanged(mode)
                    }
                }
            }

            settingsGroup(L.t("settings.grp.tools")) {
                toolRow("QEMU (ARM64)", path: EnvironmentService.shared.locate("qemu-system-aarch64", customPath: state.config.customQemuPath))
                Divider().background(Theme.sep)
                toolRow("ADB", path: EnvironmentService.shared.locate("adb", customPath: state.config.customAdbPath))
                Divider().background(Theme.sep)
                toolRow("scrcpy", path: EnvironmentService.shared.locate("scrcpy", customPath: state.config.customScrcpyPath))
            }
        }
    }

    private var subsystemTab: some View {
        VStack(alignment: .leading, spacing: 20) {
            settingsGroup(L.t("settings.grp.vm")) {
                settingsRow(L.t("settings.power_profile")) {
                    segmented3(
                        items: [
                            (PowerProfile.eco, L.t("power.eco")),
                            (PowerProfile.balanced, L.t("power.balanced")),
                            (PowerProfile.performance, L.t("power.performance"))
                        ],
                        selection: state.config.powerProfile
                    ) { state.setPowerProfile($0) }
                }
                Divider().background(Theme.sep)
                settingsRow(L.t("settings.vm_image")) {
                    HStack(spacing: 8) {
                        Text(
                            (state.config.vmImagePath ?? EnvironmentService.shared.resolveVMImage(customPath: nil))
                                .map { URL(fileURLWithPath: $0).lastPathComponent } ?? L.t("vm.no_image")
                        )
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(Theme.text2)
                        .lineLimit(1)
                        Button {
                            state.downloadLineageImage()
                        } label: {
                            Text(
                                state.isExtractingImage
                                    ? L.t("btn.extracting_image")
                                    : (state.isDownloadingImage
                                        ? L.t("btn.downloading_image", Int(state.imageDownloadProgress * 100))
                                        : L.t("btn.download_image"))
                            )
                        }
                        .buttonStyle(SmallCapsuleButtonStyle())
                        .disabled(state.isDownloadingImage)
                        Button(L.t("btn.choose_image")) { browseVMImage() }
                            .buttonStyle(SmallCapsuleButtonStyle())
                    }
                }
            }

            settingsGroup(L.t("settings.grp.display")) {
                settingsRow(L.t("settings.screen_profile")) {
                    Picker("", selection: Binding(
                        get: { state.config.screenProfileID },
                        set: { state.setScreenProfile($0) }
                    )) {
                        ForEach(ScreenProfile.presets) { preset in
                            if preset.isDeviceNative {
                                if let w = state.selectedTarget?.screenWidth, let h = state.selectedTarget?.screenHeight {
                                    Text("\(L.t("settings.screen_profile.device")) (\(w)×\(h))").tag(preset.id)
                                } else {
                                    Text(L.t("settings.screen_profile.device")).tag(preset.id)
                                }
                            } else {
                                Text("\(preset.displayName) (\(preset.width)×\(preset.height))").tag(preset.id)
                            }
                        }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                Divider().background(Theme.sep)
                settingsRow(L.t("settings.orientation")) {
                    HStack(spacing: 2) {
                        segBtn(L.t("settings.orientation.portrait"), active: state.config.orientation == .portrait) {
                            state.setOrientation(.portrait)
                        }
                        segBtn(L.t("settings.orientation.landscape"), active: state.config.orientation == .landscape) {
                            state.setOrientation(.landscape)
                        }
                    }
                    .padding(2)
                    .background(Capsule().fill(Theme.fill))
                }
            }
        }
    }

    private var bridgesTab: some View {
        settingsGroup(L.t("sec.bridges")) {
            bridgeToggleRow(L.t("bridge.notifications"), isOn: Binding(
                get: { state.config.bridges.notifications },
                set: { state.config.bridges.notifications = $0; state.saveConfig() }
            ))
            Divider().background(Theme.sep)
            bridgeToggleRow(L.t("bridge.clipboard"), isOn: Binding(
                get: { state.config.bridges.clipboard },
                set: { state.config.bridges.clipboard = $0; state.saveConfig() }
            ))
            Divider().background(Theme.sep)
            bridgeToggleRow(L.t("bridge.gamepads"), isOn: Binding(
                get: { state.config.bridges.gamepads },
                set: { state.config.bridges.gamepads = $0; state.saveConfig() }
            ))
            Divider().background(Theme.sep)
            bridgeToggleRow(L.t("bridge.audio"), isOn: Binding(
                get: { state.config.bridges.audioMic },
                set: { state.config.bridges.audioMic = $0; state.saveConfig() }
            ))
        }
    }

    private var updatesTab: some View {
        settingsGroup(L.t("settings.tab.updates")) {
            bridgeToggleRow(L.t("upd.auto"), isOn: $updater.autoUpdate)
            Divider().background(Theme.sep)
            settingsRow(updateStatusText) {
                HStack(spacing: 8) {
                    if case .available(let v) = updater.state {
                        Button {
                            Task { await updater.install(busy: state.isBusy) }
                        } label: {
                            Text(L.t("upd.install", v))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.onAccent)
                                .padding(.horizontal, 12)
                                .frame(height: 26)
                                .background(Capsule().fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            Task { await updater.check() }
                        } label: {
                            Text(L.t("upd.check"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.text)
                                .padding(.horizontal, 12)
                                .frame(height: 26)
                                .background(Capsule().fill(Theme.fillPress))
                        }
                        .buttonStyle(.plain)
                        .disabled(updater.state == .checking || updater.state == .downloading)
                    }
                }
            }
        }
    }

    private var updateStatusText: String {
        switch updater.state {
        case .idle: return L.t("upd.idle", updater.currentVersion)
        case .checking: return L.t("upd.checking")
        case .upToDate: return L.t("upd.uptodate", updater.currentVersion)
        case .available(let v): return L.t("upd.available", v)
        case .downloading: return L.t("upd.downloading")
        case .failed(let msg): return msg
        }
    }

    // MARK: - Components

    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.text2)
                .padding(.horizontal, 8)
            VStack(spacing: 0) {
                content()
            }
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.fill))
        }
    }

    private func settingsRow<Content: View>(_ title: String, @ViewBuilder trailing: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.text)
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 42)
    }

    private func toolRow(_ name: String, path: String?) -> some View {
        settingsRow(name) {
            Text(path ?? L.t("badge.to_install"))
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(path != nil ? Theme.text2 : Theme.orange)
                .lineLimit(1)
        }
    }

    private func bridgeToggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        settingsRow(title) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.green)
        }
    }

    private func segmented3<T: Equatable>(items: [(T, String)], selection: T, onSelect: @escaping (T) -> Void) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<items.count, id: \.self) { idx in
                segBtn(items[idx].1, active: items[idx].0 == selection) {
                    onSelect(items[idx].0)
                }
            }
        }
        .padding(2)
        .background(Capsule().fill(Theme.fill))
        .frame(width: 280)
    }

    private func segBtn(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? Theme.onAccent : Theme.text2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? Theme.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func browseVMImage() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            state.config.vmImagePath = url.path
            state.saveConfig()
            state.refreshEnvironment()
        }
    }
}
