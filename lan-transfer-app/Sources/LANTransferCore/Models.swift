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
    public var isPinned: Bool
    public var isLocked: Bool
    public var sortOrder: Int

    public init(
        id: UUID,
        name: String,
        storedFileName: String,
        mimeType: String,
        size: Int64,
        createdAt: Date,
        isPinned: Bool = false,
        isLocked: Bool = false,
        sortOrder: Int = Int.max
    ) {
        self.id = id
        self.name = name
        self.storedFileName = storedFileName
        self.mimeType = mimeType
        self.size = size
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.isLocked = isLocked
        self.sortOrder = sortOrder
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, storedFileName, mimeType, size, createdAt, isPinned, isLocked, sortOrder
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        storedFileName = try container.decode(String.self, forKey: .storedFileName)
        mimeType = try container.decode(String.self, forKey: .mimeType)
        size = try container.decode(Int64.self, forKey: .size)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? Int.max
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
    public var isPinned: Bool
    public var isLocked: Bool
    public var sortOrder: Int

    public init(
        id: UUID,
        text: String,
        createdAt: Date,
        isPinned: Bool = false,
        isLocked: Bool = false,
        sortOrder: Int = Int.max
    ) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.isLocked = isLocked
        self.sortOrder = sortOrder
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, createdAt, isPinned, isLocked, sortOrder
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        text = try container.decode(String.self, forKey: .text)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? Int.max
    }

    public var detectedURLs: [URL] {
        URLDetector.extractHTTPURLs(from: text)
    }
}

public enum TransferItemKey: Hashable, Codable, Sendable {
    case file(UUID)
    case text(UUID)

    public var storageID: String {
        switch self {
        case .file(let id): "file-\(id.uuidString)"
        case .text(let id): "text-\(id.uuidString)"
        }
    }

    public init?(storageID: String) {
        if storageID.hasPrefix("file-"), let id = UUID(uuidString: String(storageID.dropFirst(5))) {
            self = .file(id)
        } else if storageID.hasPrefix("text-"), let id = UUID(uuidString: String(storageID.dropFirst(5))) {
            self = .text(id)
        } else {
            return nil
        }
    }
}

public enum TransferOrdering {
    private enum UnifiedEntry {
        case file(SharedFile)
        case text(SharedText)

        var key: TransferItemKey {
            switch self {
            case .file(let f): .file(f.id)
            case .text(let t): .text(t.id)
            }
        }

        var isPinned: Bool {
            get {
                switch self {
                case .file(let f): f.isPinned
                case .text(let t): t.isPinned
                }
            }
            set {
                switch self {
                case .file(var f):
                    f.isPinned = newValue
                    self = .file(f)
                case .text(var t):
                    t.isPinned = newValue
                    self = .text(t)
                }
            }
        }

        var isLocked: Bool {
            get {
                switch self {
                case .file(let f): f.isLocked
                case .text(let t): t.isLocked
                }
            }
            set {
                switch self {
                case .file(var f):
                    f.isLocked = newValue
                    self = .file(f)
                case .text(var t):
                    t.isLocked = newValue
                    self = .text(t)
                }
            }
        }

        var sortOrder: Int {
            get {
                switch self {
                case .file(let f): f.sortOrder
                case .text(let t): t.sortOrder
                }
            }
            set {
                switch self {
                case .file(var f):
                    f.sortOrder = newValue
                    self = .file(f)
                case .text(var t):
                    t.sortOrder = newValue
                    self = .text(t)
                }
            }
        }

        var createdAt: Date {
            switch self {
            case .file(let f): f.createdAt
            case .text(let t): t.createdAt
            }
        }

        var tieBreaker: String { key.storageID }
    }

