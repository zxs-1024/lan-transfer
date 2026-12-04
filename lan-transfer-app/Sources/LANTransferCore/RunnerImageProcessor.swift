import AppKit
import CoreGraphics
import Foundation
import ImageIO

public struct CustomRunnerMetadata: Codable, Equatable, Sendable {
    public let frameCount: Int
    public let useTemplate: Bool
    public let hasOriginalAlpha: Bool
    public let updatedAt: Date

    public init(frameCount: Int, useTemplate: Bool, hasOriginalAlpha: Bool, updatedAt: Date = Date()) {
        self.frameCount = frameCount
        self.useTemplate = useTemplate
        self.hasOriginalAlpha = hasOriginalAlpha
        self.updatedAt = updatedAt
    }
}

public enum CustomRunnerImportError: Error, Equatable, Sendable {
    case noValidImages
    case ioFailed
}

public enum RunnerImageProcessor {
    public static let maxFrames = 24
    public static let targetHeightPx = 36   // 18 pt @2x
    public static let maxWidthPx = 56       // 28 pt @2x

    public static func decodeFrames(from urls: [URL]) throws -> (frames: [CGImage], hasAlpha: Bool) {
        let sortedURLs = urls.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }

        var rawFrames: [CGImage] = []
        for url in sortedURLs {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { continue }
            let count = CGImageSourceGetCount(source)
            guard count > 0 else { continue }

            if count > 1 {
                let composited = compositeAnimatedFrames(from: source, count: count)
                let indices = sampledIndices(total: composited.count, limit: maxFrames)
                for idx in indices {
                    rawFrames.append(composited[idx])
                    if rawFrames.count >= maxFrames { break }
                }
            } else if let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                rawFrames.append(cg)
            }
            if rawFrames.count >= maxFrames { break }
        }

        guard !rawFrames.isEmpty else {
            throw CustomRunnerImportError.noValidImages
        }

        var normalized: [CGImage] = []
        var anyAlpha = false
        for frame in rawFrames {
            if inspectHasTransparency(frame) {
                anyAlpha = true
            }
            if let scaled = normalizeFrame(frame) {
                normalized.append(scaled)
            }
        }

        guard !normalized.isEmpty else {
            throw CustomRunnerImportError.noValidImages
        }
        return (normalized, anyAlpha)
    }

    public static func inspectHasTransparency(_ cgImage: CGImage) -> Bool {
        let alphaInfo = cgImage.alphaInfo
        if alphaInfo == .none || alphaInfo == .noneSkipFirst || alphaInfo == .noneSkipLast {
            return false
        }
        guard let rgba = rgbaBytes(from: cgImage) else { return false }
        let pixels = rgba.bytes
        let count = rgba.width * rgba.height
        for i in 0..<count {
            if pixels[i * 4 + 3] < 245 {
                return true
            }
        }
        return false
    }

    public static func normalizeFrame(_ cgImage: CGImage) -> CGImage? {
        let srcW = CGFloat(cgImage.width)
        let srcH = CGFloat(cgImage.height)
        guard srcW > 0, srcH > 0 else { return nil }

        let scale = min(CGFloat(maxWidthPx) / srcW, CGFloat(targetHeightPx) / srcH)
        let dstW = max(2, min(maxWidthPx, Int(round(srcW * scale))))
        let dstH = max(2, min(targetHeightPx, Int(round(srcH * scale))))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: dstW,
            height: dstH,
            bitsPerComponent: 8,
            bytesPerRow: dstW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.interpolationQuality = .high
        ctx.clear(CGRect(x: 0, y: 0, width: dstW, height: dstH))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: dstW, height: dstH))
        return ctx.makeImage()
    }

    public static func makeTemplateMask(from cgImage: CGImage) -> CGImage? {
        guard let rgba = rgbaBytes(from: cgImage) else { return nil }
        let w = rgba.width
        let h = rgba.height
        let src = rgba.bytes
        var out = [UInt8](repeating: 0, count: w * h * 4)

        let hasTransparency = stride(from: 3, to: src.count, by: 4).contains { src[$0] < 250 }
        if hasTransparency {
            for i in 0..<(w * h) {
                let a = src[i * 4 + 3]
                out[i * 4 + 0] = 0
                out[i * 4 + 1] = 0
                out[i * 4 + 2] = 0
                out[i * 4 + 3] = a
            }
        } else {
            // Sample 4 corners to estimate solid background color, then convert contrast distance to alpha.
            let cornerCoords = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
            var bgR = 0.0
            var bgG = 0.0
            var bgB = 0.0
            for (cx, cy) in cornerCoords {
                let offset = (cy * w + cx) * 4
                bgR += Double(src[offset + 0])
                bgG += Double(src[offset + 1])
                bgB += Double(src[offset + 2])
            }
            bgR /= 4.0
            bgG /= 4.0
            bgB /= 4.0

            let maxDist = 441.67295593 // sqrt(255^2 * 3)
            let lowThreshold = 0.14
            let highThreshold = 0.34

            for i in 0..<(w * h) {
                let r = Double(src[i * 4 + 0])
                let g = Double(src[i * 4 + 1])
                let b = Double(src[i * 4 + 2])
                let dr = r - bgR
                let dg = g - bgG
                let db = b - bgB
                let dist = sqrt(dr * dr + dg * dg + db * db) / maxDist

                let alphaDouble: Double
                if dist <= lowThreshold {
                    alphaDouble = 0
                } else if dist >= highThreshold {
                    alphaDouble = 255
                } else {
                    alphaDouble = ((dist - lowThreshold) / (highThreshold - lowThreshold)) * 255.0
                }

                out[i * 4 + 0] = 0
                out[i * 4 + 1] = 0
                out[i * 4 + 2] = 0
                out[i * 4 + 3] = UInt8(min(255, max(0, Int(round(alphaDouble)))))
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let dest = ctx.data else {
            return nil
        }
        out.withUnsafeBytes { rawBuffer in
            if let base = rawBuffer.baseAddress {
                dest.copyMemory(from: base, byteCount: out.count)
            }
        }
        return ctx.makeImage()
    }

    private static func sampledIndices(total: Int, limit: Int) -> [Int] {
        guard total > limit else { return Array(0..<total) }
        var indices: [Int] = []
        indices.reserveCapacity(limit)
        let step = Double(total) / Double(limit)
        for i in 0..<limit {
            indices.append(min(total - 1, Int(Double(i) * step)))
        }
        return indices
    }

    private static func compositeAnimatedFrames(from source: CGImageSource, count: Int) -> [CGImage] {
        guard count > 0, let firstFrame = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return []
        }

        // Determine logical canvas dimensions from container properties or frame 0
        let containerProps = CGImageSourceCopyProperties(source, nil) as? [CFString: Any]
        let canvasW = max(firstFrame.width, (containerProps?[kCGImagePropertyPixelWidth] as? Int) ?? firstFrame.width)
        let canvasH = max(firstFrame.height, (containerProps?[kCGImagePropertyPixelHeight] as? Int) ?? firstFrame.height)
        guard canvasW > 0, canvasH > 0 else { return [firstFrame] }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let canvas = CGContext(
            data: nil,
            width: canvasW,
            height: canvasH,
            bitsPerComponent: 8,
            bytesPerRow: canvasW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return [firstFrame]
        }

        canvas.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))
        var results: [CGImage] = []
        results.reserveCapacity(count)

        for index in 0..<count {
            guard let frameCG = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let frameProps = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let gifDict = frameProps?[kCGImagePropertyGIFDictionary] as? [CFString: Any]

            // GIF disposal method (0/1: keep on canvas, 2: clear after render, 3: restore previous)
            let disposal = (gifDict?["DisposalMethod" as CFString] as? Int) ?? 0
            let snapshotBeforeDraw: CGImage? = (disposal == 3) ? canvas.makeImage() : nil

            let left = CGFloat((gifDict?["Left" as CFString] as? Double) ?? 0)
            let top = CGFloat((gifDict?["Top" as CFString] as? Double) ?? 0)
            let frameW = CGFloat(frameCG.width)
            let frameH = CGFloat(frameCG.height)
            // CoreGraphics Y=0 is bottom, GIF Top=0 is top
            let drawRect = CGRect(
                x: left,
                y: CGFloat(canvasH) - top - frameH,
                width: frameW,
                height: frameH
            )

            canvas.draw(frameCG, in: drawRect)
            if let composited = canvas.makeImage() {
                results.append(composited)
            }

            if disposal == 2 {
                canvas.clear(drawRect)
            } else if disposal == 3, let previous = snapshotBeforeDraw {
                canvas.clear(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))
                canvas.draw(previous, in: CGRect(x: 0, y: 0, width: canvasW, height: canvasH))
            }
        }

        return results
    }

    private static func rgbaBytes(from cgImage: CGImage) -> (width: Int, height: Int, bytes: [UInt8])? {
        let w = cgImage.width
        let h = cgImage.height
        guard w > 0, h > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &bytes,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (w, h, bytes)
    }
}

