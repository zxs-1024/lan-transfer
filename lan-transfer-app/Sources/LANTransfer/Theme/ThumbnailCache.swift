import AppKit
import Foundation
import ImageIO

@MainActor
final class ThumbnailCache: ObservableObject {
    @Published private(set) var images: [UUID: NSImage] = [:]
    private var inFlight: Set<UUID> = []

    func thumbnail(for id: UUID, fileURL: URL) -> NSImage? {
        if let existing = images[id] {
            return existing
        }
        guard !inFlight.contains(id) else { return nil }
        inFlight.insert(id)

        Task.detached(priority: .utility) {
            let cgImage = Self.decodeThumbnail(at: fileURL, maxPixelSize: 144)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.inFlight.remove(id)
                if let cgImage {
                    self.images[id] = NSImage(
                        cgImage: cgImage,
                        size: NSSize(width: cgImage.width, height: cgImage.height)
                    )
                }
            }
        }
        return nil
    }

    func prune(keeping validIDs: Set<UUID>) {
        images = images.filter { validIDs.contains($0.key) }
    }

    private nonisolated static func decodeThumbnail(at url: URL, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
