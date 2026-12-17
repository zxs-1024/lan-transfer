import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LANTransferCore

struct TransferStudioView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @ObservedObject var thumbnails: ThumbnailCache
    @ObservedObject var monitor: SystemMonitorService
    @Binding var showClearConfirm: Bool
    @FocusState private var isSearchFocused: Bool
    @State private var expandedTextIDs: Set<UUID> = []
    @State private var draggingKey: TransferItemKey?
    @State private var lastDragActivityTime: CFAbsoluteTime = 0
    @State private var lastReorderSwapTime: CFAbsoluteTime = 0
    @State private var lastSwappedTargetKey: TransferItemKey?
    @State private var dragCleanupTask: Task<Void, Never>?
    @State private var dragEventMonitor: Any?
    @State private var dragSessionID: UInt64 = 0

    private static let reorderDragType: UTType = .binaryPropertyList

    private var isDragReorderEnabled: Bool {
        model.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var draftCount: Int { model.textDraft.count }
    private var maxChars: Int { LocalStore.maximumTextLength }

    private var counterColor: Color {
        if draftCount > maxChars { return BrandTheme.danger }
        if draftCount >= Int(Double(maxChars) * 0.85) { return BrandTheme.warning }
        return BrandTheme.textTertiary
    }

    private var canSubmitDraft: Bool {
        !model.textDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && draftCount <= maxChars
            && !model.isAddingText
    }

    private var showAddButton: Bool {
        !model.autoAddText || !model.textDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canClearCurrentFilter: Bool {
        switch model.streamFilter {
        case .all: model.hasContent
        case .files: !model.state.files.isEmpty
        case .text: !model.state.texts.isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            studioHeader
            quickComposerCard
            toolbarRow
            streamSection
        }
        .padding(.horizontal, 20)
        .padding(.top, 11)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(BrandTheme.canvas)
        .background(
            Button("") { isSearchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)
        )
        .onChange(of: model.searchQuery) { _, newValue in
            if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && draggingKey != nil {
                finishDragSession()
            }
        }
        .onChange(of: model.streamFilter) { _, _ in
            if draggingKey != nil {
                finishDragSession()
            }
        }
        .onDisappear {
            if draggingKey != nil {
                finishDragSession()
            }
        }
    }

    // MARK: - Unified Fixed-Height Studio Header

    private var studioHeader: some View {
        HStack(spacing: 8) {
            Text(model.t(.studioTitle))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)

            if model.totalItemCount > 0 {
                CountBadge(text: "\(model.totalItemCount)")
            }

            Spacer(minLength: 8)

            NativeIconButton(
                systemImage: model.isWindowPinned ? "pin.fill" : "pin",
                help: model.t(model.isWindowPinned ? .unpinWindow : .pinWindow),
                size: 26,
                iconFont: .caption.weight(.semibold),
                cornerRadius: 13,
                isActive: model.isWindowPinned,
                activeForeground: BrandTheme.accentOnSoft,
                activeBackground: BrandTheme.accentSoft
            ) {
                model.isWindowPinned.toggle()
            }

            MonitorPanelToggleButton(
                isOpen: model.isMonitorPanelOpen,
                label: model.t(.tabMonitor),
                cpuReadout: model.computedBackgroundSamplingMode() != .idle
                    ? TelemetryFormatter.wholePercent(monitor.snapshot.cpu.totalPercent)
                    : nil,
                helpText: model.t(model.isMonitorPanelOpen ? .hideWorkbench : .showWorkbench)
            ) {
                if reduceMotion {
                    model.isMonitorPanelOpen.toggle()
                } else {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.isMonitorPanelOpen.toggle()
                    }
                }
            }
        }
        .frame(height: 28)
    }

    // MARK: - Top Quick Composer

    private var quickComposerCard: some View {
        SurfaceCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                PasteAwareTextEditor(
                    text: $model.textDraft,
                    placeholder: model.t(.textPlaceholder),
                    autoAddOnPaste: model.autoAddText,
                    onAutoPaste: model.handleAutoAddPaste,
                    onSubmitShortcut: model.addText
                )
                .frame(minHeight: 58, maxHeight: 88)
                .background(BrandTheme.controlFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(draftCount > maxChars ? BrandTheme.danger : BrandTheme.borderSubtle, lineWidth: 1)
                )

                HStack(spacing: 8) {
                    Toggle(model.t(.autoAdd), isOn: $model.autoAddText)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .tint(BrandTheme.accent)

                    Text(model.autoAddText ? model.t(.pasteToAdd) : model.t(.pasteToReview))
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textTertiary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text("\(draftCount.formatted()) / \(maxChars.formatted())")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(counterColor)

                    Button {
                        model.pasteFromClipboard()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.caption.weight(.medium))
                            Text(model.t(.paste))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(StudioButtonStyle(role: .secondary, height: 26, cornerRadius: 7, horizontalPadding: 10))
                    .disabled(model.isAddingText)

                    if showAddButton {
                        Button(action: model.addText) {
                            Text(model.t(.add))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .buttonStyle(StudioButtonStyle(role: .primary, height: 26, cornerRadius: 7, horizontalPadding: 12))
                        .disabled(!canSubmitDraft)
                    }
                }
            }
        }
    }

    // MARK: - Filter & Search Toolbar

    private var toolbarRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                filterPill(.all, title: "\(model.t(.filterAll)) (\(model.totalItemCount))")
                filterPill(.files, title: "\(model.t(.filterFiles)) (\(model.state.files.count))")
                filterPill(.text, title: "\(model.t(.filterText)) (\(model.state.texts.count))")
            }
            .padding(3)
            .frame(height: 30)
            .background(BrandTheme.controlFill, in: Capsule())
            .fixedSize(horizontal: true, vertical: false)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(isSearchFocused ? BrandTheme.accent : BrandTheme.textTertiary)
                TextField(model.t(.searchPlaceholder), text: $model.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .focused($isSearchFocused)
                if !model.searchQuery.isEmpty {
                    NativeIconButton(
                        systemImage: "xmark.circle.fill",
                        help: model.t(.clearSearch),
                        size: 20,
                        iconFont: .caption,
                        cornerRadius: 10
                    ) {
                        model.searchQuery = ""
                    }
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(BrandTheme.surface, in: Capsule())
            .overlay(
                Capsule().stroke(
                    isSearchFocused ? BrandTheme.accent.opacity(0.65) : BrandTheme.borderSubtle,
                    lineWidth: isSearchFocused ? 1.25 : 1
                )
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isSearchFocused)

            if canClearCurrentFilter {
                let hasUnlockedToClear = model.unlockedItemCount(for: model.streamFilter) > 0
                Button {
                    showClearConfirm = true
                } label: {
                    Text(model.t(.clearAll))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .buttonStyle(StudioButtonStyle(role: .danger, height: 30, cornerRadius: 15, horizontalPadding: 11))
                .fixedSize(horizontal: true, vertical: false)
                .disabled(!hasUnlockedToClear)
                .help(hasUnlockedToClear ? model.t(.clearAll) : model.t(.allItemsLockedHint))
            }
        }
    }

    private func filterPill(_ filter: StreamFilter, title: String) -> some View {
        FilterPillButton(
            title: title,
            isActive: model.streamFilter == filter
        ) {
            if reduceMotion {
                model.streamFilter = filter
            } else {
                withAnimation(.easeOut(duration: 0.15)) {
                    model.streamFilter = filter
                }
            }
        }
    }

    // MARK: - Unified Transfer Stream

    @ViewBuilder
    private var streamSection: some View {
        let items = model.filteredItems
        if !model.hasContent {
            emptyStudioState
        } else if items.isEmpty {
            noMatchesState
        } else {
            let pinnedItems = items.filter(\.isPinned)
            let unpinnedItems = items.filter { !$0.isPinned }

            ScrollView {
                LazyVStack(spacing: 10) {
                    if !pinnedItems.isEmpty {
                        pinnedSectionHeader(count: pinnedItems.count)

                        ForEach(pinnedItems) { item in
                            streamCardRow(for: item)
                        }

                        if !unpinnedItems.isEmpty {
                            pinnedSectionDivider
                        }
                    }

                    ForEach(unpinnedItems) { item in
                        streamCardRow(for: item)
                    }
                }
                .padding(.bottom, 12)
            }
            .onDrop(
                of: [Self.reorderDragType],
                delegate: TransferStreamFallbackDropDelegate(
                    draggingKey: $draggingKey,
                    onActivity: markDragActivity,
                    onCommit: finishDragSession
                )
            )
        }
    }

    private func pinnedSectionHeader(count: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "pin.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(BrandTheme.accent)
            Text(model.t(.pinnedSection))
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.textSecondary)
            CountBadge(text: "\(count)")
            Spacer()
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    private var pinnedSectionDivider: some View {
        Rectangle()
            .fill(BrandTheme.separator)
            .frame(height: 1)
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
    }

    @ViewBuilder
    private func streamCardRow(for item: TransferItem) -> some View {
        let isDragging = draggingKey == item.key
        let isSelected = model.selectedItemKey == item.key
        Group {
            switch item {
            case .file(let file):
                FileStreamCardView(
                    file: file,
                    thumb: file.isSafePreviewableImage
                        ? thumbnails.thumbnail(for: file.id, fileURL: model.storedFileURL(for: file))
                        : nil,
                    isSelected: isSelected,
                    isDragging: isDragging,
                    isDragReorderEnabled: isDragReorderEnabled,
                    onSelect: { model.selectedItemKey = .file(file.id) },
                    onBeginDrag: { beginDrag(for: item) },
                    onPreview: { model.quickLook(file) },
                    onOpen: { model.openFile(file) },
                    onReveal: { model.reveal(file) },
                    onSaveCopy: { model.saveCopy(file) },
                    onTogglePin: {
                        if reduceMotion {
                            model.togglePin(item)
                        } else {
                            withAnimation(.easeOut(duration: 0.18)) {
                                model.togglePin(item)
                            }
                        }
                    },
                    onToggleLock: {
                        if reduceMotion {
                            model.toggleLock(item)
                        } else {
                            withAnimation(.easeOut(duration: 0.16)) {
                                model.toggleLock(item)
                            }
                        }
                    },
                    onRemove: { model.removeFile(file) },
                    dragPreview: { dragPreviewPill(for: item) }
                )
            case .text(let text):
                TextStreamCardView(
                    item: text,
                    isExpanded: expandedTextIDs.contains(text.id),
                    isCopied: model.copiedToken == text.id.uuidString,
                    isDragging: isDragging,
                    isDragReorderEnabled: isDragReorderEnabled,
                    onBeginDrag: { beginDrag(for: item) },
                    onCopy: { model.copyText(text.text, itemID: text.id) },
                    onOpenURL: { model.openExternalURL($0) },
                    onToggleExpanded: {
                        let toggle = {
                            if expandedTextIDs.contains(text.id) {
                                expandedTextIDs.remove(text.id)
                            } else {
                                expandedTextIDs.insert(text.id)
                            }
                        }
                        if reduceMotion {
                            toggle()
                        } else {
                            withAnimation(.easeOut(duration: 0.15), toggle)
                        }
                    },
                    onTogglePin: {
                        if reduceMotion {
                            model.togglePin(item)
                        } else {
                            withAnimation(.easeOut(duration: 0.18)) {
                                model.togglePin(item)
                            }
                        }
                    },
                    onToggleLock: {
                        if reduceMotion {
                            model.toggleLock(item)
                        } else {
                            withAnimation(.easeOut(duration: 0.16)) {
                                model.toggleLock(item)
                            }
                        }
                    },
                    onRemove: { model.removeText(text) },
                    dragPreview: { dragPreviewPill(for: item) }
                )
            }
        }
        .opacity(isDragging ? 0.48 : 1.0)
        .onDrop(
            of: [Self.reorderDragType],
            delegate: TransferItemDropDelegate(
                targetKey: item.key,
                draggingKey: $draggingKey,
                onActivity: markDragActivity,
                onMove: handleLiveMove,
                onCommit: finishDragSession
            )
        )
    }

    private var emptyStudioState: some View {
        VStack(spacing: 12) {
            Spacer()
            ZStack {
                Circle()
                    .fill(BrandTheme.accentSoft)
                    .frame(width: 56, height: 56)
                Image(systemName: "paperplane.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(BrandTheme.accentOnSoft)
            }
            Text(model.t(.emptyStudioTitle))
                .font(.title3.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
            Text(model.t(.emptyStudioHint))
                .font(.callout)
                .foregroundStyle(BrandTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)

            HStack(spacing: 10) {
                Button(action: model.chooseFiles) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.callout.weight(.semibold))
                        Text(model.t(.addFiles))
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(StudioButtonStyle(role: .primary, height: 32, cornerRadius: 8, horizontalPadding: 14))

                Button(action: model.pasteFromClipboard) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.callout.weight(.medium))
                        Text(model.t(.paste))
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 32, cornerRadius: 8, horizontalPadding: 14))
            }
            .padding(.top, 4)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandTheme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(BrandTheme.border, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
        )
    }

    private var noMatchesState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.title)
                .foregroundStyle(BrandTheme.textTertiary)
            Text(model.t(.noMatches))
                .font(.headline)
                .foregroundStyle(BrandTheme.textPrimary)
            Text(model.t(.noMatchesHint))
                .font(.callout)
                .foregroundStyle(BrandTheme.textSecondary)
            Button {
                model.searchQuery = ""
                model.streamFilter = .all
            } label: {
                Text(model.t(.clearSearch))
                    .font(.callout.weight(.semibold))
            }
            .buttonStyle(StudioButtonStyle(role: .secondary, height: 30, cornerRadius: 8, horizontalPadding: 14))
            .padding(.top, 2)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandTheme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(BrandTheme.border, lineWidth: 1)
        )
    }

    private func dragPreviewPill(for item: TransferItem) -> some View {
        let iconName: String
        let title: String
        switch item {
        case .file(let file):
            iconName = file.category.sfSymbol
            title = file.name
        case .text(let text):
            iconName = "text.quote"
            title = text.text
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return HStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.accent)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 240, alignment: .leading)
        .background(BrandTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BrandTheme.accent.opacity(0.45), lineWidth: 1)
        )
    }

    // MARK: - Drag Session Lifecycle

    private func beginDrag(for item: TransferItem) -> NSItemProvider {
        dragSessionID &+= 1
        let activeSessionID = dragSessionID
        draggingKey = item.key
        lastSwappedTargetKey = nil
        markDragActivity()
        installDragEventMonitor(sessionID: activeSessionID)
        startDragCleanupWatchdog(sessionID: activeSessionID)
        let provider = NSItemProvider()
        let payload = Data("lantransfer-item:\(item.key.storageID)".utf8)
        provider.registerDataRepresentation(
            forTypeIdentifier: Self.reorderDragType.identifier,
            visibility: .ownProcess
        ) { completion in
            completion(payload, nil)
            return nil
        }
        return provider
    }

    private func markDragActivity() {
        lastDragActivityTime = CFAbsoluteTimeGetCurrent()
    }

    private func handleLiveMove(source: TransferItemKey, target: TransferItemKey) {
        let now = CFAbsoluteTimeGetCurrent()
        if lastSwappedTargetKey == target && now - lastReorderSwapTime < 0.14 {
            return
        }
        let didMove: Bool
        if reduceMotion {
            didMove = model.previewMoveItem(source: source, target: target)
        } else {
            didMove = withAnimation(.easeOut(duration: 0.16)) {
                model.previewMoveItem(source: source, target: target)
            }
        }
        if didMove {
            lastSwappedTargetKey = target
            lastReorderSwapTime = now
        }
    }

    private func installDragEventMonitor(sessionID: UInt64) {
        removeDragEventMonitor()
        dragEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .keyDown]) { event in
            if event.type == .keyDown && event.keyCode == 53 {
                DispatchQueue.main.async {
                    if dragSessionID == sessionID && draggingKey != nil {
                        finishDragSession()
                    }
                }
            } else if event.type == .leftMouseUp {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    if dragSessionID == sessionID && draggingKey != nil {
                        finishDragSession()
                    }
                }
            }
            return event
        }
    }

    private func removeDragEventMonitor() {
        if let monitor = dragEventMonitor {
            NSEvent.removeMonitor(monitor)
            dragEventMonitor = nil
        }
    }

    private func startDragCleanupWatchdog(sessionID: UInt64) {
        dragCleanupTask?.cancel()
        dragCleanupTask = Task { @MainActor in
            while !Task.isCancelled, dragSessionID == sessionID, draggingKey != nil {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled, dragSessionID == sessionID, draggingKey != nil else { break }
                let elapsed = CFAbsoluteTimeGetCurrent() - lastDragActivityTime
                let primaryButtonDown = (NSEvent.pressedMouseButtons & 1) != 0
                if !primaryButtonDown && elapsed > 0.22 {
                    finishDragSession()
                    break
                }
            }
        }
    }

    private func finishDragSession() {
        removeDragEventMonitor()
        dragCleanupTask?.cancel()
        dragCleanupTask = nil
        draggingKey = nil
        lastSwappedTargetKey = nil
        model.commitReorderedState()
    }
}

