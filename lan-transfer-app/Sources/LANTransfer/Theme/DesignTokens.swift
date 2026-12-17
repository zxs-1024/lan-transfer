import AppKit
import SwiftUI
import LANTransferCore

enum BrandTheme {
    private static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    private static func hex(_ value: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    // Airbeam Studio Core Surfaces
    static let canvas = adaptive(light: hex(0xF5F7FB), dark: hex(0x0D111A))
    static let surface = adaptive(light: hex(0xFFFFFF), dark: hex(0x141B27))
    static let surfaceMaterialCard = adaptive(light: hex(0xFFFFFF, alpha: 0.78), dark: hex(0x161E2C, alpha: 0.68))
    static let surfaceElevated = adaptive(light: hex(0xEEF2F7), dark: hex(0x1B2332))
    static let border = adaptive(light: hex(0xDCE4EE), dark: hex(0x283548))
    static let borderSubtle = adaptive(light: hex(0x0F172A, alpha: 0.08), dark: hex(0xFFFFFF, alpha: 0.09))
    static let separator = adaptive(light: hex(0x0F172A, alpha: 0.10), dark: hex(0xFFFFFF, alpha: 0.10))
    static let divider = adaptive(light: hex(0xEDF1F7), dark: hex(0x1E293B))

    // Interactive Control Fills (borderless native hover/press states)
    static let controlFill = adaptive(light: hex(0x0F172A, alpha: 0.045), dark: hex(0xFFFFFF, alpha: 0.065))
    static let controlHover = adaptive(light: hex(0x0F172A, alpha: 0.09), dark: hex(0xFFFFFF, alpha: 0.12))
    static let controlPressed = adaptive(light: hex(0x0F172A, alpha: 0.14), dark: hex(0xFFFFFF, alpha: 0.17))

    // Typography Ink
    static let textPrimary = adaptive(light: hex(0x0F172A), dark: hex(0xF1F5F9))
    static let textSecondary = adaptive(light: hex(0x475569), dark: hex(0x9FB0C7))
    static let textTertiary = adaptive(light: hex(0x64748B), dark: hex(0x8899B0))

    // Primary Accent (Airbeam Cobalt-Cyan)
    static let accent = adaptive(light: hex(0x0B6BCB), dark: hex(0x38BDF8))
    static let accentHover = adaptive(light: hex(0x0954A5), dark: hex(0x7DD3FC))
    static let onAccent = adaptive(light: hex(0xFFFFFF), dark: hex(0x061B2B))
    static let accentSoft = adaptive(light: hex(0xE0F2FE), dark: hex(0x38BDF8, alpha: 0.15))
    static let accentOnSoft = adaptive(light: hex(0x075985), dark: hex(0x7DD3FC))

    // Live Signal Emerald (Status & Copied Feedback)
    static let signal = adaptive(light: hex(0x10B981), dark: hex(0x34D399))
    static let signalText = adaptive(light: hex(0x047857), dark: hex(0x6EE7B7))
    static let signalSoft = adaptive(light: hex(0xECFDF5), dark: hex(0x34D399, alpha: 0.15))
    static let signalBorder = adaptive(light: hex(0xA7F3D0), dark: hex(0x34D399, alpha: 0.30))

    // Semantic Warning & Danger
    static let warning = adaptive(light: hex(0xD97706), dark: hex(0xFBBF24))
    static let warningSoft = adaptive(light: hex(0xFFFBEB), dark: hex(0xFBBF24, alpha: 0.14))
    static let warningOnSoft = adaptive(light: hex(0xB45309), dark: hex(0xFDE68A))
    static let warningBorder = adaptive(light: hex(0xFDE68A), dark: hex(0xFBBF24, alpha: 0.30))

    static let danger = adaptive(light: hex(0xDC2626), dark: hex(0xF87171))
    static let onDanger = adaptive(light: hex(0xFFFFFF), dark: hex(0x2A0808))
    static let dangerSoft = adaptive(light: hex(0xFEF2F2), dark: hex(0xF87171, alpha: 0.15))
    static let dangerBorder = adaptive(light: hex(0xFECACA), dark: hex(0xF87171, alpha: 0.30))

    // Toast
    static let toastBackground = adaptive(light: hex(0x0F172A), dark: hex(0x1E293B))
    static let toastForeground = adaptive(light: hex(0xFFFFFF), dark: hex(0xF1F5F9))

    // Signature Brand Icon Gradient Stops (Liquid Glass Sapphire -> Cobalt -> Cyan)
    static let iconGradient = LinearGradient(
        colors: [
            Color(nsColor: hex(0x09184D)),
            Color(nsColor: hex(0x0B6BCB)),
            Color(nsColor: hex(0x15D4EC))
        ],
        startPoint: .bottomLeading,
        endPoint: .topTrailing
    )

    static func categoryWell(_ category: FileCategory) -> Color {
        switch category {
        case .image: adaptive(light: hex(0xF3E8FF), dark: hex(0xA78BFA, alpha: 0.16))
        case .video: adaptive(light: hex(0xFFE4E6), dark: hex(0xFB7185, alpha: 0.16))
        case .audio: adaptive(light: hex(0xFEF3C7), dark: hex(0xFBBF24, alpha: 0.16))
        case .archive: adaptive(light: hex(0xCCFBF1), dark: hex(0x2DD4BF, alpha: 0.16))
        case .document: adaptive(light: hex(0xE0F2FE), dark: hex(0x38BDF8, alpha: 0.16))
        case .other: adaptive(light: hex(0xF1F5F9), dark: hex(0x94A3B8, alpha: 0.16))
        }
    }

    static func categoryForeground(_ category: FileCategory) -> Color {
        switch category {
        case .image: adaptive(light: hex(0x7C3AED), dark: hex(0xC4B5FD))
        case .video: adaptive(light: hex(0xE11D48), dark: hex(0xFDA4AF))
        case .audio: adaptive(light: hex(0xB45309), dark: hex(0xFCD34D))
        case .archive: adaptive(light: hex(0x0F766E), dark: hex(0x5EEAD4))
        case .document: adaptive(light: hex(0x0369A1), dark: hex(0x7DD3FC))
        case .other: adaptive(light: hex(0x475569), dark: hex(0xCBD5E1))
        }
    }
}

extension FileCategory {
    var sfSymbol: String {
        switch self {
        case .image: "photo"
        case .video: "film"
        case .audio: "music.note"
        case .archive: "archivebox"
        case .document: "doc.text"
        case .other: "doc"
        }
    }
}

enum StatusTone {
    case ready
    case warning
    case error

