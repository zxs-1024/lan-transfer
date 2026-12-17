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
                NativeIconButton(
                    systemImage: "xmark",
                    help: model.t(.close),
                    size: 28,
                    iconFont: .caption.weight(.bold),
                    cornerRadius: 14
                ) {
                    dismiss()
                }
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
                .background(BrandTheme.controlFill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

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
