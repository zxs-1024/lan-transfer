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
        loaded = TransferOrdering.enforceTextCap(loaded, maxTexts: Self.maximumTextItems)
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

        let previousState = state
        state = TransferOrdering.insertNewFile(file, into: state)
        do {
            try save()
            return state.files.first(where: { $0.id == id }) ?? file
        } catch {
            state = previousState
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
        let previousState = state
        state = TransferOrdering.insertNewText(item, into: state, maxTexts: Self.maximumTextItems)
        do {
            try save()
            return state.texts.first(where: { $0.id == item.id }) ?? item
        } catch {
            state = previousState
            throw error
        }
    }

    public func setFilePinned(id: UUID, isPinned: Bool) throws {
        guard state.files.contains(where: { $0.id == id }) else { return }
        let previousState = state
        state = TransferOrdering.setPinned(state, key: .file(id), isPinned: isPinned)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func setTextPinned(id: UUID, isPinned: Bool) throws {
        guard state.texts.contains(where: { $0.id == id }) else { return }
        let previousState = state
        state = TransferOrdering.setPinned(state, key: .text(id), isPinned: isPinned)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func setFileLocked(id: UUID, isLocked: Bool) throws {
        guard state.files.contains(where: { $0.id == id }) else { return }
        let previousState = state
        state = TransferOrdering.setLocked(state, key: .file(id), isLocked: isLocked)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func setTextLocked(id: UUID, isLocked: Bool) throws {
        guard state.texts.contains(where: { $0.id == id }) else { return }
        let previousState = state
        state = TransferOrdering.setLocked(state, key: .text(id), isLocked: isLocked)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func reorderItem(source: TransferItemKey, target: TransferItemKey) throws {
        guard source != target else { return }
        let previousState = state
        state = TransferOrdering.reorder(state, moving: source, to: target)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func applyOrder(_ orderedKeys: [TransferItemKey]) throws {
        let previousState = state
        state = TransferOrdering.applyOrder(state, orderedKeys: orderedKeys)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    public func removeFile(id: UUID) throws {
        guard let index = state.files.firstIndex(where: { $0.id == id }) else { return }
        if state.files[index].isLocked {
            throw StoreError.itemLocked
        }
        let previousState = state
        let file = state.files.remove(at: index)
        state = TransferOrdering.normalize(state)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
        try? FileManager.default.removeItem(at: fileURL(for: file))
    }

    public func removeText(id: UUID) throws {
        guard let existing = state.texts.first(where: { $0.id == id }) else { return }
        if existing.isLocked {
            throw StoreError.itemLocked
        }
        let previousState = state
        state.texts.removeAll { $0.id == id }
        state = TransferOrdering.normalize(state)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
    }

    @discardableResult
    public func clearAllFiles() throws -> Int {
        let removable = state.files.filter { !$0.isLocked }
        guard !removable.isEmpty else { return 0 }
        let previousState = state
        state.files.removeAll { !$0.isLocked }
        state = TransferOrdering.normalize(state)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
        for file in removable {
            try? FileManager.default.removeItem(at: fileURL(for: file))
        }
        return removable.count
    }

    @discardableResult
    public func clearAllTexts() throws -> Int {
        let removableCount = state.texts.filter { !$0.isLocked }.count
        guard removableCount > 0 else { return 0 }
        let previousState = state
        state.texts.removeAll { !$0.isLocked }
        state = TransferOrdering.normalize(state)
        do {
            try save()
        } catch {
            state = previousState
            throw error
        }
        return removableCount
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
    case itemLocked

    public var localizedKey: LocalizedKey {
        switch self {
        case .emptyText: .emptyText
        case .textTooLong: .textTooLong
        case .unsupportedFileType: .unsupportedFileType
        case .itemLocked: .itemLockedError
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
