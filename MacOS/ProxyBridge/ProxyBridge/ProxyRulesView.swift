import SwiftUI
import NetworkExtension
import UniformTypeIdentifiers
import AppKit
import Combine

struct ProxyRule: Identifiable, Codable {
    var localId: String
    var name: String
    let processNames: String
    let targetHosts: String
    let targetPorts: String
    let ruleProtocol: String
    let action: String
    var enabled: Bool
    // opt in to rules matching connections to 127.0.0.0/8 and ::1 (off by default)
    var includeLocalhost: Bool = false

    // localId is the stable gui side identity, ruleId in the extension is not stable
    var id: String { localId }

    enum CodingKeys: String, CodingKey {
        case localId
        case name
        case processNames
        case targetHosts
        case targetPorts
        case ruleProtocol = "protocol"
        case action
        case enabled
        case includeLocalhost
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.localId = try c.decodeIfPresent(String.self, forKey: .localId) ?? UUID().uuidString
        self.name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        self.processNames = try c.decode(String.self, forKey: .processNames)
        self.targetHosts = try c.decode(String.self, forKey: .targetHosts)
        self.targetPorts = try c.decode(String.self, forKey: .targetPorts)
        self.ruleProtocol = try c.decode(String.self, forKey: .ruleProtocol)
        self.action = try c.decode(String.self, forKey: .action)
        self.enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        self.includeLocalhost = try c.decodeIfPresent(Bool.self, forKey: .includeLocalhost) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        // drop localId on export so imported rules get fresh ids
        try c.encode(name, forKey: .name)
        try c.encode(processNames, forKey: .processNames)
        try c.encode(targetHosts, forKey: .targetHosts)
        try c.encode(targetPorts, forKey: .targetPorts)
        try c.encode(ruleProtocol, forKey: .ruleProtocol)
        try c.encode(action, forKey: .action)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(includeLocalhost, forKey: .includeLocalhost)
    }

    init(localId: String = UUID().uuidString, name: String = "", processNames: String, targetHosts: String, targetPorts: String, ruleProtocol: String, action: String, enabled: Bool, includeLocalhost: Bool = false) {
        self.localId = localId
        self.name = name
        self.processNames = processNames
        self.targetHosts = targetHosts
        self.targetPorts = targetPorts
        self.ruleProtocol = ruleProtocol
        self.action = action
        self.enabled = enabled
        self.includeLocalhost = includeLocalhost
    }

    // UserDefaults stores rules as plain dictionaries, these bridge to that
    init(dict: [String: Any]) {
        self.localId = dict["localId"] as? String ?? UUID().uuidString
        self.name = dict["name"] as? String ?? ""
        self.processNames = dict["processNames"] as? String ?? ""
        self.targetHosts = dict["targetHosts"] as? String ?? ""
        self.targetPorts = dict["targetPorts"] as? String ?? ""
        self.ruleProtocol = dict["protocol"] as? String ?? "BOTH"
        self.action = dict["action"] as? String ?? "DIRECT"
        self.enabled = dict["enabled"] as? Bool ?? true
        self.includeLocalhost = dict["includeLocalhost"] as? Bool ?? false
    }

    func toDict() -> [String: Any] {
        return [
            "localId": localId,
            "name": name,
            "processNames": processNames,
            "targetHosts": targetHosts,
            "targetPorts": targetPorts,
            "protocol": ruleProtocol,
            "action": action,
            "enabled": enabled,
            "includeLocalhost": includeLocalhost
        ]
    }
}

// the rule list of the active profile. rules live in UserDefaults on the gui side and the
// extension is just a mirror, exactly as before. this only keeps one copy in memory that the
// rules page and the overview share, and follows outside changes (profile switch, a deleted proxy)
final class RulesStore: ObservableObject {
    static let shared = RulesStore()

    @Published private(set) var rules: [ProxyRule] = []
    private var cancellable: AnyCancellable?
    private var lastSnapshot: NSArray = []

