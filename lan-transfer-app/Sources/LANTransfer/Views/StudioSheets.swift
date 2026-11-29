import AppKit
import SwiftUI
import LANTransferCore

struct QRZoomSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private var isLinkCopied: Bool {
        model.copiedToken == "share-link"
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.t(.qrZoomTitle))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(model.t(.qrZoomHint))
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(BrandTheme.surfaceElevated, in: Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }

            QRCodeTile(
                image: model.qrImage,
                placeholderText: model.t(.waitingNetwork),
                size: 244
            )

            if model.addresses.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(model.addresses) { address in
                            let selected = address.id == model.activeAddress?.id
                            Button {
                                model.selectAddress(address)
                            } label: {
                                Text(address.displayLabel)
                                    .font(.caption.weight(selected ? .semibold : .medium).monospacedDigit())
                                    .foregroundStyle(selected ? BrandTheme.accentOnSoft : BrandTheme.textSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(selected ? BrandTheme.accentSoft : BrandTheme.surfaceElevated, in: Capsule())
                                    .overlay(
                                        Capsule().stroke(selected ? BrandTheme.accent : BrandTheme.border, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Text(model.shareURLText)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(BrandTheme.textPrimary)
                .textSelection(.enabled)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(BrandTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(BrandTheme.border, lineWidth: 1))

            HStack(spacing: 10) {
                Button(action: model.copyShareLink) {
                    HStack(spacing: 6) {
                        Image(systemName: isLinkCopied ? "checkmark" : "doc.on.doc")
                            .font(.callout.weight(.semibold))
                        Text(isLinkCopied ? model.t(.copied) : model.t(.copyLink))
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(StudioButtonStyle(
                    role: isLinkCopied ? .signal : .primary,
                    height: 34,
                    cornerRadius: 8,
                    horizontalPadding: 14,
                    fullWidth: true
                ))
                .disabled(model.shareURL == nil)

                Button(action: model.openSharePage) {
                    HStack(spacing: 6) {
                        Image(systemName: "safari")
                            .font(.callout.weight(.semibold))
                        Text(model.t(.preview))
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(StudioButtonStyle(
                    role: .secondary,
                    height: 34,
                    cornerRadius: 8,
                    horizontalPadding: 14
                ))
                .disabled(model.shareURL == nil)
            }
        }
        .padding(20)
        .frame(width: 368)
        .background(BrandTheme.surface)
    }
}

struct ImagePreviewSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let file: SharedFile
    @State private var fullImage: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.name)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                Spacer()
                Button {
                    model.reveal(file)
                } label: {
                    Text(model.t(.reveal))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 28, cornerRadius: 7, horizontalPadding: 10))

                Button {
                    model.saveCopy(file)
                } label: {
                    Text(model.t(.saveCopy))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 28, cornerRadius: 7, horizontalPadding: 10))

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(BrandTheme.surfaceElevated, in: Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
            }
            .padding(14)
            .background(BrandTheme.surface)

            Rectangle()
                .fill(BrandTheme.border)
                .frame(height: 1)

            ZStack {
                BrandTheme.canvas
                if let fullImage {
                    Image(nsImage: fullImage)
                        .resizable()
                        .scaledToFit()
                        .padding(18)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 620, height: 480)
        .task(id: file.id) {
            let url = model.storedFileURL(for: file)
            let data = await Task.detached(priority: .userInitiated) {
                try? Data(contentsOf: url)
            }.value
            fullImage = data.flatMap(NSImage.init(data:))
        }
    }
}
