import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct InstallAPKSheet: View {
    @ObservedObject var state: AppState

    @State private var createDockLauncher = true
    @State private var watchAPK = true
    @State private var openLogcat = false
    @State private var isInstalling = false

    private var selectedFileName: String? {
        guard let p = state.pendingAPKPath, !p.isEmpty else { return nil }
        return URL(fileURLWithPath: p).lastPathComponent
    }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.scrim
                .ignoresSafeArea()
                .onTapGesture {
                    if !isInstalling { state.showInstallSheet = false }
                }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.t("sheet.apk.title"))
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Theme.text)
                    Text(L.t("sheet.apk.subtitle"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.text2)
                }

                // Zone de dépôt / sélection APK
                VStack(spacing: 8) {
                    if let name = selectedFileName, let path = state.pendingAPKPath {
                        Text(L.t("sheet.apk.selected", name))
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(Theme.text)
                        Text(path)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(Theme.text2)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text(L.t("sheet.apk.drop"))
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.text2)
                    }

                    Button {
                        browseAPK()
                    } label: {
                        Text(L.t("btn.choose_apk"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 14)
                            .frame(height: 28)
                            .background(Capsule().fill(Theme.fillPress))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.fill))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .stroke(Theme.sep, style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                )

                // Options
                VStack(spacing: 0) {
                    optionRow(
                        title: L.t("sheet.apk.dock_title"),
                        subtitle: L.t("sheet.apk.dock_sub"),
                        isOn: $createDockLauncher
                    )
                    Divider().background(Theme.sep)
                    optionRow(
                        title: L.t("sheet.apk.watch_title"),
                        subtitle: L.t("sheet.apk.watch_sub"),
                        isOn: $watchAPK
                    )
                    Divider().background(Theme.sep)
                    optionRow(
                        title: L.t("sheet.apk.logcat_title"),
                        subtitle: L.t("sheet.apk.logcat_sub"),
                        isOn: $openLogcat
                    )
                }
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))

                HStack(spacing: 10) {
                    Spacer()
                    Button {
                        state.showInstallSheet = false
                    } label: {
                        Text(L.t("btn.cancel"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 18)
                            .frame(height: 32)
                            .background(Capsule().fill(Theme.fill))
                    }
                    .buttonStyle(.plain)
                    .disabled(isInstalling)

                    Button {
                        guard let path = state.pendingAPKPath else { return }
                        isInstalling = true
                        Task {
                            await state.installAPK(
                                path: path,
                                createDockLauncher: createDockLauncher,
                                watchAPK: watchAPK,
                                openLogcat: openLogcat
                            )
                            isInstalling = false
                            state.showInstallSheet = false
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isInstalling { ProgressView().controlSize(.small) }
                            Text(L.t("sheet.apk.install_on", state.selectedTarget?.name ?? "Android"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Theme.onAccent)
                        }
                        .padding(.horizontal, 20)
                        .frame(height: 32)
                        .background(Capsule().fill(Theme.accent.opacity(state.pendingAPKPath == nil ? 0.45 : 1.0)))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.pendingAPKPath == nil || isInstalling)
                }
            }
            .padding(.top, 24)
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
            .frame(width: 680)
            .mat(radius: 26, fill: Theme.solid2, floating: true)
            .padding(.top, 44)
        }
    }

    private func optionRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.text2)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.green)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func browseAPK() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if let apkType = UTType(filenameExtension: "apk") {
            panel.allowedContentTypes = [apkType]
        }
        if panel.runModal() == .OK, let url = panel.url {
            state.pendingAPKPath = url.path
        }
    }
}
