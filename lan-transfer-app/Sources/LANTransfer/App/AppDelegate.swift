import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers
import LANTransferCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    let model = AppModel()
    private var mainWindow: TransferWindow?
    private var settingsWindow: NSWindow?
    private var statusBarController: StatusBarController?
    private var hotkeyController: GlobalHotkeyController?
    private lazy var quickLookController = QuickLookController(previewCacheURL: model.paths.previewCacheURL)
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDockVisibilityPolicy(model.dockVisibilityMode, preserveFocus: false)
        configureMainMenu()
        model.$language
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.configureMainMenu()
                self.mainWindow?.title = self.model.t(.appName)
                self.settingsWindow?.title = self.model.t(.settings)
            }
            .store(in: &cancellables)
        model.$isWindowPinned
            .receive(on: RunLoop.main)
            .sink { [weak self] pinned in
                self?.applyWindowLevel(pinned: pinned)
            }
            .store(in: &cancellables)
        model.$dockVisibilityMode
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] mode in
                self?.applyDockVisibilityPolicy(mode, preserveFocus: true)
            }
            .store(in: &cancellables)
        model.$hotkeyConfig
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] config in
                guard let self, let controller = self.hotkeyController else { return }
                self.model.hotkeyConflictActions = controller.apply(config)
            }
            .store(in: &cancellables)
        model.onHotkeyRecordingChanged = { [weak self] isRecording in
            guard let self, let controller = self.hotkeyController else { return }
            let conflicts = controller.setSuspended(isRecording)
            if !isRecording {
                self.model.hotkeyConflictActions = conflicts
            }
        }
        model.onOpenSettings = { [weak self] in
            self?.showSettingsWindow()
        }
        model.onOpenZodiacGallery = { [weak self] in
            self?.openZodiacGalleryInMainWindow()
        }
        model.onImportCustomRunnerPanel = { [weak self] in
            self?.presentCustomRunnerOpenPanel()
        }
        model.onMonitorPanelToggled = { [weak self] isOpen in
            self?.updateMainWindowBoundsForPanel(open: isOpen, animate: true)
        }
        model.onQuickLookFile = { [weak self] file in
            guard let self else { return }
            self.quickLookController.preview(
                files: self.model.visibleFiles,
                selectedID: file.id,
                storedURLProvider: { self.model.storedFileURL(for: $0) }
            )
        }
        model.onSyncQuickLook = { [weak self] in
            guard let self else { return }
            self.quickLookController.syncOpenPanel(
                files: self.model.visibleFiles,
                storedURLProvider: { self.model.storedFileURL(for: $0) }
            )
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
        applyWindowLevel(pinned: model.isWindowPinned)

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

        let controller = GlobalHotkeyController { [weak self] action in
            self?.handleGlobalHotkey(action)
        }
        hotkeyController = controller
        model.hotkeyConflictActions = controller.apply(model.hotkeyConfig)

        showMainWindow(center: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyController?.unregisterAll()
        hotkeyController = nil
        quickLookController.cleanupCache()
        model.cleanupTransientDataOnQuit()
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
        guard (notification.object as? NSWindow) === settingsWindow else { return }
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
        window.quickLookController = quickLookController
        window.onHideToStatusBar = { [weak self] in
            self?.hideToStatusBar()
        }
        window.onSpacebarQuickLook = { [weak self] in
            guard let self else { return false }
            return self.quickLookController.toggle(
                files: self.model.visibleFiles,
                selectedID: self.model.selectedFileID,
                storedURLProvider: { self.model.storedFileURL(for: $0) }
            )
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
            let shouldAnimate = animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            window.setFrame(frame, display: true, animate: shouldAnimate)
        }
    }

    private func syncMainWindowVisibility() {
        let visible = (mainWindow?.isVisible == true)
            && (mainWindow?.isMiniaturized == false)
            && !NSApp.isHidden
        model.isMainWindowVisible = visible
    }

    private func applyWindowLevel(pinned: Bool) {
        mainWindow?.level = pinned ? .floating : .normal
    }

    private func applyDockVisibilityPolicy(_ mode: DockVisibilityMode, preserveFocus: Bool) {
        let targetPolicy: NSApplication.ActivationPolicy = (mode == .dockAndMenuBar) ? .regular : .accessory
        guard NSApp.activationPolicy() != targetPolicy else { return }
        let frontWindow = preserveFocus ? (NSApp.keyWindow ?? settingsWindow ?? mainWindow) : nil
        NSApp.setActivationPolicy(targetPolicy)
        if let frontWindow, frontWindow.isVisible {
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                frontWindow.makeKeyAndOrderFront(nil)
            }
        }
    }

    private func openZodiacGalleryInMainWindow() {
        showMainWindow(center: false)
        model.workbenchTab = .zodiac
        if !model.isMonitorPanelOpen {
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                model.isMonitorPanelOpen = true
            } else {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.isMonitorPanelOpen = true
                }
            }
        }
    }

    func showMainWindow(center: Bool = false) {
        if NSApp.isHidden {
            NSApp.unhide(nil)
        }
        guard let window = mainWindow else { return }
        window.title = model.t(.appName)
        applyWindowLevel(pinned: model.isWindowPinned)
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
        quickLookController.close()
        mainWindow?.orderOut(nil)
        syncMainWindowVisibility()
    }

    func toggleMainWindow() {
        if let window = mainWindow, window.isVisible, !window.isMiniaturized, !NSApp.isHidden, NSApp.isActive, window.isKeyWindow {
            hideToStatusBar()
        } else {
            showMainWindow(center: false)
        }
    }

    func showSettingsWindow() {
        if settingsWindow == nil {
            let panel = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 410),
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
        settingsWindow?.orderFrontRegardless()
    }

    private func handleGlobalHotkey(_ action: GlobalHotkeyAction) {
        switch action {
        case .toggleWindow:
            toggleMainWindow()
        case .shareClipboard:
            model.shareClipboardSmart()
        }
    }

    func presentCustomRunnerOpenPanel() {
        NSApp.activate(ignoringOtherApps: true)

        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.gif, .png, .jpeg, .webP]
        panel.prompt = model.t(.customRunnerImport)

        let response = panel.runModal()
        let selectedURLs = response == .OK ? panel.urls : []

        if !selectedURLs.isEmpty {
            model.importCustomRunner(from: selectedURLs)
        }
    }

    private func presentStandaloneAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    // MARK: - Native Menu Bar

    private func configureMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: model.t(.appName))
        appMenu.addItem(withTitle: model.t(.openSettings), action: #selector(menuOpenSettings), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: model.t(.menuHideApp), action: #selector(menuHideApplication), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: model.t(.quit), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // File menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: model.t(.menuFile))
        fileMenu.addItem(withTitle: model.t(.menuAddFiles), action: #selector(menuAddFiles), keyEquivalent: "o")
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: model.t(.menuCloseToStatusBar), action: #selector(menuHideToStatusBar), keyEquivalent: "w")
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // Edit menu (essential for native Cmd+C / Cmd+V / Cmd+A / Undo in NSTextView + deletion undo)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: model.t(.menuEdit))
        let undoItem = NSMenuItem(title: model.t(.menuUndo), action: #selector(menuUndoAction(_:)), keyEquivalent: "z")
        undoItem.target = self
        editMenu.addItem(undoItem)
        editMenu.addItem(withTitle: model.t(.menuRedo), action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: model.t(.menuCut), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: model.t(.menuCopy), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: model.t(.menuPaste), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: model.t(.menuSelectAll), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // View menu
        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: model.t(.menuView))
        viewMenu.addItem(withTitle: model.t(.menuToggleMonitor), action: #selector(menuToggleMonitorPanel), keyEquivalent: "\\")
        let pinWindowItem = NSMenuItem(title: model.t(.menuKeepWindowOnTop), action: #selector(menuToggleWindowPinned), keyEquivalent: "T")
        pinWindowItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(pinWindowItem)
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: model.t(.menuRefreshNetwork), action: #selector(menuRefreshNetwork), keyEquivalent: "r")
        let copyLinkItem = NSMenuItem(title: model.t(.menuCopyShareLink), action: #selector(menuCopyShareLink), keyEquivalent: "C")
        copyLinkItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(copyLinkItem)
        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: model.t(.menuWindow))
        windowMenu.addItem(withTitle: model.t(.menuMinimizeToStatusBar), action: #selector(menuHideToStatusBar), keyEquivalent: "m")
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
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            model.isMonitorPanelOpen.toggle()
        } else {
            withAnimation(.easeOut(duration: 0.18)) {
                model.isMonitorPanelOpen.toggle()
            }
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(menuUndoAction(_:)) {
            if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
               textView.undoManager?.canUndo == true {
                menuItem.title = model.t(.menuUndo)
                return true
            }
            if model.canUndoDeletion {
                menuItem.title = model.t(.menuUndoRemove)
                return true
            }
            menuItem.title = model.t(.menuUndo)
            return false
        }
        if menuItem.action == #selector(menuToggleWindowPinned) {
            menuItem.state = model.isWindowPinned ? .on : .off
            return true
        }
        return true
    }

    @objc private func menuUndoAction(_ sender: Any?) {
        if let textView = NSApp.keyWindow?.firstResponder as? NSTextView,
           textView.undoManager?.canUndo == true {
            textView.undoManager?.undo()
            return
        }
        if model.canUndoDeletion {
            model.undoLastDeletion()
        }
    }

    @objc private func menuToggleWindowPinned() {
        model.isWindowPinned.toggle()
    }

    @objc private func menuRefreshNetwork() {
        model.refreshNetwork()
    }

    @objc private func menuCopyShareLink() {
        model.copyShareLink()
    }
}
