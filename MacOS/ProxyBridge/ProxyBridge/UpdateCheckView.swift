import SwiftUI
import Combine

// current vs latest version, two rows
struct VersionRows: View {
    let current: String
    let latest: String
    var latestTint: Color = .secondary

    var body: some View {
        VStack(spacing: 0) {
            row("当前版本", current, .secondary)
            Divider().opacity(0.6)
            row("最新版本", latest, latestTint)
        }
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.container, style: .continuous)
                .fill(DS.Palette.subtleFill)
        )
    }

    private func row(_ title: String, _ value: String, _ tint: Color) -> some View {
        HStack {
            Text(title).font(DS.Font.body)
            Spacer()
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, 10)
    }
}

struct UpdateCheckView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = UpdateCheckViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            HStack(spacing: DS.Space.m) {
                Group {
                    if viewModel.isChecking {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: viewModel.hasError ? "exclamationmark.triangle.fill"
                              : (viewModel.isUpdateAvailable ? "arrow.down.circle.fill" : "checkmark.circle.fill"))
                            .font(.system(size: 22))
                            .foregroundStyle(viewModel.statusColor)
                    }
                }
                .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.isChecking ? "正在检查更新…" : viewModel.statusMessage)
                        .font(.system(size: 15, weight: .semibold))
                    if viewModel.hasError {
                        Text(viewModel.errorMessage)
                            .font(DS.Font.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else if let notes = viewModel.releaseNotesUrl, let url = URL(string: notes) {
                        Link("查看更新说明", destination: url).font(DS.Font.caption)
                    }
                }
            }
            .animation(DS.Motion.standard, value: viewModel.isChecking)

            VersionRows(current: viewModel.currentVersion, latest: viewModel.latestVersion, latestTint: viewModel.latestVersionColor)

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

            Spacer(minLength: 0)

            HStack(spacing: DS.Space.s) {
                Spacer()
                Button(viewModel.isDownloading ? "取消" : "关闭") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(viewModel.isDownloading)
                if !viewModel.isChecking && !viewModel.isDownloading && !viewModel.isUpdateAvailable {
                    Button("重新检查") {
                        Task { await viewModel.checkForUpdates() }
                    }
                }
                if viewModel.isUpdateAvailable && !viewModel.isDownloading {
                    Button("立即下载") {
                        Task { await viewModel.downloadAndInstall() }
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(.horizontal, DS.Space.xl)
        .padding(.top, 40)
        .padding(.bottom, DS.Space.xl)
        .frame(width: 420, height: 320)
        .animation(DS.Motion.standard, value: viewModel.isDownloading)
        .task {
            await viewModel.checkForUpdates()
        }
    }
}

@MainActor
class UpdateCheckViewModel: ObservableObject {
    @Published var currentVersion = ""
    @Published var latestVersion = ""
    @Published var statusMessage = ""
    @Published var statusColor = Color.secondary
    @Published var latestVersionColor = Color.secondary
    @Published var errorMessage = ""
    @Published var isChecking = false
    @Published var hasError = false
    @Published var isUpdateAvailable = false
    @Published var isDownloading = false
    @Published var downloadProgress: Double = 0
    @Published var downloadStatus = ""
    @Published var releaseNotesUrl: String?

    private let updateService = UpdateService()
    private var versionInfo: VersionInfo?

    func checkForUpdates() async {
        isChecking = true
        hasError = false
        statusMessage = ""
        errorMessage = ""

        let info = await updateService.checkForUpdates()
        versionInfo = info

        currentVersion = info.currentVersion
        latestVersion = info.latestVersion
        isUpdateAvailable = info.isUpdateAvailable
        releaseNotesUrl = info.isUpdateAvailable ? info.releaseNotesUrl : nil

        if let error = info.error {
            hasError = true
            errorMessage = error
            statusMessage = "无法检查更新"
            statusColor = DS.Palette.danger
            latestVersionColor = .secondary
        } else if info.isUpdateAvailable {
            statusMessage = "有新版本可用"
            statusColor = .accentColor
            latestVersionColor = .accentColor
        } else {
            statusMessage = "已是最新版本"
            statusColor = DS.Palette.ok
            latestVersionColor = .secondary
        }

        isChecking = false
    }

    func downloadAndInstall() async {
        guard let info = versionInfo,
              let downloadUrl = info.downloadUrl,
              let fileName = info.fileName else {
            errorMessage = "下载地址不可用"
            hasError = true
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
            try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay

            updateService.installUpdateAndQuit(installerPath: installerPath)
        } catch {
            hasError = true
            errorMessage = "下载出错：\(error.localizedDescription)"
            downloadStatus = "下载失败"
            isDownloading = false
        }
    }
}
