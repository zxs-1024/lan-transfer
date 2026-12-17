import SwiftUI
import LANTransferCore

struct ConnectionRailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: AppModel
    @Binding var showQRZoom: Bool
    @State private var isQRHovered = false
    @State private var isDropDockHovered = false

    private var isLinkCopied: Bool {
        model.copiedToken == "share-link"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            brandHeader

            if shouldShowWarningCard {
                connectionWarningCard
            }

            qrStageCard

            dropDockButton

            Spacer(minLength: 4)

            railFooter
        }
        .padding(.horizontal, 16)
        .padding(.top, 38)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(NativeSidebarMaterial(material: .sidebar, blendingMode: .behindWindow))
    }

    private var shouldShowWarningCard: Bool {
        switch model.serverState {
        case .starting, .failed: true
        case .running: model.activeAddress == nil
        }
    }

    private var brandHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                BrandMarkView(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.t(.appName))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(model.t(.tagline))
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                NativeIconButton(
                    systemImage: "arrow.clockwise",
                    help: model.t(.refreshNetwork),
                    size: 26,
                    iconFont: .caption.weight(.semibold),
                    cornerRadius: 7
                ) {
                    model.refreshNetwork()
                }
            }

            HStack(spacing: 8) {
                StatusPill(text: model.statusBadgeText, tone: model.statusTone)
                Spacer(minLength: 4)
                if case .running(let port) = model.serverState, model.activeAddress != nil {
                    Text(":\(String(port))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(BrandTheme.textTertiary)
                }
            }
        }
    }

    private var connectionWarningCard: some View {
        HStack(spacing: 8) {
            Image(systemName: model.statusTone == .error ? "exclamationmark.triangle.fill" : "wifi.exclamationmark")
                .font(.caption.weight(.semibold))
                .foregroundStyle(model.statusTone.textColor)
            Text(model.statusTitle)
                .font(.caption.weight(.medium))
                .foregroundStyle(model.statusTone.textColor)
                .lineLimit(2)
            Spacer(minLength: 4)
            if case .failed = model.serverState {
                Button(action: model.retryServer) {
                    Text(model.t(.retry))
                        .font(.caption2.weight(.semibold))
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 24, cornerRadius: 6, horizontalPadding: 8))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(model.statusTone.backgroundColor, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(model.statusTone.borderColor, lineWidth: 1)
        )
    }

    private var qrStageCard: some View {
        SurfaceCard(padding: 13, translucent: true) {
            VStack(spacing: 11) {
                Button {
                    if model.qrImage != nil {
                        showQRZoom = true
                    }
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        QRCodeTile(
                            image: model.qrImage,
                            placeholderText: qrPlaceholderText,
                            size: 152
                        )
                        if model.qrImage != nil {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(isQRHovered ? BrandTheme.accent : Color(nsColor: .darkGray))
                                .padding(5)
                                .background(Color.white.opacity(isQRHovered ? 0.98 : 0.90), in: Circle())
                                .overlay(Circle().stroke(Color.black.opacity(0.08), lineWidth: 0.75))
                                .padding(6)
                        }
                    }
                    .scaleEffect(!reduceMotion && isQRHovered && model.qrImage != nil ? 1.015 : 1.0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isQRHovered)
                }
                .buttonStyle(.plain)
                .disabled(model.qrImage == nil)
                .help(model.t(.clickToZoom))
                .onHover { isQRHovered = $0 }

                if model.addresses.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(model.addresses) { address in
                                HoverAddressChip(
                                    label: address.displayLabel,
                                    selected: address.id == model.activeAddress?.id
                                ) {
                                    model.selectAddress(address)
                                }
                            }
                        }
                    }
                }

                Text(model.shareURLText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(model.shareURL == nil ? BrandTheme.textTertiary : BrandTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BrandTheme.controlFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                HStack(spacing: 7) {
                    Button(action: model.copyShareLink) {
                        HStack(spacing: 5) {
                            Image(systemName: isLinkCopied ? "checkmark" : "doc.on.doc")
                                .font(.caption.weight(.semibold))
                            Text(isLinkCopied ? model.t(.copied) : model.t(.copyLink))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(StudioButtonStyle(
                        role: isLinkCopied ? .signal : .primary,
                        height: 30,
                        cornerRadius: 8,
                        horizontalPadding: 10,
                        fullWidth: true
                    ))
                    .disabled(model.shareURL == nil)

                    Button(action: model.openSharePage) {
                        HStack(spacing: 4) {
                            Image(systemName: "safari")
                                .font(.caption.weight(.semibold))
                            Text(model.t(.preview))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(StudioButtonStyle(
                        role: .secondary,
                        height: 30,
                        cornerRadius: 8,
                        horizontalPadding: 10
                    ))
                    .disabled(model.shareURL == nil)
                }
            }
        }
    }

    private var dropDockButton: some View {
        Button(action: model.chooseFiles) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(BrandTheme.accentSoft)
                        .frame(width: 34, height: 34)
                    if model.isAddingFiles {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(BrandTheme.accentOnSoft)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.t(.dropDockTitle))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(model.t(.dropDockSubtitle))
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                isDropDockHovered ? BrandTheme.surfaceMaterialCard : BrandTheme.surfaceMaterialCard.opacity(0.75),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(
                        BrandTheme.accent.opacity(isDropDockHovered ? 0.68 : 0.36),
                        style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(model.isAddingFiles)
        .onHover { isDropDockHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isDropDockHovered)
    }

    private var railFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Picker("", selection: $model.language) {
                    Text("EN").tag(AppLanguage.en)
                    Text("中文").tag(AppLanguage.zh)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 94)

                Spacer()

                Button {
                    model.openSettings()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "gearshape")
                            .font(.caption.weight(.medium))
                        Text(model.t(.settings))
                            .font(.caption.weight(.medium))
                    }
                }
                .buttonStyle(StudioButtonStyle(role: .secondary, height: 24, cornerRadius: 7, horizontalPadding: 9))
            }

            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "menubar.arrow.up.rectangle")
                    .font(.caption2)
                    .padding(.top, 1)
                Text(model.t(.statusBarHint))
                    .font(.caption2)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(BrandTheme.textTertiary)
        }
    }

    private var qrPlaceholderText: String {
        switch model.serverState {
        case .starting: model.t(.waitingServer)
        case .running: model.t(.waitingNetwork)
        case .failed: model.t(.notConnected)
        }
    }
}

struct QRCodeTile: View {
    let image: NSImage?
    let placeholderText: String
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                VStack(spacing: 7) {
                    Image(systemName: "qrcode")
                        .font(.system(size: size * 0.22))
                        .foregroundStyle(Color(nsColor: .secondaryLabelColor))
                    Text(placeholderText)
                        .font(.caption2)
                        .foregroundStyle(Color(nsColor: .secondaryLabelColor))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                }
            }
        }
        .frame(width: size, height: size)
        .padding(9)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BrandTheme.borderSubtle, lineWidth: 1)
        )
    }
}

private struct HoverAddressChip: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption2.weight(selected ? .semibold : .medium).monospacedDigit())
                .foregroundStyle(selected ? BrandTheme.accentOnSoft : (isHovered ? BrandTheme.textPrimary : BrandTheme.textSecondary))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    selected ? BrandTheme.accentSoft : (isHovered ? BrandTheme.controlHover : BrandTheme.controlFill),
                    in: Capsule()
                )
                .overlay(
                    Capsule().stroke(
                        selected ? BrandTheme.accent.opacity(0.65) : .clear,
                        lineWidth: 0.75
                    )
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }
}
