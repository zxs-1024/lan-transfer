import AppKit
import Quartz

final class TransferWindow: NSWindow {
    var onHideToStatusBar: (() -> Void)?
    var onSpacebarQuickLook: (() -> Bool)?
    weak var quickLookController: QuickLookController?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown,
           event.keyCode == 49,
           event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
           attachedSheet == nil,
           !(firstResponder is NSTextView),
           !(firstResponder is NSControl),
           onSpacebarQuickLook?() == true {
            return
        }
        super.sendEvent(event)
    }

    override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
        quickLookController != nil
    }

    override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        guard let panel else { return }
        quickLookController?.beginControl(of: panel)
    }

    override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        guard let panel else { return }
        quickLookController?.endControl(of: panel)
    }

    override func performMiniaturize(_ sender: Any?) {
        hideToStatusBarIfConfigured(fallback: { super.performMiniaturize(sender) })
    }

    override func miniaturize(_ sender: Any?) {
        hideToStatusBarIfConfigured(fallback: { super.miniaturize(sender) })
    }

    func interceptMinimizeButton() {
        guard let button = standardWindowButton(.miniaturizeButton) else { return }
        button.target = self
        button.action = #selector(handleMiniaturizeButtonClick(_:))
    }

    @objc private func handleMiniaturizeButtonClick(_ sender: Any?) {
        onHideToStatusBar?()
    }

    private func hideToStatusBarIfConfigured(fallback: () -> Void) {
        if let onHideToStatusBar {
            onHideToStatusBar()
        } else {
            fallback()
        }
    }
}