// MARK: - Studio Header & Filter Controls

private struct MonitorPanelToggleButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let isOpen: Bool
    let label: String
    let cpuReadout: String?
    let helpText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "sidebar.right")
                    .font(.caption.weight(.semibold))
                if !isOpen {
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if let cpuReadout {
                        Text("·")
                            .font(.caption2.weight(.semibold))
                            .opacity(0.55)
                        Text("CPU \(cpuReadout)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                }
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, isOpen ? 8 : 10)
            .frame(height: 26)
            .background(backgroundColor, in: Capsule())
            .overlay(
                Capsule().stroke(borderColor, lineWidth: isOpen || isHovered ? 0.75 : 0)
            )
            .fixedSize(horizontal: true, vertical: false)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityLabel(helpText)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: isHovered)
    }

    private var foregroundColor: Color {
        if isOpen { return BrandTheme.accentOnSoft }
        return isHovered ? BrandTheme.textPrimary : BrandTheme.textSecondary
    }

    private var backgroundColor: Color {
        if isOpen { return BrandTheme.accentSoft }
        return isHovered ? BrandTheme.controlHover : BrandTheme.controlFill
    }

    private var borderColor: Color {
        if isOpen { return BrandTheme.accent.opacity(0.32) }
        return BrandTheme.borderSubtle
    }
}

