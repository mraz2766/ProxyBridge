import Combine
import SwiftUI
import AppKit

// the state of the transparent proxy, read from the view model
enum ProxyStatus {
    case running, starting, stopped

    var title: String {
        switch self {
        case .running: return "代理运行中"
        case .starting: return "正在启动"
        case .stopped: return "代理未运行"
        }
    }

    var short: String {
        switch self {
        case .running: return "运行中"
        case .starting: return "启动中"
        case .stopped: return "未运行"
        }
    }

    var color: Color {
        switch self {
        case .running: return DS.Palette.ok
        case .starting: return DS.Palette.warn
        case .stopped: return Color.secondary.opacity(0.7)
        }
    }
}

extension ProxyBridgeViewModel {
    var status: ProxyStatus {
        if tunnelSession != nil { return .running }
        return isProxyActive ? .starting : .stopped
    }
}

struct ContentView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @ObservedObject private var router = AppRouter.shared
    @ObservedObject private var rules = RulesStore.shared

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 216, max: 260)
        } detail: {
            ZStack {
                DS.Palette.window.ignoresSafeArea()
                page(router.page)
                    .id(router.page)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 6)),
                        removal: .opacity
                    ))
            }
            .animation(DS.Motion.standard, value: router.page)
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                StatusPill(viewModel: viewModel)
            }
        }
        .frame(minWidth: 860, minHeight: 560)
        .sheet(item: $router.profilePrompt) { prompt in
            ProfileNameSheet(prompt: prompt, viewModel: viewModel)
        }
    }

    @ViewBuilder
    private func page(_ page: AppPage) -> some View {
        switch page {
        case .overview: OverviewView(viewModel: viewModel)
        case .proxies: ProxySettingsView(viewModel: viewModel)
        case .rules: ProxyRulesView(viewModel: viewModel)
        case .connections: ConnectionsView(viewModel: viewModel)
        case .activity: ActivityLogsView(viewModel: viewModel)
        case .settings: SettingsPage(viewModel: viewModel)
        }
    }

    private var selection: Binding<AppPage?> {
        Binding(get: { router.page }, set: { if let p = $0 { router.page = p } })
    }

    private var sidebar: some View {
        List(selection: selection) {
            Section {
                row(.overview)
            }
            Section("配置") {
                row(.proxies, badge: viewModel.proxyConfigs.count)
                row(.rules, badge: rules.rules.count)
            }
            Section("监控") {
                row(.connections)
                row(.activity)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                sidebarRow(.settings)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 4)
                Divider().opacity(0.5)
                ProfileSwitcher(viewModel: viewModel)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
            }
        }
    }

    private func row(_ page: AppPage, badge: Int = 0) -> some View {
        Label(page.title, systemImage: page.symbol)
            .badge(badge)
            .tag(page)
    }

    // settings sits at the bottom of the sidebar, outside the list, styled like a list row
    private func sidebarRow(_ page: AppPage) -> some View {
        let selected = router.page == page
        return Button { router.page = page } label: {
            HStack(spacing: 8) {
                Image(systemName: page.symbol)
                    .frame(width: 18)
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                Text(page.title)
                Spacer()
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                    .fill(selected ? Color.primary.opacity(0.08) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// the compact status shown in the toolbar on every page
struct StatusPill: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel

    var body: some View {
        Button { AppRouter.shared.show(.overview) } label: {
            HStack(spacing: 2) {
                StatusDot(color: viewModel.status.color, pulsing: viewModel.status == .starting, size: 7)
                Text(viewModel.status.short)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.trailing, 6)
        }
        .buttonStyle(.plain)
        .help("ProxyBridge \(viewModel.status.title)")
        .animation(DS.Motion.standard, value: viewModel.status)
    }
}

// active profile at the bottom of the sidebar, a menu to switch or manage profiles
struct ProfileSwitcher: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @State private var open = false
    @State private var hovering = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.accentColor.opacity(0.15))
                    Text(String(viewModel.activeProfile.prefix(1)).uppercased())
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text("配置文件").font(.system(size: 10)).foregroundStyle(.tertiary)
                    Text(viewModel.activeProfile)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                    .fill(hovering || open ? DS.Palette.hover : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(DS.Motion.quick) { hovering = h } }
        .popover(isPresented: $open, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("切换配置文件")
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
                ForEach(viewModel.profiles, id: \.self) { name in
                    PopoverRow(title: name, symbol: name == viewModel.activeProfile ? "checkmark" : nil) {
                        open = false
                        withAnimation(DS.Motion.standard) { viewModel.switchProfile(to: name) }
                    }
                }
                Divider().padding(.vertical, 4)
                PopoverRow(title: "新建配置文件…", symbol: "plus") {
                    open = false
                    AppRouter.shared.profilePrompt = .create
                }
                PopoverRow(title: "管理配置文件…", symbol: "gearshape") {
                    open = false
                    AppRouter.shared.show(.settings)
                }
            }
            .padding(8)
            .frame(width: 220)
        }
    }
}

