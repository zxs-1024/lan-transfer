import SwiftUI
import LANTransferCore

struct TransferStudioView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var thumbnails: ThumbnailCache
    @Binding var pendingRemoveText: SharedText?
    @Binding var pendingRemoveFile: SharedFile?
    @Binding var showClearConfirm: Bool
    @Binding var previewImageFile: SharedFile?
    @FocusState private var isSearchFocused: Bool
    @State private var expandedTextIDs: Set<UUID> = []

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
            quickComposerCard
            toolbarRow
            streamSection
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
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
                }
                .buttonStyle(.plain)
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
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(items) { item in
                        switch item {
                        case .file(let file):
                            fileStreamCard(file)
                        case .text(let text):
                            textStreamCard(text)
                        }
                    }
                }
                .padding(.bottom, 12)
            }
        }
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

    private func fileStreamCard(_ file: SharedFile) -> some View {
        let category = file.category
        let fileURL = model.storedFileURL(for: file)
        let thumb: NSImage? = file.isSafePreviewableImage
            ? thumbnails.thumbnail(for: file.id, fileURL: fileURL)
            : nil

        return SurfaceCard(padding: 12) {
            HStack(spacing: 12) {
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
                    rowActionButton(systemImage: "trash", help: model.t(.remove), destructive: true) {
                        pendingRemoveFile = file
                    }
                }
            }
        }
    }

    private func textStreamCard(_ item: SharedText) -> some View {
        let isLong = item.text.count > 180 || item.text.components(separatedBy: .newlines).count > 3
        let isExpanded = expandedTextIDs.contains(item.id)
        let isCopied = model.copiedToken == item.id.uuidString
        let urls = item.detectedURLs

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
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

                    rowActionButton(systemImage: "trash", help: model.t(.remove), destructive: true) {
                        pendingRemoveText = item
                    }
                }
            }
        }
        .padding(12)
        .background(
            isCopied ? BrandTheme.signalSoft.opacity(0.6) : BrandTheme.surface,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isCopied ? BrandTheme.signalBorder : BrandTheme.border, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onTapGesture {
            model.copyText(item.text, itemID: item.id)
        }
    }

    private func rowActionButton(
        systemImage: String,
        help: String,
        destructive: Bool = false,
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
