import AppKit
import SwiftUI
import Combine

@MainActor
final class AppCoordinator: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate, ObservableObject {
    let model: PomodoroModel

    @Published var isPanelExpanded: Bool = true
    @Published var panelScale: CGFloat = 1.0

    private(set) var settingsWindow: NSWindow?
    private(set) var panel: FloatingPanel?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?

    private let panelLeftKey = "panel.topLeft.x"
    private let panelTopKey = "panel.topLeft.y"
    private let panelScaleKey = "panel.scale"
    private let screenMargin: CGFloat = 26

    override init() {
        self.model = PomodoroModel()
        super.init()
        let savedScale = UserDefaults.standard.double(forKey: panelScaleKey)
        if savedScale > 0 {
            self.panelScale = PanelMetrics.clampedScale(CGFloat(savedScale))
        }
    }

    // MARK: - App lifecycle

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMainMenu()
        buildStatusItem()
        buildSettingsWindow()
        buildFloatingPanel()
        showSettings()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let panel {
            savePanelPosition(panel.frame)
        }
        UserDefaults.standard.set(Double(panelScale), forKey: panelScaleKey)
        model.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication,
                                       hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard let panel else { return }
        let size = panel.frame.size
        let clamped = clampFrameOrigin(panel.frame.origin, size: size)
        if clamped != panel.frame.origin {
            panel.setFrameOrigin(clamped)
        }
        if let win = settingsWindow, !isWindowOnAnyScreen(win) {
            centerSettingsWindow()
        }
    }

    // MARK: - Windows

    private func buildSettingsWindow() {
        let root = SettingsRootView(
            model: model,
            onStart: { [weak self] config in
                self?.startSession(config: config)
            },
            onClose: { [weak self] in
                self?.hideSettings()
            }
        )

        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(x: 0, y: 0, width: 476, height: 500)
        hosting.autoresizingMask = [.width, .height]

        let window = KeyableWindow(
            contentRect: NSRect(x: 0, y: 0, width: 476, height: 500),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.title = "学习时段"
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isRestorable = false
        window.contentView = hosting
        window.delegate = self

        settingsWindow = window
        centerSettingsWindow()
    }

    private func buildFloatingPanel() {
        let root = FloatingRootView(model: model, coordinator: self)
        let size = PanelMetrics.windowSize(expanded: isPanelExpanded, scale: panelScale)
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]

        let newPanel = FloatingPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.title = "Paraiba"
        newPanel.isFloatingPanel = true
        newPanel.level = .floating
        newPanel.hidesOnDeactivate = false
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.isMovableByWindowBackground = true
        newPanel.isReleasedWhenClosed = false
        newPanel.isRestorable = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        newPanel.animationBehavior = .utilityWindow
        newPanel.contentView = hosting

        let origin = initialPanelOrigin(for: size)
        newPanel.setFrame(NSRect(origin: origin, size: size), display: false)
        newPanel.delegate = self
        panel = newPanel
    }

    private func centerSettingsWindow() {
        guard let window = settingsWindow else { return }
        let screenFrame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let size = window.frame.size
        let origin = NSPoint(
            x: screenFrame.midX - size.width / 2,
            y: screenFrame.midY - size.height / 2
        )
        window.setFrameOrigin(origin)
    }

    private func isWindowOnAnyScreen(_ window: NSWindow) -> Bool {
        let view = window.frame.insetBy(dx: 24, dy: 24)
        return NSScreen.screens.contains { $0.visibleFrame.intersects(view) }
    }

    func showSettings() {
        guard let window = settingsWindow else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func hideSettings() {
        settingsWindow?.orderOut(nil)
        if let panel, panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    func openSettings() {
        showSettings()
    }

    private func startSession(config: PomodoroConfig) {
        model.start(config: config)
        isPanelExpanded = true
        resizePanel(animated: false)
        settingsWindow?.orderOut(nil)
        panel?.orderFrontRegardless()
    }

    // MARK: - Panel geometry

    private func initialPanelOrigin(for size: CGSize) -> NSPoint {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: panelLeftKey) != nil,
           defaults.object(forKey: panelTopKey) != nil {
            let topLeft = NSPoint(
                x: defaults.double(forKey: panelLeftKey),
                y: defaults.double(forKey: panelTopKey)
            )
            let origin = NSPoint(x: topLeft.x, y: topLeft.y - size.height)
            return clampFrameOrigin(origin, size: size)
        }

        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            return NSPoint(x: 100, y: 100)
        }
        let visible = screen.visibleFrame
        let origin = NSPoint(
            x: visible.maxX - size.width - screenMargin,
            y: visible.maxY - size.height - screenMargin
        )
        return clampFrameOrigin(origin, size: size)
    }

    private func clampFrameOrigin(_ origin: NSPoint, size: CGSize) -> NSPoint {
        let desired = NSRect(origin: origin, size: size)
        let screen = NSScreen.screens.max { lhs, rhs in
            intersectionArea(lhs.visibleFrame, desired) < intersectionArea(rhs.visibleFrame, desired)
        } ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return origin }

        var x = origin.x
        var y = origin.y
        let edge: CGFloat = 8
        if x < visible.minX + edge { x = visible.minX + edge }
        if x + size.width > visible.maxX - edge { x = visible.maxX - size.width - edge }
        if y < visible.minY + edge { y = visible.minY + edge }
        if y + size.height > visible.maxY - edge { y = visible.maxY - size.height - edge }
        return NSPoint(x: x, y: y)
    }

    private func intersectionArea(_ a: NSRect, _ b: NSRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0 : i.width * i.height
    }

    private func savePanelPosition(_ frame: NSRect) {
        let defaults = UserDefaults.standard
        defaults.set(Double(frame.minX), forKey: panelLeftKey)
        defaults.set(Double(frame.maxY), forKey: panelTopKey)
    }

    func togglePanelExpanded() {
        isPanelExpanded.toggle()
        resizePanel(animated: true)
    }

    func setPanelScale(_ newScale: CGFloat, animated: Bool = false) {
        let clamped = PanelMetrics.clampedScale(newScale)
        guard abs(clamped - panelScale) > 0.0001 else { return }
        panelScale = clamped
        UserDefaults.standard.set(Double(clamped), forKey: panelScaleKey)
        resizePanel(animated: animated)
    }

    private func resizePanel(animated: Bool) {
        guard let panel else { return }
        let size = PanelMetrics.windowSize(expanded: isPanelExpanded, scale: panelScale)
        let topLeft = NSPoint(x: panel.frame.minX, y: panel.frame.maxY)
        let wantedOrigin = NSPoint(x: topLeft.x, y: topLeft.y - size.height)
        let origin = clampFrameOrigin(wantedOrigin, size: size)
        let newFrame = NSRect(origin: origin, size: size)
        if animated {
            panel.setFrame(newFrame, display: true, animate: true)
        } else {
            panel.setFrame(newFrame, display: true)
        }
        savePanelPosition(newFrame)
    }

    // MARK: - Window delegate

    func windowDidMove(_ notification: Notification) {
        guard let moved = notification.object as? NSWindow,
              let panel,
              moved === panel else { return }
        savePanelPosition(panel.frame)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender === settingsWindow {
            hideSettings()
            return false
        }
        return true
    }

    // MARK: - Main menu

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        // Application menu
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu(title: "Paraiba")
        appItem.submenu = appMenu

        appMenu.addItem(
            withTitle: "关于 Paraiba",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        let settingsItem = NSMenuItem(
            title: "时段设置…",
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "隐藏 Paraiba",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "退出 Paraiba",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        // Edit menu (needed for text editing shortcuts in the custom-value field)
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        addEditItem(editMenu, "撤销", "undo:", "z", [.command])
        addEditItem(editMenu, "重做", "redo:", "z", [.command, .shift])
        editMenu.addItem(.separator())
        addEditItem(editMenu, "剪切", "cut:", "x", [.command])
        addEditItem(editMenu, "拷贝", "copy:", "c", [.command])
        addEditItem(editMenu, "粘贴", "paste:", "v", [.command])
        addEditItem(editMenu, "全选", "selectAll:", "a", [.command])

        // Window menu
        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "窗口")
        windowItem.submenu = windowMenu
        let showSettingsItem = NSMenuItem(
            title: "时段设置",
            action: #selector(openSettingsAction),
            keyEquivalent: ""
        )
        showSettingsItem.target = self
        windowMenu.addItem(showSettingsItem)
        let toggleItem = NSMenuItem(
            title: "显示 / 隐藏悬浮窗",
            action: #selector(togglePanelVisibilityAction),
            keyEquivalent: ""
        )
        toggleItem.target = self
        windowMenu.addItem(toggleItem)

        let sizeMenuItem = NSMenuItem(title: "悬浮窗大小", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu(title: "悬浮窗大小")
        for percent in [75, 100, 125, 150] {
            let sizeItem = NSMenuItem(
                title: "\(percent)%",
                action: #selector(setPanelScaleFromMenu(_:)),
                keyEquivalent: ""
            )
            sizeItem.tag = percent
            sizeItem.target = self
            sizeMenu.addItem(sizeItem)
        }
        sizeMenuItem.submenu = sizeMenu
        windowMenu.addItem(sizeMenuItem)
        windowMenu.addItem(.separator())
        windowMenu.addItem(
            withTitle: "关闭窗口",
            action: NSSelectorFromString("performClose:"),
            keyEquivalent: "w"
        )
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    private func addEditItem(_ menu: NSMenu,
                             _ title: String,
                             _ selectorName: String,
                             _ key: String,
                             _ modifiers: NSEvent.ModifierFlags) {
        let item = NSMenuItem(title: title, action: NSSelectorFromString(selectorName), keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        menu.addItem(item)
    }

    // MARK: - Status item menu

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Paraiba")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "Paraiba"
        }
        let menu = NSMenu(title: "Paraiba")
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        statusItem = item
        statusMenu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusMenu else { return }
        rebuildStatusMenu(menu)
    }

    private func rebuildStatusMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let summary = NSMenuItem(title: statusSummary(), action: nil, keyEquivalent: "")
        summary.isEnabled = false
        menu.addItem(summary)
        menu.addItem(.separator())

        let settings = NSMenuItem(title: "时段设置…", action: #selector(openSettingsAction), keyEquivalent: "")
        settings.target = self
        settings.isEnabled = true
        menu.addItem(settings)

        let visibility = NSMenuItem(
            title: panel?.isVisible == true ? "隐藏悬浮窗" : "显示悬浮窗",
            action: #selector(togglePanelVisibilityAction),
            keyEquivalent: ""
        )
        visibility.target = self
        visibility.isEnabled = true
        menu.addItem(visibility)

        let sizeMenuItem = NSMenuItem(title: "悬浮窗大小", action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu(title: "悬浮窗大小")
        for percent in [75, 100, 125, 150] {
            let sizeItem = NSMenuItem(
                title: "\(percent)%",
                action: #selector(setPanelScaleFromMenu(_:)),
                keyEquivalent: ""
            )
            sizeItem.tag = percent
            sizeItem.target = self
            sizeItem.state = abs(panelScale - CGFloat(percent) / 100) < 0.01 ? .on : .off
            sizeMenu.addItem(sizeItem)
        }
        sizeMenuItem.submenu = sizeMenu
        menu.addItem(sizeMenuItem)

        if model.runState == .running || model.runState == .paused {
            let pauseTitle = model.runState == .paused ? "继续计时" : "暂停计时"
            let pause = NSMenuItem(title: pauseTitle, action: #selector(pauseResumeFromMenu), keyEquivalent: "")
            pause.target = self
            pause.isEnabled = true
            menu.addItem(pause)
        }

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出 Paraiba", action: #selector(quitAction), keyEquivalent: "")
        quit.target = self
        quit.isEnabled = true
        menu.addItem(quit)
    }

    private func statusSummary() -> String {
        switch model.runState {
        case .idle:
            return "时段未开始"
        case .completed:
            return "全部完成 · \(model.config.periods) 个学习时段"
        case .paused:
            return "\(phaseLabel()) \(model.timeString) · 已暂停"
        case .flashing:
            return "\(phaseLabel())结束 · 即将切换"
        case .running:
            return "\(phaseLabel()) \(model.timeString) · 第 \(model.currentSlotNumber)/\(model.config.periods) 段"
        }
    }

    private func phaseLabel() -> String {
        model.phase == .rest ? "休息" : "学习"
    }

    @objc private func openSettingsAction() {
        showSettings()
    }

    @objc private func togglePanelVisibilityAction() {
        guard let panel else { return }
        if panel.isVisible {
            panel.orderOut(nil)
        } else if model.isActive {
            panel.orderFrontRegardless()
        } else {
            showSettings()
        }
    }

    @objc private func pauseResumeFromMenu() {
        model.togglePause()
    }

    @objc private func setPanelScaleFromMenu(_ sender: NSMenuItem) {
        setPanelScale(CGFloat(sender.tag) / 100, animated: true)
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }
}
