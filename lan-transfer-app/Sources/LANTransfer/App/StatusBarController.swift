import AppKit
import Combine
import LANTransferCore

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let model: AppModel
    private let isMainWindowVisible: () -> Bool
    private let onToggleWindow: () -> Void
    private let onShowWindow: () -> Void
    private let onHideWindow: () -> Void
    private let onShowSettings: () -> Void

    private var frames: [NSImage] = []
    private var frameIndex = 0
    private var animationTimer: Timer?
    private var currentFrameInterval: TimeInterval?
    private var cancellables = Set<AnyCancellable>()

    init(
        model: AppModel,
        isMainWindowVisible: @escaping () -> Bool,
        onToggleWindow: @escaping () -> Void,
        onShowWindow: @escaping () -> Void,
        onHideWindow: @escaping () -> Void,
        onShowSettings: @escaping () -> Void
    ) {
        self.model = model
        self.isMainWindowVisible = isMainWindowVisible
        self.onToggleWindow = onToggleWindow
        self.onShowWindow = onShowWindow
        self.onHideWindow = onHideWindow
        self.onShowSettings = onShowSettings
        self.statusItem = NSStatusBar.system.statusItem(withLength: 30)
        super.init()

        configureButton()
        bindModel()
        reloadRunnerAndSampling()
    }

    deinit {
        animationTimer?.invalidate()
    }

    // MARK: - Setup

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.toolTip = model.t(.appName)
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func bindModel() {
        Publishers.CombineLatest4(
            model.$runnerKind,
            model.$runnerPalette,
            model.$runnerSpeedMode,
            model.$statusBarMetricStyle
        )
        .combineLatest(model.$customRunnerRevision)
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _ in
            self?.reloadRunnerAndSampling()
        }
        .store(in: &cancellables)

        model.$language
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.statusItem.button?.toolTip = self.model.t(.appName)
            }
            .store(in: &cancellables)

        model.monitor.$snapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.updateStatusBarReadout()
                if self.model.runnerSpeedMode == .cpuResponsive {
                    self.updateAnimationTimer()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Runner Frames & Animation

    private func reloadRunnerAndSampling() {
        let resolved = RunnerLibrary.frames(
            for: model.runnerKind,
            palette: model.runnerPalette,
            customStore: model.customRunnerStore
        )
        frames = resolved.frames.isEmpty ? [StatusBarIcon.templateImage()] : resolved.frames
        frameIndex = 0
        applyCurrentFrame()
        updateStatusBarReadout()
        updateAnimationTimer()
        model.syncMonitorSamplingMode()
    }

    private func applyCurrentFrame() {
        guard let button = statusItem.button else { return }
        let safeImage = frames.indices.contains(frameIndex) ? frames[frameIndex] : StatusBarIcon.templateImage()
        button.image = safeImage
    }

    private func updateAnimationTimer() {
        guard frames.count > 1,
              let targetInterval = RunnerCadence.frameInterval(
                cpuPercent: model.monitor.snapshot.cpu.totalPercent,
                mode: model.runnerSpeedMode
              ) else {
            stopAnimationTimer()
            if frameIndex != 0 {
                frameIndex = 0
                applyCurrentFrame()
            }
            return
        }

        if let existing = currentFrameInterval,
           animationTimer != nil,
           abs(existing - targetInterval) <= 0.015 {
            return
        }

        stopAnimationTimer()
        currentFrameInterval = targetInterval
        let timer = Timer(timeInterval: targetInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.animationTimer != nil, self.frames.count > 1 else { return }
                self.frameIndex = (self.frameIndex + 1) % self.frames.count
                self.applyCurrentFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func stopAnimationTimer() {
        animationTimer?.invalidate()
        animationTimer = nil
        currentFrameInterval = nil
    }

    private func updateStatusBarReadout() {
        guard let button = statusItem.button else { return }
        let snap = model.monitor.snapshot

        let text: String?
        switch model.statusBarMetricStyle {
        case .none:
            text = nil
        case .cpu:
            text = TelemetryFormatter.wholePercent(snap.cpu.totalPercent)
        case .memory:
            text = TelemetryFormatter.wholePercent(snap.memory.usedPercent)
        case .network:
            text = TelemetryFormatter.compactMenuBarRate(
                upload: snap.network.uploadBytesPerSecond,
                download: snap.network.downloadBytesPerSecond
            )
        }

        if let text {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            button.attributedTitle = NSAttributedString(
                string: " \(text)",
                attributes: [.font: font]
            )
            button.imagePosition = .imageLeading
            statusItem.length = NSStatusItem.variableLength
        } else {
            button.attributedTitle = NSAttributedString()
            button.title = ""
            button.imagePosition = .imageOnly
            let maxFrameWidth = Double(frames.map(\.size.width).max() ?? 24)
            statusItem.length = CGFloat(StatusBarLayout.iconOnlyLength(maxFrameWidth: maxFrameWidth))
        }
    }

    // MARK: - Click Handling (Left Click -> Direct Transfer Window Toggle, Right Click -> Native Menu)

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

    // MARK: - Right-Click Context Menu

    private func presentContextMenu() {
        guard let button = statusItem.button else { return }
        button.toolTip = model.t(.appName)

        let menu = NSMenu()
        menu.delegate = self

        let visible = isMainWindowVisible()
        let toggleItem = NSMenuItem(
            title: visible ? model.t(.hideWindow) : model.t(.showWindow),
            action: visible ? #selector(menuHideWindow) : #selector(menuShowWindow),
            keyEquivalent: ""
        )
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

        let runnerMenuItem = NSMenuItem(title: model.t(.statusBarRunner), action: nil, keyEquivalent: "")
        let runnerSubmenu = NSMenu()
        for kind in RunnerKind.zodiacCases {
            runnerSubmenu.addItem(makeRunnerItem(kind))
        }
        runnerSubmenu.addItem(.separator())
        runnerSubmenu.addItem(makeRunnerItem(.classic))
        if model.customRunnerMetadata != nil {
            runnerSubmenu.addItem(makeRunnerItem(.custom))
        }
        runnerSubmenu.addItem(.separator())
        for palette in RunnerPalette.allCases {
            let item = NSMenuItem(
                title: model.t(palette.localizedKey),
                action: #selector(menuSelectPalette(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = palette.rawValue
            item.state = model.runnerPalette == palette ? .on : .off
            runnerSubmenu.addItem(item)
        }
        runnerMenuItem.submenu = runnerSubmenu
        menu.addItem(runnerMenuItem)

        let settingsItem = NSMenuItem(title: model.t(.openSettings), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: model.t(.quit), action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        button.performClick(nil)
    }

    private func makeRunnerItem(_ kind: RunnerKind) -> NSMenuItem {
        let item = NSMenuItem(
            title: model.t(kind.localizedKey),
            action: #selector(menuSelectRunner(_:)),
            keyEquivalent: ""
        )
        item.target = self
        item.representedObject = kind.rawValue
        item.state = model.runnerKind == kind ? .on : .off
        return item
    }

    func menuDidClose(_ menu: NSMenu) {
        statusItem.menu = nil
    }

    @objc private func menuShowWindow() {
        onShowWindow()
    }

    @objc private func menuHideWindow() {
        onHideWindow()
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

    @objc private func menuSelectRunner(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let kind = RunnerKind(rawValue: raw) else { return }
        model.runnerKind = kind
    }

    @objc private func menuSelectPalette(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let palette = RunnerPalette(rawValue: raw) else { return }
        model.runnerPalette = palette
    }

    @objc private func menuOpenSettings() {
        onShowSettings()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