    private init() {
        reload()
        cancellable = NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reloadIfChanged() }
    }

    var enabledCount: Int { rules.filter(\.enabled).count }

    private func saved() -> [[String: Any]] {
        UserDefaults.standard.array(forKey: "proxyRules") as? [[String: Any]] ?? []
    }

    func reload() {
        let dicts = saved()
        lastSnapshot = dicts as NSArray
        rules = dicts.map { ProxyRule(dict: $0) }
    }

    private func reloadIfChanged() {
        let dicts = saved()
        if (dicts as NSArray).isEqual(lastSnapshot) { return }
        lastSnapshot = dicts as NSArray
        rules = dicts.map { ProxyRule(dict: $0) }
    }

    // persist the current list and push it to the extension if the tunnel is up
    private func saveAndSync(_ newRules: [ProxyRule], viewModel: ProxyBridgeViewModel) {
        let dicts = newRules.map { $0.toDict() }
        lastSnapshot = dicts as NSArray
        rules = newRules
        UserDefaults.standard.set(dicts, forKey: "proxyRules")
        if let session = viewModel.tunnelSession {
            RuleManager.resyncRules(session: session) { _, _ in }
        }
    }

    func commit(_ rule: ProxyRule, viewModel: ProxyBridgeViewModel) {
        var list = rules
        if let index = list.firstIndex(where: { $0.localId == rule.localId }) {
            list[index] = rule
        } else {
            list.append(rule)
        }
        saveAndSync(list, viewModel: viewModel)
    }

    func delete(_ ids: Set<String>, viewModel: ProxyBridgeViewModel) {
        saveAndSync(rules.filter { !ids.contains($0.localId) }, viewModel: viewModel)
    }

    func setEnabled(_ rule: ProxyRule, _ enabled: Bool, viewModel: ProxyBridgeViewModel) {
        guard let index = rules.firstIndex(where: { $0.localId == rule.localId }) else { return }
        var list = rules
        list[index].enabled = enabled
        saveAndSync(list, viewModel: viewModel)
    }

    func duplicate(_ rule: ProxyRule, viewModel: ProxyBridgeViewModel) {
        guard let index = rules.firstIndex(where: { $0.localId == rule.localId }) else { return }
        var copy = rule
        copy.localId = UUID().uuidString
        var list = rules
        list.insert(copy, at: index + 1)
        saveAndSync(list, viewModel: viewModel)
    }

    func move(_ rule: ProxyRule, by offset: Int, viewModel: ProxyBridgeViewModel) {
        guard let index = rules.firstIndex(where: { $0.localId == rule.localId }) else { return }
        let target = index + offset
        guard rules.indices.contains(target) else { return }
        var list = rules
        list.swapAt(index, target)
        saveAndSync(list, viewModel: viewModel)
    }

    func append(_ imported: [ProxyRule], viewModel: ProxyBridgeViewModel) {
        saveAndSync(rules + imported, viewModel: viewModel)
    }

    // MARK: - files

    func export(_ selection: [ProxyRule]) {
        guard !selection.isEmpty else { return }
        let savePanel = NSSavePanel()
        savePanel.title = "导出规则"
        savePanel.message = "选择保存规则文件的位置"
        savePanel.nameFieldStringValue = "ProxyBridge-Rules.json"
        savePanel.allowedContentTypes = [.json]
        savePanel.canCreateDirectories = true
        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(selection).write(to: url)
        } catch {
            print("Export failed: \(error)")
        }
    }

    func importFromFile(viewModel: ProxyBridgeViewModel) {
        let openPanel = NSOpenPanel()
        openPanel.title = "导入规则"
        openPanel.message = "选择要导入的规则文件"
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false
        guard openPanel.runModal() == .OK, let url = openPanel.urls.first else { return }
        do {
            let data = try Data(contentsOf: url)
            // decode drops localId so each imported rule already has a fresh one
            let imported = try JSONDecoder().decode([ProxyRule].self, from: data)
            append(imported, viewModel: viewModel)
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法导入规则"
            alert.informativeText = "文件不是有效的 ProxyBridge 规则文件。"
            alert.runModal()
        }
    }
}

// MARK: - Rules page

