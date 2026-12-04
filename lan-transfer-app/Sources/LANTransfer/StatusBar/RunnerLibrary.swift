import AppKit
import CoreGraphics
import Foundation
import LANTransferCore

@MainActor
enum RunnerLibrary {
    private struct CacheKey: Hashable {
        let kind: RunnerKind
        let palette: RunnerPalette
    }

    // Vibrant traditional Chinese paper-cut vermilion crimson — crisp on both Light and Dark macOS menu bars
    static let paperCutRedColor = NSColor(srgbRed: 0.925, green: 0.212, blue: 0.196, alpha: 1.0) // #EC3632
    static let spriteLogicalSize = NSSize(width: 24, height: 18)

    private static let renderScale: CGFloat = 3.0 // 72x54 px offscreen bitmap -> ultra crisp at 1x menu bar & 2.4x preview
    private static var builtInCache: [CacheKey: [NSImage]] = [:]
    private static var customCache: [NSImage]?
    private static var customCacheLoaded = false

    static func frames(
        for kind: RunnerKind,
        palette: RunnerPalette,
        customStore: CustomRunnerStore
    ) -> (frames: [NSImage], resolvedKind: RunnerKind) {
        if kind == .custom {
            if !customCacheLoaded {
                customCache = customStore.loadImages()?.images
                customCacheLoaded = true
            }
            if let custom = customCache, !custom.isEmpty {
                return (custom, .custom)
            }
            return (builtInFrames(for: .rabbit, palette: palette), .rabbit)
        }
        return (builtInFrames(for: kind, palette: palette), kind)
    }

    static func builtInFrames(for kind: RunnerKind, palette: RunnerPalette) -> [NSImage] {
        let key = CacheKey(kind: kind, palette: palette)
        if let cached = builtInCache[key] {
            return cached
        }
        let generated: [NSImage]
        switch kind {
        case .rat:     generated = (0..<5).map { renderRatFrame($0, palette: palette) }
        case .ox:      generated = (0..<5).map { renderOxFrame($0, palette: palette) }
        case .tiger:   generated = (0..<5).map { renderTigerFrame($0, palette: palette) }
        case .rabbit:  generated = (0..<5).map { renderRabbitFrame($0, palette: palette) }
        case .dragon:  generated = (0..<5).map { renderDragonFrame($0, palette: palette) }
        case .snake:   generated = (0..<5).map { renderSnakeFrame($0, palette: palette) }
        case .horse:   generated = (0..<5).map { renderHorseFrame($0, palette: palette) }
        case .goat:    generated = (0..<5).map { renderGoatFrame($0, palette: palette) }
        case .monkey:  generated = (0..<5).map { renderMonkeyFrame($0, palette: palette) }
        case .rooster: generated = (0..<5).map { renderRoosterFrame($0, palette: palette) }
        case .dog:     generated = (0..<5).map { renderDogFrame($0, palette: palette) }
        case .pig:     generated = (0..<5).map { renderPigFrame($0, palette: palette) }
        case .classic: generated = [StatusBarIcon.templateImage()]
        case .custom:  generated = (0..<5).map { renderRabbitFrame($0, palette: palette) }
        }
        builtInCache[key] = generated
        return generated
    }

    static func invalidateCustomCache() {
        customCache = nil
        customCacheLoaded = false
    }

    // MARK: - Offscreen Paper-Cut Renderer (24x18 pt logical, y=0 top, y=18 bottom)

    /// Draws solid silhouette into a fresh transparent RGBA bitmap, then switches blend mode to `.clear`
    /// to carve authentic transparent Chinese paper-cut negative-space cutouts ("千剪不断" connected contours).
    private static func makePaperCutSprite(
        palette: RunnerPalette,
        silhouette: () -> Void,
        cutouts: () -> Void
    ) -> NSImage {
        let pixelWidth = Int(spriteLogicalSize.width * renderScale)
        let pixelHeight = Int(spriteLogicalSize.height * renderScale)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        guard let cg = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return StatusBarIcon.templateImage()
        }

