import Combine
import SwiftUI

// the proxy servers page
struct ProxySettingsView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @ObservedObject private var router = AppRouter.shared

    @State private var showAddProxy = false
    @State private var editingConfig: ProxyBridgeViewModel.ProxyConfig?
    @State private var deletingConfig: ProxyBridgeViewModel.ProxyConfig?
    @State private var checkingConfig: ProxyBridgeViewModel.ProxyConfig?
    @State private var affectedRulesCount = 0

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "代理服务器", subtitle: subtitle) {
                Button { showAddProxy = true } label: {
                    Label("添加代理", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("n", modifiers: .command)
            }

            if viewModel.proxyConfigs.isEmpty {
                EmptyStateView(
                    symbol: "server.rack",
                    title: "还没有代理服务器",
                    message: "添加一个 SOCKS5 或 HTTP 代理，然后在规则中选择让哪些应用通过它连接。",
                    actionTitle: "添加代理",
                    action: { showAddProxy = true }
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        LazyVStack(spacing: 1) {
                            ForEach(viewModel.proxyConfigs) { config in
                                ProxyRow(
                                    config: config,
                                    isDefault: viewModel.effectiveDefaultProxy?.id == config.id,
                                    onMakeDefault: { withAnimation(DS.Motion.spring) { viewModel.setDefaultProxy(config.id) } },
                                    onTest: { checkingConfig = config },
                                    onEdit: { editingConfig = config },
                                    onDelete: { confirmDelete(config) }
                                )
                                .transition(.opacity)
                            }
                        }
                        FieldHint(text: "设为默认的代理会被“默认代理”规则使用。更换默认代理即可让这些规则整体切换。", symbol: "star")
                            .padding(.horizontal, 8)
                            .padding(.top, DS.Space.l)
                    }
                    .padding(.horizontal, DS.Space.page - 8)
                    .padding(.bottom, DS.Space.xl)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear(perform: consumePendingAdd)
        .onChange(of: router.pendingAdd) { _ in consumePendingAdd() }
        .alert("删除代理“\(deletingConfig.map { $0.name.isEmpty ? $0.serverText : $0.name } ?? "")”？", isPresented: Binding(
            get: { deletingConfig != nil },
            set: { if !$0 { deletingConfig = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let c = deletingConfig {
                    withAnimation(DS.Motion.standard) { viewModel.removeProxyConfig(c) }
                }
                deletingConfig = nil
            }
            Button("取消", role: .cancel) { deletingConfig = nil }
        } message: {
            if affectedRulesCount > 0 {
                Text("有 \(affectedRulesCount) 条规则使用此代理，删除后这些规则将改为直连。")
            } else if deletingConfig?.id == viewModel.effectiveDefaultProxy?.id, viewModel.proxyConfigs.count > 1 {
                Text("这是默认代理，删除后列表中的下一个代理将成为默认代理。")
            } else {
                Text("此代理将被永久删除。")
            }
        }
        .sheet(isPresented: $showAddProxy) {
            ProxyConfigEditorView(viewModel: viewModel, existing: nil)
        }
        .sheet(item: $editingConfig) { config in
            ProxyConfigEditorView(viewModel: viewModel, existing: config)
        }
        .sheet(item: $checkingConfig) { config in
            ProxyCheckerView(config: config)
        }
    }

    private var subtitle: String {
        let n = viewModel.proxyConfigs.count
        return n == 0 ? "管理 SOCKS5 与 HTTP 代理" : "共 \(n) 个 · 配置文件「\(viewModel.activeProfile)」"
    }

    private func consumePendingAdd() {
        if router.pendingAdd == .proxies {
            router.pendingAdd = nil
            showAddProxy = true
        }
    }

    private func confirmDelete(_ config: ProxyBridgeViewModel.ProxyConfig) {
        affectedRulesCount = viewModel.rulesUsingProxy(id: config.id)
        deletingConfig = config
    }
}

private struct ProxyRow: View {
    let config: ProxyBridgeViewModel.ProxyConfig
    let isDefault: Bool
    let onMakeDefault: () -> Void
    let onTest: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: DS.Space.m) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                    .fill(DS.Palette.subtleFill)
                Image(systemName: config.type.lowercased() == "socks5" ? "point.3.connected.trianglepath.dotted" : "globe")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(config.name.isEmpty ? config.serverText : config.name)
                        .font(DS.Font.rowTitle)
                        .lineLimit(1)
                    if isDefault {
                        Chip(text: "默认", tint: .accentColor)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                HStack(spacing: 6) {
                    Text(config.typeLabel)
                    if !config.name.isEmpty {
                        Text("·")
                        Text(config.serverText).font(.system(size: 11, design: .monospaced))
                    }
                    if config.username != nil {
                        Text("·")
                        Label("需认证", systemImage: "lock").labelStyle(.titleAndIcon)
                    }
                    if !config.sendDomain {
                        Text("·")
                        Text("发送 IP")
                    }
                }
                .font(DS.Font.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 2) {
                Button(action: onTest) {
                    Label("测试", systemImage: "bolt.horizontal")
                        .font(.system(size: 12))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.trailing, 4)

                IconButton(symbol: isDefault ? "star.fill" : "star",
                           help: isDefault ? "当前默认代理" : "设为默认代理",
                           tint: .yellow,
                           active: isDefault,
                           action: onMakeDefault)
                IconButton(symbol: "pencil", help: "编辑", tint: .accentColor, action: onEdit)
                IconButton(symbol: "trash", help: "删除", tint: DS.Palette.danger, action: onDelete)
            }
            .opacity(hovering || isDefault ? 1 : 0.55)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 9)
        .hoverRow()
        .onHover { h in withAnimation(DS.Motion.quick) { hovering = h } }
        .onTapGesture(count: 2, perform: onEdit)
        .contextMenu {
            Button("测试连接", action: onTest)
            Button("编辑…", action: onEdit)
            Button("设为默认代理", action: onMakeDefault).disabled(isDefault)
            Divider()
            Button("删除", role: .destructive, action: onDelete)
        }
    }
}

struct ProxyConfigEditorView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    var existing: ProxyBridgeViewModel.ProxyConfig?
    @Environment(\.dismiss) private var dismiss

    @State private var configName = ""
    @State private var proxyType = "socks5"
    @State private var proxyHost = ""
    @State private var proxyPort = ""
    @State private var username = ""
    @State private var password = ""
    @State private var sendDomain = true
    @State private var validationError = ""

    private var isSaveDisabled: Bool {
        proxyHost.isEmpty || proxyPort.isEmpty || !validationError.isEmpty
    }

    var body: some View {
        SheetScaffold(title: existing == nil ? "添加代理" : "编辑代理",
                      subtitle: "填写代理服务器的地址与认证信息。",
                      width: 500) {
            Form {
                Section {
                    TextField("名称", text: $configName, prompt: Text("可选，例如：家里的 SOCKS"))
                    Picker("类型", selection: $proxyType) {
                        Text("SOCKS5").tag("socks5")
                        Text("HTTP").tag("http")
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    TextField("地址", text: $proxyHost, prompt: Text("127.0.0.1 或 proxy.example.com"))
                        .font(DS.Font.mono)
                        .onChange(of: proxyHost) { _ in validateInputs() }
                    TextField("端口", text: $proxyPort, prompt: Text("1080"))
                        .font(DS.Font.mono)
                        .onChange(of: proxyPort) { _ in validateInputs() }
                } header: {
                    Text("服务器")
                } footer: {
                    if !validationError.isEmpty {
                        FieldHint(text: validationError, symbol: "exclamationmark.circle.fill", tint: DS.Palette.danger)
                            .transition(.opacity)
                    }
                }

                Section {
                    TextField("用户名", text: $username, prompt: Text("无需认证时留空"))
                    SecureField("密码", text: $password, prompt: Text("无需认证时留空"))
                } header: {
                    Text("认证")
                }

                Section {
                    Toggle("由代理解析域名（发送主机名）", isOn: $sendDomain)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        FieldHint(text: "开启：代理收到应用查询的主机名；关闭：代理收到 IP 地址。代理无法解析本机能解析的域名时请关闭。")
                        if !viewModel.isDNSEnabled {
                            FieldHint(text: "DNS 已关闭，主机名不会被发送。可在设置中开启 DNS。",
                                      symbol: "exclamationmark.triangle.fill", tint: DS.Palette.warn)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .frame(height: 460)
            .animation(DS.Motion.quick, value: validationError)
        } footer: {
            Spacer()
            Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
            Button(existing == nil ? "添加" : "保存") { save(); dismiss() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isSaveDisabled)
        }
        .onAppear {
            if let e = existing {
                configName = e.name
                proxyType = e.type
                proxyHost = e.host
                proxyPort = String(e.port)
                username = e.username ?? ""
                password = e.password ?? ""
                sendDomain = e.sendDomain
            }
            validateInputs()
        }
    }

    private func validateInputs() {
        if !proxyHost.isEmpty {
            let validCharsIPv6 = CharacterSet(charactersIn: "0123456789abcdefABCDEF:")
            let isIPv6 = proxyHost.rangeOfCharacter(from: validCharsIPv6.inverted) == nil && proxyHost.contains(":")
            let ipv4Parts = proxyHost.split(separator: ".")
            let isIPv4 = ipv4Parts.count == 4 && ipv4Parts.allSatisfy { Int($0).map { $0 >= 0 && $0 <= 255 } ?? false }
            let domainPattern = "^([a-zA-Z0-9]([a-zA-Z0-9\\-]{0,61}[a-zA-Z0-9])?\\.)*[a-zA-Z0-9]([a-zA-Z0-9\\-]{0,61}[a-zA-Z0-9])?$"
            let isDomain = NSPredicate(format: "SELF MATCHES %@", domainPattern).evaluate(with: proxyHost) || proxyHost == "localhost"
            if !isIPv4 && !isIPv6 && !isDomain {
                validationError = "代理地址不是有效的 IP 或域名"
                return
            }
        }
        if !proxyPort.isEmpty {
            if let port = Int(proxyPort) {
                if port < 1 || port > 65535 {
                    validationError = "端口必须在 1 到 65535 之间"
                    return
                }
            } else {
                validationError = "端口必须是数字"
                return
            }
        }
        validationError = ""
    }

    private func save() {
        guard let port = Int(proxyPort) else { return }
        let config = ProxyBridgeViewModel.ProxyConfig(
            id: existing?.id ?? UUID().uuidString,
            name: configName.trimmingCharacters(in: .whitespaces),
            type: proxyType,
            host: proxyHost,
            port: port,
            username: username.isEmpty ? nil : username,
            password: password.isEmpty ? nil : password,
            sendDomain: sendDomain
        )
        if existing != nil {
            viewModel.updateProxyConfig(config)
        } else {
            viewModel.addProxyConfig(config)
        }
    }
}