    var dotColor: Color {
        switch self {
        case .ready: BrandTheme.signal
        case .warning: BrandTheme.warning
        case .error: BrandTheme.danger
        }
    }

    var textColor: Color {
        switch self {
        case .ready: BrandTheme.signalText
        case .warning: BrandTheme.warningOnSoft
        case .error: BrandTheme.danger
        }
    }

    var backgroundColor: Color {
        switch self {
        case .ready: BrandTheme.signalSoft
        case .warning: BrandTheme.warningSoft
        case .error: BrandTheme.dangerSoft
        }
    }

    var borderColor: Color {
        switch self {
        case .ready: BrandTheme.signalBorder
        case .warning: BrandTheme.warningBorder
        case .error: BrandTheme.dangerBorder
        }
    }
}

// MARK: - Brand Icon & Status Bar Template Icon

enum StatusBarIcon {
    static func templateImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            let topBeam = NSBezierPath()
            topBeam.move(to: NSPoint(x: 2.3, y: 9.7))
            topBeam.curve(
                to: NSPoint(x: 9.2, y: 3.9),
                controlPoint1: NSPoint(x: 2.3, y: 5.8),
                controlPoint2: NSPoint(x: 5.2, y: 3.9)
            )
            topBeam.line(to: NSPoint(x: 14.5, y: 3.9))
            topBeam.lineWidth = 1.75
            topBeam.lineCapStyle = .round
            topBeam.lineJoinStyle = .round
            topBeam.stroke()