    private static func compare(_ lhs: UnifiedEntry, _ rhs: UnifiedEntry) -> Bool {
        if lhs.isPinned != rhs.isPinned {
            return lhs.isPinned && !rhs.isPinned
        }
        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt > rhs.createdAt
        }
        return lhs.tieBreaker < rhs.tieBreaker
    }

    public static func sortFiles(_ files: [SharedFile]) -> [SharedFile] {
        files.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public static func sortTexts(_ texts: [SharedText]) -> [SharedText] {
        texts.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned && !rhs.isPinned }
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private static func sortedEntries(from state: SharedState) -> [UnifiedEntry] {
        var entries: [UnifiedEntry] = []
        entries.reserveCapacity(state.files.count + state.texts.count)
        for file in state.files { entries.append(.file(file)) }
        for text in state.texts { entries.append(.text(text)) }
        entries.sort(by: compare)
        return entries
    }

    private static func pack(_ entries: [UnifiedEntry]) -> SharedState {
        var files: [SharedFile] = []
        var texts: [SharedText] = []
        files.reserveCapacity(entries.count)
        texts.reserveCapacity(entries.count)

        for (index, entry) in entries.enumerated() {
            switch entry {
            case .file(var f):
                f.sortOrder = index
                files.append(f)
            case .text(var t):
                t.sortOrder = index
                texts.append(t)
            }
        }
        return SharedState(files: files, texts: texts)
    }

    public static func unifiedKeys(in state: SharedState) -> [TransferItemKey] {
        sortedEntries(from: state).map(\.key)
    }

    public static func normalize(_ state: SharedState) -> SharedState {
        pack(sortedEntries(from: state))
    }

    public static func insertNewFile(_ file: SharedFile, into state: SharedState) -> SharedState {
        var entries = sortedEntries(from: state)
        var inserted = file
        inserted.isPinned = false
        let firstUnpinnedIndex = entries.firstIndex(where: { !$0.isPinned }) ?? entries.count
        entries.insert(.file(inserted), at: firstUnpinnedIndex)
        return pack(entries)
    }

    public static func insertNewText(
        _ text: SharedText,
        into state: SharedState,
        maxTexts: Int
    ) -> SharedState {
        var entries = sortedEntries(from: state)
        var inserted = text
        inserted.isPinned = false
        let firstUnpinnedIndex = entries.firstIndex(where: { !$0.isPinned }) ?? entries.count
        entries.insert(.text(inserted), at: firstUnpinnedIndex)
        trimExcessTexts(in: &entries, maxTexts: maxTexts, protectedID: inserted.id)
        return pack(entries)
    }

    public static func enforceTextCap(_ state: SharedState, maxTexts: Int) -> SharedState {
        var entries = sortedEntries(from: state)
        trimExcessTexts(in: &entries, maxTexts: maxTexts, protectedID: nil)
        return pack(entries)
    }

    private static func trimExcessTexts(
        in entries: inout [UnifiedEntry],
        maxTexts: Int,
        protectedID: UUID?
    ) {
        var textCount = entries.reduce(0) { count, entry in
            if case .text = entry { return count + 1 }
            return count
        }

        while textCount > maxTexts {
            // 1. Prefer evicting the bottom-most unlocked, unpinned text (never self-evict brand-new text or locked texts)
            if let victimIndex = entries.lastIndex(where: { entry in
                if case .text(let t) = entry {
                    return !t.isLocked && !t.isPinned && t.id != protectedID
                }
                return false
            }) {
                entries.remove(at: victimIndex)
                textCount -= 1
            } else if let pinnedVictimIndex = entries.lastIndex(where: { entry in
                if case .text(let t) = entry {
                    return !t.isLocked && t.isPinned && t.id != protectedID
                }
                return false
            }) {
                // 2. Fall back to bottom-most unlocked pinned text only if zero other unlocked unpinned texts exist
                entries.remove(at: pinnedVictimIndex)
                textCount -= 1
            } else {
                // 3. Never evict locked texts or the brand-new text
                break
            }
        }
    }

    public static func setLocked(
        _ state: SharedState,
        key: TransferItemKey,
        isLocked: Bool
    ) -> SharedState {
        var entries = sortedEntries(from: state)
        if let index = entries.firstIndex(where: { $0.key == key }) {
            entries[index].isLocked = isLocked
        }
        return pack(entries)
    }

    public static func setPinned(
        _ state: SharedState,
        key: TransferItemKey,
        isPinned: Bool
    ) -> SharedState {
        var entries = sortedEntries(from: state)
        guard let existingIndex = entries.firstIndex(where: { $0.key == key }) else {
            return pack(entries)
        }
        var targetEntry = entries.remove(at: existingIndex)
        targetEntry.isPinned = isPinned
        if isPinned {
            entries.insert(targetEntry, at: 0)
        } else {
            let firstUnpinnedIndex = entries.firstIndex(where: { !$0.isPinned }) ?? entries.count
            entries.insert(targetEntry, at: firstUnpinnedIndex)
        }
        return pack(entries)
    }

    public static func reorder(
        _ state: SharedState,
        moving source: TransferItemKey,
        to target: TransferItemKey
    ) -> SharedState {
        guard source != target else { return normalize(state) }
        var entries = sortedEntries(from: state)
        guard let sourceIndex = entries.firstIndex(where: { $0.key == source }),
              let targetIndex = entries.firstIndex(where: { $0.key == target }) else {
            return pack(entries)
        }

        let moved = entries.remove(at: sourceIndex)
        let pinnedCount = entries.filter(\.isPinned).count

        let destinationIndex: Int
        if moved.isPinned {
            // Clamp strictly inside pinned section (0...pinnedCount)
            if entries.indices.contains(targetIndex) && entries[targetIndex].isPinned {
                destinationIndex = targetIndex
            } else {
                destinationIndex = min(targetIndex, pinnedCount)
            }
        } else {
            // Clamp strictly inside unpinned section (pinnedCount...entries.count)
            destinationIndex = max(pinnedCount, min(targetIndex, entries.count))
        }

        entries.insert(moved, at: destinationIndex)
        return pack(entries)
    }

    public static func applyOrder(
        _ state: SharedState,
        orderedKeys: [TransferItemKey]
    ) -> SharedState {
        let entries = sortedEntries(from: state)
        var rankByKey: [TransferItemKey: Int] = [:]
        rankByKey.reserveCapacity(orderedKeys.count)
        for (idx, key) in orderedKeys.enumerated() where rankByKey[key] == nil {
            rankByKey[key] = idx
        }

        let pinned = entries.filter(\.isPinned).sorted { lhs, rhs in
            let lRank = rankByKey[lhs.key] ?? Int.max
            let rRank = rankByKey[rhs.key] ?? Int.max
            if lRank != rRank { return lRank < rRank }
            return compare(lhs, rhs)
        }
        let unpinned = entries.filter { !$0.isPinned }.sorted { lhs, rhs in
            let lRank = rankByKey[lhs.key] ?? Int.max
            let rRank = rankByKey[rhs.key] ?? Int.max
            if lRank != rRank { return lRank < rRank }
            return compare(lhs, rhs)
        }
        return pack(pinned + unpinned)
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
    public let isPinned: Bool
    public let isLocked: Bool

    public init(
        id: String,
        name: String,
        size: Int64,
        mimeType: String,
        createdAt: Date,
        downloadPath: String,
        isPinned: Bool = false,
        isLocked: Bool = false
    ) {
        self.id = id
        self.name = name
        self.size = size
        self.mimeType = mimeType
        self.createdAt = createdAt
        self.downloadPath = downloadPath
        self.isPinned = isPinned
        self.isLocked = isLocked
    }
}

public struct PublicText: Codable, Sendable, Equatable {
    public let id: String
    public let text: String
    public let createdAt: Date
    public let isPinned: Bool
    public let isLocked: Bool

    public init(id: String, text: String, createdAt: Date, isPinned: Bool = false, isLocked: Bool = false) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.isLocked = isLocked
    }
}

public struct PublicState: Codable, Sendable, Equatable {
    public let hostName: String
    public let apiStatePath: String
    public let files: [PublicFile]
    public let texts: [PublicText]

    public static func from(snapshot: SharedSnapshot, token: String) -> PublicState {
        let prefix = token.isEmpty ? "" : "/s/\(token)"
        let orderedFiles = TransferOrdering.sortFiles(snapshot.files)
        let orderedTexts = TransferOrdering.sortTexts(snapshot.texts)
        return PublicState(
            hostName: snapshot.hostName,
            apiStatePath: token.isEmpty ? "" : "\(prefix)/api/state",
            files: orderedFiles.map {
                PublicFile(
                    id: $0.id.uuidString,
                    name: $0.name,
                    size: $0.size,
                    mimeType: $0.mimeType,
                    createdAt: $0.createdAt,
                    downloadPath: "\(prefix)/download/\($0.id.uuidString)",
                    isPinned: $0.isPinned,
                    isLocked: $0.isLocked
                )
            },
            texts: orderedTexts.map {
                PublicText(
                    id: $0.id.uuidString,
                    text: $0.text,
                    createdAt: $0.createdAt,
                    isPinned: $0.isPinned,
                    isLocked: $0.isLocked
                )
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
