import SwiftUI
import UniformTypeIdentifiers
import ServiceManagement
import Combine

// launch-at-login. the desired state lives in the "runAtStartup" working key so
// it can be part of a profile, and applyToSystem keeps the real login item in sync
enum LoginItem {
    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: "runAtStartup") }

    static func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "runAtStartup")
        applyToSystem(enabled)
    }

    static func applyToSystem(_ enabled: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if enabled, SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            } else if !enabled, SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // registration can fail if the app isn't in /Applications, ignore
        }
    }
}

// no @main here, main.swift starts this for a normal launch (and the command line mode otherwise)
struct ProxyBridgeGUIApp: App {
    @StateObject private var viewModel = ProxyBridgeViewModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // when on, closing the window hides the app to the menu bar instead of quitting
    @AppStorage("closeToMenuBar") private var closeToMenuBar = false

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .background(WindowAccessor())
                .onAppear {
                    AppDelegate.viewModel = viewModel
                    AppDelegate.shared?.observeStatus(of: viewModel)
                    checkForUpdatesOnStartup()
                }
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1040, height: 680)
        .commands {
            CommandGroup(replacing: .newItem) { }

            CommandGroup(replacing: .appSettings) {
                Button("设置…") { AppRouter.shared.show(.settings) }
                    .keyboardShortcut(",", modifiers: .command)
            }

            CommandGroup(before: .sidebar) {
                ForEach(AppPage.allCases.filter { $0 != .settings }) { page in
                    if let key = page.shortcut {
                        Button(page.title) { AppRouter.shared.show(page) }
                            .keyboardShortcut(key, modifiers: .command)
                    }
                }
                Divider()
            }

            CommandMenu("代理") {
                Button(viewModel.status == .stopped ? "启动代理" : "停止代理") {
                    if viewModel.status == .stopped { viewModel.startProxy() } else { viewModel.stopProxy() }
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Divider()

                Button("添加代理服务器…") {
                    AppRouter.shared.pendingAdd = .proxies
                    AppRouter.shared.show(.proxies)
                }
                Button("新建规则…") {
                    AppRouter.shared.pendingAdd = .rules
                    AppRouter.shared.show(.rules)
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Toggle("流量日志", isOn: Binding(
                    get: { viewModel.isTrafficLoggingEnabled },
                    set: { _ in viewModel.toggleTrafficLogging() }
                ))

                // saved in the profile. off: ProxyBridge does not use the system DNS proxy, so another
                // tool can use it, and host name rules and send hostname stop working
                Toggle("DNS 代理", isOn: Binding(
                    get: { viewModel.isDNSEnabled },
                    set: { _ in viewModel.toggleDNS() }
                ))
            }

            CommandMenu("配置文件") {
                ForEach(viewModel.profiles, id: \.self) { name in
                    Button(action: { viewModel.switchProfile(to: name) }) {
                        // checkmark marks the active profile
                        if name == viewModel.activeProfile {
                            Label(name, systemImage: "checkmark")
                        } else {
                            Text(name)
                        }
                    }
                }

                Divider()

                Button("新建配置文件…") {
                    AppDelegate.bringMainWindowForward()
                    AppRouter.shared.profilePrompt = .create
                }

                Button("重命名“\(viewModel.activeProfile)”…") {
                    AppDelegate.bringMainWindowForward()
                    AppRouter.shared.profilePrompt = .rename(viewModel.activeProfile)
                }

                Button("删除“\(viewModel.activeProfile)”…") {
                    ProfileActions.confirmDelete(viewModel.activeProfile, viewModel: viewModel)
                }
                .disabled(viewModel.profiles.count <= 1)

                Divider()

                Button("导出“\(viewModel.activeProfile)”…") {
                    ProfileActions.export(viewModel.activeProfile, viewModel: viewModel)
                }

                Button("导入配置文件…") {
                    ProfileActions.importFromFile(viewModel: viewModel)
                }
            }

            CommandGroup(replacing: .help) {
                Button("使用文档") {
                    if let url = URL(string: "https://interceptsuite.com/docs/proxybridge/") {
                        NSWorkspace.shared.open(url)
                    }
                }

                Button("检查更新…") {
                    openUpdateCheckWindow()
                }

                Divider()

                Button("关于 ProxyBridge") {
                    openAboutWindow()
                }
            }

            CommandGroup(replacing: .appInfo) {
                Button("关于 ProxyBridge") { openAboutWindow() }
            }
        }
    }

    private func openAboutWindow() {
        NSApp.sendAction(#selector(AppDelegate.openAbout), to: nil, from: nil)
    }

    private func openUpdateCheckWindow() {
        NSApp.sendAction(#selector(AppDelegate.openUpdateCheck), to: nil, from: nil)
    }

    private func checkForUpdatesOnStartup() {
        let shouldCheck = UserDefaults.standard.object(forKey: "checkForUpdatesOnStartup") as? Bool ?? true

        if shouldCheck {
            Task {
                let updateService = UpdateService()
                let versionInfo = await updateService.checkForUpdates()

                if versionInfo.isUpdateAvailable {
                    await MainActor.run {
                        AppDelegate.pendingUpdateInfo = versionInfo
                        NSApp.sendAction(#selector(AppDelegate.showUpdateNotification(_:)), to: nil, from: nil)
                    }
                }
            }
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static var viewModel: ProxyBridgeViewModel?
    static var pendingUpdateInfo: VersionInfo?
    static weak var shared: AppDelegate?
    static weak var mainWindow: NSWindow?
    // set at launch, tells WindowAccessor to keep the first window hidden
    static var startHidden = false

    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var toggleMenuItem: NSMenuItem?
    private var statusCancellable: AnyCancellable?

    private var closeToMenuBar: Bool { UserDefaults.standard.bool(forKey: "closeToMenuBar") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        AppearanceMode.current.apply()
        setupStatusItem()
        // keep the real login item in sync with the active profile's setting
        LoginItem.applyToSystem(LoginItem.isEnabled)

        // a login-item / resume launch is not a "default" launch. if we got here
        // that way and startup is enabled, come up in the menu bar with no window
        let isDefaultLaunch = notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool ?? true
        if !isDefaultLaunch && LoginItem.isEnabled {
            AppDelegate.startHidden = true
            NSApp.setActivationPolicy(.accessory)
        }
    }

    // never let AppKit decide this. it counts every window, including the one
    // behind the menu bar item, and on macOS 26 dismissing that menu looks like
    // the last window closing, so the app quit when you clicked away from it
    // (#233). the main window's own close decides instead, see windowWillClose.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // close-to-menu-bar off: closing the main window quits, matching the windows
    // "close = exit" behavior. when on, windowShouldClose hides the window instead
    // so this never fires.
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              window === AppDelegate.mainWindow,
              !closeToMenuBar else { return }
        NSApp.terminate(nil)
    }

    // the window's close button, hide to the menu bar instead of closing when enabled
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard closeToMenuBar else { return true }
        sender.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)  // drop the dock icon, live in the menu bar
        return false
    }

    static func bringMainWindowForward() {
        NSApp.setActivationPolicy(.regular)
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "network", accessibilityDescription: "ProxyBridge")

        let menu = NSMenu()
        let status = NSMenuItem(title: "代理未运行", action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        let toggle = NSMenuItem(title: "启动代理", action: #selector(toggleProxy), keyEquivalent: "")
        menu.addItem(toggle)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "打开 ProxyBridge", action: #selector(showMainWindow), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 ProxyBridge", action: #selector(quitApp), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
        statusMenuItem = status
        toggleMenuItem = toggle
    }

    // keeps the menu bar item's first two lines in step with the proxy state
    func observeStatus(of viewModel: ProxyBridgeViewModel) {
        guard statusCancellable == nil else { return }
        statusCancellable = viewModel.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self, weak viewModel] _ in
                guard let self, let viewModel else { return }
                let status = viewModel.status
                self.statusMenuItem?.title = status.title
                self.toggleMenuItem?.title = status == .stopped ? "启动代理" : "停止代理"
                self.statusItem?.button?.appearsDisabled = status == .stopped
            }
    }

    @objc private func toggleProxy() {
        guard let vm = AppDelegate.viewModel else { return }
        if vm.status == .stopped { vm.startProxy() } else { vm.stopProxy() }
    }

    @objc private func showMainWindow() {
        AppDelegate.bringMainWindowForward()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Clear extension memory before app quits
        AppDelegate.viewModel?.stopProxy()

        // Give time for memory clearing to complete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            NSApp.reply(toApplicationShouldTerminate: true)
        }

        return .terminateLater
    }

    // kept for the old menu actions: the proxy and rule windows are pages of the main window now
    @objc func openProxySettings() {
        AppRouter.shared.show(.proxies)
    }

    @objc func openProxyRules() {
        AppRouter.shared.show(.rules)
    }

    @objc func openAbout() {
        openWindow(title: "关于 ProxyBridge", size: NSSize(width: 360, height: 340)) {
            AboutView()
        }
    }

    @objc func openUpdateCheck() {
        openWindow(title: "检查更新", size: NSSize(width: 420, height: 320)) {
            UpdateCheckView()
        }
    }

    @objc func showUpdateNotification(_ sender: Any?) {
        if let versionInfo = AppDelegate.pendingUpdateInfo {
            openWindow(title: "发现新版本", size: NSSize(width: 420, height: 340)) {
                UpdateNotificationView(versionInfo: versionInfo)
            }
            AppDelegate.pendingUpdateInfo = nil
        }
    }

    private func openWindow<Content: View>(
        title: String,
        size: NSSize,
        resizable: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        if let window = NSApplication.shared.windows.first(where: { $0.title == title }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            let controller = NSHostingController(rootView: content())
            let window = NSWindow(contentViewController: controller)
            window.title = title
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.setContentSize(size)
            var mask: NSWindow.StyleMask = [.titled, .closable, .fullSizeContentView]
            if resizable { mask.insert(.resizable) }
            window.styleMask = mask
            window.isMovableByWindowBackground = true
            window.center()
            window.makeKeyAndOrderFront(nil)
        }
    }
}

// grabs the main SwiftUI window so the app delegate can intercept its close
struct WindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            AppDelegate.mainWindow = window
            window.delegate = AppDelegate.shared
            // launched at login, keep it hidden in the menu bar
            if AppDelegate.startHidden {
                AppDelegate.startHidden = false
                window.orderOut(nil)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