            let topHead = NSBezierPath()
            topHead.move(to: NSPoint(x: 11.9, y: 1.6))
            topHead.line(to: NSPoint(x: 15.1, y: 3.9))
            topHead.line(to: NSPoint(x: 11.9, y: 6.2))
            topHead.lineWidth = 1.75
            topHead.lineCapStyle = .round
            topHead.lineJoinStyle = .round
            topHead.stroke()

            let bottomBeam = NSBezierPath()
            bottomBeam.move(to: NSPoint(x: 15.7, y: 8.3))
            bottomBeam.curve(
                to: NSPoint(x: 8.8, y: 14.1),
                controlPoint1: NSPoint(x: 15.7, y: 12.2),
                controlPoint2: NSPoint(x: 12.8, y: 14.1)
            )
            bottomBeam.line(to: NSPoint(x: 3.5, y: 14.1))
            bottomBeam.lineWidth = 1.75
            bottomBeam.lineCapStyle = .round
            bottomBeam.lineJoinStyle = .round
            bottomBeam.stroke()

            let bottomHead = NSBezierPath()
            bottomHead.move(to: NSPoint(x: 6.1, y: 16.4))
            bottomHead.line(to: NSPoint(x: 2.9, y: 14.1))
            bottomHead.line(to: NSPoint(x: 6.1, y: 11.8))
            bottomHead.lineWidth = 1.75
            bottomHead.lineCapStyle = .round
            bottomHead.lineJoinStyle = .round
            bottomHead.stroke()

            NSBezierPath(ovalIn: NSRect(x: 7.4, y: 7.4, width: 3.2, height: 3.2)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

struct BrandMarkView: View {
    var size: CGFloat = 34

    private static let bundledAppIcon: NSImage? = {
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        if let appIcon = Self.bundledAppIcon {
            // AppIcon.icns uses standard macOS HIG 824/1024 squircle padding; scale slightly so visual tile fills `size`.
            Image(nsImage: appIcon)
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .scaledToFit()
                .frame(width: size * 1.24, height: size * 1.24)
                .frame(width: size, height: size)
        } else {
            liquidGlassFallbackMark
        }
    }

    private var liquidGlassFallbackMark: some View {
        let cornerRadius = size * 0.255
        let s = size / 32.0

        return ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(BrandTheme.iconGradient)

            // Liquid Glass upper dome reflection sheen
            Ellipse()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 1.15, height: size * 0.56)
                .offset(y: -size * 0.28)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))

