import SwiftUI
import Combine

struct UpdateNotificationView: View {
    @Environment(\.dismiss) private var dismiss
    let versionInfo: VersionInfo
    @StateObject private var viewModel: UpdateNotificationViewModel

    init(versionInfo: VersionInfo) {
        self.versionInfo = versionInfo
        _viewModel = StateObject(wrappedValue: UpdateNotificationViewModel(versionInfo: versionInfo))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            HStack(spacing: DS.Space.m) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ProxyBridge 有新版本")
                        .font(.system(size: 15, weight: .semibold))
                    if let notes = versionInfo.releaseNotesUrl, let url = URL(string: notes) {
                        Link("查看更新说明", destination: url).font(DS.Font.caption)
                    }
                }
            }

            VersionRows(current: versionInfo.currentVersion, latest: versionInfo.latestVersion, latestTint: .accentColor)

            if viewModel.isDownloading {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: viewModel.downloadProgress, total: 1.0)
                        .progressViewStyle(.linear)
                    Text(viewModel.downloadStatus)
                        .font(DS.Font.caption)
                        .foregroundStyle(.secondary)
                }
                .transition(.opacity)
            }

            if viewModel.hasError {
                FieldHint(text: viewModel.errorMessage, symbol: "exclamationmark.circle.fill", tint: DS.Palette.danger)
            }

            Spacer(minLength: 0)

            HStack(spacing: DS.Space.s) {
                if !viewModel.isDownloading {
                    Button("不再提示") {
                        viewModel.dontAskAgain()
                        dismiss()
                    }
                    .buttonStyle(.link)
                    Spacer()
                    Button("稍后") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button("立即更新") {
                        Task { await viewModel.downloadAndInstall() }
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                } else {
                    Spacer()
                    Button("取消") { dismiss() }
                        .disabled(true)
                }
            }
        }
        .padding(.horizontal, DS.Space.xl)
        .padding(.top, 40)
        .padding(.bottom, DS.Space.xl)
        .frame(width: 420, height: 340)
        .animation(DS.Motion.standard, value: viewModel.isDownloading)
    }
}

@MainActor
class UpdateNotificationViewModel: ObservableObject {
    @Published var downloadStatus = ""
    @Published var errorMessage = ""
    @Published var downloadProgress: Double = 0
    @Published var isDownloading = false
    @Published var hasError = false

    private let updateService = UpdateService()
    private let versionInfo: VersionInfo

    init(versionInfo: VersionInfo) {
        self.versionInfo = versionInfo
    }

    func downloadAndInstall() async {
        guard let downloadUrl = versionInfo.downloadUrl,
              let fileName = versionInfo.fileName else {
            hasError = true
            errorMessage = "下载地址不可用"
            return
        }

        isDownloading = true
        downloadProgress = 0
        downloadStatus = "正在开始下载…"
        hasError = false
        errorMessage = ""

        do {
            let installerPath = try await updateService.downloadUpdate(
                from: downloadUrl,
                fileName: fileName
            ) { progress in
                Task { @MainActor in
                    self.downloadProgress = progress
                    self.downloadStatus = String(format: "正在下载… %.0f%%", progress * 100)
                }
            }

            downloadStatus = "下载完成，正在启动安装程序…"
            try await Task.sleep(nanoseconds: 1_000_000_000)

            updateService.installUpdateAndQuit(installerPath: installerPath)
        } catch {
            hasError = true
            errorMessage = "下载更新出错：\(error.localizedDescription)"
            downloadStatus = "下载失败"
            isDownloading = false
        }
    }

    func dontAskAgain() {
        UserDefaults.standard.set(false, forKey: "checkForUpdatesOnStartup")
    }
}