private struct FilterPillButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let title: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(isActive ? BrandTheme.onAccent : (isHovered ? BrandTheme.textPrimary : BrandTheme.textSecondary))
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(
                    isActive ? BrandTheme.accent : (isHovered ? BrandTheme.controlHover : .clear),
                    in: Capsule()
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }
}

// MARK: - Stream Cards (Hover-Progressive Actions + Context Menus)

private struct FileStreamCardView<DragPreview: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @State private var isHovered = false

    let file: SharedFile
    let thumb: NSImage?
    let isSelected: Bool
    let isDragging: Bool
    let isDragReorderEnabled: Bool
    let onSelect: () -> Void
    let onBeginDrag: () -> NSItemProvider
    let onPreview: () -> Void
    let onOpen: () -> Void
    let onReveal: () -> Void
    let onSaveCopy: () -> Void
    let onTogglePin: () -> Void
    let onToggleLock: () -> Void
    let onRemove: () -> Void
    @ViewBuilder let dragPreview: () -> DragPreview

    private var showHoverActions: Bool {
        isHovered || isDragging
    }

    var body: some View {
        let category = file.category
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        ZStack(alignment: .trailing) {
            HStack(spacing: 10) {
                cardDragHandle

                Button(action: onPreview) {
                    if let thumb {
                        Image(nsImage: thumb)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(BrandTheme.borderSubtle, lineWidth: 1)
                            )
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(BrandTheme.categoryWell(category))
                            Image(systemName: category.sfSymbol)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(BrandTheme.categoryForeground(category))
                        }
                        .frame(width: 46, height: 46)
                    }
                }
                .buttonStyle(.plain)
                .help("\(model.t(.quickPreview)) (Space)")

                VStack(alignment: .leading, spacing: 3) {
                    Text(file.name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(file.name)

                    HStack(spacing: 6) {
                        if file.isPinned {
                            StreamBadgePill(
                                symbol: "pin.fill",
                                text: model.t(.pinnedSection),
                                foreground: BrandTheme.accentOnSoft,
                                background: BrandTheme.accentSoft,
                                border: BrandTheme.accent.opacity(0.24)
                            )
                        }
                        if file.isLocked {
                            StreamBadgePill(
                                symbol: "lock.fill",
                                text: model.t(.lockedBadge),
                                foreground: BrandTheme.warningOnSoft,
                                background: BrandTheme.warningSoft,
                                border: BrandTheme.warningBorder
                            )
                        }
                        if file.source == .phone {
                            StreamBadgePill(
                                symbol: "iphone",
                                text: model.t(.fromPhoneBadge),
                                foreground: BrandTheme.signalText,
                                background: BrandTheme.signalSoft,
                                border: BrandTheme.signalBorder
                            )
                        }
                        Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.textTertiary)
                        Text(file.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Resting trailing primary action (Quick Look for all file types)
                NativeIconButton(
                    systemImage: "eye",
                    help: "\(model.t(.quickPreview)) (Space)",
                    size: 28,
                    action: onPreview
                )
                .opacity(showHoverActions ? 0 : 0.72)
                .allowsHitTesting(!showHoverActions)
            }

            if showHoverActions {
                HStack(spacing: 2) {
                    NativeIconButton(
                        systemImage: file.isPinned ? "pin.fill" : "pin",
                        help: file.isPinned ? model.t(.unpinItem) : model.t(.pinItem),
                        size: 26,
                        isActive: file.isPinned,
                        activeForeground: BrandTheme.accentOnSoft,
                        activeBackground: BrandTheme.accentSoft,
                        action: onTogglePin
                    )
                    NativeIconButton(
                        systemImage: file.isLocked ? "lock.fill" : "lock.open",
                        help: file.isLocked ? model.t(.unlockItem) : model.t(.lockItem),
                        size: 26,
                        isActive: file.isLocked,
                        activeForeground: BrandTheme.warningOnSoft,
                        activeBackground: BrandTheme.warningSoft,
                        action: onToggleLock
                    )
                    NativeIconButton(
                        systemImage: "eye",
                        help: "\(model.t(.quickPreview)) (Space)",
                        size: 26,
                        action: onPreview
                    )
                    NativeIconButton(
                        systemImage: "folder",
                        help: model.t(.reveal),
                        size: 26,
                        action: onReveal
                    )
                    NativeIconButton(
                        systemImage: "square.and.arrow.down",
                        help: model.t(.saveCopy),
                        size: 26,
                        action: onSaveCopy
                    )
                    NativeIconButton(
                        systemImage: "trash",
                        help: file.isLocked ? model.t(.lockedCannotRemove) : model.t(.remove),
                        size: 26,
                        destructive: true,
                        disabled: file.isLocked,
                        action: onRemove
                    )
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(BrandTheme.surface.opacity(0.96), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(BrandTheme.borderSubtle, lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.08 : 0.28), radius: 8, y: 2)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 11)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .background(streamCardBackground(isPinned: file.isPinned, isCopied: false, colorScheme: colorScheme), in: shape)
        .overlay(
            streamCardBorderOverlay(
                shape: shape,
                isPinned: file.isPinned,
                isLocked: file.isLocked,
                isCopied: false,
                isSelected: isSelected,
                isDragging: isDragging,
                isHovered: isHovered
            )
        )
        .shadow(
            color: colorScheme == .light ? Color.black.opacity(isHovered ? 0.065 : 0.035) : .clear,
            radius: colorScheme == .light ? (isHovered ? 10 : 6) : 0,
            y: colorScheme == .light ? 2 : 0
        )
        .contentShape(shape)
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
        .contextMenu {
            Button(model.t(.quickPreview), systemImage: "eye", action: onPreview)
            Button(model.t(.openFile), systemImage: "arrow.up.right.square", action: onOpen)
            Button(model.t(.reveal), systemImage: "folder", action: onReveal)
            Button(model.t(.saveCopy), systemImage: "square.and.arrow.down", action: onSaveCopy)
            Divider()
            Button(
                file.isPinned ? model.t(.unpinItem) : model.t(.pinItem),
                systemImage: file.isPinned ? "pin.slash" : "pin",
                action: onTogglePin
            )
            Button(
                file.isLocked ? model.t(.unlockItem) : model.t(.lockItem),
                systemImage: file.isLocked ? "lock.open" : "lock",
                action: onToggleLock
            )
            Divider()
            Button(role: .destructive, action: onRemove) {
                Label(model.t(.remove), systemImage: "trash")
            }
            .disabled(file.isLocked)
        }
    }

    @ViewBuilder
    private var cardDragHandle: some View {
        let handle = DragGripHandleView(
            isEnabled: isDragReorderEnabled,
            isPinned: file.isPinned,
            isParentHovered: showHoverActions,
            helpText: isDragReorderEnabled ? model.t(.dragToReorder) : model.t(.dragDisabledWhileSearching)
        )
        if isDragReorderEnabled {
            handle.onDrag(onBeginDrag, preview: dragPreview)
        } else {
            handle
        }
    }
}

private struct TextStreamCardView<DragPreview: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @State private var isHovered = false

    let item: SharedText
    let isExpanded: Bool
    let isCopied: Bool
    let isDragging: Bool
    let isDragReorderEnabled: Bool
    let onBeginDrag: () -> NSItemProvider
    let onCopy: () -> Void
    let onOpenURL: (URL) -> Void
    let onToggleExpanded: () -> Void
    let onTogglePin: () -> Void
    let onToggleLock: () -> Void
    let onRemove: () -> Void
    @ViewBuilder let dragPreview: () -> DragPreview

    private var isLong: Bool {
        item.text.count > 180 || item.text.components(separatedBy: .newlines).count > 3
    }

    private var showHoverActions: Bool {
        isHovered || isDragging
    }

    var body: some View {
        let urls = item.detectedURLs
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        ZStack(alignment: .topTrailing) {
            HStack(alignment: .top, spacing: 10) {
                cardDragHandle
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.text)
                        .font(.callout)
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(isExpanded ? nil : 3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.trailing, 34)

                    if !urls.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(urls, id: \.absoluteString) { url in
                                    HoverURLChip(url: url, onOpen: onOpenURL)
                                }
                            }
                        }
                    }

                    HStack(spacing: 7) {
                        if item.isPinned {
                            StreamBadgePill(
                                symbol: "pin.fill",
                                text: model.t(.pinnedSection),
                                foreground: BrandTheme.accentOnSoft,
                                background: BrandTheme.accentSoft,
                                border: BrandTheme.accent.opacity(0.24)
                            )
                        }
                        if item.isLocked {
                            StreamBadgePill(
                                symbol: "lock.fill",
                                text: model.t(.lockedBadge),
                                foreground: BrandTheme.warningOnSoft,
                                background: BrandTheme.warningSoft,
                                border: BrandTheme.warningBorder
                            )
                        }
                        if item.source == .phone {
                            StreamBadgePill(
                                symbol: "iphone",
                                text: model.t(.fromPhoneBadge),
                                foreground: BrandTheme.signalText,
                                background: BrandTheme.signalSoft,
                                border: BrandTheme.signalBorder
                            )
                        }
                        Text("\(item.text.count.formatted()) \(model.t(.charactersUnit))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(BrandTheme.textTertiary)
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.textTertiary)
                        Text(item.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.textTertiary)

                        if isLong {
                            Button(isExpanded ? model.t(.showLess) : model.t(.showMore), action: onToggleExpanded)
                                .buttonStyle(.plain)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BrandTheme.accent)
                        }
                    }
                }
            }

            if showHoverActions {
                HStack(spacing: 2) {
                    NativeIconButton(
                        systemImage: item.isPinned ? "pin.fill" : "pin",
                        help: item.isPinned ? model.t(.unpinItem) : model.t(.pinItem),
                        size: 26,
                        isActive: item.isPinned,
                        activeForeground: BrandTheme.accentOnSoft,
                        activeBackground: BrandTheme.accentSoft,
                        action: onTogglePin
                    )
                    NativeIconButton(
                        systemImage: item.isLocked ? "lock.fill" : "lock.open",
                        help: item.isLocked ? model.t(.unlockItem) : model.t(.lockItem),
                        size: 26,
                        isActive: item.isLocked,
                        activeForeground: BrandTheme.warningOnSoft,
                        activeBackground: BrandTheme.warningSoft,
                        action: onToggleLock
                    )
                    NativeIconButton(
                        systemImage: isCopied ? "checkmark" : "doc.on.doc",
                        help: isCopied ? model.t(.copied) : model.t(.copy),
                        size: 26,
                        iconFont: .caption.weight(.semibold),
                        isActive: isCopied,
                        activeForeground: BrandTheme.signalText,
                        activeBackground: BrandTheme.signalSoft,
                        action: onCopy
                    )
                    NativeIconButton(
                        systemImage: "trash",
                        help: item.isLocked ? model.t(.lockedCannotRemove) : model.t(.remove),
                        size: 26,
                        destructive: true,
                        disabled: item.isLocked,
                        action: onRemove
                    )
                }
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(BrandTheme.surface.opacity(0.96), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(BrandTheme.borderSubtle, lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(colorScheme == .light ? 0.08 : 0.28), radius: 8, y: 2)
                .transition(.opacity)
            } else {
                NativeIconButton(
                    systemImage: isCopied ? "checkmark" : "doc.on.doc",
                    help: isCopied ? model.t(.copied) : model.t(.copy),
                    size: 28,
                    iconFont: .caption.weight(.semibold),
                    isActive: isCopied,
                    activeForeground: BrandTheme.signalText,
                    activeBackground: BrandTheme.signalSoft,
                    action: onCopy
                )
                .opacity(isCopied ? 1.0 : 0.72)
            }
        }
        .padding(.vertical, 11)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .background(streamCardBackground(isPinned: item.isPinned, isCopied: isCopied, colorScheme: colorScheme), in: shape)
        .overlay(
            streamCardBorderOverlay(
                shape: shape,
                isPinned: item.isPinned,
                isLocked: item.isLocked,
                isCopied: isCopied,
                isSelected: false,
                isDragging: isDragging,
                isHovered: isHovered
            )
        )
        .shadow(
            color: colorScheme == .light ? Color.black.opacity(isHovered ? 0.065 : 0.035) : .clear,
            radius: colorScheme == .light ? (isHovered ? 10 : 6) : 0,
            y: colorScheme == .light ? 2 : 0
        )
        .contentShape(shape)
        .onTapGesture(count: 2) {
            onCopy()
        }
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
        .contextMenu {
            Button(model.t(.copy), systemImage: "doc.on.doc", action: onCopy)
            if let firstURL = urls.first {
                Button(firstURL.host ?? firstURL.absoluteString, systemImage: "arrow.up.right.square") {
                    onOpenURL(firstURL)
                }
            }
            if isLong {
                Button(
                    isExpanded ? model.t(.showLess) : model.t(.showMore),
                    systemImage: isExpanded ? "chevron.up" : "chevron.down",
                    action: onToggleExpanded
                )
            }
            Divider()
            Button(
                item.isPinned ? model.t(.unpinItem) : model.t(.pinItem),
                systemImage: item.isPinned ? "pin.slash" : "pin",
                action: onTogglePin
            )
            Button(
                item.isLocked ? model.t(.unlockItem) : model.t(.lockItem),
                systemImage: item.isLocked ? "lock.open" : "lock",
                action: onToggleLock
            )
            Divider()
            Button(role: .destructive, action: onRemove) {
                Label(model.t(.remove), systemImage: "trash")
            }
            .disabled(item.isLocked)
        }
    }

    @ViewBuilder
    private var cardDragHandle: some View {
        let handle = DragGripHandleView(
            isEnabled: isDragReorderEnabled,
            isPinned: item.isPinned,
            isParentHovered: showHoverActions,
            helpText: isDragReorderEnabled ? model.t(.dragToReorder) : model.t(.dragDisabledWhileSearching)
        )
        if isDragReorderEnabled {
            handle.onDrag(onBeginDrag, preview: dragPreview)
        } else {
            handle
        }
    }
}