            // Subtle concentric refraction glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 0.42, green: 0.92, blue: 1.0).opacity(0.32), .clear],
                        center: .center,
                        startRadius: 1,
                        endRadius: size * 0.36
                    )
                )

            // Specular glass bevel rim
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.72),
                            Color(red: 0.72, green: 0.92, blue: 1.0).opacity(0.24),
                            Color.black.opacity(0.30)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(0.85, 0.95 * s)
                )

            Canvas { context, _ in
                let shadowColor = Color(red: 0.02, green: 0.09, blue: 0.26).opacity(0.36)
                let style = StrokeStyle(lineWidth: 2.75 * s, lineCap: .round, lineJoin: .round)
                let highlightStyle = StrokeStyle(lineWidth: 0.85 * s, lineCap: .round, lineJoin: .round)

                var top = Path()
                top.move(to: CGPoint(x: 7.4 * s, y: 16.4 * s))
                top.addCurve(
                    to: CGPoint(x: 15.8 * s, y: 9.6 * s),
                    control1: CGPoint(x: 7.6 * s, y: 11.6 * s),
                    control2: CGPoint(x: 11.0 * s, y: 9.6 * s)
                )
                top.addLine(to: CGPoint(x: 23.0 * s, y: 9.6 * s))
                top.move(to: CGPoint(x: 19.6 * s, y: 6.2 * s))
                top.addLine(to: CGPoint(x: 23.8 * s, y: 9.6 * s))
                top.addLine(to: CGPoint(x: 19.6 * s, y: 13.0 * s))

                var bottom = Path()
                bottom.move(to: CGPoint(x: 24.6 * s, y: 15.6 * s))
                bottom.addCurve(
                    to: CGPoint(x: 16.2 * s, y: 22.4 * s),
                    control1: CGPoint(x: 24.4 * s, y: 20.4 * s),
                    control2: CGPoint(x: 21.0 * s, y: 22.4 * s)
                )
                bottom.addLine(to: CGPoint(x: 9.0 * s, y: 22.4 * s))
                bottom.move(to: CGPoint(x: 12.4 * s, y: 25.8 * s))
                bottom.addLine(to: CGPoint(x: 8.2 * s, y: 22.4 * s))
                bottom.addLine(to: CGPoint(x: 12.4 * s, y: 19.0 * s))

                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: shadowColor, radius: 1.8 * s, x: 0, y: 1.1 * s))
                    layer.stroke(top, with: .color(Color.white.opacity(0.92)), style: style)
                    layer.stroke(bottom, with: .color(Color(red: 0.72, green: 0.94, blue: 1.0).opacity(0.90)), style: style)
                    layer.stroke(top, with: .color(Color.white.opacity(0.65)), style: highlightStyle)
                }

                // Translucent central crystal spark orb
                let orbRect = CGRect(x: 13.7 * s, y: 13.7 * s, width: 4.6 * s, height: 4.6 * s)
                context.fill(
                    Path(ellipseIn: orbRect),
                    with: .radialGradient(
                        Gradient(colors: [.white, Color(red: 0.75, green: 0.96, blue: 1.0), Color(red: 0.35, green: 0.84, blue: 1.0).opacity(0.85)]),
                        center: CGPoint(x: 15.3 * s, y: 15.1 * s),
                        startRadius: 0.2 * s,
                        endRadius: 2.6 * s
                    )
                )
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.03, green: 0.14, blue: 0.42).opacity(0.28), radius: 5, y: 2)
    }
}

// MARK: - Native macOS Vibrancy Material

struct NativeSidebarMaterial: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material {
            nsView.material = material
        }
        if nsView.blendingMode != blendingMode {
            nsView.blendingMode = blendingMode
        }
    }
}

// MARK: - Reusable Surfaces & Badges

struct SurfaceCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var padding: CGFloat = 14
    var translucent: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        content()
            .padding(padding)
            .background(translucent ? BrandTheme.surfaceMaterialCard : BrandTheme.surface, in: shape)
            .overlay(
                shape.stroke(BrandTheme.borderSubtle, lineWidth: 1)
            )
            .shadow(
                color: colorScheme == .light ? Color.black.opacity(translucent ? 0.035 : 0.04) : .clear,
                radius: colorScheme == .light ? 8 : 0,
                y: colorScheme == .light ? 2 : 0
            )
    }
}

struct StatusPill: View {
    let text: String
    let tone: StatusTone

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tone.dotColor)
                .frame(width: 7, height: 7)
                .shadow(color: tone == .ready ? tone.dotColor.opacity(0.55) : .clear, radius: 3)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tone.textColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(tone.backgroundColor, in: Capsule())
        .overlay(Capsule().stroke(tone.borderColor, lineWidth: 0.75))
    }
}

struct CountBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(BrandTheme.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(BrandTheme.controlFill, in: Capsule())
    }
}

struct InlineToastView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isActionHovered = false

    let toast: ToastBanner
    var onAction: (() -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.isUndo ? "trash.circle.fill" : "checkmark.circle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(toast.isUndo ? BrandTheme.warning : BrandTheme.signal)
            Text(toast.message)
                .font(.callout.weight(.medium))
                .foregroundStyle(BrandTheme.toastForeground)

            if let actionTitle = toast.actionTitle, let onAction {
                Button(action: onAction) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption2.weight(.bold))
                        Text(actionTitle)
                            .font(.caption.weight(.semibold))
                        Text("⌘Z")
                            .font(.caption2.weight(.medium))
                            .opacity(0.75)
                    }
                    .foregroundStyle(BrandTheme.toastForeground)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Color.white.opacity(isActionHovered ? 0.24 : 0.14),
                        in: Capsule()
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .onHover { isActionHovered = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isActionHovered)
            }
        }
        .padding(.leading, 15)
        .padding(.trailing, toast.actionTitle == nil ? 16 : 10)
        .padding(.vertical, 9)
        .background(BrandTheme.toastBackground, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.75))
        .shadow(color: .black.opacity(0.24), radius: 14, y: 6)
    }
}

