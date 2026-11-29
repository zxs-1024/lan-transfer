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
    static let canvas = adaptive(light: hex(0xF4F6FA), dark: hex(0x0B0F17))
    static let surface = adaptive(light: hex(0xFFFFFF), dark: hex(0x131924))
    static let surfaceElevated = adaptive(light: hex(0xEEF2F7), dark: hex(0x1B2332))
    static let border = adaptive(light: hex(0xE2E8F0), dark: hex(0x263245))
    static let divider = adaptive(light: hex(0xEDF1F7), dark: hex(0x1E293B))

    // Typography Ink
    static let textPrimary = adaptive(light: hex(0x0F172A), dark: hex(0xF1F5F9))
    static let textSecondary = adaptive(light: hex(0x475569), dark: hex(0x94A3B8))
    static let textTertiary = adaptive(light: hex(0x64748B), dark: hex(0x64748B))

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

    // Signature Brand Icon Gradient Stops
    static let iconGradient = LinearGradient(
        colors: [
            Color(nsColor: hex(0x1E3A8A)),
            Color(nsColor: hex(0x0B6BCB)),
            Color(nsColor: hex(0x06B6D4))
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

    var body: some View {
        let cornerRadius = size * 0.265
        let s = size / 32.0

        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(BrandTheme.iconGradient)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.52), Color.black.opacity(0.24)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: max(0.75, 0.85 * s)
                )
            Canvas { context, _ in
                let style = StrokeStyle(lineWidth: 2.65 * s, lineCap: .round, lineJoin: .round)

                var top = Path()
                top.move(to: CGPoint(x: 7.6 * s, y: 16.8 * s))
                top.addCurve(
                    to: CGPoint(x: 16.2 * s, y: 9.4 * s),
                    control1: CGPoint(x: 7.6 * s, y: 11.7 * s),
                    control2: CGPoint(x: 11.2 * s, y: 9.4 * s)
                )
                top.addLine(to: CGPoint(x: 23.0 * s, y: 9.4 * s))
                top.move(to: CGPoint(x: 19.7 * s, y: 6.0 * s))
                top.addLine(to: CGPoint(x: 23.8 * s, y: 9.4 * s))
                top.addLine(to: CGPoint(x: 19.7 * s, y: 12.8 * s))
                context.stroke(top, with: .color(.white), style: style)

                var bottom = Path()
                bottom.move(to: CGPoint(x: 24.4 * s, y: 15.2 * s))
                bottom.addCurve(
                    to: CGPoint(x: 15.8 * s, y: 22.6 * s),
                    control1: CGPoint(x: 24.4 * s, y: 20.3 * s),
                    control2: CGPoint(x: 20.8 * s, y: 22.6 * s)
                )
                bottom.addLine(to: CGPoint(x: 9.0 * s, y: 22.6 * s))
                bottom.move(to: CGPoint(x: 12.3 * s, y: 26.0 * s))
                bottom.addLine(to: CGPoint(x: 8.2 * s, y: 22.6 * s))
                bottom.addLine(to: CGPoint(x: 12.3 * s, y: 19.2 * s))
                context.stroke(bottom, with: .color(Color(red: 0.714, green: 0.925, blue: 1.0)), style: style)

                context.fill(
                    Path(ellipseIn: CGRect(x: 13.9 * s, y: 13.9 * s, width: 4.2 * s, height: 4.2 * s)),
                    with: .color(.white)
                )
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.04, green: 0.42, blue: 0.80).opacity(0.22), radius: 5, y: 2)
    }
}

// MARK: - Reusable Surfaces & Badges

struct SurfaceCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(BrandTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(BrandTheme.border, lineWidth: 1)
            )
            .shadow(
                color: colorScheme == .light ? Color.black.opacity(0.04) : .clear,
                radius: colorScheme == .light ? 10 : 0,
                y: colorScheme == .light ? 3 : 0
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
        .overlay(Capsule().stroke(tone.borderColor, lineWidth: 1))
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
            .background(BrandTheme.surfaceElevated, in: Capsule())
            .overlay(Capsule().stroke(BrandTheme.border, lineWidth: 1))
    }
}

struct InlineToastView: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(BrandTheme.signal)
            Text(message)
                .font(.callout.weight(.medium))
                .foregroundStyle(BrandTheme.toastForeground)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(BrandTheme.toastBackground, in: Capsule())
        .shadow(color: .black.opacity(0.24), radius: 14, y: 6)
    }
}

enum StudioButtonRole {
    case primary
    case secondary
    case signal
}

struct StudioButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let role: StudioButtonRole
    let height: CGFloat
    var cornerRadius: CGFloat = 8
    var horizontalPadding: CGFloat = 12
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background(backgroundColor(pressed: configuration.isPressed), in: shape)
            .overlay(shape.stroke(borderColor, lineWidth: role == .primary ? 0 : 1))
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1.0) : 0.45)
    }

    private var foregroundColor: Color {
        switch role {
        case .primary: BrandTheme.onAccent
        case .secondary: BrandTheme.textPrimary
        case .signal: BrandTheme.signalText
        }
    }

    private func backgroundColor(pressed: Bool) -> Color {
        switch role {
        case .primary: pressed ? BrandTheme.accentHover : BrandTheme.accent
        case .secondary: BrandTheme.surfaceElevated
        case .signal: BrandTheme.signalSoft
        }
    }

    private var borderColor: Color {
        switch role {
        case .primary: .clear
        case .secondary: BrandTheme.border
        case .signal: BrandTheme.signalBorder
        }
    }
}
