import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var viewer: ViewerController?
    private var accessibilityItem: NSMenuItem?
    private var healthTimer: Timer?
    private var lastHealthTick = ProcessInfo.processInfo.systemUptime
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.start()
        let info = Bundle.main.infoDictionary
        Log.write("launch \(info?["CFBundleShortVersionString"] ?? "?") (\(info?["CFBundleVersion"] ?? "?")) macOS \(ProcessInfo.processInfo.operatingSystemVersionString) path=\(Bundle.main.bundlePath) accessibility=\(AXIsProcessTrusted())")
        let capture = KeyCapture.shared
        capture.restoreLeftovers()
        CrashGuard.install()
        installTerminationSignalHandlers()
        buildMenu()

        let viewer = ViewerController()
        self.viewer = viewer
        capture.onForward = { [weak viewer] script in viewer?.evaluate(script) }
        capture.onNativePaste = { [weak viewer] in viewer?.pasteFromLocalClipboard() }
        capture.onRelease = { NSApp.hide(nil) }
        capture.onStateChange = { [weak self] in self?.refreshCaptureUI() }

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(appDidBecomeActive(_:)),
                           name: NSApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(appDidResignActive(_:)),
                           name: NSApplication.didResignActiveNotification, object: nil)

        _ = capture.installTapIfPossible(prompt: true)
        capture.installLocalMonitor()
        healthTimer = Timer.scheduledTimer(timeInterval: 1.0, target: self, selector: #selector(healthTick(_:)),
                                           userInfo: nil, repeats: true)

        viewer.showWindow()
        NSApp.activate(ignoringOtherApps: true)
        capture.setAppActive(NSApp.isActive)
        refreshCaptureUI()

        if let url = launchURL() {
            viewer.load(url)
        } else {
            viewer.promptConnect()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        KeyCapture.shared.shutdown()
        Log.flush()
    }

    // MARK: - Activation & health

    @objc private func appDidBecomeActive(_ notification: Notification) {
        KeyCapture.shared.setAppActive(true)
    }

    @objc private func appDidResignActive(_ notification: Notification) {
        KeyCapture.shared.setAppActive(false)
    }

    @objc private func healthTick(_ timer: Timer) {
        let capture = KeyCapture.shared
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastHealthTick > 2.5 {
            Log.write("main timer gapMs=\(Int((now - lastHealthTick) * 1000)) active=\(NSApp.isActive)")
        }
        lastHealthTick = now
        if !capture.tapInstalled {
            _ = capture.installTapIfPossible(prompt: false)
        }
        capture.checkHealth()
    }

    @objc private func openAccessibilitySettings(_ sender: Any?) {
        _ = KeyCapture.shared.installTapIfPossible(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            _ = NSWorkspace.shared.open(url)
        }
    }

    private func refreshCaptureUI() {
        let capture = KeyCapture.shared
        accessibilityItem?.isHidden = capture.tapInstalled
        viewer?.showCaptureState(capture.status)
    }

    // MARK: - Menu actions (keyboard shortcuts only work while capture is not armed)

    @objc private func connect(_ sender: Any?) {
        viewer?.promptConnect()
    }

    @objc private func reload(_ sender: Any?) {
        viewer?.reload()
    }

    @objc private func refreshVideo(_ sender: Any?) {
        Log.write("manual video refresh requested")
        viewer?.evaluate("window.dispatchEvent(new Event('trv-refresh-video'))")
    }

    // MARK: - Setup

    private func launchURL() -> URL? {
        var args = Array(CommandLine.arguments.dropFirst())
        while let arg = args.first {
            args.removeFirst()
            if arg.hasPrefix("-") {
                if let next = args.first, !next.hasPrefix("-") { args.removeFirst() }
                continue
            }
            if let url = ViewerController.normalize(arg) { return url }
        }
        if let last = RecentHosts.list.first { return URL(string: last) }
        return nil
    }

    private func installTerminationSignalHandlers() {
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler {
                KeyCapture.shared.shutdown()
                Log.flush()
                exit(0)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appMenu = NSMenu(title: "CokacRemote Viewer")
        appMenu.addItem(withTitle: "CokacRemote Viewer 정보",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let chordInfo = NSMenuItem(title: "Mac으로 돌아가기: \(KeyCapture.releaseChordLabel)", action: nil, keyEquivalent: "")
        chordInfo.isEnabled = false
        appMenu.addItem(chordInfo)
        let accessibility = NSMenuItem(title: "손쉬운 사용 권한 허용…",
                                       action: #selector(openAccessibilitySettings(_:)), keyEquivalent: "")
        accessibility.target = self
        appMenu.addItem(accessibility)
        accessibilityItem = accessibility
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "CokacRemote Viewer 가리기", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "CokacRemote Viewer 종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        addSubmenu(appMenu, to: mainMenu)

        let connectionMenu = NSMenu(title: "연결")
        let connectItem = NSMenuItem(title: "호스트에 연결…", action: #selector(connect(_:)), keyEquivalent: "o")
        connectItem.keyEquivalentModifierMask = [.command, .shift]
        connectItem.target = self
        connectionMenu.addItem(connectItem)
        let reloadItem = NSMenuItem(title: "새로고침", action: #selector(reload(_:)), keyEquivalent: "r")
        reloadItem.keyEquivalentModifierMask = [.command, .shift]
        reloadItem.target = self
        connectionMenu.addItem(reloadItem)
        addSubmenu(connectionMenu, to: mainMenu)

        // Needed for typing in local dialogs (connect sheet) and the page's own forms.
        let editMenu = NSMenu(title: "편집")
        editMenu.addItem(withTitle: "실행 취소", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "실행 복귀", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "오려두기", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "복사하기", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "붙여넣기", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "모두 선택", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        addSubmenu(editMenu, to: mainMenu)

        let viewMenu = NSMenu(title: "보기")
        viewMenu.addItem(withTitle: "영상 다시 표시", action: #selector(refreshVideo(_:)), keyEquivalent: "").target = self
        let fullScreen = NSMenuItem(title: "전체 화면", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreen)
        addSubmenu(viewMenu, to: mainMenu)

        let windowMenu = NSMenu(title: "윈도우")
        windowMenu.addItem(withTitle: "최소화", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        addSubmenu(windowMenu, to: mainMenu)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func addSubmenu(_ submenu: NSMenu, to menu: NSMenu) {
        let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
    }
}

enum RecentHosts {
    private static let key = "recentHosts"

    static var list: [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    /// Stores only the origin, so a Direct Network `?token=` secret is never written to disk.
    static func add(_ url: URL) {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        components.path = "/"
        components.query = nil
        components.fragment = nil
        components.user = nil
        components.password = nil
        guard let origin = components.url?.absoluteString else { return }
        var hosts = list.filter { $0 != origin }
        hosts.insert(origin, at: 0)
        UserDefaults.standard.set(Array(hosts.prefix(8)), forKey: key)
    }
}