struct ProxyRulesView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @ObservedObject private var store = RulesStore.shared
    @ObservedObject private var router = AppRouter.shared

    @State private var search = ""
    @State private var selecting = false
    @State private var selection: Set<String> = []
    @State private var showAddRule = false
    @State private var editingRule: ProxyRule?
    @State private var deleting: Set<String> = []

    private var filtered: [(Int, ProxyRule)] {
        let all = Array(store.rules.enumerated()).map { ($0.offset + 1, $0.element) }
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { _, r in
            [r.name, r.processNames, r.targetHosts, r.targetPorts, r.ruleProtocol, Labels.action(r.action, viewModel: viewModel)]
                .contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "规则", subtitle: subtitle) {
                Menu {
                    Button("导入规则…") { store.importFromFile(viewModel: viewModel) }
                    Divider()
                    Button("导出全部规则…") { store.export(store.rules) }
                        .disabled(store.rules.isEmpty)
                    Button("导出所选规则…") { store.export(store.rules.filter { selection.contains($0.id) }) }
                        .disabled(selection.isEmpty)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 28)
                .help("导入与导出")

                Button { showAddRule = true } label: {
                    Label("新建规则", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("n", modifiers: .command)
            }

            if store.rules.isEmpty {
                EmptyStateView(
                    symbol: "list.bullet.rectangle",
                    title: "还没有规则",
                    message: "规则决定哪些应用的流量走代理、直连或被阻止。没有匹配到任何规则的流量将直接连接。",
                    actionTitle: "新建规则",
                    action: { showAddRule = true }
                )
            } else {
                toolbar
                list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: viewModel.activeProfile) { _ in
            selection.removeAll()
            store.reload()
        }
        .onAppear(perform: consumePendingAdd)
        .onChange(of: router.pendingAdd) { _ in consumePendingAdd() }
        .sheet(isPresented: $showAddRule) {
            RuleEditorView(viewModel: viewModel, onCommit: { store.commit($0, viewModel: viewModel) })
        }
        .sheet(item: $editingRule) { rule in
            RuleEditorView(viewModel: viewModel, existingRule: rule, onCommit: { store.commit($0, viewModel: viewModel) })
        }
        .alert(deleting.count > 1 ? "删除 \(deleting.count) 条规则？" : "删除这条规则？", isPresented: Binding(
            get: { !deleting.isEmpty },
            set: { if !$0 { deleting = [] } }
        )) {
            Button("删除", role: .destructive) {
                withAnimation(DS.Motion.standard) {
                    store.delete(deleting, viewModel: viewModel)
                    selection.subtract(deleting)
                }
                deleting = []
            }
            Button("取消", role: .cancel) { deleting = [] }
        } message: {
            Text("此操作无法撤销。")
        }
    }

    private var subtitle: String {
        let total = store.rules.count
        guard total > 0 else { return "按应用、目标和端口分流流量" }
        return "共 \(total) 条，已启用 \(store.enabledCount) 条 · 配置文件「\(viewModel.activeProfile)」"
    }

    private func consumePendingAdd() {
        if router.pendingAdd == .rules {
            router.pendingAdd = nil
            showAddRule = true
        }
    }

    private var toolbar: some View {
        HStack(spacing: DS.Space.s) {
            SearchField(placeholder: "搜索名称、应用、目标或动作", text: $search)
                .frame(maxWidth: 320)
            Spacer()
            if selecting {
                Text("已选 \(selection.count) 条")
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
                Button("全选") { selection = Set(filtered.map { $0.1.id }) }
                    .controlSize(.small)
                Button("删除") { deleting = selection }
                    .controlSize(.small)
                    .disabled(selection.isEmpty)
            }
            Button(selecting ? "完成" : "选择") {
                withAnimation(DS.Motion.standard) {
                    selecting.toggle()
                    if !selecting { selection.removeAll() }
                }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, DS.Space.page)
        .padding(.bottom, DS.Space.m)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 1) {
                ruleHeader
                ForEach(filtered, id: \.1.id) { index, rule in
                    RuleRow(
                        index: index,
                        rule: rule,
                        viewModel: viewModel,
                        selecting: selecting,
                        isSelected: selection.contains(rule.id),
                        isFirst: index == 1,
                        isLast: index == store.rules.count,
                        onToggleSelect: { toggleSelection(rule) },
                        onEnable: { store.setEnabled(rule, $0, viewModel: viewModel) },
                        onEdit: { editingRule = rule },
                        onDuplicate: { withAnimation(DS.Motion.standard) { store.duplicate(rule, viewModel: viewModel) } },
                        onMove: { offset in withAnimation(DS.Motion.standard) { store.move(rule, by: offset, viewModel: viewModel) } },
                        onDelete: { deleting = [rule.id] }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if filtered.isEmpty {
                    Text("没有匹配“\(search)”的规则")
                        .font(DS.Font.body)
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)
                }
            }
            .padding(.horizontal, DS.Space.page - 8)
            .padding(.bottom, DS.Space.xl)
        }
    }

    private var ruleHeader: some View {
        HStack(spacing: DS.Space.m) {
            if selecting { Color.clear.frame(width: 16) }
            Color.clear.frame(width: 34)
            Text("#").frame(width: 20, alignment: .trailing)
            Text("规则").frame(maxWidth: .infinity, alignment: .leading)
            Text("协议").frame(width: 76, alignment: .leading)
            Text("动作").frame(width: 170, alignment: .leading)
            Color.clear.frame(width: 26)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.tertiary)
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }

    private func toggleSelection(_ rule: ProxyRule) {
        if selection.contains(rule.id) { selection.remove(rule.id) } else { selection.insert(rule.id) }
    }
}

private struct RuleRow: View {
    let index: Int
    let rule: ProxyRule
    @ObservedObject var viewModel: ProxyBridgeViewModel
    let selecting: Bool
    let isSelected: Bool
    let isFirst: Bool
    let isLast: Bool
    let onToggleSelect: () -> Void
    let onEnable: (Bool) -> Void
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onMove: (Int) -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: DS.Space.m) {
            if selecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.6))
                    .frame(width: 16)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            Toggle("", isOn: Binding(get: { rule.enabled }, set: onEnable))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
                .frame(width: 34)

            Text(verbatim: "\(index)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 20, alignment: .trailing)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DS.Font.rowTitle)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    detail("app", Labels.any(rule.processNames))
                    detail("globe", Labels.any(rule.targetHosts) + (rule.includeLocalhost ? " + localhost" : ""))
                    detail("number", Labels.any(rule.targetPorts))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Chip(text: Labels.protocolName(rule.ruleProtocol), tint: .secondary)
                .frame(width: 76, alignment: .leading)

            HStack(spacing: 5) {
                Circle().fill(Labels.actionTint(rule.action, viewModel: viewModel)).frame(width: 6, height: 6)
                Text(Labels.action(rule.action, viewModel: viewModel))
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(width: 170, alignment: .leading)

            Menu {
                Button("编辑…", action: onEdit)
                Button("创建副本", action: onDuplicate)
                Divider()
                Button("上移", action: { onMove(-1) }).disabled(isFirst)
                Button("下移", action: { onMove(1) }).disabled(isLast)
                Divider()
                Button("删除", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 24)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 26)
        }
        .opacity(rule.enabled ? 1 : 0.5)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .hoverRow(selected: selecting && isSelected)
        .onTapGesture(count: 2) { if !selecting { onEdit() } }
        .simultaneousGesture(TapGesture().onEnded { if selecting { onToggleSelect() } })
        .contextMenu {
            Button("编辑…", action: onEdit)
            Button("创建副本", action: onDuplicate)
            Button(rule.enabled ? "停用" : "启用") { onEnable(!rule.enabled) }
            Divider()
            Button("删除", role: .destructive, action: onDelete)
        }
        .animation(DS.Motion.quick, value: rule.enabled)
    }

    private var title: String {
        if !rule.name.isEmpty { return rule.name }
        return Labels.any(rule.processNames) == "任意" ? "所有应用" : rule.processNames
    }

    private func detail(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol == "app" ? "app.dashed" : symbol)
                .font(.system(size: 9))
            Text(text).lineLimit(1).truncationMode(.tail)
        }
        .font(DS.Font.caption)
        .foregroundStyle(.secondary)
    }
}