private struct PopoverRow: View {
    let title: String
    let symbol: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol ?? "circle")
                    .font(.system(size: 11, weight: .medium))
                    .opacity(symbol == nil ? 0 : 1)
                    .frame(width: 14)
                Text(title).font(DS.Font.body).lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .hoverRow()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Connections

enum RouteFilter: Hashable { case all, proxied, direct, blocked }

extension ProxyBridgeViewModel.ConnectionLog {
    var isDirect: Bool { proxy == "Direct" }
    var isBlocked: Bool { proxy == "BLOCK" }

    var routeLabel: String {
        if isDirect { return "直连" }
        if isBlocked { return "已阻止" }
        return proxy
    }

    var routeTint: Color {
        if isDirect { return DS.Palette.neutral }
        if isBlocked { return DS.Palette.danger }
        return DS.Palette.proxy
    }

    var line: String { "[\(timestamp)] [\(connectionProtocol)] \(process) → \(destination):\(port) → \(proxy)" }
}

struct ConnectionsView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @State private var search = ""
    @State private var filter: RouteFilter = .all

    private var filtered: [ProxyBridgeViewModel.ConnectionLog] {
        let q = search
        return viewModel.connections.reversed().filter { c in
            switch filter {
            case .all: break
            case .proxied: if c.isDirect || c.isBlocked { return false }
            case .direct: if !c.isDirect { return false }
            case .blocked: if !c.isBlocked { return false }
            }
            guard !q.isEmpty else { return true }
            // match against every field so a search finds protocol, ip, port, process, proxy or time
            return c.timestamp.localizedCaseInsensitiveContains(q) ||
                c.connectionProtocol.localizedCaseInsensitiveContains(q) ||
                c.process.localizedCaseInsensitiveContains(q) ||
                c.destination.localizedCaseInsensitiveContains(q) ||
                c.port.localizedCaseInsensitiveContains(q) ||
                c.proxy.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "连接", subtitle: "实时查看各应用的连接以及它们的去向") {
                Button("清空") { withAnimation(DS.Motion.standard) { viewModel.clearConnections() } }
                    .disabled(viewModel.connections.isEmpty)
            }

            if !viewModel.isTrafficLoggingEnabled {
                LoggingOffBanner(viewModel: viewModel)
                    .padding(.horizontal, DS.Space.page)
                    .padding(.bottom, DS.Space.m)
            }

            HStack(spacing: DS.Space.s) {
                FilterTabs(options: [(.all, "全部"), (.proxied, "代理"), (.direct, "直连"), (.blocked, "阻止")], selection: $filter)
                Spacer()
                SearchField(placeholder: "搜索应用、地址、端口", text: $search)
                    .frame(maxWidth: 260)
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.bottom, DS.Space.m)

            let items = filtered
            if items.isEmpty {
                EmptyStateView(
                    symbol: "arrow.left.arrow.right",
                    title: viewModel.connections.isEmpty ? "暂无连接" : "没有匹配的连接",
                    message: viewModel.connections.isEmpty
                        ? "被规则匹配的应用发起连接后，会实时显示在这里。"
                        : "试试调整筛选条件或搜索关键词。"
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { c in
                            ConnectionRow(connection: c)
                        }
                    }
                    .padding(.horizontal, DS.Space.page - 8)
                    .padding(.bottom, DS.Space.l)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct ConnectionRow: View {
    let connection: ProxyBridgeViewModel.ConnectionLog

    var body: some View {
        HStack(spacing: DS.Space.m) {
            Text(connection.timestamp)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 58, alignment: .leading)
            Chip(text: connection.connectionProtocol, tint: .secondary, mono: true)
                .frame(width: 40, alignment: .leading)
            Text(connection.process)
                .font(DS.Font.rowTitle)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 180, alignment: .leading)
            Image(systemName: "arrow.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.quaternary)
            Text(verbatim: "\(connection.destination):\(connection.port)")
                .font(DS.Font.mono)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 5) {
                Circle().fill(connection.routeTint).frame(width: 6, height: 6)
                Text(connection.routeLabel)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(width: 170, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .hoverRow()
        .contextMenu {
            Button("复制") { copy(connection.line) }
            Button("复制目标地址") { copy("\(connection.destination):\(connection.port)") }
            Button("复制应用名称") { copy(connection.process) }
        }
    }

    private func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }
}

struct LoggingOffBanner: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel

    var body: some View {
        HStack(spacing: DS.Space.s) {
            Image(systemName: "pause.circle").foregroundStyle(DS.Palette.warn)
            Text("流量日志已关闭，新的连接不会被记录。")
                .font(DS.Font.body)
            Spacer()
            Button("开启") { viewModel.toggleTrafficLogging() }
                .controlSize(.small)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.s)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                .fill(DS.Palette.warn.opacity(0.1))
        )
    }
}

