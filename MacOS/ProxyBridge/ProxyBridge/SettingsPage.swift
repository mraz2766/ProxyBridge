import Combine
import SwiftUI
import AppKit

struct SettingsPage: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @AppStorage(AppearanceMode.storageKey) private var appearance = AppearanceMode.system.rawValue
    @AppStorage("closeToMenuBar") private var closeToMenuBar = false
    @AppStorage("checkForUpdatesOnStartup") private var checkUpdates = true
    @State private var runAtStartup = LoginItem.isEnabled

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "设置", subtitle: "外观、启动行为与配置文件")
            Form {
                Section("外观") {
                    AppearancePicker(selection: $appearance)
                        .padding(.vertical, 4)
                }

                Section("通用") {
                    Toggle("关闭窗口时隐藏到菜单栏", isOn: $closeToMenuBar)
                    Toggle("登录时自动启动", isOn: Binding(
                        get: { runAtStartup },
                        set: { LoginItem.setEnabled($0); runAtStartup = $0 }
                    ))
                    Toggle("启动时检查更新", isOn: $checkUpdates)
                }

                Section {
                    Toggle("DNS 代理", isOn: Binding(get: { viewModel.isDNSEnabled }, set: { _ in viewModel.toggleDNS() }))
                    Toggle("流量日志", isOn: Binding(get: { viewModel.isTrafficLoggingEnabled }, set: { _ in viewModel.toggleTrafficLogging() }))
                } header: {
                    Text("网络")
                } footer: {
                    FieldHint(text: "关闭 DNS 代理后，域名规则与“发送主机名”将不再生效，但其他工具可以使用系统的 DNS 代理。以上设置随配置文件保存。")
                }

                Section {
                    ForEach(viewModel.profiles, id: \.self) { name in
                        ProfileRow(name: name, viewModel: viewModel)
                    }
                } header: {
                    HStack {
                        Text("配置文件")
                        Spacer()
                        Button("导入…") { ProfileActions.importFromFile(viewModel: viewModel) }
                            .buttonStyle(.link)
                        Button("新建…") { AppRouter.shared.profilePrompt = .create }
                            .buttonStyle(.link)
                    }
                } footer: {
                    FieldHint(text: "每个配置文件保存一组代理服务器、规则以及上方的设置，切换后立即生效。")
                }

                Section("关于") {
                    LabeledContent("版本", value: appVersion)
                    LabeledContent("作者", value: "Sourav Kalal / InterceptSuite")
                    LabeledContent("许可证", value: "MIT")
                    HStack(spacing: DS.Space.l) {
                        Link("官网", destination: URL(string: "https://interceptsuite.com/?utm_source=proxybridge")!)
                        Link("使用文档", destination: URL(string: "https://interceptsuite.com/docs/proxybridge/")!)
                        Link("GitHub", destination: URL(string: "https://github.com/InterceptSuite/ProxyBridge")!)
                        Spacer()
                        Button("检查更新…") {
                            NSApp.sendAction(#selector(AppDelegate.openUpdateCheck), to: nil, from: nil)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Space.page - 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: appearance) { value in
            withAnimation(DS.Motion.standard) {
                (AppearanceMode(rawValue: value) ?? .system).apply()
            }
        }
        // the profile decides these, refresh after a switch
        .onChange(of: viewModel.activeProfile) { _ in runAtStartup = LoginItem.isEnabled }
    }
}

// three swatches, a small picture of each mode
private struct AppearancePicker: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: DS.Space.l) {
            ForEach(AppearanceMode.allCases) { mode in
                let selected = selection == mode.rawValue
                Button {
                    selection = mode.rawValue
                } label: {
                    VStack(spacing: 6) {
                        Swatch(mode: mode)
                            .frame(width: 92, height: 58)
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.Radius.container, style: .continuous)
                                    .strokeBorder(selected ? Color.accentColor : DS.Palette.separator,
                                                  lineWidth: selected ? 2 : 0.5)
                            )
                        Text(mode.title)
                            .font(.system(size: 12, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .primary : .secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .animation(DS.Motion.quick, value: selected)
            }
            Spacer()
        }
    }
}

private struct Swatch: View {
    let mode: AppearanceMode

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch mode {
                case .light: half(light: true)
                case .dark: half(light: false)
                case .system:
                    HStack(spacing: 0) {
                        half(light: true).frame(width: geo.size.width / 2).clipped()
                        half(light: false).frame(width: geo.size.width / 2).clipped()
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.container, style: .continuous))
    }

    private func half(light: Bool) -> some View {
        let bg = light ? Color(white: 0.96) : Color(white: 0.14)
        let side = light ? Color(white: 0.9) : Color(white: 0.2)
        let line = light ? Color(white: 0.8) : Color(white: 0.32)
        return HStack(spacing: 0) {
            side.frame(width: 22)
            VStack(alignment: .leading, spacing: 5) {
                RoundedRectangle(cornerRadius: 2).fill(line).frame(width: 34, height: 5)
                RoundedRectangle(cornerRadius: 2).fill(line.opacity(0.7)).frame(width: 50, height: 4)
                RoundedRectangle(cornerRadius: 2).fill(Color.accentColor.opacity(0.8)).frame(width: 22, height: 4)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(bg)
    }
}

private struct ProfileRow: View {
    let name: String
    @ObservedObject var viewModel: ProxyBridgeViewModel

    private var isActive: Bool { name == viewModel.activeProfile }

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary.opacity(0.5))
            Text(name).font(DS.Font.body)
            if isActive {
                Chip(text: "当前", tint: .accentColor)
            }
            Spacer()
            if !isActive {
                Button("切换") { withAnimation(DS.Motion.standard) { viewModel.switchProfile(to: name) } }
                    .controlSize(.small)
            }
            Menu {
                Button("重命名…") { AppRouter.shared.profilePrompt = .rename(name) }
                Button("导出…") { ProfileActions.export(name, viewModel: viewModel) }
                Divider()
                Button("删除…", role: .destructive) { ProfileActions.confirmDelete(name, viewModel: viewModel) }
                    .disabled(viewModel.profiles.count <= 1)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 24)
        }
        .contentShape(Rectangle())
        .animation(DS.Motion.quick, value: isActive)
    }
}
