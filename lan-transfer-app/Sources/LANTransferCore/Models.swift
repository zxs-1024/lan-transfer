import Foundation

public enum FileCategory: String, CaseIterable, Sendable, Equatable {
    case image
    case video
    case audio
    case archive
    case document
    case other

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "svg", "heic", "heif", "bmp", "tiff", "tif", "ico", "avif"
    ]
    private static let videoExtensions: Set<String> = [
        "mp4", "mov", "m4v", "mkv", "webm", "avi", "wmv", "flv", "3gp"
    ]
    private static let audioExtensions: Set<String> = [
        "mp3", "m4a", "wav", "aac", "flac", "ogg", "opus", "aiff", "wma"
    ]
    private static let archiveExtensions: Set<String> = [
        "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "dmg", "iso", "pkg"
    ]
    private static let documentExtensions: Set<String> = [
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "md", "rtf",
        "csv", "json", "xml", "yaml", "yml", "pages", "numbers", "key", "epub", "html", "css", "js", "swift", "py"
    ]

    public static func classify(mimeType: String, fileName: String) -> FileCategory {
        let lowerMime = mimeType.lowercased()
        let ext = URL(fileURLWithPath: fileName).pathExtension.lowercased()

        if lowerMime.hasPrefix("image/") || imageExtensions.contains(ext) {
            return .image
        }
        if lowerMime.hasPrefix("video/") || videoExtensions.contains(ext) {
            return .video
        }
        if lowerMime.hasPrefix("audio/") || audioExtensions.contains(ext) {
            return .audio
        }
        if archiveExtensions.contains(ext)
            || lowerMime.contains("zip")
            || lowerMime.contains("tar")
            || lowerMime.contains("gzip")
            || lowerMime.contains("x-rar")
            || lowerMime.contains("7z")
            || lowerMime.contains("compressed") {
            return .archive
        }
        if documentExtensions.contains(ext)
            || lowerMime.contains("pdf")
            || lowerMime.hasPrefix("text/")
            || lowerMime.contains("document")
            || lowerMime.contains("spreadsheet")
            || lowerMime.contains("presentation")
            || lowerMime.contains("json")
            || lowerMime.contains("xml") {
            return .document
        }
        return .other
    }
}

public enum URLDetector {
    private static let regex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"https?://[^\s<>"'`]+"#,
        options: [.caseInsensitive]
    )

    private static let trailingTrimChars = CharacterSet(charactersIn: ".,;:!?)\\]}\"'")

    public static func extractHTTPURLs(from text: String, limit: Int = 5) -> [URL] {
        guard let regex, !text.isEmpty else { return [] }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        var seen = Set<String>()
        var results: [URL] = []
        for match in matches {
            let raw = nsText.substring(with: match.range)
            var cleaned = raw
            while let last = cleaned.unicodeScalars.last, trailingTrimChars.contains(last) {
                cleaned.removeLast()
            }
            guard let url = URL(string: cleaned),
                  let scheme = url.scheme?.lowercased(),
                  (scheme == "http" || scheme == "https"),
                  let host = url.host, !host.isEmpty else {
                continue
            }
            if seen.insert(url.absoluteString).inserted {
                results.append(url)
                if results.count >= limit { break }
            }
        }
        return results
    }
}

public struct SharedFile: Codable, Identifiable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public let storedFileName: String
    public let mimeType: String
    public let size: Int64
    public let createdAt: Date

    public init(id: UUID, name: String, storedFileName: String, mimeType: String, size: Int64, createdAt: Date) {
        self.id = id
        self.name = name
        self.storedFileName = storedFileName
        self.mimeType = mimeType
        self.size = size
        self.createdAt = createdAt
    }

    public var category: FileCategory {
        FileCategory.classify(mimeType: mimeType, fileName: name)
    }

    public var isSafePreviewableImage: Bool {
        HTTPHeaders.isSafeInlineImage(mimeType: mimeType)
    }
}

public struct SharedText: Codable, Identifiable, Sendable, Equatable {
    public let id: UUID
    public let text: String
    public let createdAt: Date

    public init(id: UUID, text: String, createdAt: Date) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }

    public var detectedURLs: [URL] {
        URLDetector.extractHTTPURLs(from: text)
    }
}

public struct SharedState: Codable, Sendable, Equatable {
    public var files: [SharedFile] = []
    public var texts: [SharedText] = []

    public init(files: [SharedFile] = [], texts: [SharedText] = []) {
        self.files = files
        self.texts = texts
    }
}

public struct SharedSnapshot: Sendable, Equatable {
    public var files: [SharedFile] = []
    public var texts: [SharedText] = []
    public var hostName: String = ProcessInfo.processInfo.hostName

    public init(state: SharedState = SharedState(), hostName: String = ProcessInfo.processInfo.hostName) {
        files = state.files
        texts = state.texts
        self.hostName = hostName
    }
}

public struct PublicFile: Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let size: Int64
    public let mimeType: String
    public let createdAt: Date
    public let downloadPath: String
}

public struct PublicText: Codable, Sendable, Equatable {
    public let id: String
    public let text: String
    public let createdAt: Date
}

public struct PublicState: Codable, Sendable, Equatable {
    public let hostName: String
    public let apiStatePath: String
    public let files: [PublicFile]
    public let texts: [PublicText]

    public static func from(snapshot: SharedSnapshot, token: String) -> PublicState {
        let prefix = token.isEmpty ? "" : "/s/\(token)"
        return PublicState(
            hostName: snapshot.hostName,
            apiStatePath: token.isEmpty ? "" : "\(prefix)/api/state",
            files: snapshot.files.map {
                PublicFile(
                    id: $0.id.uuidString,
                    name: $0.name,
                    size: $0.size,
                    mimeType: $0.mimeType,
                    createdAt: $0.createdAt,
                    downloadPath: "\(prefix)/download/\($0.id.uuidString)"
                )
            },
            texts: snapshot.texts.map {
                PublicText(id: $0.id.uuidString, text: $0.text, createdAt: $0.createdAt)
            }
        )
    }

    public func encodedData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(self)) ?? Data(#"{"hostName":"","apiStatePath":"","files":[],"texts":[]}"#.utf8)
    }

    public func encodedInlineJSONString() -> String {
        let raw = String(data: encodedData(), encoding: .utf8) ?? #"{"hostName":"","apiStatePath":"","files":[],"texts":[]}"#
        return raw
            .replacingOccurrences(of: "</", with: "<\\/")
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case en
    case zh

    public var id: String { rawValue }
    public var shortLabel: String { self == .en ? "EN" : "中文" }
    public var fullLabel: String { self == .en ? "English" : "中文" }
}

public enum ServerState: Equatable, Sendable {
    case starting
    case running(port: UInt16)
    case failed(String)
}