public struct CustomRunnerStore: Sendable {
    public let directoryURL: URL

    private var metadataURL: URL {
        directoryURL.appendingPathComponent("meta.json")
    }

    public init(directoryURL: URL) {
        self.directoryURL = directoryURL
    }

    public func loadMetadata() -> CustomRunnerMetadata? {
        guard let data = try? Data(contentsOf: metadataURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CustomRunnerMetadata.self, from: data)
    }

    public func loadValidatedMetadata() -> CustomRunnerMetadata? {
        guard let metadata = loadMetadata(), metadata.frameCount > 0 else { return nil }
        for index in 0..<metadata.frameCount {
            let frameURL = directoryURL.appendingPathComponent(String(format: "frame-%02d.png", index))
            if let source = CGImageSourceCreateWithURL(frameURL as CFURL, nil),
               CGImageSourceGetCount(source) > 0,
               CGImageSourceCreateImageAtIndex(source, 0, nil) != nil {
                return metadata
            }
        }
        return nil
    }

    public func importFrames(from urls: [URL]) throws -> CustomRunnerMetadata {
        let decoded = try RunnerImageProcessor.decodeFrames(from: urls)
        let fm = FileManager.default
        let parentDir = directoryURL.deletingLastPathComponent()
        try fm.createDirectory(at: parentDir, withIntermediateDirectories: true)

        let stagingDir = parentDir.appendingPathComponent("custom-runner.staging.\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer {
            if fm.fileExists(atPath: stagingDir.path) {
                try? fm.removeItem(at: stagingDir)
            }
        }

        for (index, cgFrame) in decoded.frames.enumerated() {
            let rep = NSBitmapImageRep(cgImage: cgFrame)
            guard let pngData = rep.representation(using: .png, properties: [:]) else {
                throw CustomRunnerImportError.ioFailed
            }
            let frameURL = stagingDir.appendingPathComponent(String(format: "frame-%02d.png", index))
            try pngData.write(to: frameURL, options: .atomic)
        }

        let metadata = CustomRunnerMetadata(
            frameCount: decoded.frames.count,
            useTemplate: decoded.hasAlpha,
            hasOriginalAlpha: decoded.hasAlpha,
            updatedAt: Date()
        )
        try saveMetadata(metadata, in: stagingDir)

        if fm.fileExists(atPath: directoryURL.path) {
            _ = try fm.replaceItemAt(directoryURL, withItemAt: stagingDir)
        } else {
            try fm.moveItem(at: stagingDir, to: directoryURL)
        }
        return metadata
    }