        cg.clear(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))
        cg.setAllowsAntialiasing(true)
        cg.setShouldAntialias(true)
        cg.translateBy(x: 0, y: CGFloat(pixelHeight))
        cg.scaleBy(x: renderScale, y: -renderScale)

        let nsContext = NSGraphicsContext(cgContext: cg, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext

        let fillColor: NSColor = (palette == .paperCutRed) ? paperCutRedColor : .black
        fillColor.setFill()
        fillColor.setStroke()
        cg.setBlendMode(.normal)
        silhouette()

        // Carve crisp transparent negative-space paper-cut patterns
        cg.setBlendMode(.clear)
        NSColor.black.setFill()
        NSColor.black.setStroke()
        cutouts()

        NSGraphicsContext.restoreGraphicsState()

        guard let cgImage = cg.makeImage() else {
            return StatusBarIcon.templateImage()
        }
        let image = NSImage(cgImage: cgImage, size: spriteLogicalSize)
        image.isTemplate = (palette == .monochromeTemplate)
        return image
    }

    // MARK: - Vector Primitives & Traditional Folk Paper-Cut Motifs

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        NSPoint(x: x, y: y)
    }

    private static func fillOval(center: NSPoint, rx: CGFloat, ry: CGFloat, degrees: CGFloat = 0) {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: center.x, yBy: center.y)
        if degrees != 0 { t.rotate(byDegrees: degrees) }
        t.concat()
        NSBezierPath(ovalIn: NSRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func strokeLine(from p1: NSPoint, to p2: NSPoint, width: CGFloat) {
        let path = NSBezierPath()
        path.move(to: p1)
        path.line(to: p2)
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func strokeQuad(from p0: NSPoint, to p2: NSPoint, control c: NSPoint, width: CGFloat) {
        let path = NSBezierPath()
        path.move(to: p0)
        path.curve(
            to: p2,
            controlPoint1: pt(p0.x + (c.x - p0.x) * 0.67, p0.y + (c.y - p0.y) * 0.67),
            controlPoint2: pt(p2.x + (c.x - p2.x) * 0.67, p2.y + (c.y - p2.y) * 0.67)
        )
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func strokeCubic(from p0: NSPoint, to p3: NSPoint, c1: NSPoint, c2: NSPoint, width: CGFloat) {
        let path = NSBezierPath()
        path.move(to: p0)
        path.curve(to: p3, controlPoint1: c1, controlPoint2: c2)
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func fillPolygon(_ points: [NSPoint]) {
        guard let first = points.first, points.count >= 3 else { return }
        let path = NSBezierPath()
        path.move(to: first)
        for p in points.dropFirst() { path.line(to: p) }
        path.close()
        path.fill()
    }

    /// Paper-cut eye cutout
    private static func cutoutEye(at p: NSPoint, r: CGFloat = 0.62) {
        fillOval(center: p, rx: r * 1.12, ry: r * 0.84, degrees: -10)
    }

    /// Traditional Chinese paper-cut crescent moon motif (月牙纹)
    private static func cutoutCrescent(center: NSPoint, width: CGFloat, arch: CGFloat, angle: CGFloat = 0) {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: center.x, yBy: center.y)
        if angle != 0 { t.rotate(byDegrees: angle) }
        t.concat()
        let hw = width * 0.5
        let path = NSBezierPath()
        path.move(to: pt(-hw, 0))
        path.curve(
            to: pt(hw, 0),
            controlPoint1: pt(-hw * 0.45, -arch),
            controlPoint2: pt(hw * 0.45, -arch)
        )
        path.curve(
            to: pt(-hw, 0),
            controlPoint1: pt(hw * 0.4, -arch * 0.26),
            controlPoint2: pt(-hw * 0.4, -arch * 0.26)
        )
        path.close()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Traditional willow-leaf / teardrop paper-cut motif (柳叶纹)
    private static func cutoutLeaf(center: NSPoint, length: CGFloat, width: CGFloat, angle: CGFloat = 0) {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: center.x, yBy: center.y)
        if angle != 0 { t.rotate(byDegrees: angle) }
        t.concat()
        let hl = length * 0.5
        let hw = width * 0.5
        let path = NSBezierPath()
        path.move(to: pt(-hl, 0))
        path.curve(to: pt(hl, 0), controlPoint1: pt(-hl * 0.3, -hw), controlPoint2: pt(hl * 0.3, -hw))
        path.curve(to: pt(-hl, 0), controlPoint1: pt(hl * 0.3, hw), controlPoint2: pt(-hl * 0.3, hw))
        path.close()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Auspicious round punch (如意圆孔)
    private static func cutoutDot(at p: NSPoint, r: CGFloat = 0.56) {
        fillOval(center: p, rx: r, ry: r)
    }

    // MARK: - 1. 子鼠 Rat (scurrying teardrop silhouette, pointed snout, hollowed round ear, curling tail)

    private static func renderRatFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [0.0, -0.8, -0.2, 0.4, 0.2][i]
        let stretch: CGFloat = [0.4, 0.8, 0.1, -0.5, -0.2][i]
        let fPawX: CGFloat = [19.4, 20.4, 18.6, 16.8, 18.0][i]
        let fPawY: CGFloat = [14.8, 13.6, 15.6, 15.7, 15.2][i]
        let bPawX: CGFloat = [7.6, 6.0, 8.2, 10.8, 9.0][i]
        let bPawY: CGFloat = [15.5, 14.3, 15.6, 15.7, 15.6][i]
        let tailWave: CGFloat = [-1.4, -2.2, 0.4, 1.2, -0.5][i]

        let bodyC = pt(11.9, 11.3 + bounce)
        let headC = pt(17.5 + stretch * 0.35, 10.6 + bounce * 0.7)
        let earC = pt(15.6 + stretch * 0.25, 7.6 + bounce * 0.7)

        return makePaperCutSprite(palette: palette) {
            strokeCubic(
                from: pt(7.2, 12.1 + bounce),
                to: pt(1.5, 7.5 + tailWave),
                c1: pt(3.5, 13.1 + bounce),
                c2: pt(1.4, 10.5 + tailWave * 0.5),
                width: 1.25
            )
            fillOval(center: bodyC, rx: 4.9 + stretch * 0.3, ry: 3.35 - stretch * 0.12, degrees: -8)
            fillOval(center: headC, rx: 2.8, ry: 2.2, degrees: 12)
            fillPolygon([
                pt(headC.x + 1.4, headC.y - 1.3),
                pt(headC.x + 4.9, headC.y + 0.5),
                pt(headC.x + 1.4, headC.y + 1.9)
            ])
            fillOval(center: earC, rx: 2.15, ry: 2.25, degrees: -12)
            strokeQuad(from: pt(15.8, 12.8 + bounce), to: pt(fPawX, fPawY), control: pt(17.2, 14.2), width: 1.6)
            strokeQuad(from: pt(9.0, 13.2 + bounce), to: pt(bPawX, bPawY), control: pt(8.0, 14.6), width: 1.8)
        } cutouts: {
            cutoutEye(at: pt(headC.x + 1.4, headC.y - 0.35), r: 0.58)
            cutoutCrescent(center: pt(earC.x + 0.1, earC.y + 0.25), width: 1.9, arch: 1.0, angle: -20)
            cutoutCrescent(center: pt(bodyC.x - 0.5, bodyC.y + 0.35), width: 3.4, arch: 1.5, angle: -12)
            cutoutDot(at: pt(bodyC.x + 1.7, bodyC.y + 0.45), r: 0.55)
        }
    }

    // MARK: - 2. 丑牛 Ox (deep muscular torso, hump, sweeping curved crescent bull horns, heavy trot)

    private static func renderOxFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [0.0, -0.7, 0.2, 0.5, -0.3][i]
        let fLeg1X: CGFloat = [18.6, 19.5, 17.6, 15.4, 17.2][i]
        let fLeg2X: CGFloat = [15.4, 16.4, 18.4, 17.6, 14.8][i]
        let bLeg1X: CGFloat = [5.2, 4.4, 6.8, 9.4, 7.6][i]
        let bLeg2X: CGFloat = [8.6, 9.4, 5.8, 6.6, 9.2][i]
        let tailTipX: CGFloat = [2.2, 1.8, 2.8, 3.5, 2.4][i]

        let bodyC = pt(10.9, 9.7 + bounce)
        let humpC = pt(13.8, 7.6 + bounce)
        let headC = pt(18.5, 9.1 + bounce * 0.8)

        return makePaperCutSprite(palette: palette) {
            // Swinging tufted tail
            strokeQuad(from: pt(5.7, 8.7 + bounce), to: pt(tailTipX, 12.2 + bounce), control: pt(3.2, 9.2 + bounce), width: 1.3)
            fillOval(center: pt(tailTipX, 12.6 + bounce), rx: 1.15, ry: 0.85, degrees: 25)
            // Sturdy 4-leg stride
            strokeLine(from: pt(15.0, 11.4 + bounce), to: pt(fLeg2X, 16.0), width: 1.7)
            strokeLine(from: pt(7.8, 11.4 + bounce), to: pt(bLeg2X, 16.0), width: 1.8)
            strokeLine(from: pt(15.8, 11.2 + bounce), to: pt(fLeg1X, 15.8), width: 1.95)
            strokeLine(from: pt(6.8, 11.2 + bounce), to: pt(bLeg1X, 15.8), width: 2.1)
            // Broad deep torso + muscular shoulder hump
            fillOval(center: bodyC, rx: 5.5, ry: 3.5, degrees: -4)
            fillOval(center: humpC, rx: 3.2, ry: 2.4, degrees: 10)
            // Lowered sturdy bull head & square muzzle
            fillOval(center: headC, rx: 2.7, ry: 2.35, degrees: 22)
            let muzzle = NSRect(x: headC.x + 1.4, y: headC.y - 0.1, width: 2.4, height: 2.3)
            NSBezierPath(roundedRect: muzzle, xRadius: 0.85, yRadius: 0.85).fill()
            // Classic open sweeping upward crescent bull horn (no closed loop)
            strokeCubic(
                from: pt(headC.x - 0.6, headC.y - 1.5),
                to: pt(headC.x + 2.8, max(1.3, headC.y - 5.4)),
                c1: pt(headC.x - 1.8, max(2.2, headC.y - 4.2)),
                c2: pt(headC.x + 0.8, max(1.6, headC.y - 5.2)),
                width: 1.65
            )
            // Shorter second horn curving back-upward cleanly separated
            strokeQuad(
                from: pt(headC.x - 1.5, headC.y - 1.3),
                to: pt(headC.x - 2.9, max(2.0, headC.y - 4.7)),
                control: pt(headC.x - 3.0, headC.y - 2.6),
                width: 1.35
            )
        } cutouts: {
            cutoutEye(at: pt(headC.x + 0.75, headC.y - 0.15), r: 0.6)
            // Strictly interior folk paper-cut motifs ("千剪不断")
            cutoutCrescent(center: pt(bodyC.x - 1.1, bodyC.y + 0.3), width: 3.8, arch: 1.65, angle: -8)
            cutoutLeaf(center: pt(bodyC.x + 2.3, bodyC.y - 0.2), length: 2.4, width: 1.05, angle: 28)
        }
    }

    // MARK: - 3. 寅虎 Tiger (pouncing big cat with connected dorsal contour & crisp carved tiger stripes)

    private static func renderTigerFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [-0.4, -1.2, -0.3, 0.5, 0.2][i]
        let angle: CGFloat = [-10, -2, 9, 4, -6][i]
        let bodyRx: CGFloat = [5.3, 5.7, 5.2, 4.5, 5.0][i]
        let fPaw: NSPoint = [pt(21.4, 12.2), pt(22.4, 10.6), pt(20.4, 15.8), pt(16.6, 15.8), pt(19.6, 14.0)][i]
        let bPaw: NSPoint = [pt(4.8, 15.8), pt(3.0, 12.8), pt(6.0, 14.4), pt(11.6, 15.8), pt(7.4, 15.8)][i]
        let tailTip: NSPoint = [pt(2.0, 5.4), pt(1.5, 6.8), pt(2.6, 3.8), pt(3.6, 4.2), pt(2.2, 4.8)][i]

        let bodyC = pt(11.7, 9.6 + bounce)
        let headC = pt(18.0, 7.6 + bounce * 0.9)

        return makePaperCutSprite(palette: palette) {
            strokeCubic(
                from: pt(bodyC.x - bodyRx + 0.8, bodyC.y - 0.5),
                to: tailTip,
                c1: pt(4.6, 10.2 + bounce),
                c2: pt(4.2, 4.8),
                width: 1.6
            )
            // Fuller muscular tiger torso so carved stripes stay strictly inside silhouette
            fillOval(center: bodyC, rx: bodyRx, ry: 2.9, degrees: angle)
            strokeQuad(from: pt(bodyC.x + 3.2, bodyC.y + 1.1), to: fPaw, control: pt(bodyC.x + 5.8, bodyC.y + 2.8), width: 2.15)
            strokeQuad(from: pt(bodyC.x - 3.3, bodyC.y + 1.1), to: bPaw, control: pt(bodyC.x - 4.6, bodyC.y + 3.2), width: 2.3)
            fillOval(center: headC, rx: 2.85, ry: 2.55, degrees: 6)
            fillOval(center: pt(headC.x + 2.0, headC.y + 0.75), rx: 1.5, ry: 1.2, degrees: 5)
            fillOval(center: pt(headC.x - 1.3, headC.y - 2.1), rx: 1.05, ry: 1.05)
            fillOval(center: pt(headC.x + 0.6, headC.y - 2.1), rx: 1.0, ry: 1.0)
        } cutouts: {
            cutoutEye(at: pt(headC.x + 1.0, headC.y - 0.4), r: 0.65)
            // 3 crisp interior willow-leaf tiger stripes (connected red ridge above & belly below)
            cutoutLeaf(center: pt(bodyC.x - 2.2, bodyC.y - 0.1), length: 2.8, width: 0.95, angle: 78 + angle)
            cutoutLeaf(center: pt(bodyC.x + 0.0, bodyC.y - 0.1), length: 3.1, width: 1.0, angle: 82 + angle)
            cutoutLeaf(center: pt(bodyC.x + 2.1, bodyC.y - 0.1), length: 2.7, width: 0.95, angle: 86 + angle)
        }
    }

    // MARK: - 4. 卯兔 Rabbit (DEFAULT: tall twin ears, cotton tail, crescent paper-cut flank, springy leap)

    private struct RabbitPose {
        let bodyCenter: NSPoint
        let bodyRx: CGFloat
        let bodyRy: CGFloat
        let bodyAngle: CGFloat
        let headCenter: NSPoint
        let ear1Tip: NSPoint
        let ear2Tip: NSPoint
        let tailCenter: NSPoint
        let frontKnee: NSPoint
        let frontPaw: NSPoint
        let backHaunch: NSPoint
        let backFoot: NSPoint
    }

    private static let rabbitPoses: [RabbitPose] = [
        RabbitPose(
            bodyCenter: NSPoint(x: 11.4, y: 9.8), bodyRx: 4.8, bodyRy: 3.0, bodyAngle: -15,
            headCenter: NSPoint(x: 17.0, y: 7.4),
            ear1Tip: NSPoint(x: 12.8, y: 1.9), ear2Tip: NSPoint(x: 15.2, y: 1.6),
            tailCenter: NSPoint(x: 6.1, y: 10.6),
            frontKnee: NSPoint(x: 17.2, y: 10.8), frontPaw: NSPoint(x: 19.9, y: 11.6),
            backHaunch: NSPoint(x: 8.1, y: 11.9), backFoot: NSPoint(x: 3.6, y: 15.6)
        ),
        RabbitPose(
            bodyCenter: NSPoint(x: 11.7, y: 8.6), bodyRx: 5.2, bodyRy: 2.75, bodyAngle: -3,
            headCenter: NSPoint(x: 17.6, y: 7.2),
            ear1Tip: NSPoint(x: 12.2, y: 3.0), ear2Tip: NSPoint(x: 14.6, y: 2.2),
            tailCenter: NSPoint(x: 5.8, y: 8.2),
            frontKnee: NSPoint(x: 18.8, y: 9.8), frontPaw: NSPoint(x: 21.8, y: 10.6),
            backHaunch: NSPoint(x: 6.8, y: 10.2), backFoot: NSPoint(x: 2.4, y: 12.5)
        ),
        RabbitPose(
            bodyCenter: NSPoint(x: 11.3, y: 9.4), bodyRx: 4.9, bodyRy: 2.95, bodyAngle: 12,
            headCenter: NSPoint(x: 17.1, y: 8.7),
            ear1Tip: NSPoint(x: 12.8, y: 2.9), ear2Tip: NSPoint(x: 15.3, y: 2.4),
            tailCenter: NSPoint(x: 5.7, y: 8.1),
            frontKnee: NSPoint(x: 17.6, y: 12.2), frontPaw: NSPoint(x: 20.1, y: 15.6),
            backHaunch: NSPoint(x: 7.7, y: 11.3), backFoot: NSPoint(x: 5.1, y: 13.8)
        ),
        RabbitPose(
            bodyCenter: NSPoint(x: 11.0, y: 10.9), bodyRx: 4.4, bodyRy: 3.35, bodyAngle: 6,
            headCenter: NSPoint(x: 16.3, y: 9.0),
            ear1Tip: NSPoint(x: 13.6, y: 2.4), ear2Tip: NSPoint(x: 16.0, y: 2.2),
            tailCenter: NSPoint(x: 6.0, y: 11.3),
            frontKnee: NSPoint(x: 16.1, y: 13.0), frontPaw: NSPoint(x: 17.3, y: 15.8),
            backHaunch: NSPoint(x: 8.8, y: 13.2), backFoot: NSPoint(x: 12.2, y: 15.8)
        ),
        RabbitPose(
            bodyCenter: NSPoint(x: 11.1, y: 10.4), bodyRx: 4.6, bodyRy: 3.15, bodyAngle: -10,
            headCenter: NSPoint(x: 16.5, y: 7.9),
            ear1Tip: NSPoint(x: 13.0, y: 2.0), ear2Tip: NSPoint(x: 15.4, y: 1.8),
            tailCenter: NSPoint(x: 5.9, y: 11.1),
            frontKnee: NSPoint(x: 16.8, y: 11.5), frontPaw: NSPoint(x: 19.2, y: 13.6),
            backHaunch: NSPoint(x: 8.2, y: 13.0), backFoot: NSPoint(x: 6.8, y: 15.8)
        )
    ]

    private static func renderRabbitFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let p = rabbitPoses[index % rabbitPoses.count]
        return makePaperCutSprite(palette: palette) {
            fillOval(center: p.tailCenter, rx: 1.8, ry: 1.8)
            fillOval(center: p.bodyCenter, rx: p.bodyRx, ry: p.bodyRy, degrees: p.bodyAngle)
            fillOval(center: p.backHaunch, rx: 2.25, ry: 1.9)
            strokeQuad(
                from: p.backHaunch,
                to: p.backFoot,
                control: pt((p.backHaunch.x + p.backFoot.x) * 0.5, max(p.backHaunch.y, p.backFoot.y) + 0.8),
                width: 2.25
            )
            strokeLine(from: p.backFoot, to: pt(p.backFoot.x + 1.6, p.backFoot.y), width: 1.8)
            strokeQuad(from: pt(p.headCenter.x - 1.4, p.headCenter.y + 1.9), to: p.frontPaw, control: p.frontKnee, width: 1.9)
            fillOval(center: p.headCenter, rx: 2.75, ry: 2.3, degrees: 8)
            fillOval(center: pt(p.headCenter.x + 2.3, p.headCenter.y + 0.3), rx: 1.05, ry: 0.95)
            let earBase1 = pt(p.headCenter.x - 1.1, p.headCenter.y - 1.4)
            let earBase2 = pt(p.headCenter.x + 0.2, p.headCenter.y - 1.6)
            strokeQuad(
                from: earBase1,
                to: p.ear1Tip,
                control: pt((earBase1.x + p.ear1Tip.x) * 0.5 - 0.5, (earBase1.y + p.ear1Tip.y) * 0.5 - 0.7),
                width: 1.95
            )
            strokeQuad(
                from: earBase2,
                to: p.ear2Tip,
                control: pt((earBase2.x + p.ear2Tip.x) * 0.5 + 0.2, (earBase2.y + p.ear2Tip.y) * 0.5 - 0.6),
                width: 1.8
            )
        } cutouts: {
            cutoutEye(at: pt(p.headCenter.x + 1.0, p.headCenter.y - 0.3), r: 0.65)
            cutoutCrescent(center: pt(p.bodyCenter.x - 0.4, p.bodyCenter.y + 0.05), width: 3.5, arch: 1.45, angle: p.bodyAngle - 6)
            cutoutDot(at: pt(p.bodyCenter.x + 1.6, p.bodyCenter.y - 0.2), r: 0.54)
        }
    }

    // MARK: - 5. 辰龙 Dragon (majestic undulating Chinese imperial dragon, forked antlers, flowing mane & flame tail)

    private static func renderDragonFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let phase = CGFloat(index % 5) * (2.0 * .pi / 5.0)
        func waveY(_ x: CGFloat) -> CGFloat {
            10.2 + sin((x * 0.40) - phase) * 2.25
        }
        let headX: CGFloat = 18.2
        let headY = 6.2 + sin(phase) * 0.95

        return makePaperCutSprite(palette: palette) {
            // Smooth continuous imperial dragon body sweeping up to the elevated head
            let xs: [CGFloat] = stride(from: 2.6, through: 16.6, by: 0.8).map { $0 }
            for idx in 0..<(xs.count - 1) {
                let x0 = xs[idx], x1 = xs[idx + 1]
                let t = CGFloat(idx) / CGFloat(xs.count - 1)
                let thickness = 2.0 + sin(t * .pi * 0.85 + 0.18) * 1.95
                let y0 = idx >= xs.count - 4 ? (waveY(x0) * 0.45 + (headY + 2.2) * 0.55) : waveY(x0)
                let y1 = idx + 1 >= xs.count - 3 ? (headY + 1.4) : waveY(x1)
                strokeLine(from: pt(x0, y0), to: pt(x1, y1), width: thickness)
            }
            // Flowing curved dorsal flame fins (sweeping backward, not spiky)
            for sx in [6.4, 10.2, 13.8] as [CGFloat] {
                let sy = waveY(sx)
                strokeQuad(from: pt(sx + 0.4, sy - 1.2), to: pt(sx - 1.5, sy - 3.3), control: pt(sx - 0.1, sy - 2.9), width: 1.35)
            }
            // Flaring auspicious flame tail at left
            let tailY = waveY(2.6)
            strokeQuad(from: pt(3.2, tailY), to: pt(0.9, tailY - 2.8), control: pt(1.5, tailY - 0.6), width: 1.55)
            strokeQuad(from: pt(3.2, tailY), to: pt(0.8, tailY + 2.1), control: pt(1.5, tailY + 1.5), width: 1.35)

            // Imperial dragon claws reaching downward
            let c1y = waveY(13.6)
            strokeQuad(from: pt(13.8, c1y + 1.1), to: pt(16.0, min(16.2, c1y + 3.6)), control: pt(15.2, c1y + 2.4), width: 1.35)
            let c2y = waveY(7.8)
            strokeQuad(from: pt(7.8, c2y + 1.1), to: pt(6.2, min(16.2, c2y + 3.5)), control: pt(6.6, c2y + 2.6), width: 1.35)

            // Proud raised Chinese dragon head + fierce open jaws + flowing beard + branched deer antlers
            fillOval(center: pt(headX, headY), rx: 2.75, ry: 2.2, degrees: -8)
            // Upper snout
            fillPolygon([
                pt(headX + 1.2, headY - 1.4),
                pt(headX + 4.9, headY - 0.6),
                pt(headX + 4.2, headY + 0.4),
                pt(headX + 1.2, headY + 0.5)
            ])
            // Lower jaw (slightly open mouth silhouette!)
            fillPolygon([
                pt(headX + 1.3, headY + 0.8),
                pt(headX + 4.1, headY + 1.3),
                pt(headX + 3.2, headY + 2.2),
                pt(headX + 0.9, headY + 1.9)
            ])
            // Branched deer-like imperial antlers sweeping up and back
            strokeQuad(
                from: pt(headX - 0.6, headY - 1.5),
                to: pt(headX - 4.0, max(1.1, headY - 4.6)),
                control: pt(headX - 1.8, max(1.2, headY - 4.0)),
                width: 1.35
            )
            strokeLine(
                from: pt(headX - 2.1, max(1.8, headY - 3.2)),
                to: pt(headX - 1.0, max(1.0, headY - 4.7)),
                width: 1.1
            )
            // Flowing dragon mane & whisker streaming back
            strokeQuad(
                from: pt(headX - 1.5, headY + 0.3),
                to: pt(headX - 4.2, headY + 2.5),
                control: pt(headX - 3.2, headY + 0.6),
                width: 1.3
            )
        } cutouts: {
            cutoutEye(at: pt(headX + 0.85, headY - 0.5), r: 0.62)
            // Refined interior scale crescents strictly inside the thick dragon body
            for cx in [7.4, 11.2] as [CGFloat] {
                cutoutLeaf(center: pt(cx, waveY(cx)), length: 1.9, width: 0.85, angle: 12)
            }
        }
    }

    // MARK: - 6. 巳蛇 Snake (pure sleek sinusoidal slithering S-body, raised poised head & flicking tongue)

    private static func renderSnakeFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let phase = CGFloat(index % 5) * (2.0 * .pi / 5.0)
        func snakeY(_ x: CGFloat) -> CGFloat {
            10.3 + sin((x * 0.48) - phase) * 2.95
        }
        let headX: CGFloat = 18.4
        let headY = 7.2 + sin(phase) * 1.05
        let tongueOut = (index % 5 == 1 || index % 5 == 2)

        return makePaperCutSprite(palette: palette) {
            let xs: [CGFloat] = stride(from: 2.0, through: 17.8, by: 0.85).map { $0 }
            for idx in 0..<(xs.count - 1) {
                let x0 = xs[idx], x1 = xs[idx + 1]
                let t = CGFloat(idx) / CGFloat(xs.count - 1)
                let thickness = 1.45 + pow(sin(t * .pi * 0.90 + 0.14), 0.72) * 2.55
                let y0 = idx >= xs.count - 3 ? (snakeY(x0) * 0.4 + headY * 0.6) : snakeY(x0)
                let y1 = idx + 1 >= xs.count - 2 ? headY + 0.7 : snakeY(x1)
                strokeLine(from: pt(x0, y0), to: pt(x1, y1), width: thickness)
            }
            let tY = snakeY(2.0)
            strokeQuad(from: pt(2.2, tY), to: pt(1.3, tY - 2.6), control: pt(0.9, tY - 1.1), width: 1.15)

            fillOval(center: pt(headX + 0.5, headY), rx: 2.75, ry: 1.85, degrees: -6)
            let tongueEnd = tongueOut ? headX + 5.1 : headX + 4.0
            strokeLine(from: pt(headX + 2.8, headY + 0.15), to: pt(tongueEnd - 0.8, headY + 0.1), width: 0.85)
            strokeLine(from: pt(tongueEnd - 0.8, headY + 0.1), to: pt(tongueEnd, headY - 0.8), width: 0.75)
            strokeLine(from: pt(tongueEnd - 0.8, headY + 0.1), to: pt(tongueEnd, headY + 0.9), width: 0.75)
        } cutouts: {
            cutoutEye(at: pt(headX + 1.0, headY - 0.35), r: 0.58)
            // Slimmer interior diamond/leaf scale cutouts keeping snake body 100% continuous
            for cx in [7.2, 11.4, 14.8] as [CGFloat] {
                cutoutLeaf(center: pt(cx, snakeY(cx)), length: 1.85, width: 0.82, angle: 12)
            }
        }
    }

    // MARK: - 7. 午马 Horse (regal tall arched neck, sleek equine muzzle, streaming mane & flying gallop)

    private static func renderHorseFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [-0.5, -1.3, -0.3, 0.5, 0.0][i]
        let bodyAngle: CGFloat = [-9, -2, 7, 2, -5][i]
        let fHoof1: NSPoint = [pt(21.2, 12.2), pt(22.2, 10.6), pt(19.4, 16.0), pt(15.2, 16.0), pt(18.8, 14.2)][i]
        let fHoof2: NSPoint = [pt(17.4, 14.8), pt(19.0, 13.0), pt(16.4, 15.8), pt(17.8, 15.6), pt(15.8, 15.8)][i]
        let bHoof1: NSPoint = [pt(4.6, 15.8), pt(2.8, 13.0), pt(6.2, 14.6), pt(11.4, 16.0), pt(7.2, 16.0)][i]
        let bHoof2: NSPoint = [pt(7.8, 15.8), pt(5.4, 14.4), pt(9.0, 15.8), pt(8.4, 15.8), pt(10.0, 15.6)][i]
        let tailWave: CGFloat = [-0.6, -1.5, 0.8, 0.4, -0.2][i]

        let bodyC = pt(11.0, 10.2 + bounce)
        let neckTop = pt(17.2, 4.7 + bounce * 0.75)

        return makePaperCutSprite(palette: palette) {
            // Grand billowing streaming horse tail (two lush arcs)
            strokeCubic(
                from: pt(6.4, 9.6 + bounce),
                to: pt(1.2, 12.2 + tailWave),
                c1: pt(3.2, 6.8 + bounce),
                c2: pt(1.4, 8.6 + tailWave),
                width: 2.3
            )
            strokeQuad(
                from: pt(6.0, 9.8 + bounce),
                to: pt(2.2, 13.6 + tailWave),
                control: pt(3.2, 10.6 + bounce),
                width: 1.45
            )
            // Long slender galloping legs
            strokeQuad(from: pt(14.5, 11.4 + bounce), to: fHoof2, control: pt(16.4, 13.4), width: 1.4)
            strokeQuad(from: pt(8.0, 11.4 + bounce), to: bHoof2, control: pt(7.4, 13.8), width: 1.5)
            strokeQuad(from: pt(15.0, 11.2 + bounce), to: fHoof1, control: pt(18.0, 12.2), width: 1.75)
            strokeQuad(from: pt(7.2, 11.2 + bounce), to: bHoof1, control: pt(5.8, 13.6), width: 1.9)

            // Sleek muscular horse barrel torso
            fillOval(center: bodyC, rx: 4.95, ry: 2.75, degrees: bodyAngle)
            // Tall proud curved equine neck
            strokeQuad(from: pt(14.4, 9.6 + bounce), to: neckTop, control: pt(15.3, 6.4 + bounce), width: 3.1)
            // Flowing serrated paper-cut mane streaming backward from crest
            strokeQuad(from: pt(16.0, 5.2 + bounce), to: pt(12.2, 4.4 + bounce), control: pt(14.2, 3.8 + bounce), width: 1.5)
            strokeQuad(from: pt(15.2, 6.8 + bounce), to: pt(11.6, 6.6 + bounce), control: pt(13.4, 5.8 + bounce), width: 1.45)

            // Unmistakable long sloped horse head & straight equine muzzle
            fillPolygon([
                pt(neckTop.x - 0.8, neckTop.y - 1.1),
                pt(neckTop.x + 1.4, neckTop.y - 1.0),
                pt(neckTop.x + 5.1, neckTop.y + 1.8),
                pt(neckTop.x + 4.0, neckTop.y + 3.0),
                pt(neckTop.x + 0.4, neckTop.y + 1.5)
            ])
            // Crisp pointed equine ears
            fillPolygon([
                pt(neckTop.x - 0.5, neckTop.y - 0.8),
                pt(neckTop.x + 0.4, max(0.8, neckTop.y - 3.2)),
                pt(neckTop.x + 1.4, neckTop.y - 0.7)
            ])
        } cutouts: {
            cutoutEye(at: pt(neckTop.x + 1.7, neckTop.y + 0.25), r: 0.56)
            cutoutCrescent(center: pt(bodyC.x - 0.4, bodyC.y + 0.1), width: 3.7, arch: 1.45, angle: bodyAngle - 5)
            cutoutDot(at: pt(bodyC.x + 1.7, bodyC.y - 0.1), r: 0.52)
        }
    }

    // MARK: - 8. 未羊 Goat (sweeping spiral ram horns, goatee beard, woolly cloud back, lively prance)

    private static func renderGoatFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [-0.4, -1.5, -0.4, 0.5, 0.0][i]
        let fHoof: NSPoint = [pt(19.0, 14.0), pt(20.2, 12.2), pt(18.0, 15.8), pt(15.8, 15.8), pt(17.6, 14.8)][i]
        let bHoof: NSPoint = [pt(5.8, 15.6), pt(4.4, 13.2), pt(7.0, 15.0), pt(10.0, 15.8), pt(8.0, 15.8)][i]

        let bodyC = pt(10.6, 10.4 + bounce)
        let headC = pt(17.9, 7.2 + bounce * 0.85)

        return makePaperCutSprite(palette: palette) {
            // Short pert upturned tail
            strokeQuad(from: pt(5.9, 9.6 + bounce), to: pt(3.9, 7.2 + bounce), control: pt(4.5, 9.0 + bounce), width: 1.7)
            // Clearly separated prancing legs
            strokeQuad(from: pt(14.0, 11.8 + bounce), to: fHoof, control: pt(16.4, 13.4), width: 1.75)
            strokeQuad(from: pt(7.6, 11.8 + bounce), to: bHoof, control: pt(6.5, 13.8), width: 1.85)
            strokeLine(from: pt(13.2, 12.1 + bounce), to: pt(fHoof.x - 2.4, 15.8), width: 1.4)
            strokeLine(from: pt(8.8, 12.1 + bounce), to: pt(bHoof.x + 2.3, 15.8), width: 1.5)
            // Rounded woolly folk-cloud torso
            fillOval(center: bodyC, rx: 4.8, ry: 3.1, degrees: -3)
            fillOval(center: pt(bodyC.x - 2.0, bodyC.y - 2.1), rx: 1.85, ry: 1.35)
            fillOval(center: pt(bodyC.x + 0.6, bodyC.y - 2.2), rx: 1.9, ry: 1.35)
            // Upright neck + crisp goat head + pointed goatee beard
            strokeLine(from: pt(14.3, 9.6 + bounce), to: pt(headC.x - 1.1, headC.y + 0.9), width: 2.6)
            fillOval(center: headC, rx: 2.55, ry: 1.75, degrees: 16)
            fillPolygon([
                pt(headC.x + 1.0, headC.y + 1.2),
                pt(headC.x + 2.1, headC.y + 4.1),
                pt(headC.x + 2.7, headC.y + 0.9)
            ])
            // Prominent backward-curling spiral ram horn arcing cleanly over neck
            strokeCubic(
                from: pt(headC.x - 0.8, headC.y - 1.2),
                to: pt(headC.x - 4.7, headC.y - 1.5),
                c1: pt(headC.x - 1.1, max(1.0, headC.y - 4.7)),
                c2: pt(headC.x - 4.8, max(1.2, headC.y - 4.4)),
                width: 1.65
            )
        } cutouts: {
            cutoutEye(at: pt(headC.x + 0.85, headC.y - 0.25), r: 0.58)
            cutoutCrescent(center: pt(bodyC.x - 0.5, bodyC.y + 0.15), width: 3.5, arch: 1.5, angle: -8)
            cutoutDot(at: pt(bodyC.x + 1.5, bodyC.y + 0.1), r: 0.56)
        }
    }

    // MARK: - 9. 申猴 Monkey (agile bounding body, fuller connected torso + dramatic overhead spiral tail)

    private static func renderMonkeyFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [-0.5, -1.5, -0.4, 0.5, 0.0][i]
        let fHand: NSPoint = [pt(20.8, 12.0), pt(22.0, 9.8), pt(19.6, 15.6), pt(16.4, 15.6), pt(19.0, 13.8)][i]
        let bFoot: NSPoint = [pt(6.2, 15.6), pt(4.4, 12.6), pt(7.6, 14.4), pt(11.4, 15.8), pt(8.6, 15.8)][i]
        let tailCurlX: CGFloat = [5.2, 4.4, 6.2, 6.8, 5.6][i]

        let bodyC = pt(12.2, 10.6 + bounce)
        let headC = pt(17.3, 7.6 + bounce * 0.85)

        return makePaperCutSprite(palette: palette) {
            // Iconic high overhead spiral tail
            strokeCubic(
                from: pt(8.2, 10.4 + bounce),
                to: pt(tailCurlX + 2.2, 3.0 + bounce * 0.4),
                c1: pt(2.6, 10.2 + bounce),
                c2: pt(2.0, 2.2 + bounce * 0.4),
                width: 1.6
            )
            strokeQuad(
                from: pt(tailCurlX + 2.2, 3.0 + bounce * 0.4),
                to: pt(tailCurlX + 0.6, 5.4 + bounce * 0.4),
                control: pt(tailCurlX + 3.2, 4.9 + bounce * 0.4),
                width: 1.45
            )
            // Fuller connected agile monkey torso
            fillOval(center: bodyC, rx: 4.25, ry: 2.7, degrees: -20)
            strokeQuad(from: pt(15.2, 10.0 + bounce), to: fHand, control: pt(18.2, 11.4 + bounce), width: 1.8)
            strokeQuad(from: pt(9.4, 12.0 + bounce), to: bFoot, control: pt(7.4, 13.6 + bounce), width: 1.95)
            // Round expressive monkey head, projecting cheek snout, and prominent round ear
            fillOval(center: headC, rx: 2.6, ry: 2.45)
            fillOval(center: pt(headC.x + 1.95, headC.y + 0.7), rx: 1.35, ry: 1.15)
            fillOval(center: pt(headC.x - 2.15, headC.y - 0.1), rx: 1.15, ry: 1.2)
        } cutouts: {
            cutoutEye(at: pt(headC.x + 0.85, headC.y - 0.45), r: 0.62)
            // Compact interior crescent safely inside torso (zero edge break!)
            cutoutCrescent(center: pt(bodyC.x - 0.1, bodyC.y + 0.1), width: 2.75, arch: 1.1, angle: -22)
            cutoutDot(at: pt(bodyC.x + 1.4, bodyC.y - 0.55), r: 0.48)
        }
    }

    // MARK: - 10. 酉鸡 Rooster (proud strut, serrated 3-point comb, grand fanned tail plumes & wing slits)

    private static func renderRoosterFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bob: CGFloat = [0.0, -0.8, -0.2, 0.5, -0.4][i]
        let leg1X: CGFloat = [14.8, 16.4, 13.8, 11.6, 13.2][i]
        let leg1Y: CGFloat = [15.8, 14.0, 15.8, 15.8, 14.6][i]
        let leg2X: CGFloat = [11.2, 11.6, 13.4, 15.4, 13.8][i]
        let leg2Y: CGFloat = [15.8, 15.8, 14.2, 15.8, 15.8][i]
        let tailLift: CGFloat = [0.0, -1.0, 0.3, 0.7, -0.5][i]

        let bodyC = pt(12.2, 10.6 + bob)
        let headC = pt(17.6, 6.2 + bob)

        return makePaperCutSprite(palette: palette) {
            strokeQuad(from: pt(8.6, 9.6 + bob), to: pt(2.2, 3.0 + tailLift), control: pt(5.6, 3.2 + tailLift), width: 2.05)
            strokeQuad(from: pt(8.4, 10.4 + bob), to: pt(1.4, 6.4 + tailLift), control: pt(4.6, 5.8 + tailLift), width: 1.95)
            strokeQuad(from: pt(8.6, 11.2 + bob), to: pt(2.6, 9.8 + tailLift), control: pt(5.0, 9.2 + tailLift), width: 1.75)

            strokeLine(from: pt(12.6, 12.8 + bob), to: pt(leg2X, leg2Y), width: 1.45)
            strokeLine(from: pt(leg2X - 0.8, leg2Y), to: pt(leg2X + 1.5, leg2Y), width: 1.2)
            strokeLine(from: pt(13.6, 12.8 + bob), to: pt(leg1X, leg1Y), width: 1.55)
            strokeLine(from: pt(leg1X - 0.8, leg1Y), to: pt(leg1X + 1.6, leg1Y), width: 1.25)

            fillOval(center: bodyC, rx: 4.55, ry: 3.35, degrees: -18)
            strokeQuad(from: pt(15.0, 9.4 + bob), to: headC, control: pt(16.8, 8.4 + bob), width: 3.1)
            fillOval(center: headC, rx: 2.15, ry: 2.0)

            fillPolygon([
                pt(headC.x - 1.8, headC.y - 1.2),
                pt(headC.x - 2.0, max(1.1, headC.y - 4.0)),
                pt(headC.x - 0.7, headC.y - 2.3),
                pt(headC.x + 0.1, max(0.9, headC.y - 4.3)),
                pt(headC.x + 0.9, headC.y - 2.3),
                pt(headC.x + 1.8, max(1.3, headC.y - 3.6)),
                pt(headC.x + 1.6, headC.y - 1.0)
            ])
            fillPolygon([
                pt(headC.x + 1.6, headC.y - 0.7),
                pt(headC.x + 4.4, headC.y + 0.2),
                pt(headC.x + 1.5, headC.y + 1.0)
            ])
            fillOval(center: pt(headC.x + 1.6, headC.y + 2.0), rx: 0.95, ry: 1.15)
        } cutouts: {
            cutoutEye(at: pt(headC.x + 0.65, headC.y - 0.25), r: 0.6)
            cutoutCrescent(center: pt(bodyC.x - 0.4, bodyC.y - 0.15), width: 3.9, arch: 1.45, angle: -22)
            cutoutLeaf(center: pt(bodyC.x + 0.6, bodyC.y + 1.05), length: 2.7, width: 1.0, angle: -18)
        }
    }

    // MARK: - 11. 戌狗 Dog (bounding pup with snout, fuller floppy ear, upbeat tail & connected neck)

    private static func renderDogFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [-0.3, -1.2, -0.3, 0.5, 0.1][i]
        let angle: CGFloat = [-9, -2, 8, 3, -6][i]
        let earDrop: CGFloat = [0.0, -0.7, 0.4, 0.8, 0.2][i]
        let fPaw: NSPoint = [pt(20.2, 13.0), pt(21.4, 11.2), pt(19.6, 15.7), pt(16.2, 15.7), pt(18.8, 14.3)][i]
        let bPaw: NSPoint = [pt(5.2, 15.7), pt(3.6, 13.2), pt(6.2, 14.4), pt(11.4, 15.7), pt(7.6, 15.7)][i]
        let tailTip: NSPoint = [pt(3.4, 6.0), pt(2.9, 5.1), pt(3.9, 4.8), pt(4.6, 6.4), pt(3.8, 5.6)][i]

        let bodyC = pt(11.2, 10.2 + bounce)
        let headC = pt(16.9, 7.3 + bounce * 0.9)

        return makePaperCutSprite(palette: palette) {
            strokeQuad(
                from: pt(bodyC.x - 4.4, bodyC.y - 0.8),
                to: tailTip,
                control: pt(bodyC.x - 5.5, bodyC.y - 3.0),
                width: 1.85
            )
            fillOval(center: bodyC, rx: 4.95, ry: 2.85, degrees: angle)
            // Solid neck bridge connecting chest & head cleanly
            strokeLine(from: pt(bodyC.x + 3.0, bodyC.y - 0.6), to: pt(headC.x - 0.8, headC.y + 1.0), width: 3.1)
            strokeLine(from: pt(bodyC.x + 2.9, bodyC.y + 1.0), to: fPaw, width: 2.05)
            strokeLine(from: pt(bodyC.x - 3.1, bodyC.y + 1.0), to: bPaw, width: 2.15)
            fillOval(center: headC, rx: 2.6, ry: 2.35)
            fillOval(center: pt(headC.x + 2.6, headC.y + 0.4), rx: 2.05, ry: 1.35, degrees: 5)
            // Bouncing fuller floppy ear
            strokeQuad(
                from: pt(headC.x - 0.7, headC.y - 1.4),
                to: pt(headC.x - 3.0, headC.y + 1.8 + earDrop),
                control: pt(headC.x - 2.7, headC.y - 0.6 + earDrop * 0.5),
                width: 2.15
            )
        } cutouts: {
            cutoutEye(at: pt(headC.x + 0.9, headC.y - 0.45), r: 0.62)
            // Strictly interior flank crescent + auspicious chest dot (neck remains solid & unbroken!)
            cutoutCrescent(center: pt(bodyC.x - 0.8, bodyC.y + 0.1), width: 3.4, arch: 1.45, angle: angle - 6)
            cutoutDot(at: pt(bodyC.x + 1.7, bodyC.y + 0.0), r: 0.55)
        }
    }

    // MARK: - 12. 亥猪 Pig (plump folk-art 福猪, flat snout, big ear, curly spiral tail, centered belly motif)

    private static func renderPigFrame(_ index: Int, palette: RunnerPalette) -> NSImage {
        let i = index % 5
        let bounce: CGFloat = [0.0, -0.9, -0.2, 0.5, -0.4][i]
        let fLeg1X: CGFloat = [17.2, 18.2, 16.4, 14.6, 16.0][i]
        let fLeg2X: CGFloat = [14.4, 15.2, 17.0, 16.6, 14.2][i]
        let bLeg1X: CGFloat = [6.4, 5.4, 7.2, 9.2, 7.8][i]
        let bLeg2X: CGFloat = [9.2, 9.8, 6.4, 6.8, 9.6][i]

        let bodyC = pt(11.7, 9.9 + bounce)
        let headC = pt(17.9, 9.3 + bounce * 0.9)

        return makePaperCutSprite(palette: palette) {
            // Crisp curly spiral pig tail clearly visible behind rump
            strokeCubic(
                from: pt(5.9, 9.3 + bounce),
                to: pt(2.6, 7.4 + bounce),
                c1: pt(2.6, 10.2 + bounce),
                c2: pt(1.2, 6.8 + bounce),
                width: 1.35
            )
            strokeQuad(
                from: pt(2.6, 7.4 + bounce),
                to: pt(3.9, 8.9 + bounce),
                control: pt(4.1, 7.2 + bounce),
                width: 1.2
            )
            strokeLine(from: pt(14.8, 12.4 + bounce), to: pt(fLeg2X, 15.8), width: 1.7)
            strokeLine(from: pt(8.4, 12.4 + bounce), to: pt(bLeg2X, 15.8), width: 1.75)
            strokeLine(from: pt(15.6, 12.2 + bounce), to: pt(fLeg1X, 15.6), width: 1.95)
            strokeLine(from: pt(7.6, 12.2 + bounce), to: pt(bLeg1X, 15.6), width: 2.0)

            fillOval(center: bodyC, rx: 6.0, ry: 4.1, degrees: -2)
            fillOval(center: headC, rx: 3.0, ry: 2.75, degrees: 4)
            let snoutRect = NSRect(x: headC.x + 2.2, y: headC.y - 0.9, width: 2.4, height: 2.3)
            NSBezierPath(roundedRect: snoutRect, xRadius: 0.75, yRadius: 0.75).fill()
            // Distinct big forward-leaning pig ear set slightly back from eye
            fillPolygon([
                pt(headC.x - 1.9, headC.y - 1.9),
                pt(headC.x + 0.1, headC.y - 4.9),
                pt(headC.x + 1.3, headC.y - 1.9)
            ])
        } cutouts: {
            cutoutEye(at: pt(headC.x + 1.1, headC.y - 0.45), r: 0.62)
            // Centered auspicious folk paper-cut crescent + blossom dots cleanly inside the plump belly
            cutoutCrescent(center: pt(bodyC.x - 0.6, bodyC.y + 0.6), width: 4.3, arch: 1.85, angle: -5)
            cutoutDot(at: pt(bodyC.x - 0.6, bodyC.y - 0.75), r: 0.62)
            cutoutDot(at: pt(bodyC.x + 2.1, bodyC.y + 0.2), r: 0.58)
        }
    }
}