private struct StreamBadgePill: View {
    let symbol: String
    let text: String
    let foreground: Color
    let background: Color
    let border: Color

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .semibold))
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 6)
        .padding(.vertical, 1.5)
        .background(background, in: Capsule())
        .overlay(Capsule().stroke(border, lineWidth: 0.75))
    }
}

private struct HoverURLChip: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let url: URL
    let onOpen: (URL) -> Void

    var body: some View {
        Button {
            onOpen(url)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right.square")
                    .font(.caption2.weight(.semibold))
                Text(shortURLDisplay(url))
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(BrandTheme.accentOnSoft)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isHovered ? BrandTheme.accentSoft.opacity(1.35) : BrandTheme.accentSoft, in: Capsule())
            .overlay(Capsule().stroke(BrandTheme.accent.opacity(isHovered ? 0.45 : 0.22), lineWidth: 0.75))
        }
        .buttonStyle(.plain)
        .help(url.absoluteString)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }

    private func shortURLDisplay(_ url: URL) -> String {
        let host = url.host ?? url.absoluteString
        let path = url.path == "/" ? "" : url.path
        let combined = host + path
        if combined.count > 34 {
            return String(combined.prefix(33)) + "…"
        }
        return combined
    }
}

private func streamCardBackground(isPinned: Bool, isCopied: Bool, colorScheme: ColorScheme) -> AnyShapeStyle {
    if isCopied {
        return AnyShapeStyle(BrandTheme.signalSoft.opacity(0.6))
    }
    if isPinned {
        return AnyShapeStyle(
            LinearGradient(
                colors: [
                    BrandTheme.accentSoft.opacity(colorScheme == .light ? 0.34 : 0.22),
                    BrandTheme.surface
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
    return AnyShapeStyle(BrandTheme.surface)
}

@ViewBuilder
private func streamCardBorderOverlay(
    shape: RoundedRectangle,
    isPinned: Bool,
    isLocked: Bool,
    isCopied: Bool,
    isSelected: Bool,
    isDragging: Bool,
    isHovered: Bool
) -> some View {
    if isDragging {
        shape.stroke(BrandTheme.accent.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
    } else if isCopied {
        shape.stroke(BrandTheme.signalBorder, lineWidth: 1)
    } else if isSelected {
        shape.stroke(BrandTheme.accent.opacity(0.65), lineWidth: 1.25)
    } else if isPinned {
        shape.stroke(BrandTheme.accent.opacity(isHovered ? 0.50 : 0.32), lineWidth: 1)
    } else if isLocked {
        shape.stroke(BrandTheme.warningBorder, lineWidth: 1)
    } else {
        shape.stroke(isHovered ? BrandTheme.border : BrandTheme.borderSubtle, lineWidth: 1)
    }
}

// MARK: - 6-Dot Drag Handle & Drop Delegates

private struct DragGripHandleView: View {
    let isEnabled: Bool
    let isPinned: Bool
    let isParentHovered: Bool
    let helpText: String

    @State private var isHovering = false

    private var dotColor: Color {
        if !isEnabled {
            return BrandTheme.textTertiary.opacity(0.20)
        }
        if isHovering {
            return isPinned ? BrandTheme.accent : BrandTheme.textPrimary
        }
        if isParentHovered {
            return BrandTheme.textSecondary.opacity(0.75)
        }
        return BrandTheme.textTertiary.opacity(0.32)
    }

    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 2.5) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 2.6, height: 2.6)
                    Circle()
                        .fill(dotColor)
                        .frame(width: 2.6, height: 2.6)
                }
            }
        }
        .frame(width: 18, height: 32)
        .background(
            isEnabled && isHovering ? BrandTheme.controlHover : .clear,
            in: RoundedRectangle(cornerRadius: 5, style: .continuous)
        )
        .overlay(
            OpenHandCursorView(isEnabled: isEnabled)
                .allowsHitTesting(false)
        )
        .contentShape(Rectangle())
        .help(helpText)
        .onHover { hovering in
            isHovering = hovering
        }
    }
}