    public func updateUseTemplate(_ useTemplate: Bool) throws -> CustomRunnerMetadata? {
        guard let existing = loadMetadata() else { return nil }
        let updated = CustomRunnerMetadata(
            frameCount: existing.frameCount,
            useTemplate: useTemplate,
            hasOriginalAlpha: existing.hasOriginalAlpha,
            updatedAt: Date()
        )
        try saveMetadata(updated)
        return updated
    }

    public func loadImages() -> (images: [NSImage], metadata: CustomRunnerMetadata)? {
        guard let metadata = loadMetadata(), metadata.frameCount > 0 else { return nil }
        var images: [NSImage] = []
        images.reserveCapacity(metadata.frameCount)

        for index in 0..<metadata.frameCount {
            let frameURL = directoryURL.appendingPathComponent(String(format: "frame-%02d.png", index))
            guard let source = CGImageSourceCreateWithURL(frameURL as CFURL, nil),
                  let originalCG = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                continue
            }

            let finalCG: CGImage
            if metadata.useTemplate && !metadata.hasOriginalAlpha {
                finalCG = RunnerImageProcessor.makeTemplateMask(from: originalCG) ?? originalCG
            } else {
                finalCG = originalCG
            }

            let logicalSize = NSSize(
                width: CGFloat(finalCG.width) / 2.0,
                height: CGFloat(finalCG.height) / 2.0
            )
            let image = NSImage(cgImage: finalCG, size: logicalSize)
            image.isTemplate = metadata.useTemplate
            images.append(image)
        }

        guard !images.isEmpty else { return nil }
        return (images, metadata)
    }

    public func clear() throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: directoryURL.path) {
            try fm.removeItem(at: directoryURL)
        }
    }

    private func saveMetadata(_ metadata: CustomRunnerMetadata, in directory: URL? = nil) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(metadata)
        let targetURL = (directory ?? directoryURL).appendingPathComponent("meta.json")
        try data.write(to: targetURL, options: .atomic)
    }
}
