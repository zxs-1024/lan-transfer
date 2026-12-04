import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LANTransferCore

struct TransferStudioView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var model: AppModel
    @ObservedObject var thumbnails: ThumbnailCache
    @ObservedObject var monitor: SystemMonitorService
    @Binding var pendingRemoveText: SharedText?
    @Binding var pendingRemoveFile: SharedFile?
    @Binding var showClearConfirm: Bool
    @Binding var previewImageFile: SharedFile?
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
        VStack(alignment: .leading, spacing: 14) {
            if !model.isMonitorPanelOpen {
                collapsedWorkbenchBar
            }
            quickComposerCard
            toolbarRow
            streamSection
        }
        .padding(.horizontal, 20)
        .padding(.top, model.isMonitorPanelOpen ? 20 : 14)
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

    // MARK: - Collapsed Workbench Re-open Bar

    private var collapsedWorkbenchBar: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 4)

            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.isMonitorPanelOpen = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sidebar.right")
                        .font(.caption.weight(.semibold))
                    Text(model.t(.showMonitorButton))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if model.computedBackgroundSamplingMode() != .idle {
                        Text("·")
                            .font(.caption2.weight(.semibold))
                            .opacity(0.6)
                        Text("CPU \(TelemetryFormatter.wholePercent(monitor.snapshot.cpu.totalPercent))")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(BrandTheme.accentOnSoft)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(BrandTheme.accentSoft, in: Capsule())
                .overlay(Capsule().stroke(BrandTheme.accent.opacity(0.35), lineWidth: 1))
                .fixedSize(horizontal: true, vertical: false)
            }
            .buttonStyle(.plain)
            .help(model.t(.showWorkbench))
        }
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
                .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(draftCount > maxChars ? BrandTheme.danger : BrandTheme.border, lineWidth: 1)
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
            .background(BrandTheme.surfaceElevated, in: Capsule())
            .overlay(Capsule().stroke(BrandTheme.border, lineWidth: 1))
            .fixedSize(horizontal: true, vertical: false)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(BrandTheme.textTertiary)
                TextField(model.t(.searchPlaceholder), text: $model.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .focused($isSearchFocused)
                if !model.searchQuery.isEmpty {
                    Button {
                        model.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(BrandTheme.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(BrandTheme.surface, in: Capsule())
            .overlay(Capsule().stroke(BrandTheme.border, lineWidth: 1))

            if canClearCurrentFilter {
                let hasUnlockedToClear = model.unlockedItemCount(for: model.streamFilter) > 0
                Button {
                    showClearConfirm = true
                } label: {
                    Text(model.t(.clearAll))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.danger)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(BrandTheme.dangerSoft, in: Capsule())
                        .overlay(Capsule().stroke(BrandTheme.dangerBorder, lineWidth: 1))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(.plain)
                .disabled(!hasUnlockedToClear)
                .opacity(hasUnlockedToClear ? 1.0 : 0.42)
                .help(hasUnlockedToClear ? model.t(.clearAll) : model.t(.allItemsLockedHint))
            }
        }
    }

    private func filterPill(_ filter: StreamFilter, title: String) -> some View {
        let active = model.streamFilter == filter
        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                model.streamFilter = filter
            }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(active ? BrandTheme.onAccent : BrandTheme.textSecondary)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(active ? BrandTheme.accent : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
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
            .fill(BrandTheme.border)
            .frame(height: 1)
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
    }

    @ViewBuilder
    private func streamCardRow(for item: TransferItem) -> some View {
        let isDragging = draggingKey == item.key
        Group {
            switch item {
            case .file(let file):
                fileStreamCard(file, isDragging: isDragging)
            case .text(let text):
                textStreamCard(text, isDragging: isDragging)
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

    private func fileStreamCard(_ file: SharedFile, isDragging: Bool) -> some View {
        let item = TransferItem.file(file)
        let category = file.category
        let fileURL = model.storedFileURL(for: file)
        let thumb: NSImage? = file.isSafePreviewableImage
            ? thumbnails.thumbnail(for: file.id, fileURL: fileURL)
            : nil
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return HStack(spacing: 10) {
            dragHandle(for: item)

            Button {
                if file.isSafePreviewableImage {
                    previewImageFile = file
                } else {
                    model.openFile(file)
                }
            } label: {
                if let thumb {
                    Image(nsImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(BrandTheme.border, lineWidth: 1)
                        )
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(BrandTheme.categoryWell(category))
                        Image(systemName: category.sfSymbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(BrandTheme.categoryForeground(category))
                    }
                    .frame(width: 48, height: 48)
                }
            }
            .buttonStyle(.plain)
            .help(file.isSafePreviewableImage ? model.t(.quickPreview) : model.t(.openFile))

            VStack(alignment: .leading, spacing: 3) {
                Text(file.name)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(file.name)

                HStack(spacing: 6) {
                    if file.isPinned {
                        pinnedBadgePill
                    }
                    if file.isLocked {
                        lockedBadgePill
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

            Spacer(minLength: 6)

            HStack(spacing: 4) {
                pinActionButton(for: item)
                lockActionButton(for: item)
                if file.isSafePreviewableImage {
                    rowActionButton(systemImage: "eye", help: model.t(.quickPreview)) {
                        previewImageFile = file
                    }
                }
                rowActionButton(systemImage: "folder", help: model.t(.reveal)) {
                    model.reveal(file)
                }
                rowActionButton(systemImage: "square.and.arrow.down", help: model.t(.saveCopy)) {
                    model.saveCopy(file)
                }
                rowActionButton(
                    systemImage: "trash",
                    help: file.isLocked ? model.t(.lockedCannotRemove) : model.t(.remove),
                    destructive: true,
                    disabled: file.isLocked
                ) {
                    pendingRemoveFile = file
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .background(cardBackground(isPinned: file.isPinned, isCopied: false), in: shape)
        .overlay(
            cardBorderOverlay(
                shape: shape,
                isPinned: file.isPinned,
                isLocked: file.isLocked,
                isCopied: false,
                isDragging: isDragging
            )
        )
        .shadow(
            color: colorScheme == .light ? Color.black.opacity(0.04) : .clear,
            radius: colorScheme == .light ? 10 : 0,
            y: colorScheme == .light ? 3 : 0
        )
    }

    private func textStreamCard(_ item: SharedText, isDragging: Bool) -> some View {
        let transferItem = TransferItem.text(item)
        let isLong = item.text.count > 180 || item.text.components(separatedBy: .newlines).count > 3
        let isExpanded = expandedTextIDs.contains(item.id)
        let isCopied = model.copiedToken == item.id.uuidString
        let urls = item.detectedURLs
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                dragHandle(for: transferItem)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text(item.text)
                        .font(.callout)
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(isExpanded ? nil : 3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if !urls.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(urls, id: \.absoluteString) { url in
                                    Button {
                                        model.openExternalURL(url)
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
                                        .background(BrandTheme.accentSoft, in: Capsule())
                                        .overlay(Capsule().stroke(BrandTheme.accent.opacity(0.25), lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                    .help(url.absoluteString)
                                }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        if item.isPinned {
                            pinnedBadgePill
                        }
                        if item.isLocked {
                            lockedBadgePill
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
                            Button(isExpanded ? model.t(.showLess) : model.t(.showMore)) {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    if isExpanded {
                                        expandedTextIDs.remove(item.id)
                                    } else {
                                        expandedTextIDs.insert(item.id)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BrandTheme.accent)
                        }
                    }
                }

                HStack(spacing: 4) {
                    pinActionButton(for: transferItem)
                    lockActionButton(for: transferItem)

                    Button {
                        model.copyText(item.text, itemID: item.id)
                    } label: {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isCopied ? BrandTheme.signalText : BrandTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(
                                isCopied ? BrandTheme.signalSoft : BrandTheme.surfaceElevated,
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(isCopied ? BrandTheme.signalBorder : BrandTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(isCopied ? model.t(.copied) : model.t(.copy))

                    rowActionButton(
                        systemImage: "trash",
                        help: item.isLocked ? model.t(.lockedCannotRemove) : model.t(.remove),
                        destructive: true,
                        disabled: item.isLocked
                    ) {
                        pendingRemoveText = item
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .background(cardBackground(isPinned: item.isPinned, isCopied: isCopied), in: shape)
        .overlay(
            cardBorderOverlay(
                shape: shape,
                isPinned: item.isPinned,
                isLocked: item.isLocked,
                isCopied: isCopied,
                isDragging: isDragging
            )
        )
        .contentShape(shape)
        .onTapGesture {
            model.copyText(item.text, itemID: item.id)
        }
    }

    private var pinnedBadgePill: some View {
        HStack(spacing: 3) {
            Image(systemName: "pin.fill")
                .font(.system(size: 8.5, weight: .semibold))
            Text(model.t(.pinnedSection))
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(BrandTheme.accentOnSoft)
        .padding(.horizontal, 6)
        .padding(.vertical, 1.5)
        .background(BrandTheme.accentSoft, in: Capsule())
        .overlay(Capsule().stroke(BrandTheme.accent.opacity(0.24), lineWidth: 1))
    }

    private var lockedBadgePill: some View {
        HStack(spacing: 3) {
            Image(systemName: "lock.fill")
                .font(.system(size: 8.5, weight: .semibold))
            Text(model.t(.lockedBadge))
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(BrandTheme.warningOnSoft)
        .padding(.horizontal, 6)
        .padding(.vertical, 1.5)
        .background(BrandTheme.warningSoft, in: Capsule())
        .overlay(Capsule().stroke(BrandTheme.warningBorder, lineWidth: 1))
    }

    @ViewBuilder
    private func dragHandle(for item: TransferItem) -> some View {
        let handle = DragGripHandleView(
            isEnabled: isDragReorderEnabled,
            isPinned: item.isPinned,
            helpText: isDragReorderEnabled ? model.t(.dragToReorder) : model.t(.dragDisabledWhileSearching)
        )
        if isDragReorderEnabled {
            handle.onDrag {
                beginDrag(for: item)
            } preview: {
                dragPreviewPill(for: item)
            }
        } else {
            handle
        }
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

    private func pinActionButton(for item: TransferItem) -> some View {
        let isPinned = item.isPinned
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                model.togglePin(item)
            }
        } label: {
            Image(systemName: isPinned ? "pin.fill" : "pin")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isPinned ? BrandTheme.accentOnSoft : BrandTheme.textSecondary)
                .frame(width: 28, height: 28)
                .background(
                    isPinned ? BrandTheme.accentSoft : BrandTheme.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(isPinned ? BrandTheme.accent.opacity(0.35) : BrandTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(isPinned ? model.t(.unpinItem) : model.t(.pinItem))
    }

    private func lockActionButton(for item: TransferItem) -> some View {
        let isLocked = item.isLocked
        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                model.toggleLock(item)
            }
        } label: {
            Image(systemName: isLocked ? "lock.fill" : "lock.open")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isLocked ? BrandTheme.warningOnSoft : BrandTheme.textSecondary)
                .frame(width: 28, height: 28)
                .background(
                    isLocked ? BrandTheme.warningSoft : BrandTheme.surfaceElevated,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(isLocked ? BrandTheme.warningBorder : BrandTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(isLocked ? model.t(.unlockItem) : model.t(.lockItem))
    }

    private func cardBackground(isPinned: Bool, isCopied: Bool) -> AnyShapeStyle {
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
    private func cardBorderOverlay(
        shape: RoundedRectangle,
        isPinned: Bool,
        isLocked: Bool,
        isCopied: Bool,
        isDragging: Bool
    ) -> some View {
        if isDragging {
            shape.stroke(BrandTheme.accent.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        } else if isCopied {
            shape.stroke(BrandTheme.signalBorder, lineWidth: 1)
        } else if isPinned {
            shape.stroke(BrandTheme.accent.opacity(0.35), lineWidth: 1)
        } else if isLocked {
            shape.stroke(BrandTheme.warningBorder, lineWidth: 1)
        } else {
            shape.stroke(BrandTheme.border, lineWidth: 1)
        }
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
        let didMove = withAnimation(.easeOut(duration: 0.16)) {
            model.previewMoveItem(source: source, target: target)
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

    private func rowActionButton(
        systemImage: String,
        help: String,
        destructive: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.caption.weight(.medium))
                .foregroundStyle(destructive ? BrandTheme.danger : BrandTheme.textSecondary)
                .frame(width: 28, height: 28)
                .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(BrandTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.38 : 1.0)
        .help(help)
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

// MARK: - 6-Dot Drag Handle & Drop Delegates

private struct DragGripHandleView: View {
    let isEnabled: Bool
    let isPinned: Bool
    let helpText: String

    @State private var isHovering = false

    private var dotColor: Color {
        if !isEnabled {
            return BrandTheme.textTertiary.opacity(0.22)
        }
        if isHovering {
            return isPinned ? BrandTheme.accent : BrandTheme.textSecondary
        }
        return BrandTheme.textTertiary.opacity(0.50)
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
            isEnabled && isHovering ? BrandTheme.surfaceElevated.opacity(0.9) : .clear,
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
