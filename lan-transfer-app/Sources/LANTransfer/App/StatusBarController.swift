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
    private var dropView: StatusBarDropView?
    private var isDropDragHovering = false
    private var isSprintBoosted = false
    private var dropFeedbackText: String?
    private var incomingBatchCount = 0
    private var dropFeedbackTask: Task<Void, Never>?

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
        dropFeedbackTask?.cancel()
    }

    // MARK: - Setup

    private func configureButton() {
        guard let button = statusItem.button else { return }
        let tooltip = model.t(.statusBarDropTooltip)
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.toolTip = tooltip
        button.target = self
        button.action = #selector(handleStatusItemClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let overlay = StatusBarDropView(frame: button.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.toolTip = tooltip
        overlay.onContextClick = { [weak self] in
            self?.presentContextMenu()
        }
        overlay.onDragHoverChanged = { [weak self] hovering in
            guard let self else { return }
            self.isDropDragHovering = hovering
            self.updateAnimationTimer()
        }
        overlay.onDropFiles = { [weak self] urls in
            self?.handleDroppedFilesOnStatusBar(urls)
        }
        button.addSubview(overlay)
        dropView = overlay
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
                let tooltip = self.model.t(.statusBarDropTooltip)
                self.statusItem.button?.toolTip = tooltip
                self.dropView?.toolTip = tooltip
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

        NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateAnimationTimer()
            }
            .store(in: &cancellables)

        model.onIncomingFromPhone = { [weak self] _ in
            self?.triggerIncomingPhoneFeedback()
        }
        model.onClipboardSharedFeedback = { [weak self] count in
            guard let self, count > 0 else { return }
            self.triggerDropSuccessFeedback(addedCount: count)
        }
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
        let boostedInterval: TimeInterval? = (isDropDragHovering || isSprintBoosted) ? 0.075 : nil
        let resolvedInterval = boostedInterval ?? RunnerCadence.frameInterval(
            cpuPercent: model.monitor.snapshot.cpu.totalPercent,
            mode: model.runnerSpeedMode
        )

        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              frames.count > 1,
              let targetInterval = resolvedInterval else {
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
        if let dropFeedbackText {
            text = dropFeedbackText
        } else {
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

    private func handleDroppedFilesOnStatusBar(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        model.addFiles(urls) { [weak self] addedCount in
            guard let self, addedCount > 0 else { return }
            self.triggerDropSuccessFeedback(addedCount: addedCount)
        }
    }

    private func triggerDropSuccessFeedback(addedCount: Int) {
        incomingBatchCount = 0
        triggerTransientFeedback(text: "✓ +\(addedCount)")
    }

    private func triggerIncomingPhoneFeedback() {
        incomingBatchCount += 1
        triggerTransientFeedback(text: "↓ +\(incomingBatchCount)")
    }

    private func triggerTransientFeedback(text: String) {
        dropFeedbackTask?.cancel()
        isSprintBoosted = true
        dropFeedbackText = text
        updateStatusBarReadout()
        updateAnimationTimer()

        dropFeedbackTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_100_000_000)
            guard let self, !Task.isCancelled else { return }
            self.isSprintBoosted = false
            self.dropFeedbackText = nil
            self.incomingBatchCount = 0
            self.updateStatusBarReadout()
            self.updateAnimationTimer()
        }
    }

    // MARK: - Right-Click Context Menu

    private func presentContextMenu() {
        guard let button = statusItem.button else { return }
        let tooltip = model.t(.statusBarDropTooltip)
        button.toolTip = tooltip
        dropView?.toolTip = tooltip

        let menu = NSMenu()
        menu.delegate = self

        let visible = isMainWindowVisible()
        let toggleItem = NSMenuItem(
            title: visible ? model.t(.hideWindow) : model.t(.showWindow),
            action: visible ? #selector(menuHideWindow) : #selector(menuShowWindow),
            keyEquivalent: ""
        )
        toggleItem.target = self
        applyHotkeyDisplay(for: .toggleWindow, to: toggleItem)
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
        applyHotkeyDisplay(for: .shareClipboard, to: shareClipItem)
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

    private func applyHotkeyDisplay(for action: GlobalHotkeyAction, to item: NSMenuItem) {
        guard model.hotkeyConfig.isEnabled,
              let binding = model.hotkeyConfig.binding(for: action),
              let keyEquivalent = binding.menuKeyEquivalent else {
            return
        }
        item.keyEquivalent = keyEquivalent
        item.keyEquivalentModifierMask = binding.cocoaModifierFlags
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

private final class StatusBarDropView: NSView {
    var onContextClick: (() -> Void)?
    var onDragHoverChanged: ((Bool) -> Void)?
    var onDropFiles: (([URL]) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            onContextClick?()
            return
        }
        super.mouseDown(with: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        onContextClick?()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !extractFileURLs(from: sender.draggingPasteboard).isEmpty else {
            return []
        }
        setButtonHighlighted(true)
        onDragHoverChanged?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !extractFileURLs(from: sender.draggingPasteboard).isEmpty else {
            return []
        }
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        setButtonHighlighted(false)
        onDragHoverChanged?(false)
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        setButtonHighlighted(false)
        onDragHoverChanged?(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        setButtonHighlighted(false)
        onDragHoverChanged?(false)
        let urls = extractFileURLs(from: sender.draggingPasteboard)
        guard !urls.isEmpty else { return false }
        onDropFiles?(urls)
        return true
    }

    private func setButtonHighlighted(_ highlighted: Bool) {
        (superview as? NSStatusBarButton)?.highlight(highlighted)
    }

    private func extractFileURLs(from pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]
        return (pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL]) ?? []
    }
}
