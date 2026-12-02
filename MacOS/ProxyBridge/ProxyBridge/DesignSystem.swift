import Combine
import SwiftUI
import AppKit

// One place for the visual language of the app: spacing, corner radii, colors, motion
// and the small building blocks every page is made of. Colors come from the system's
// adaptive NSColors, so light and dark mode need no extra work.

enum DS {
    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let page: CGFloat = 28
    }

    enum Radius {
        static let small: CGFloat = 5
        static let control: CGFloat = 7
        static let container: CGFloat = 10
    }

    enum Motion {
        static let quick = Animation.easeOut(duration: 0.14)
        static let standard = Animation.easeInOut(duration: 0.22)
        static let spring = Animation.spring(response: 0.32, dampingFraction: 0.86)
    }

    enum Palette {
        static let surface = Color(nsColor: .controlBackgroundColor)
        static let window = Color(nsColor: .windowBackgroundColor)
        static let separator = Color(nsColor: .separatorColor)
        static let hover = Color.primary.opacity(0.045)
        static let pressed = Color.primary.opacity(0.08)
        static let subtleFill = Color.primary.opacity(0.035)

        static let ok = Color(nsColor: .systemGreen)
        static let warn = Color(nsColor: .systemOrange)
        static let danger = Color(nsColor: .systemRed)
        static let info = Color(nsColor: .systemBlue)
        static let proxy = Color(nsColor: .systemIndigo)
        static let neutral = Color.secondary
    }

    enum Font {
        static let pageTitle = SwiftUI.Font.system(size: 22, weight: .semibold)
        static let sectionTitle = SwiftUI.Font.system(size: 12, weight: .semibold)
        static let rowTitle = SwiftUI.Font.system(size: 13, weight: .medium)
        static let body = SwiftUI.Font.system(size: 13)
        static let caption = SwiftUI.Font.system(size: 11)
        static let mono = SwiftUI.Font.system(size: 12, design: .monospaced)
        static let metric = SwiftUI.Font.system(size: 20, weight: .semibold, design: .rounded)
    }
}

// MARK: - Appearance

// light / dark / follow the system. applied to NSApp so AppKit panels and alerts follow too
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    static let storageKey = "appearanceMode"

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    static var current: AppearanceMode {
        AppearanceMode(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

// MARK: - Page scaffolding

// title + subtitle on the left, the page's actions on the right
struct PageHeader<Actions: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .center, spacing: DS.Space.m) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(DS.Font.pageTitle)
                if let subtitle {
                    Text(subtitle)
                        .font(DS.Font.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: DS.Space.l)
            HStack(spacing: DS.Space.s) { actions() }
        }
        .padding(.horizontal, DS.Space.page)
        .padding(.top, DS.Space.xl)
        .padding(.bottom, DS.Space.l)
    }
}

extension PageHeader where Actions == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle, actions: { EmptyView() })
    }
}

struct SectionLabel: View {
    let text: String
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            Text(text)
                .font(DS.Font.sectionTitle)
                .foregroundStyle(.secondary)
            Spacer()
            trailing
        }
        .padding(.bottom, DS.Space.s)
    }
}

// a hairline-bordered, flat container. used sparingly, for lists that need a frame
struct Panel<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0, content: content)
            .background(DS.Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.container, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.container, style: .continuous)
                    .strokeBorder(DS.Palette.separator.opacity(0.7), lineWidth: 0.5)
            )
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: DS.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 2)
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(message)
                .font(DS.Font.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .padding(.top, DS.Space.xs)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Small parts

struct Chip: View {
    let text: String
    var tint: Color = .secondary
    var mono = false

    var body: some View {
        Text(text)
            .font(mono ? .system(size: 10.5, weight: .medium, design: .monospaced) : .system(size: 11, weight: .medium))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
                    .fill(tint.opacity(0.12))
            )
    }
}

// a status light. pulses softly while something is in progress
struct StatusDot: View {
    let color: Color
    var pulsing = false
    var size: CGFloat = 8
    @State private var animate = false

    var body: some View {
        ZStack {
            if pulsing {
                Circle()
                    .fill(color.opacity(0.35))
                    .frame(width: size, height: size)
                    .scaleEffect(animate ? 2.4 : 1)
                    .opacity(animate ? 0 : 1)
            }
            Circle().fill(color).frame(width: size, height: size)
        }
        .frame(width: size * 2.4, height: size * 2.4)
        .onAppear { startIfNeeded() }
        .onChange(of: pulsing) { _ in startIfNeeded() }
    }

    private func startIfNeeded() {
        animate = false
        guard pulsing else { return }
        withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { animate = true }
    }
}

// borderless icon button with a soft hover fill, the standard row action
struct IconButton: View {
    let symbol: String
    var help: String
    var tint: Color = .secondary
    // keeps the tint without hover, for a button that shows an on state
    var active = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hovering || active ? tint : Color.secondary)
                .frame(width: 26, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
                        .fill(hovering ? DS.Palette.pressed : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { h in withAnimation(DS.Motion.quick) { hovering = h } }
    }
}

// the search field used in page toolbars
struct SearchField: View {
    let placeholder: String
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(DS.Font.body)
                .focused($focused)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                .fill(DS.Palette.subtleFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                .strokeBorder(focused ? Color.accentColor.opacity(0.6) : DS.Palette.separator.opacity(0.6), lineWidth: focused ? 1 : 0.5)
        )
        .animation(DS.Motion.quick, value: focused)
        .animation(DS.Motion.quick, value: text.isEmpty)
    }
}

// segmented filter, lighter than the system segmented control
struct FilterTabs<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                let selected = value == selection
                Button {
                    withAnimation(DS.Motion.spring) { selection = value }
                } label: {
                    Text(title)
                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? .primary : .secondary)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: DS.Radius.small, style: .continuous)
                                    .fill(Color(nsColor: .controlColor))
                                    .shadow(color: .black.opacity(0.08), radius: 1, y: 0.5)
                                    .matchedGeometryEffect(id: "tab", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                .fill(DS.Palette.subtleFill)
        )
    }
}

// row hover highlight, used by every list on the pages
struct HoverRow: ViewModifier {
    var selected = false
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.control, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.12) : (hovering ? DS.Palette.hover : .clear))
            )
            .contentShape(Rectangle())
            .onHover { h in withAnimation(DS.Motion.quick) { hovering = h } }
    }
}

extension View {
    func hoverRow(selected: Bool = false) -> some View { modifier(HoverRow(selected: selected)) }
}

// header + body + footer layout every sheet uses, so they all look the same
struct SheetScaffold<Content: View, Footer: View>: View {
    let title: String
    var subtitle: String? = nil
    var width: CGFloat = 520
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 17, weight: .semibold))
                if let subtitle {
                    Text(subtitle).font(DS.Font.body).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Space.xl)
            .padding(.top, DS.Space.xl)
            .padding(.bottom, DS.Space.s)

            content()

            Divider().opacity(0.6)
            HStack(spacing: DS.Space.s) { footer() }
                .padding(.horizontal, DS.Space.xl)
                .padding(.vertical, DS.Space.l)
        }
        .frame(width: width)
    }
}

// a hint line under a form field
struct FieldHint: View {
    let text: String
    var symbol: String? = nil
    var tint: Color = .secondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if let symbol {
                Image(systemName: symbol).foregroundStyle(tint).font(.system(size: 10.5))
            }
            Text(text)
                .font(DS.Font.caption)
                .foregroundStyle(tint == .secondary ? Color.secondary : tint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
