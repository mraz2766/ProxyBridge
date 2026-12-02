import Combine
import SwiftUI

// the first page: is the proxy running, what will traffic do, what happened just now
struct OverviewView: View {
    @ObservedObject var viewModel: ProxyBridgeViewModel
    @ObservedObject private var rules = RulesStore.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                hero
                metrics
                if needsSetup { setupSteps }
                switches
                recent
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.top, 32)
            .padding(.bottom, DS.Space.xl)
            .frame(maxWidth: 920, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: status

    private var hero: some View {
        HStack(alignment: .center, spacing: DS.Space.l) {
            ZStack {
                Circle()
                    .fill(viewModel.status.color.opacity(0.12))
                    .frame(width: 52, height: 52)
                Image(systemName: viewModel.status == .stopped ? "bolt.slash" : "bolt.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(viewModel.status == .stopped ? Color.secondary : viewModel.status.color)
                    .contentTransition(.opacity)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 2) {
                    Text(viewModel.status.title)
                        .font(.system(size: 24, weight: .semibold))
                    StatusDot(color: viewModel.status.color, pulsing: viewModel.status != .stopped, size: 7)
                }
                Text(statusDetail)
                    .font(DS.Font.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            powerButton
        }
        .animation(DS.Motion.standard, value: viewModel.status)
    }

    private var statusDetail: String {
        switch viewModel.status {
        case .running:
            let route = viewModel.effectiveDefaultProxy.map { "默认代理 \($0.name.isEmpty ? $0.serverText : $0.name)" } ?? "尚未设置代理"
            return "\(rules.enabledCount) 条规则生效中 · \(route)"
        case .starting:
            return "正在启动网络扩展，首次使用时可能需要在“系统设置”中允许。"
        case .stopped:
            return "规则未生效，所有流量按系统默认方式连接。"
        }
    }

    @ViewBuilder
    private var powerButton: some View {
        if viewModel.status == .stopped {
            Button { viewModel.startProxy() } label: {
                Label("启动代理", systemImage: "play.fill").padding(.horizontal, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        } else {
            Button { viewModel.stopProxy() } label: {
                Label("停止代理", systemImage: "stop.fill").padding(.horizontal, 4)
            }
            .controlSize(.large)
        }
    }

    // MARK: numbers

    private var metrics: some View {
        HStack(spacing: 0) {
            Metric(title: "代理服务器", value: "\(viewModel.proxyConfigs.count)", page: .proxies)
            divider
            Metric(title: "启用规则", value: "\(rules.enabledCount)", suffix: rules.rules.isEmpty ? nil : "/ \(rules.rules.count)", page: .rules)
            divider
            Metric(title: "最近连接", value: "\(viewModel.connections.count)", page: .connections)
            divider
            Metric(title: "经代理", value: "\(viewModel.connections.filter { !$0.isDirect && !$0.isBlocked }.count)", page: .connections)
        }
        .padding(.vertical, DS.Space.l)
        .overlay(alignment: .top) { Divider().opacity(0.6) }
        .overlay(alignment: .bottom) { Divider().opacity(0.6) }
    }

    private var divider: some View {
        Rectangle().fill(DS.Palette.separator.opacity(0.6)).frame(width: 0.5, height: 34)
    }

    // MARK: first run

    private var needsSetup: Bool { viewModel.proxyConfigs.isEmpty || rules.rules.isEmpty }

    private var setupSteps: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(text: "开始使用")
            Panel {
                SetupStep(number: 1, title: "添加代理服务器", detail: "填写 SOCKS5 或 HTTP 代理的地址。",
                          done: !viewModel.proxyConfigs.isEmpty) {
                    AppRouter.shared.pendingAdd = .proxies
                    AppRouter.shared.show(.proxies)
                }
                Divider().padding(.leading, 52)
                SetupStep(number: 2, title: "创建规则", detail: "选择要走代理的应用与目标。",
                          done: !rules.rules.isEmpty) {
                    AppRouter.shared.pendingAdd = .rules
                    AppRouter.shared.show(.rules)
                }
            }
        }
    }

    // MARK: switches

    private var switches: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(text: "网络")
            Panel {
                SwitchRow(symbol: "network", title: "DNS 代理",
                          detail: "开启后可按域名匹配规则，并向代理发送主机名。关闭可让其他工具使用系统 DNS 代理。",
                          isOn: Binding(get: { viewModel.isDNSEnabled }, set: { _ in viewModel.toggleDNS() }))
                Divider().padding(.leading, 52)
                SwitchRow(symbol: "waveform.path.ecg", title: "流量日志",
                          detail: "记录每个连接的应用、目标和去向，显示在“连接”页面。",
                          isOn: Binding(get: { viewModel.isTrafficLoggingEnabled }, set: { _ in viewModel.toggleTrafficLogging() }))
            }
        }
    }

    // MARK: recent

    private var recent: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionLabel(text: "最近连接", trailing: AnyView(
                Button("查看全部") { AppRouter.shared.show(.connections) }
                    .buttonStyle(.link)
                    .font(DS.Font.caption)
                    .disabled(viewModel.connections.isEmpty)
            ))
            if viewModel.connections.isEmpty {
                Text(viewModel.isTrafficLoggingEnabled ? "暂无连接记录。" : "流量日志已关闭。")
                    .font(DS.Font.body)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, DS.Space.l)
            } else {
                VStack(spacing: 0) {
                    ForEach(viewModel.connections.suffix(6).reversed()) { c in
                        ConnectionRow(connection: c)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, -8)
                .animation(DS.Motion.standard, value: viewModel.connections.last?.id)
            }
        }
    }
}

private struct Metric: View {
    let title: String
    let value: String
    var suffix: String? = nil
    let page: AppPage
    @State private var hovering = false

    var body: some View {
        Button { AppRouter.shared.show(page) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(DS.Font.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).font(DS.Font.metric).contentTransition(.numericText())
                    if let suffix {
                        Text(suffix).font(DS.Font.body).foregroundStyle(.tertiary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Space.l)
            .contentShape(Rectangle())
            .opacity(hovering ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(DS.Motion.quick) { hovering = h } }
    }
}

private struct SwitchRow: View {
    let symbol: String
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: DS.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(DS.Font.rowTitle)
                Text(detail).font(DS.Font.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: DS.Space.l)
            Toggle("", isOn: $isOn).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
        .padding(.horizontal, DS.Space.m)
        .padding(.vertical, DS.Space.m)
    }
}

private struct SetupStep: View {
    let number: Int
    let title: String
    let detail: String
    let done: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: DS.Space.m) {
            ZStack {
                Circle()
                    .strokeBorder(done ? Color.clear : DS.Palette.separator, lineWidth: 1)
                    .background(Circle().fill(done ? DS.Palette.ok : .clear))
                if done {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 22, height: 22)
            .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(DS.Font.rowTitle).strikethrough(done, color: .secondary)
                    .foregroundStyle(done ? .secondary : .primary)
                Text(detail).font(DS.Font.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !done {
                Button("前往", action: action).controlSize(.small)
            }
        }
        .padding(DS.Space.m)
    }
}
