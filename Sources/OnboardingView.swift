import AppKit
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 84, height: 84)

            BrandedText(L.t("onboard.welcome"), size: 24, weight: .bold)
                .foregroundStyle(Theme.text)

            Text(L.t("onboard.subtitle"))
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.text2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)

            LazyVGrid(columns: [GridItem(.fixed(248), spacing: 10), GridItem(.fixed(248), spacing: 10)], spacing: 10) {
                ForEach(state.tools) { tool in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tool.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Theme.text)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(tool.detail)
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.text2)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Text(tool.isInstalled ? L.t("badge.installed") : L.t("badge.to_install"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(tool.isInstalled ? Theme.green : Theme.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill((tool.isInstalled ? Theme.green : Theme.orange).opacity(0.16)))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
                }
            }
            .padding(.top, 4)

            HStack(spacing: 10) {
                Button {
                    state.installHomebrewDependencies()
                } label: {
                    HStack(spacing: 8) {
                        if state.isInstallingBrew {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(state.isInstallingBrew ? L.t("onboard.installing") : L.t("onboard.install_brew"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Theme.onAccent)
                    }
                    .padding(.horizontal, 20)
                    .frame(height: 36)
                    .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .disabled(state.isInstallingBrew)

                if state.tools.first(where: { $0.id == "image" })?.isInstalled != true {
                    Button {
                        state.downloadLineageImage()
                    } label: {
                        HStack(spacing: 8) {
                            if state.isDownloadingImage {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text(
                                state.isExtractingImage
                                    ? L.t("btn.extracting_image")
                                    : (state.isDownloadingImage
                                        ? L.t("btn.downloading_image", Int(state.imageDownloadProgress * 100))
                                        : L.t("btn.download_image"))
                            )
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Theme.text)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(Capsule().fill(Theme.fill))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isDownloadingImage)
                }

                Button {
                    state.showOnboarding = false
                } label: {
                    Text(L.t("onboard.use_usb"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .background(Capsule().fill(Theme.fill))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 6)

            Text(L.t("onboard.privacy"))
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.text3)

            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