// MARK: - Activity logs

struct ActivityLogsView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @State private var search = ""
    @State private var errorsOnly = false

    private var filtered: [ProxyBridgeViewModel.ActivityLog] {
        viewModel.activityLogs.filter { log in
            if errorsOnly && log.level != "ERROR" { return false }
            guard !search.isEmpty else { return true }
            return log.timestamp.localizedCaseInsensitiveContains(search) ||
                log.level.localizedCaseInsensitiveContains(search) ||
                log.message.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "日志", subtitle: "代理扩展与应用的运行记录") {
                Button("复制全部") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(logsText.string, forType: .string)
                }
                .disabled(viewModel.activityLogs.isEmpty)
                Button("清空") { viewModel.clearActivityLogs() }
                    .disabled(viewModel.activityLogs.isEmpty)
            }

            HStack(spacing: DS.Space.s) {
                FilterTabs(options: [(false, "全部"), (true, "仅错误")], selection: $errorsOnly)
                Spacer()
                SearchField(placeholder: "搜索日志", text: $search)
                    .frame(maxWidth: 260)
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.bottom, DS.Space.m)

            Panel {
                if viewModel.activityLogs.isEmpty {
                    EmptyStateView(symbol: "text.alignleft", title: "暂无日志", message: "扩展安装、隧道启动等事件会记录在这里。")
                } else {
                    LogTextView(text: logsText)
                }
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.bottom, DS.Space.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var logsText: NSAttributedString {
        let out = NSMutableAttributedString()
        for log in filtered {
            out.append(LogText.seg("\(log.timestamp)  ", .tertiaryLabelColor))
            let isError = log.level == "ERROR"
            out.append(LogText.seg(isError ? "ERROR " : "INFO  ", isError ? .systemRed : .secondaryLabelColor))
            out.append(LogText.seg(log.message, isError ? .labelColor : .labelColor))
            out.append(LogText.seg("\n", .labelColor))
        }
        return out
    }
}

// builds the colored, monospaced segments used by the log view
enum LogText {
    static let font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)

    static func seg(_ string: String, _ color: NSColor) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 3
        return NSAttributedString(string: string, attributes: [.foregroundColor: color, .font: font, .paragraphStyle: p])
    }
}

// read-only NSTextView so the whole log behaves like a text area, multi-row
// drag select, select all and copy all work like any text box
struct LogTextView: NSViewRepresentable {
    let text: NSAttributedString

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.scrollerStyle = .overlay

        if let textView = scrollView.documentView as? NSTextView {
            textView.isEditable = false
            textView.isSelectable = true
            textView.drawsBackground = false
            textView.textContainerInset = NSSize(width: 12, height: 12)
            textView.font = LogText.font
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView,
              let storage = textView.textStorage else { return }

        // nothing changed, leave the current selection and scroll position alone
        if storage.string == text.string { return }

        // keep the user's selection if it still fits (holds while not trimming),
        // otherwise stick to the bottom so new lines stay in view
        let previousSelection = textView.selectedRanges
        let wasAtBottom = isScrolledToBottom(scrollView)

        storage.setAttributedString(text)

        let length = (text.string as NSString).length
        let validSelection = previousSelection.filter { value in
            let r = value.rangeValue
            return r.location + r.length <= length
        }

        if let sel = validSelection.first, sel.rangeValue.length > 0 {
            textView.selectedRanges = validSelection
        } else if wasAtBottom {
            textView.scrollToEndOfDocument(nil)
        }
    }

    private func isScrolledToBottom(_ scrollView: NSScrollView) -> Bool {
        let docHeight = scrollView.documentView?.bounds.height ?? 0
        let visible = scrollView.contentView.bounds
        return visible.maxY >= docHeight - 24
    }
}
