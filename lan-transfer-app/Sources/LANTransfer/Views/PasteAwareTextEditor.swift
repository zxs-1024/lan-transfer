import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PasteAwareTextEditor: View {
    @Binding var text: String
    var placeholder: String
    var autoAddOnPaste: Bool
    var onAutoPaste: (String) -> Void
    var onSubmitShortcut: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            PasteAwareTextViewRepresentable(
                text: $text,
                autoAddOnPaste: autoAddOnPaste,
                onAutoPaste: onAutoPaste,
                onSubmitShortcut: onSubmitShortcut
            )
            if text.isEmpty {
                Text(placeholder)
                    .font(.body)
                    .foregroundStyle(BrandTheme.textTertiary)
                    .padding(.leading, 11)
                    .padding(.top, 8)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct PasteAwareTextViewRepresentable: NSViewRepresentable {
    @Binding var text: String
    var autoAddOnPaste: Bool
    var onAutoPaste: (String) -> Void
    var onSubmitShortcut: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            onAutoPaste: onAutoPaste,
            onSubmitShortcut: onSubmitShortcut
        )
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        guard let defaultTextView = scrollView.documentView as? NSTextView else { return scrollView }
        let textView = PasteTextView()
        textView.frame = defaultTextView.frame
        textView.autoresizingMask = [.width, .height]
        textView.minSize = defaultTextView.minSize
        textView.maxSize = defaultTextView.maxSize
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.containerSize = NSSize(width: defaultTextView.bounds.width, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        scrollView.documentView = textView

        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.font = .systemFont(ofSize: NSFont.systemFontSize)
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        textView.textContainerInset = NSSize(width: 6, height: 7)
        textView.drawsBackground = false
        textView.string = text
        textView.autoAddOnPaste = autoAddOnPaste
        textView.onAutoPaste = { [weak coordinator = context.coordinator] pasted in
            coordinator?.onAutoPaste(pasted)
        }
        textView.onSubmitShortcut = { [weak coordinator = context.coordinator] in
            coordinator?.onSubmitShortcut()
        }
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? PasteTextView else { return }
        context.coordinator.onAutoPaste = onAutoPaste
        context.coordinator.onSubmitShortcut = onSubmitShortcut
        textView.autoAddOnPaste = autoAddOnPaste
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        if textView.string != text {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var onAutoPaste: (String) -> Void
        var onSubmitShortcut: () -> Void
        weak var textView: NSTextView?

        init(
            text: Binding<String>,
            onAutoPaste: @escaping (String) -> Void,
            onSubmitShortcut: @escaping () -> Void
        ) {
            self.text = text
            self.onAutoPaste = onAutoPaste
            self.onSubmitShortcut = onSubmitShortcut
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            text.wrappedValue = textView.string
        }
    }
}

private final class PasteTextView: NSTextView {
    var autoAddOnPaste = true
    var onAutoPaste: ((String) -> Void)?
    var onSubmitShortcut: (() -> Void)?

    override func paste(_ sender: Any?) {
        if autoAddOnPaste,
           let pasted = NSPasteboard.general.string(forType: .string),
           !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            onAutoPaste?(pasted)
            return
        }
        super.paste(sender)
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        if containsInternalReorderPayload(sender) {
            return []
        }
        return super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        if containsInternalReorderPayload(sender) {
            return []
        }
        return super.draggingUpdated(sender)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        if containsInternalReorderPayload(sender) {
            return false
        }
        return super.performDragOperation(sender)
    }

    private func containsInternalReorderPayload(_ sender: any NSDraggingInfo) -> Bool {
        let pasteboard = sender.draggingPasteboard
        let reorderType = NSPasteboard.PasteboardType(UTType.binaryPropertyList.identifier)
        if let types = pasteboard.types, types.contains(reorderType) {
            return true
        }
        if let string = pasteboard.string(forType: .string),
           string.hasPrefix("lantransfer-item:") {
            return true
        }
        return false
    }

    override func keyDown(with event: NSEvent) {
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        if isReturn && event.modifierFlags.contains(.command) {
            onSubmitShortcut?()
            return
        }
        super.keyDown(with: event)
    }
}
