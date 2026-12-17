import Foundation
import Security

public struct AppPaths: Sendable {
    public let rootURL: URL
    public let filesURL: URL
    public let customRunnerURL: URL
    public let undoTrashURL: URL
    public let previewCacheURL: URL
    public let incomingTempURL: URL

    public static let shared = AppPaths()

    public init(rootURL: URL? = nil) {
        if let rootURL {
            self.rootURL = rootURL
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.rootURL = base.appendingPathComponent("LAN Transfer", isDirectory: true)
        }
        filesURL = self.rootURL.appendingPathComponent("files", isDirectory: true)
        customRunnerURL = self.rootURL.appendingPathComponent("custom-runner", isDirectory: true)
        undoTrashURL = self.rootURL.appendingPathComponent("undo-trash", isDirectory: true)
        previewCacheURL = self.rootURL.appendingPathComponent("preview-cache", isDirectory: true)
        incomingTempURL = self.rootURL.appendingPathComponent("incoming-tmp", isDirectory: true)
    }

    public func prepare() throws {
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: filesURL, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: rootURL.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: filesURL.path)
    }

    public func loadOrCreateToken() throws -> String {
        try prepare()
        let tokenURL = rootURL.appendingPathComponent("share-token")
        if let token = try? String(contentsOf: tokenURL, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
           token.count >= 32 {
            return token
        }

        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw CocoaError(.fileWriteUnknown)
        }
        let token = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        try token.write(to: tokenURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tokenURL.path)
        return token
    }
}
