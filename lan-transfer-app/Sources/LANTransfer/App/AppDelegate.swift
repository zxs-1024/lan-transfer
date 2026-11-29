import AppKit
import SwiftUI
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

        let window = makeMainWindow()
        mainWindow = window

        statusBarController = StatusBarController(
            model: model,
            isMainWindowVisible: { [weak self] in
                self?.mainWindow?.isVisible == true
            },
            onToggleWindow: { [weak self] in
                self?.toggleMainWindow()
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
        let initialFrame = NSRect(x: 0, y: 0, width: 880, height: 620)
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
        window.minSize = NSSize(width: 800, height: 580)
        window.collectionBehavior = [.moveToActiveSpace]
        window.delegate = self
        window.onHideToStatusBar = { [weak self] in
            self?.hideToStatusBar()
        }

        let hosting = NSHostingController(rootView: ContentView().environmentObject(model))
        window.contentViewController = hosting
        window.interceptMinimizeButton()
        return window
    }

    func showMainWindow(center: Bool = false) {
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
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
    }

    func hideToStatusBar() {
        mainWindow?.orderOut(nil)
        if settingsWindow?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    func toggleMainWindow() {
        if let window = mainWindow, window.isVisible, NSApp.isActive, window.isKeyWindow {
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
                contentRect: NSRect(x: 0, y: 0, width: 470, height: 420),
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

    // MARK: - Native Menu Bar

    private func configureMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide LAN Transfer", action: #selector(menuHideToStatusBar), keyEquivalent: "h")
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

    @objc private func menuRefreshNetwork() {
        model.refreshNetwork()
    }

    @objc private func menuCopyShareLink() {
        model.copyShareLink()
    }
}
