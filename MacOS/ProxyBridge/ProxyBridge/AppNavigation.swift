import SwiftUI
import AppKit
import UniformTypeIdentifiers
import Combine

// the pages of the main window
enum AppPage: String, CaseIterable, Identifiable, Hashable {
    case overview, proxies, rules, connections, activity, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "概览"
        case .proxies: return "代理服务器"
        case .rules: return "规则"
        case .connections: return "连接"
        case .activity: return "日志"
        case .settings: return "设置"
        }
    }

    var symbol: String {
        switch self {
        case .overview: return "gauge.with.dots.needle.33percent"
        case .proxies: return "server.rack"
        case .rules: return "list.bullet.rectangle"
        case .connections: return "arrow.left.arrow.right"
        case .activity: return "text.alignleft"
        case .settings: return "gearshape"
        }
    }

    var shortcut: KeyEquivalent? {
        switch self {
        case .overview: return "1"
        case .proxies: return "2"
        case .rules: return "3"
        case .connections: return "4"
        case .activity: return "5"
        case .settings: return nil
        }
    }
}

// what the app wants to ask the user for a name, shown as a sheet by the main window
enum ProfilePrompt: Identifiable {
    case create
    case rename(String)
    var id: String {
        switch self {
        case .create: return "create"
        case .rename(let n): return "rename.\(n)"
        }
    }
}

// shared navigation state, so the menu bar, the app menu and the pages can move the main window
final class AppRouter: ObservableObject {
    static let shared = AppRouter()

    @Published var page: AppPage = .overview
    @Published var profilePrompt: ProfilePrompt?
    // set by "add proxy" / "add rule" shortcuts, the page opens its editor and clears it
    @Published var pendingAdd: AppPage?

    func show(_ page: AppPage) {
        withAnimation(DS.Motion.standard) { self.page = page }
        AppDelegate.bringMainWindowForward()
    }
}

// labels shared by the pages, so the same thing reads the same everywhere
enum Labels {
    static func action(_ action: String, viewModel: ProxyBridgeViewModel) -> String {
        switch action {
        case "DIRECT": return "直连"
        case "BLOCK": return "阻止"
        case DefaultProxy.action:
            if let p = viewModel.effectiveDefaultProxy { return "默认 · \(p.name.isEmpty ? p.serverText : p.name)" }
            return "默认（无代理，直连）"
        default:
            if let p = viewModel.proxyConfigs.first(where: { $0.id == action }) {
                return p.name.isEmpty ? p.serverText : p.name
            }
            return action
        }
    }

    static func actionTint(_ action: String, viewModel: ProxyBridgeViewModel) -> Color {
        switch action {
        case "BLOCK": return DS.Palette.danger
        case "DIRECT": return DS.Palette.neutral
        case DefaultProxy.action: return viewModel.effectiveDefaultProxy == nil ? DS.Palette.neutral : DS.Palette.proxy
        default: return DS.Palette.proxy
        }
    }

    static func protocolName(_ p: String) -> String {
        p == "BOTH" ? "TCP + UDP" : p
    }

    static func any(_ value: String) -> String {
        let v = value.trimmingCharacters(in: .whitespaces)
        return v.isEmpty || v == "*" ? "任意" : v
    }
}

extension ProxyBridgeViewModel.ProxyConfig {
    // host:port as one string, built first so an Int port gets no grouping separator (1,080)
    var serverText: String {
        let h = host.contains(":") ? "[\(host)]" : host
        return "\(h):\(String(port))"
    }

    var typeLabel: String { type.lowercased() == "socks5" ? "SOCKS5" : "HTTP" }
}

// profile import / export, shared by the app menu and the settings page
enum ProfileActions {
    static func export(_ name: String, viewModel: ProxyBridgeViewModel) {
        guard let data = viewModel.exportProfileData(name) else { return }
        let panel = NSSavePanel()
        panel.title = "导出配置文件"
        panel.nameFieldStringValue = "\(name).pbprofile"
        if let type = UTType(filenameExtension: "pbprofile") {
            panel.allowedContentTypes = [type]
        }
        if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url)
        }
    }

    static func importFromFile(viewModel: ProxyBridgeViewModel) {
        let panel = NSOpenPanel()
        panel.title = "导入配置文件"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        var types: [UTType] = [.json]
        if let pb = UTType(filenameExtension: "pbprofile") { types.insert(pb, at: 0) }
        panel.allowedContentTypes = types
        if panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) {
            _ = viewModel.importProfile(from: data)
        }
    }

    static func confirmDelete(_ name: String, viewModel: ProxyBridgeViewModel) {
        let alert = NSAlert()
        alert.messageText = "删除配置文件“\(name)”？"
        alert.informativeText = "其中的代理服务器和规则会一并删除，此操作无法撤销。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "删除")
        alert.addButton(withTitle: "取消")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn {
            viewModel.deleteProfile(name)
        }
    }
}

// a small sheet asking for a profile name
struct ProfileNameSheet: View {
    let prompt: ProfilePrompt
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @FocusState private var focused: Bool

    private var title: String {
        if case .rename = prompt { return "重命名配置文件" }
        return "新建配置文件"
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var original: String? {
        if case .rename(let n) = prompt { return n }
        return nil
    }
    private var isDuplicate: Bool { trimmed != original && viewModel.profiles.contains(trimmed) }

    var body: some View {
        SheetScaffold(title: title, subtitle: "配置文件包含一组代理服务器、规则和相关设置。", width: 400) {
            VStack(alignment: .leading, spacing: 6) {
                TextField("名称", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .onSubmit(commit)
                if isDuplicate {
                    FieldHint(text: "已存在同名配置文件", symbol: "exclamationmark.circle.fill", tint: DS.Palette.danger)
                }
            }
            .padding(.horizontal, DS.Space.xl)
            .padding(.vertical, DS.Space.m)
        } footer: {
            Spacer()
            Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
            Button(original == nil ? "创建" : "重命名", action: commit)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(trimmed.isEmpty || isDuplicate || trimmed == original)
        }
        .onAppear {
            name = original ?? ""
            focused = true
        }
    }

    private func commit() {
        guard !trimmed.isEmpty, !isDuplicate else { return }
        switch prompt {
        case .create: viewModel.createProfile(trimmed)
        case .rename(let old): viewModel.renameProfile(old, to: trimmed)
        }
        dismiss()
    }
}
