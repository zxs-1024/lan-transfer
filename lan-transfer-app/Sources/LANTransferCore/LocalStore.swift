import Foundation
import UniformTypeIdentifiers

public actor LocalStore {
    public static let maximumTextLength = 20_000
    public static let maximumTextItems = 20

    private let paths: AppPaths
    private let stateURL: URL
    private var state = SharedState()

    public init(paths: AppPaths = .shared) {
        self.paths = paths
        stateURL = paths.rootURL.appendingPathComponent("state.json")
    }

    public func load() throws -> SharedState {
        try paths.prepare()
        cleanupStaleTempFiles()
        guard FileManager.default.fileExists(atPath: stateURL.path) else { return state }
        let data = try Data(contentsOf: stateURL)
        var loaded = try JSONDecoder.appDecoder.decode(SharedState.self, from: data)
        loaded.files = loaded.files.filter { FileManager.default.fileExists(atPath: fileURL(for: $0).path) }
        loaded.texts = Array(loaded.texts.prefix(Self.maximumTextItems))
        state = loaded
        return state
    }

    public func currentState() -> SharedState { state }

    public func addFile(from sourceURL: URL) throws -> SharedFile {
        try paths.prepare()
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        let values = try sourceURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isPackageKey])
        guard values.isRegularFile == true, values.isPackage != true else {
            throw StoreError.unsupportedFileType
        }

        let id = UUID()
        let storedFileName = "\(id.uuidString).data"
        let destination = paths.filesURL.appendingPathComponent(storedFileName)
        try FileManager.default.copyItem(at: sourceURL, to: destination)

        let size = Int64((try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? values.fileSize ?? 0)
        let mimeType = UTType(filenameExtension: sourceURL.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let file = SharedFile(
            id: id,
            name: sourceURL.lastPathComponent,
            storedFileName: storedFileName,
            mimeType: mimeType,
            size: size,
            createdAt: Date()
        )

        let previousFiles = state.files
        state.files.insert(file, at: 0)
        do {
            try save()
            return file
        } catch {
            state.files = previousFiles
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    public func addText(_ text: String) throws -> SharedText {
        try paths.prepare()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw StoreError.emptyText
        }
        guard text.count <= Self.maximumTextLength else {
            throw StoreError.textTooLong
        }
        let item = SharedText(id: UUID(), text: text, createdAt: Date())
        let previousTexts = state.texts
        state.texts.insert(item, at: 0)
        if state.texts.count > Self.maximumTextItems {
            state.texts = Array(state.texts.prefix(Self.maximumTextItems))
        }
        do {
            try save()
            return item
        } catch {
            state.texts = previousTexts
            throw error
        }
    }

    public func removeFile(id: UUID) throws {
        guard let index = state.files.firstIndex(where: { $0.id == id }) else { return }
        let file = state.files.remove(at: index)
        try? FileManager.default.removeItem(at: fileURL(for: file))
        try save()
    }

    public func removeText(id: UUID) throws {
        guard state.texts.contains(where: { $0.id == id }) else { return }
        state.texts.removeAll { $0.id == id }
        try save()
    }

    public func clearAllFiles() throws {
        guard !state.files.isEmpty else { return }
        let removedFiles = state.files
        state.files.removeAll()
        for file in removedFiles {
            try? FileManager.default.removeItem(at: fileURL(for: file))
        }
        try save()
    }

    public func clearAllTexts() throws {
        guard !state.texts.isEmpty else { return }
        state.texts.removeAll()
        try save()
    }

    public func fileURL(for file: SharedFile) -> URL {
        paths.filesURL.appendingPathComponent(file.storedFileName)
    }

    private func cleanupStaleTempFiles() {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: paths.rootURL,
            includingPropertiesForKeys: nil
        ) else {
            return
        }
        for url in entries where url.lastPathComponent.hasPrefix("state") && url.pathExtension == "tmp" {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func save() throws {
        try paths.prepare()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)

        let temporaryURL = paths.rootURL.appendingPathComponent("state.\(UUID().uuidString).tmp")
        do {
            try data.write(to: temporaryURL, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporaryURL.path)
            if FileManager.default.fileExists(atPath: stateURL.path) {
                _ = try FileManager.default.replaceItemAt(stateURL, withItemAt: temporaryURL)
            } else {
                try FileManager.default.moveItem(at: temporaryURL, to: stateURL)
            }
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: stateURL.path)
        } catch {
            try? FileManager.default.removeItem(at: temporaryURL)
            throw error
        }
    }
}

public enum StoreError: LocalizedError, Equatable, Sendable {
    case emptyText
    case textTooLong
    case unsupportedFileType

    public var localizedKey: LocalizedKey {
        switch self {
        case .emptyText: .emptyText
        case .textTooLong: .textTooLong
        case .unsupportedFileType: .unsupportedFileType
        }
    }

    public var errorDescription: String? {
        localizedKey.english
    }
}

extension JSONDecoder {
    static var appDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
