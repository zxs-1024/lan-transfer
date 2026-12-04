import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LANTransferCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    private var mainWindow: TransferWindow?
    private var settingsWindow: NSWindow?
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureMainMenu()
        model.onOpenSettings = { [weak self] in
            self?.showSettingsWindow()
        }
        model.onImportCustomRunnerPanel = { [weak self] in
            self?.presentCustomRunnerOpenPanel()
        }
        model.onMonitorPanelToggled = { [weak self] isOpen in
            self?.updateMainWindowBoundsForPanel(open: isOpen, animate: true)
        }
        model.onPresentNativeAlert = { [weak self] title, message in
            guard let self else { return false }
            let mainVisible = (self.mainWindow?.isVisible == true)
                && (self.mainWindow?.isMiniaturized == false)
                && !NSApp.isHidden
            let settingsIsKey = NSApp.keyWindow === self.settingsWindow
            guard !mainVisible || settingsIsKey else { return false }
            self.presentStandaloneAlert(title: title, message: message)
            return true
        }

        let window = makeMainWindow()
        mainWindow = window

        statusBarController = StatusBarController(
            model: model,
            isMainWindowVisible: { [weak self] in
                guard let self else { return false }
                return (self.mainWindow?.isVisible == true)
                    && (self.mainWindow?.isMiniaturized == false)
                    && !NSApp.isHidden
            },
            onToggleWindow: { [weak self] in
                self?.toggleMainWindow()
            },
            onShowWindow: { [weak self] in
                self?.showMainWindow(center: false)
            },
            onHideWindow: { [weak self] in
                self?.hideToStatusBar()
            },
            onShowSettings: { [weak self] in
                self?.showSettingsWindow()
            }
        )

        showMainWindow(center: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow(center: false)
        return true
    }

    func applicationDidHide(_ notification: Notification) {
        syncMainWindowVisibility()
    }

    func applicationDidUnhide(_ notification: Notification) {
        syncMainWindowVisibility()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncMainWindowVisibility()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncMainWindowVisibility()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender === mainWindow {
            hideToStatusBar()
            return false
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        guard let closedWindow = notification.object as? NSWindow, closedWindow === settingsWindow else { return }
        if mainWindow?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    // MARK: - Window Lifecycle

    private func makeMainWindow() -> TransferWindow {
        let initialWidth: CGFloat = model.isMonitorPanelOpen ? 1080 : 800
        let initialFrame = NSRect(x: 0, y: 0, width: initialWidth, height: 650)
        let window = TransferWindow(
            contentRect: initialFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = model.t(.appName)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: model.isMonitorPanelOpen ? 980 : 760, height: 580)
        window.collectionBehavior = [.moveToActiveSpace]
        window.delegate = self
        window.onHideToStatusBar = { [weak self] in
            self?.hideToStatusBar()
        }

        let hosting = NSHostingController(rootView: ContentView().environmentObject(model))
        hosting.sizingOptions = []
        window.contentViewController = hosting
        window.interceptMinimizeButton()
        return window
    }

    private func updateMainWindowBoundsForPanel(open: Bool, animate: Bool) {
        guard let window = mainWindow else { return }
        let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        let maxAvailableWidth = visibleFrame?.width ?? 1080
        let desiredMinWidth: CGFloat = open ? 980 : 760
        let targetMinWidth = min(desiredMinWidth, maxAvailableWidth)
        window.minSize = NSSize(width: targetMinWidth, height: 580)

        guard open else { return }
        var frame = window.frame
        if frame.width < targetMinWidth {
            let desiredWidth: CGFloat = min(1080, maxAvailableWidth)
            let newWidth = max(targetMinWidth, desiredWidth)
            let delta = newWidth - frame.width
            frame.size.width = newWidth
            frame.origin.x -= delta * 0.5
            if let visibleFrame {
                if frame.maxX > visibleFrame.maxX {
                    frame.origin.x = visibleFrame.maxX - frame.width
                }
                if frame.minX < visibleFrame.minX {
                    frame.origin.x = visibleFrame.minX
                }
            }
            window.setFrame(frame, display: true, animate: animate)
        }
    }

    private func syncMainWindowVisibility() {
        let visible = (mainWindow?.isVisible == true)
            && (mainWindow?.isMiniaturized == false)
            && !NSApp.isHidden
        model.isMainWindowVisible = visible
    }

    func showMainWindow(center: Bool = false) {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        if NSApp.isHidden {
            NSApp.unhide(nil)
        }
        guard let window = mainWindow else { return }
        window.title = model.t(.appName)
        if center {
            window.center()
        }
        window.interceptMinimizeButton()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        syncMainWindowVisibility()
    }

    func hideToStatusBar() {
        mainWindow?.orderOut(nil)
        syncMainWindowVisibility()
        if settingsWindow?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func toggleMainWindow() {
        if let window = mainWindow, window.isVisible, !window.isMiniaturized, !NSApp.isHidden, NSApp.isActive, window.isKeyWindow {
            hideToStatusBar()
        } else {
            showMainWindow(center: false)
        }
    }

    func showSettingsWindow() {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        if settingsWindow == nil {
            let panel = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 470, height: 560),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            panel.contentViewController = NSHostingController(rootView: SettingsView().environmentObject(model))
            panel.center()
            settingsWindow = panel
        }
        settingsWindow?.title = model.t(.settings)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func presentCustomRunnerOpenPanel() {
        let wasAccessory = NSApp.activationPolicy() != .regular
        if wasAccessory {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)

        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.gif, .png, .jpeg, .webP]
        panel.prompt = model.t(.customRunnerImport)

        let response = panel.runModal()
        let selectedURLs = response == .OK ? panel.urls : []

        if mainWindow?.isVisible != true && settingsWindow?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }

        if !selectedURLs.isEmpty {
            model.importCustomRunner(from: selectedURLs)
        }
    }

    private func presentStandaloneAlert(title: String, message: String) {
        let wasAccessory = NSApp.activationPolicy() != .regular
        if wasAccessory {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
        if mainWindow?.isVisible != true && settingsWindow?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    // MARK: - Native Menu Bar

    private func configureMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide LAN Transfer", action: #selector(menuHideApplication), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit LAN Transfer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // File menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(withTitle: "Add Files…", action: #selector(menuAddFiles), keyEquivalent: "o")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "Close to Status Bar", action: #selector(menuHideToStatusBar), keyEquivalent: "w")
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // Edit menu (essential for native Cmd+C / Cmd+V / Cmd+A / Undo in NSTextView)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // View menu
        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "Toggle Device Monitor", action: #selector(menuToggleMonitorPanel), keyEquivalent: "\\")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "Refresh Network", action: #selector(menuRefreshNetwork), keyEquivalent: "r")
        let copyLinkItem = NSMenuItem(title: "Copy Share Link", action: #selector(menuCopyShareLink), keyEquivalent: "C")
        copyLinkItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(copyLinkItem)
        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimize to Status Bar", action: #selector(menuHideToStatusBar), keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        for menu in [appMenu, fileMenu, viewMenu, windowMenu] {
            for item in menu.items where item.action != #selector(NSApplication.terminate(_:)) {
                item.target = self
            }
        }

        NSApp.mainMenu = mainMenu
    }

    @objc private func menuOpenSettings() {
        showSettingsWindow()
    }

    @objc private func menuHideApplication() {
        settingsWindow?.orderOut(nil)
        hideToStatusBar()
    }

    @objc private func menuHideToStatusBar() {
        if NSApp.keyWindow === settingsWindow {
            settingsWindow?.close()
        } else {
            hideToStatusBar()
        }
    }

    @objc private func menuAddFiles() {
        showMainWindow(center: false)
        model.chooseFiles()
    }

    @objc private func menuToggleMonitorPanel() {
        if mainWindow?.isVisible != true || mainWindow?.isMiniaturized == true || NSApp.isHidden {
            showMainWindow(center: false)
        }
        withAnimation(.easeOut(duration: 0.18)) {
            model.isMonitorPanelOpen.toggle()
        }
    }

    @objc private func menuRefreshNetwork() {
        model.refreshNetwork()
    }

    @objc private func menuCopyShareLink() {
        model.copyShareLink()
    }
}