// MARK: - Rule editor

struct RuleEditorView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    var existingRule: ProxyRule?
    var onCommit: (ProxyRule) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var ruleName: String
    @State private var processNames: String
    @State private var targetHosts: String
    @State private var targetPorts: String
    @State private var selectedProtocol: String
    @State private var selectedAction: String
    @State private var includeLocalhost: Bool

    private var isEditMode: Bool { existingRule != nil }

    init(viewModel: ProxyBridgeViewModel, existingRule: ProxyRule? = nil, onCommit: @escaping (ProxyRule) -> Void) {
        self.viewModel = viewModel
        self.existingRule = existingRule
        self.onCommit = onCommit

        _ruleName = State(initialValue: existingRule?.name ?? "")
        _processNames = State(initialValue: existingRule?.processNames ?? "*")
        _targetHosts = State(initialValue: existingRule?.targetHosts ?? "*")
        _targetPorts = State(initialValue: existingRule?.targetPorts ?? "*")
        _selectedProtocol = State(initialValue: existingRule?.ruleProtocol ?? "TCP")
        // a new rule follows the default proxy when there is a proxy, otherwise it is direct
        let defaultAction = existingRule?.action ?? (viewModel.proxyConfigs.isEmpty ? "DIRECT" : DefaultProxy.action)
        _selectedAction = State(initialValue: defaultAction)
        _includeLocalhost = State(initialValue: existingRule?.includeLocalhost ?? false)
    }

    private var usesUDP: Bool { selectedProtocol == "UDP" || selectedProtocol == "BOTH" }

    private var chosenProxyIsHTTP: Bool {
        let chosenId = selectedAction == DefaultProxy.action ? viewModel.effectiveDefaultProxy?.id : selectedAction
        return viewModel.proxyConfigs.first(where: { $0.id == chosenId })?.type.lowercased() == "http"
    }

    var body: some View {
        SheetScaffold(title: isEditMode ? "编辑规则" : "新建规则",
                      subtitle: "匹配到的流量将按所选动作处理。",
                      width: 560) {
            Form {
                Section {
                    TextField("名称", text: $ruleName, prompt: Text("可选，例如：工作流量"))
                } footer: {
                    FieldHint(text: "显示在规则列表中，可留空。")
                }

                Section {
                    TextField("应用", text: $processNames, prompt: Text("*"))
                        .font(DS.Font.mono)
                } header: {
                    Text("匹配条件")
                } footer: {
                    FieldHint(text: "匹配 Bundle ID 或进程名，多个用分号分隔。例如：com.apple.Safari; curl; *chrome*; *")
                }

                Section {
                    TextField("目标主机", text: $targetHosts, prompt: Text("*"))
                        .font(DS.Font.mono)
                    TextField("目标端口", text: $targetPorts, prompt: Text("*"))
                        .font(DS.Font.mono)
                    Toggle("包含本机流量（127.0.0.1、::1）", isOn: $includeLocalhost)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        FieldHint(text: "主机示例：127.0.0.1; 192.168.1.*; 10.0.0.1-10.0.0.254; github.com; *.github.com。端口示例：80; 8000-9000")
                        FieldHint(text: viewModel.isDNSEnabled
                                  ? "域名仅在开启 DNS 时匹配，IP 地址始终有效。目标主机与端口仅对 TCP 生效。"
                                  : "DNS 已关闭，域名不会被匹配，IP 地址仍然有效。",
                                  symbol: viewModel.isDNSEnabled ? nil : "exclamationmark.triangle.fill",
                                  tint: viewModel.isDNSEnabled ? .secondary : DS.Palette.warn)
                        if includeLocalhost {
                            FieldHint(text: "仅 TCP。请勿对运行在本机上的代理使用 *，否则该代理自身的流量会形成回环。",
                                      symbol: "exclamationmark.triangle.fill", tint: DS.Palette.warn)
                        }
                    }
                }

                Section {
                    Picker("协议", selection: $selectedProtocol) {
                        Text("TCP").tag("TCP")
                        Text("UDP").tag("UDP")
                        Text("TCP + UDP").tag("BOTH")
                    }
                    .pickerStyle(.segmented)

                    Picker("动作", selection: $selectedAction) {
                        Text("直连").tag("DIRECT")
                        Text("阻止").tag("BLOCK")
                        if !viewModel.proxyConfigs.isEmpty {
                            Divider()
                            Text("默认代理（\(viewModel.effectiveDefaultProxy.map { $0.name.isEmpty ? $0.serverText : $0.name } ?? "无")）").tag(DefaultProxy.action)
                            Divider()
                            ForEach(viewModel.proxyConfigs) { config in
                                Text(config.name.isEmpty ? "\(config.typeLabel) \(config.serverText)" : "\(config.name) · \(config.typeLabel)").tag(config.id)
                            }
                        }
                    }
                } header: {
                    Text("处理方式")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if usesUDP {
                            FieldHint(text: chosenProxyIsHTTP
                                      ? "HTTP 代理不支持 UDP，UDP 流量需要 SOCKS5 代理。"
                                      : "UDP 仅支持 SOCKS5 代理，且并非所有 SOCKS5 代理都支持 UDP 或 QUIC/HTTP3，请自行确认。UDP 规则仅按应用匹配。",
                                      symbol: "exclamationmark.triangle.fill", tint: DS.Palette.warn)
                        }
                        if viewModel.proxyConfigs.isEmpty {
                            FieldHint(text: "尚未添加代理服务器，可在“代理服务器”页面添加。", symbol: "info.circle")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .frame(height: 430)
        } footer: {
            Spacer()
            Button("取消") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button(isEditMode ? "保存" : "添加规则") { saveRule() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
        }
    }

    private func saveRule() {
        let rule = ProxyRule(
            localId: existingRule?.localId ?? UUID().uuidString,
            name: ruleName.trimmingCharacters(in: .whitespaces),
            processNames: processNames,
            targetHosts: targetHosts,
            targetPorts: targetPorts,
            ruleProtocol: selectedProtocol,
            action: selectedAction,
            enabled: existingRule?.enabled ?? true,
            includeLocalhost: includeLocalhost
        )
        onCommit(rule)
        dismiss()
    }
}

struct RulesDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var rules: [ProxyRule]

    init(rules: [ProxyRule]) {
        self.rules = rules
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let decoder = JSONDecoder()
        rules = try decoder.decode([ProxyRule].self, from: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(rules)
        return FileWrapper(regularFileWithContents: data)
    }
}
