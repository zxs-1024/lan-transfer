import AppKit
import LANTransferCore

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let model: AppModel
    private let isMainWindowVisible: () -> Bool
    private let onToggleWindow: () -> Void
    private let onShowSettings: () -> Void

    init(
        model: AppModel,
        isMainWindowVisible: @escaping () -> Bool,
        onToggleWindow: @escaping () -> Void,
        onShowSettings: @escaping () -> Void
    ) {
        self.model = model
        self.isMainWindowVisible = isMainWindowVisible
        self.onToggleWindow = onToggleWindow
        self.onShowSettings = onShowSettings
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        configureButton()
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.image = StatusBarIcon.templateImage()
        button.imagePosition = .imageOnly
        button.toolTip = model.t(.appName)
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func handleStatusItemClick(_ sender: Any?) {
        guard let event = NSApp.currentEvent else {
            onToggleWindow()
            return
        }
        let isContextClick = event.type == .rightMouseUp
            || (event.type == .leftMouseUp && event.modifierFlags.contains(.control))

        if isContextClick {
            presentContextMenu()
        } else {
            onToggleWindow()
        }
    }

    private func presentContextMenu() {
        guard let button = statusItem.button else { return }
        button.toolTip = model.t(.appName)

        let menu = NSMenu()
        menu.delegate = self

        let toggleTitle = isMainWindowVisible() ? model.t(.hideWindow) : model.t(.showWindow)
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(menuToggleWindow), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let statusLine = NSMenuItem(
            title: "\(model.statusTitle) · \(model.statusDetail)",
            action: nil,
            keyEquivalent: ""
        )
        statusLine.isEnabled = false
        menu.addItem(statusLine)

        menu.addItem(.separator())

        let copyItem = NSMenuItem(title: model.t(.copyLink), action: #selector(menuCopyLink), keyEquivalent: "")
        copyItem.target = self
        copyItem.isEnabled = model.shareURL != nil
        menu.addItem(copyItem)

        let shareClipItem = NSMenuItem(title: model.t(.shareClipboard), action: #selector(menuShareClipboard), keyEquivalent: "")
        shareClipItem.target = self
        menu.addItem(shareClipItem)

        let previewItem = NSMenuItem(title: model.t(.preview), action: #selector(menuOpenSharePage), keyEquivalent: "")
        previewItem.target = self
        previewItem.isEnabled = model.shareURL != nil
        menu.addItem(previewItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: model.t(.openSettings), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: model.t(.quit), action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        button.performClick(nil)
    }

    func menuDidClose(_ menu: NSMenu) {
        statusItem.menu = nil
    }

    @objc private func menuToggleWindow() {
        onToggleWindow()
    }

    @objc private func menuCopyLink() {
        model.copyShareLink()
    }

    @objc private func menuShareClipboard() {
        model.shareClipboardText()
    }

    @objc private func menuOpenSharePage() {
        model.openSharePage()
    }

    @objc private func menuOpenSettings() {
        onShowSettings()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
