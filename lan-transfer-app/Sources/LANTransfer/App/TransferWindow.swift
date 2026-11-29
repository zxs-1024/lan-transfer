import AppKit

final class TransferWindow: NSWindow {
    var onHideToStatusBar: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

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