private struct OpenHandCursorView: NSViewRepresentable {
    let isEnabled: Bool

    func makeNSView(context: Context) -> CursorRectNSView {
        let view = CursorRectNSView()
        view.isCursorEnabled = isEnabled
        return view
    }

    func updateNSView(_ nsView: CursorRectNSView, context: Context) {
        guard nsView.isCursorEnabled != isEnabled else { return }
        nsView.isCursorEnabled = isEnabled
        nsView.window?.invalidateCursorRects(for: nsView)
    }

    final class CursorRectNSView: NSView {
        var isCursorEnabled = false

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func resetCursorRects() {
            super.resetCursorRects()
            if isCursorEnabled {
                addCursorRect(bounds, cursor: .openHand)
            }
        }
    }
}

private struct TransferItemDropDelegate: DropDelegate {
    let targetKey: TransferItemKey
    @Binding var draggingKey: TransferItemKey?
    let onActivity: () -> Void
    let onMove: (TransferItemKey, TransferItemKey) -> Void
    let onCommit: () -> Void

    func validateDrop(info: DropInfo) -> Bool {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return false
        }
        return info.hasItemsConforming(to: [.binaryPropertyList])
    }

    func dropEntered(info: DropInfo) {
        guard let sourceKey = draggingKey,
              !info.hasItemsConforming(to: [.fileURL]) else {
            return
        }
        onActivity()
        if sourceKey != targetKey {
            onMove(sourceKey, targetKey)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return nil
        }
        onActivity()
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return false
        }
        onCommit()
        return true
    }
}

private struct TransferStreamFallbackDropDelegate: DropDelegate {
    @Binding var draggingKey: TransferItemKey?
    let onActivity: () -> Void
    let onCommit: () -> Void

    func validateDrop(info: DropInfo) -> Bool {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return false
        }
        return info.hasItemsConforming(to: [.binaryPropertyList])
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return nil
        }
        onActivity()
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard draggingKey != nil, !info.hasItemsConforming(to: [.fileURL]) else {
            return false
        }
        onCommit()
        return true
    }
}