enum StudioButtonRole {
    case primary
    case secondary
    case signal
    case danger
}

struct StudioButtonStyle: ButtonStyle {
    let role: StudioButtonRole
    let height: CGFloat
    var cornerRadius: CGFloat = 8
    var horizontalPadding: CGFloat = 12
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        StudioButtonBody(
            configuration: configuration,
            role: role,
            height: height,
            cornerRadius: cornerRadius,
            horizontalPadding: horizontalPadding,
            fullWidth: fullWidth
        )
    }
}

private struct StudioButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let configuration: ButtonStyle.Configuration
    let role: StudioButtonRole
    let height: CGFloat
    let cornerRadius: CGFloat
    let horizontalPadding: CGFloat
    let fullWidth: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background(backgroundColor, in: shape)
            .overlay(shape.stroke(borderColor, lineWidth: borderWidth))
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.90 : 1.0) : 0.42)
            .onHover { hovering in
                isHovered = hovering
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
    }

    private var foregroundColor: Color {
        switch role {
        case .primary: BrandTheme.onAccent
        case .secondary: BrandTheme.textPrimary
        case .signal: BrandTheme.signalText
        case .danger: BrandTheme.danger
        }
    }

    private var backgroundColor: Color {
        switch role {
        case .primary:
            if configuration.isPressed || (isHovered && isEnabled) {
                return BrandTheme.accentHover
            }
            return BrandTheme.accent
        case .secondary:
            if configuration.isPressed {
                return BrandTheme.controlPressed
            }
            return (isHovered && isEnabled) ? BrandTheme.controlHover : BrandTheme.controlFill
        case .signal:
            return (isHovered && isEnabled) ? BrandTheme.signalSoft.opacity(1.2) : BrandTheme.signalSoft
        case .danger:
            if configuration.isPressed {
                return BrandTheme.dangerSoft.opacity(1.35)
            }
            return (isHovered && isEnabled) ? BrandTheme.dangerSoft : BrandTheme.dangerSoft.opacity(0.72)
        }
    }

    private var borderColor: Color {
        switch role {
        case .primary: .clear
        case .secondary: (isHovered && isEnabled) ? BrandTheme.border : BrandTheme.borderSubtle
        case .signal: BrandTheme.signalBorder
        case .danger: BrandTheme.dangerBorder
        }
    }

    private var borderWidth: CGFloat {
        role == .primary ? 0 : 0.75
    }
}

struct NativeIconButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    let systemImage: String
    let help: String
    var size: CGFloat = 28
    var iconFont: Font = .caption.weight(.medium)
    var cornerRadius: CGFloat = 7
    var isActive: Bool = false
    var activeForeground: Color = BrandTheme.accentOnSoft
    var activeBackground: Color = BrandTheme.accentSoft
    var destructive: Bool = false
    var disabled: Bool = false
    var action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Button(action: action) {
            Image(systemName: systemImage)
                .font(iconFont)
                .foregroundStyle(foregroundColor)
                .frame(width: size, height: size)
                .background(backgroundColor, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.36 : 1.0)
        .help(help)
        .accessibilityLabel(help)
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.11), value: isHovered)
    }

    private var foregroundColor: Color {
        if destructive {
            return (isHovered && !disabled) ? BrandTheme.danger : BrandTheme.textSecondary
        }
        if isActive {
            return activeForeground
        }
        return (isHovered && !disabled) ? BrandTheme.textPrimary : BrandTheme.textSecondary
    }

    private var backgroundColor: Color {
        if destructive && isHovered && !disabled {
            return BrandTheme.dangerSoft
        }
        if isActive {
            return activeBackground
        }
        return (isHovered && !disabled) ? BrandTheme.controlHover : .clear
    }
}
