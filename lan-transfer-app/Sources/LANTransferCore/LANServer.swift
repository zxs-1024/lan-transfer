import Foundation
import Network

public enum IncomingTransferItem: Sendable, Equatable {
    case file(SharedFile)
    case text(SharedText)
}

public final class LANServer: @unchecked Sendable {
    public static let defaultPort: UInt16 = 34567
    public static let defaultMaximumUploadFileBytes: Int64 = 2 * 1024 * 1024 * 1024
    private static let streamChunkSize = 64 * 1024
    private static let maxHeaderSize = 64 * 1024
    private static let maxTextPayloadBytes: Int64 = 128 * 1024
    private static let minimumFreeDiskReserveBytes: Int64 = 64 * 1024 * 1024
    private static let uploadIdleTimeoutSeconds: TimeInterval = 30.0

    private let store: LocalStore
    private let token: String
    private let maxUploadFileBytes: Int64
    private let onIncomingItem: (@Sendable (IncomingTransferItem) -> Void)?
    private let queue = DispatchQueue(label: "com.lantransfer.server")
    private let lock = NSLock()
    private var listener: NWListener?
    private var boundPort: UInt16 = 0

    public var port: UInt16 {
        lock.lock()
        defer { lock.unlock() }
        return boundPort
    }

    public init(
        store: LocalStore,
        token: String,
        maxUploadFileBytes: Int64 = LANServer.defaultMaximumUploadFileBytes,
        onIncomingItem: (@Sendable (IncomingTransferItem) -> Void)? = nil
    ) {
        self.store = store
        self.token = token
        self.maxUploadFileBytes = max(1, maxUploadFileBytes)
        self.onIncomingItem = onIncomingItem
    }

    @discardableResult
    public func start(preferredPort: UInt16 = LANServer.defaultPort) async throws -> UInt16 {
        stop()
        var candidate = preferredPort
        var lastError: Error = ServerError.portUnavailable

        for _ in 0..<10 {
            do {
                let (newListener, actualPort) = try await bindListener(on: candidate)
                setActiveListener(newListener, port: actualPort)
                return actualPort
            } catch {
                lastError = error
                candidate = candidate >= 65535 ? LANServer.defaultPort : candidate + 1
            }
        }
        throw lastError
    }

    public func stop() {
        let activeListener: NWListener? = lock.withLock {
            let current = listener
            listener = nil
            boundPort = 0
            return current
        }
        activeListener?.cancel()
    }

    private func setActiveListener(_ newListener: NWListener, port: UInt16) {
        lock.withLock {
            listener = newListener
            boundPort = port
        }
    }

    private func bindListener(on requestedPort: UInt16) async throws -> (NWListener, UInt16) {
        let nwListener: NWListener
        if requestedPort == 0 {
            nwListener = try NWListener(using: .tcp)
        } else {
            guard let nwPort = NWEndpoint.Port(rawValue: requestedPort) else {
                throw ServerError.portUnavailable
            }
            nwListener = try NWListener(using: .tcp, on: nwPort)
        }

        return try await withCheckedThrowingContinuation { continuation in
            let box = ListenerBindBox(listener: nwListener, continuation: continuation)

            nwListener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let actualPort = nwListener.port?.rawValue ?? requestedPort
                    if actualPort > 0 {
                        box.finish(.success((nwListener, actualPort)))
                    } else {
                        box.finish(.failure(ServerError.portUnavailable))
                    }
                case .failed(let error):
                    box.finish(.failure(error))
                case .cancelled:
                    box.finish(.failure(ServerError.portUnavailable))
                default:
                    break
                }
            }

            nwListener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection)
            }

            nwListener.start(queue: queue)

            queue.asyncAfter(deadline: .now() + 2.0) {
                box.finish(.failure(ServerError.portUnavailable))
            }
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveRequest(on: connection, accumulated: Data())
    }

    private func receiveRequest(on connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: Self.maxHeaderSize) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var buffer = accumulated
            if let data { buffer.append(data) }

            let headerParts = HTTPRequest.splitHeaderAndInitialBody(buffer)
            if headerParts == nil, error == nil, !isComplete, buffer.count < Self.maxHeaderSize {
                self.receiveRequest(on: connection, accumulated: buffer)
                return
            }

            guard error == nil,
                  let parts = headerParts,
                  parts.headerData.count <= Self.maxHeaderSize,
                  let request = try? HTTPRequest.parse(parts.headerData) else {
                self.respond(
                    connection,
                    status: 400,
                    contentType: "text/plain; charset=utf-8",
                    body: Data("Bad Request".utf8),
                    headOnly: false
                )
                return
            }

            Task { [weak self] in
                guard let self else { return }
                await self.route(request, initialBody: parts.initialBody, connection: connection)
            }
        }
    }

    private func route(_ request: HTTPRequest, initialBody: Data, connection: NWConnection) async {
        let isHead = request.method == "HEAD"
        let isGetOrHead = request.method == "GET" || isHead
        let isPost = request.method == "POST"

        guard let subPath = validatedShareSubpath(from: request.path) else {
            respond(
                connection,
                status: 404,
                contentType: "text/plain; charset=utf-8",
                body: Data("Share not found".utf8),
                headOnly: isHead
            )
            return
        }

        if subPath == "api/text" {
            guard isPost else {
                respond(
                    connection,
                    status: 405,
                    contentType: "text/plain; charset=utf-8",
                    body: Data("Method Not Allowed".utf8),
                    extraHeaders: [("Allow", "POST")],
                    headOnly: isHead
                )
                return
            }
            await handleTextUpload(request, initialBody: initialBody, connection: connection)
            return
        }

        if subPath == "api/upload" {
            guard isPost else {
                respond(
                    connection,
                    status: 405,
                    contentType: "text/plain; charset=utf-8",
                    body: Data("Method Not Allowed".utf8),
                    extraHeaders: [("Allow", "POST")],
                    headOnly: isHead
                )
                return
            }
            await handleFileUpload(request, initialBody: initialBody, connection: connection)
            return
        }

        guard isGetOrHead else {
            respond(
                connection,
                status: 405,
                contentType: "text/plain; charset=utf-8",
                body: Data("Method Not Allowed".utf8),
                extraHeaders: [("Allow", "GET, HEAD")],
                headOnly: false
            )
            return
        }

        if subPath.isEmpty || subPath == "index.html" {
            let state = await store.currentState()
            let snapshot = SharedSnapshot(state: state)
            let html = PhonePage.html(snapshot: snapshot, token: token, maxUploadBytes: maxUploadFileBytes)
            respond(
                connection,
                status: 200,
                contentType: "text/html; charset=utf-8",
                body: Data(html.utf8),
                cacheControl: "no-store",
                extraHeaders: [
                    ("Content-Security-Policy", "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data:; base-uri 'none'; frame-ancestors 'none'")
                ],
                headOnly: isHead
            )
            return
        }

        if subPath == "api/state" {
            let state = await store.currentState()
            let snapshot = SharedSnapshot(state: state)
            let body = PublicState.from(snapshot: snapshot, token: token, maxUploadBytes: maxUploadFileBytes).encodedData()
            respond(
                connection,
                status: 200,
                contentType: "application/json; charset=utf-8",
                body: body,
                cacheControl: "no-store",
                headOnly: isHead
            )
            return
        }

        if subPath.hasPrefix("download/") {
            let idString = String(subPath.dropFirst("download/".count))
            guard !idString.contains("/"), let id = UUID(uuidString: idString) else {
                respond(
                    connection,
                    status: 404,
                    contentType: "text/plain; charset=utf-8",
                    body: Data("File not found".utf8),
                    headOnly: isHead
                )
                return
            }
            let state = await store.currentState()
            guard let file = state.files.first(where: { $0.id == id }) else {
                respond(
                    connection,
                    status: 404,
                    contentType: "text/plain; charset=utf-8",
                    body: Data("File not found".utf8),
                    headOnly: isHead
                )
                return
            }
            let fileURL = await store.fileURL(for: file)
            streamFile(file, fileURL: fileURL, request: request, headOnly: isHead, connection: connection)
            return
        }

        respond(
            connection,
            status: 404,
            contentType: "text/plain; charset=utf-8",
            body: Data("Not Found".utf8),
            headOnly: isHead
        )
    }

    // MARK: - Bidirectional Upload Endpoints

    private func handleTextUpload(_ request: HTTPRequest, initialBody: Data, connection: NWConnection) async {
        guard isAllowedPOSTOrigin(request) else {
            respondJSONError(connection, status: 403, code: "forbidden_origin")
            return
        }
        if let transferEncoding = request.headers["transfer-encoding"],
           transferEncoding.lowercased().contains("chunked") {
            respondJSONError(connection, status: 411, code: "length_required")
            return
        }
        guard let contentLength = request.contentLength else {
            respondJSONError(connection, status: 411, code: "length_required")
            return
        }
        guard contentLength <= Self.maxTextPayloadBytes else {
            respondJSONError(connection, status: 413, code: "payload_too_large")
            return
        }

        if shouldSendContinue(request, initialBodyCount: initialBody.count, expectedLength: contentLength) {
            await sendContinueIfNeeded(on: connection)
        }

        let bodyData: Data
        do {
            bodyData = try await readBodyData(
                from: connection,
                initialBody: initialBody,
                expectedLength: contentLength
            )
        } catch UploadReceiveError.timedOut {
            respondJSONError(connection, status: 408, code: "upload_timeout")
            return
        } catch {
            respondJSONError(connection, status: 400, code: "incomplete_body")
            return
        }

        let contentType = (request.headers["content-type"] ?? "").lowercased()
        let submittedText: String
        if contentType.hasPrefix("text/plain") {
            guard let plain = String(data: bodyData, encoding: .utf8) else {
                respondJSONError(connection, status: 400, code: "invalid_encoding")
                return
            }
            submittedText = plain
        } else {
            guard let payload = try? JSONDecoder().decode(UploadTextRequest.self, from: bodyData) else {
                respondJSONError(connection, status: 400, code: "invalid_payload")
                return
            }
            submittedText = payload.text
        }

        do {
            let created = try await store.addText(submittedText, source: .phone)
            let state = await store.currentState()
            let publicState = PublicState.from(
                snapshot: SharedSnapshot(state: state),
                token: token,
                maxUploadBytes: maxUploadFileBytes
            )
            let publicText = PublicText(
                id: created.id.uuidString,
                text: created.text,
                createdAt: created.createdAt,
                isPinned: created.isPinned,
                isLocked: created.isLocked,
                source: created.source
            )
            onIncomingItem?(.text(created))

            let responseBody = encodeJSON(UploadTextResponse(item: publicText, state: publicState))
            respond(
                connection,
                status: 201,
                contentType: "application/json; charset=utf-8",
                body: responseBody,
                cacheControl: "no-store",
                headOnly: false
            )
        } catch StoreError.emptyText {
            respondJSONError(connection, status: 400, code: "empty_text")
        } catch StoreError.textTooLong {
            respondJSONError(connection, status: 413, code: "text_too_long")
        } catch {
            respondJSONError(connection, status: 500, code: "store_failed")
        }
    }

    private func handleFileUpload(_ request: HTTPRequest, initialBody: Data, connection: NWConnection) async {
        guard isAllowedPOSTOrigin(request) else {
            respondJSONError(connection, status: 403, code: "forbidden_origin")
            return
        }
        if let transferEncoding = request.headers["transfer-encoding"],
           transferEncoding.lowercased().contains("chunked") {
            respondJSONError(connection, status: 411, code: "length_required")
            return
        }
        guard let contentLength = request.contentLength else {
            respondJSONError(connection, status: 411, code: "length_required")
            return
        }
        guard contentLength <= maxUploadFileBytes else {
            respondJSONError(connection, status: 413, code: "file_too_large")
            return
        }

        let incomingDir = store.paths.incomingTempURL
        do {
            try store.paths.prepare()
            try FileManager.default.createDirectory(at: incomingDir, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: incomingDir.path)
        } catch {
            respondJSONError(connection, status: 500, code: "storage_unavailable")
            return
        }

        if !hasSufficientDiskSpace(at: incomingDir, requiredBytes: contentLength) {
            respondJSONError(connection, status: 507, code: "insufficient_storage")
            return
        }

        let rawFileName = extractUploadFileName(from: request)
        let mimeHint = extractUploadMIMETypeHint(from: request)
        let tempFileURL = incomingDir.appendingPathComponent("\(UUID().uuidString).part")
        var didMoveTempFile = false
        defer {
            if !didMoveTempFile {
                try? FileManager.default.removeItem(at: tempFileURL)
            }
        }

        guard FileManager.default.createFile(
            atPath: tempFileURL.path,
            contents: nil,
            attributes: [.posixPermissions: 0o600]
        ) else {
            respondJSONError(connection, status: 500, code: "temp_file_failed")
            return
        }

        if shouldSendContinue(request, initialBodyCount: initialBody.count, expectedLength: contentLength) {
            await sendContinueIfNeeded(on: connection)
        }

        do {
            try await streamBodyToFile(
                from: connection,
                initialBody: initialBody,
                expectedLength: contentLength,
                destinationURL: tempFileURL
            )
        } catch UploadReceiveError.timedOut {
            respondJSONError(connection, status: 408, code: "upload_timeout")
            return
        } catch UploadReceiveError.writeFailed {
            respondJSONError(connection, status: 500, code: "write_failed")
            return
        } catch {
            respondJSONError(connection, status: 400, code: "incomplete_upload")
            return
        }

        do {
            let created = try await store.addUploadedFile(
                fromTemporaryURL: tempFileURL,
                originalName: rawFileName,
                mimeTypeHint: mimeHint,
                source: .phone
            )
            didMoveTempFile = true

            let state = await store.currentState()
            let publicState = PublicState.from(
                snapshot: SharedSnapshot(state: state),
                token: token,
                maxUploadBytes: maxUploadFileBytes
            )
            let prefix = token.isEmpty ? "" : "/s/\(token)"
            let publicFile = PublicFile(
                id: created.id.uuidString,
                name: created.name,
                size: created.size,
                mimeType: created.mimeType,
                createdAt: created.createdAt,
                downloadPath: "\(prefix)/download/\(created.id.uuidString)",
                isPinned: created.isPinned,
                isLocked: created.isLocked,
                source: created.source
            )
            onIncomingItem?(.file(created))

            let responseBody = encodeJSON(UploadFileResponse(item: publicFile, state: publicState))
            respond(
                connection,
                status: 201,
                contentType: "application/json; charset=utf-8",
                body: responseBody,
                cacheControl: "no-store",
                headOnly: false
            )
        } catch StoreError.unsupportedFileType {
            respondJSONError(connection, status: 415, code: "unsupported_file_type")
        } catch {
            respondJSONError(connection, status: 500, code: "store_failed")
        }
    }

    private func isAllowedPOSTOrigin(_ request: HTTPRequest) -> Bool {
        guard let origin = request.headers["origin"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !origin.isEmpty else {
            return true
        }
        guard origin.lowercased() != "null",
              let originURL = URL(string: origin),
              let originHost = originURL.host?.lowercased(),
              let rawHostHeader = request.headers["host"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !rawHostHeader.isEmpty else {
            return false
        }
        let originAuthority: String
        if let originPort = originURL.port {
            originAuthority = "\(originHost):\(originPort)"
        } else {
            originAuthority = originHost
        }
        if rawHostHeader == originAuthority {
            return true
        }
        if originURL.port == nil {
            let defaultPort = originURL.scheme?.lowercased() == "https" ? 443 : 80
            return rawHostHeader == "\(originHost):\(defaultPort)"
        }
        return false
    }

    private func extractUploadFileName(from request: HTTPRequest) -> String {
        if let rawHeader = request.headers["x-file-name"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawHeader.isEmpty {
            let decoded = rawHeader.removingPercentEncoding ?? rawHeader
            if !decoded.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return decoded
            }
        }
        if let queryName = request.queryValue(named: "name"),
           !queryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return queryName
        }
        return "upload"
    }

    private func extractUploadMIMETypeHint(from request: HTTPRequest) -> String? {
        let candidate = request.headers["x-file-type"] ?? request.headers["content-type"]
        guard let raw = candidate?.split(separator: ";").first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !raw.isEmpty,
              raw != "application/octet-stream" else {
            return nil
        }
        return raw
    }

    private func hasSufficientDiskSpace(at directoryURL: URL, requiredBytes: Int64) -> Bool {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]
        guard let values = try? directoryURL.resourceValues(forKeys: keys) else {
            return true
        }
        let available: Int64?
        if let important = values.volumeAvailableCapacityForImportantUsage {
            available = important
        } else if let standard = values.volumeAvailableCapacity {
            available = Int64(standard)
        } else {
            available = nil
        }
        guard let available else { return true }
        return available >= requiredBytes + Self.minimumFreeDiskReserveBytes
    }

    private func shouldSendContinue(_ request: HTTPRequest, initialBodyCount: Int, expectedLength: Int64) -> Bool {
        guard Int64(initialBodyCount) < expectedLength,
              let expect = request.headers["expect"]?.lowercased() else {
            return false
        }
        return expect.contains("100-continue")
    }

    private func sendContinueIfNeeded(on connection: NWConnection) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let response = Data("HTTP/1.1 100 Continue\r\n\r\n".utf8)
            connection.send(content: response, completion: .contentProcessed { _ in
                continuation.resume()
            })
        }
    }

    private func readBodyData(
        from connection: NWConnection,
        initialBody: Data,
        expectedLength: Int64
    ) async throws -> Data {
        let targetCount = Int(expectedLength)
        if targetCount == 0 {
            return Data()
        }
        if initialBody.count >= targetCount {
            return Data(initialBody.prefix(targetCount))
        }

        return try await withCheckedThrowingContinuation { continuation in
            let receiver = MemoryBodyReceiver(
                connection: connection,
                queue: queue,
                initialBody: initialBody,
                expectedLength: targetCount,
                idleTimeout: Self.uploadIdleTimeoutSeconds,
                continuation: continuation
            )
            receiver.start()
        }
    }

    private func streamBodyToFile(
        from connection: NWConnection,
        initialBody: Data,
        expectedLength: Int64,
        destinationURL: URL
    ) async throws {
        if expectedLength == 0 {
            return
        }
        let handle: FileHandle
        do {
            handle = try FileHandle(forWritingTo: destinationURL)
        } catch {
            throw UploadReceiveError.writeFailed
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let receiver = FileBodyStreamReceiver(
                connection: connection,
                queue: queue,
                fileHandle: handle,
                initialBody: initialBody,
                expectedLength: expectedLength,
                chunkSize: Self.streamChunkSize,
                idleTimeout: Self.uploadIdleTimeoutSeconds,
                continuation: continuation
            )
            receiver.start()
        }
    }

    private func validatedShareSubpath(from path: String) -> String? {
        guard path.hasPrefix("/s/") else { return nil }
        let remainder = path.dropFirst(3)
        let candidateToken: Substring
        let subPath: String
        if let slashIndex = remainder.firstIndex(of: "/") {
            candidateToken = remainder[..<slashIndex]
            subPath = String(remainder[remainder.index(after: slashIndex)...])
        } else {
            candidateToken = remainder
            subPath = ""
        }
        guard !candidateToken.isEmpty, HTTPHeaders.constantTimeEqual(String(candidateToken), token) else {
            return nil
        }
        return subPath
    }

    private func streamFile(
        _ file: SharedFile,
        fileURL: URL,
        request: HTTPRequest,
        headOnly: Bool,
        connection: NWConnection
    ) {
        do {
            let resourceValues = try fileURL.resourceValues(forKeys: [.fileSizeKey])
            let total = Int64(resourceValues.fileSize ?? Int(file.size))

            var start: Int64 = 0
            var length: Int64 = total
            var isPartial = false

            if let rangeHeader = request.headers["range"] {
                guard let parsed = HTTPRange.parse(rangeHeader, total: total) else {
                    respond(
                        connection,
                        status: 416,
                        contentType: "text/plain; charset=utf-8",
                        body: Data(),
                        cacheControl: "private, no-store",
                        extraHeaders: [
                            ("Content-Range", "bytes */\(total)"),
                            ("Accept-Ranges", "bytes")
                        ],
                        headOnly: true
                    )
                    return
                }
                start = parsed.lowerBound
                length = parsed.upperBound - parsed.lowerBound + 1
                isPartial = true
            }

            let status = isPartial ? 206 : 200
            let serveInline = request.queryValue(named: "inline") == "1"
                && HTTPHeaders.isSafeInlineImage(mimeType: file.mimeType)
            var headers: [(String, String)] = [
                ("Content-Disposition", HTTPHeaders.contentDisposition(fileName: file.name, inline: serveInline)),
                ("Accept-Ranges", "bytes")
            ]
            if isPartial {
                let end = start + length - 1
                headers.append(("Content-Range", "bytes \(start)-\(end)/\(total)"))
            }

            let head = HTTPHeaders.formatResponseHead(
                status: status,
                contentType: file.mimeType,
                contentLength: length,
                cacheControl: "private, no-store",
                extraHeaders: headers
            )

            if headOnly || length == 0 {
                connection.send(content: head, completion: .contentProcessed { _ in
                    connection.cancel()
                })
                return
            }

            let handle = try FileHandle(forReadingFrom: fileURL)
            if start > 0 {
                try handle.seek(toOffset: UInt64(start))
            }

            connection.send(content: head, completion: .contentProcessed { [weak self] error in
                if error != nil {
                    try? handle.close()
                    connection.cancel()
                    return
                }
                self?.sendNextChunk(from: handle, remaining: length, on: connection)
            })
        } catch {
            respond(
                connection,
                status: 500,
                contentType: "text/plain; charset=utf-8",
                body: Data("Unable to read file".utf8),
                headOnly: headOnly
            )
        }
    }

    private func sendNextChunk(from handle: FileHandle, remaining: Int64, on connection: NWConnection) {
        guard remaining > 0 else {
            try? handle.close()
            connection.cancel()
            return
        }

        let toRead = Int(min(Int64(Self.streamChunkSize), remaining))
        do {
            guard let chunk = try handle.read(upToCount: toRead), !chunk.isEmpty else {
                try? handle.close()
                connection.cancel()
                return
            }
            let nextRemaining = remaining - Int64(chunk.count)
            connection.send(content: chunk, completion: .contentProcessed { [weak self] error in
                if error != nil || nextRemaining <= 0 {
                    try? handle.close()
                    connection.cancel()
                    return
                }
                self?.sendNextChunk(from: handle, remaining: nextRemaining, on: connection)
            })
        } catch {
            try? handle.close()
            connection.cancel()
        }
    }

    private func respondJSONError(_ connection: NWConnection, status: Int, code: String) {
        let body = encodeJSON(APIErrorResponse(error: code))
        respond(
            connection,
            status: status,
            contentType: "application/json; charset=utf-8",
            body: body,
            cacheControl: "no-store",
            headOnly: false
        )
    }

    private func encodeJSON<T: Encodable>(_ value: T) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(value)) ?? Data("{}".utf8)
    }

    private func respond(
        _ connection: NWConnection,
        status: Int,
        contentType: String,
        body: Data,
        cacheControl: String = "no-store",
        extraHeaders: [(String, String)] = [],
        headOnly: Bool
    ) {
        let head = HTTPHeaders.formatResponseHead(
            status: status,
            contentType: contentType,
            contentLength: Int64(body.count),
            cacheControl: cacheControl,
            extraHeaders: extraHeaders
        )
        let payload = headOnly ? head : (head + body)
        connection.send(content: payload, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}

public enum ServerError: LocalizedError, Sendable {
    case portUnavailable
    public var errorDescription: String? { "No local network port is available." }
}

private enum UploadReceiveError: Error {
    case incomplete
    case timedOut
    case writeFailed
}

private struct UploadTextRequest: Decodable {
    let text: String
}

private struct UploadTextResponse: Encodable {
    let item: PublicText
    let state: PublicState
}

private struct UploadFileResponse: Encodable {
    let item: PublicFile
    let state: PublicState
}

private struct APIErrorResponse: Encodable {
    let error: String
}

private final class MemoryBodyReceiver: @unchecked Sendable {
    private let lock = NSLock()
    private let connection: NWConnection
    private let queue: DispatchQueue
    private let expectedLength: Int
    private let idleTimeout: TimeInterval
    private var buffer: Data
    private var timeoutWorkItem: DispatchWorkItem?
    private var continuation: CheckedContinuation<Data, Error>?
    private var activeRetention: MemoryBodyReceiver?

    init(
        connection: NWConnection,
        queue: DispatchQueue,
        initialBody: Data,
        expectedLength: Int,
        idleTimeout: TimeInterval,
        continuation: CheckedContinuation<Data, Error>
    ) {
        self.connection = connection
        self.queue = queue
        self.expectedLength = expectedLength
        self.idleTimeout = idleTimeout
        self.buffer = Data(capacity: expectedLength)
        self.buffer.append(initialBody.prefix(expectedLength))
        self.continuation = continuation
    }

    func start() {
        lock.withLock { activeRetention = self }
        queue.async {
            if self.buffer.count >= self.expectedLength {
                self.finish(.success(self.buffer))
                return
            }
            self.armTimeout()
            self.receiveNext()
        }
    }

    private func armTimeout() {
        timeoutWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.finish(.failure(UploadReceiveError.timedOut))
        }
        timeoutWorkItem = item
        queue.asyncAfter(deadline: .now() + idleTimeout, execute: item)
    }

    private func receiveNext() {
        let remaining = expectedLength - buffer.count
        guard remaining > 0 else {
            finish(.success(buffer))
            return
        }
        connection.receive(minimumIncompleteLength: 1, maximumLength: min(remaining, 64 * 1024)) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                let toAppend = min(data.count, self.expectedLength - self.buffer.count)
                if toAppend > 0 {
                    self.buffer.append(data.prefix(toAppend))
                }
                self.armTimeout()
            }
            if self.buffer.count >= self.expectedLength {
                self.finish(.success(self.buffer))
            } else if error != nil || isComplete {
                self.finish(.failure(UploadReceiveError.incomplete))
            } else {
                self.receiveNext()
            }
        }
    }

    private func finish(_ result: Result<Data, Error>) {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        let pending: CheckedContinuation<Data, Error>? = lock.withLock {
            let current = continuation
            continuation = nil
            activeRetention = nil
            return current
        }
        guard let pending else { return }
        pending.resume(with: result)
    }
}

private final class FileBodyStreamReceiver: @unchecked Sendable {
    private let lock = NSLock()
    private let connection: NWConnection
    private let queue: DispatchQueue
    private let fileHandle: FileHandle
    private let initialBody: Data
    private let expectedLength: Int64
    private let chunkSize: Int
    private let idleTimeout: TimeInterval
    private var bytesWritten: Int64 = 0
    private var timeoutWorkItem: DispatchWorkItem?
    private var continuation: CheckedContinuation<Void, Error>?
    private var activeRetention: FileBodyStreamReceiver?

    init(
        connection: NWConnection,
        queue: DispatchQueue,
        fileHandle: FileHandle,
        initialBody: Data,
        expectedLength: Int64,
        chunkSize: Int,
        idleTimeout: TimeInterval,
        continuation: CheckedContinuation<Void, Error>
    ) {
        self.connection = connection
        self.queue = queue
        self.fileHandle = fileHandle
        self.initialBody = initialBody
        self.expectedLength = expectedLength
        self.chunkSize = chunkSize
        self.idleTimeout = idleTimeout
        self.continuation = continuation
    }

    func start() {
        lock.withLock { activeRetention = self }
        queue.async {
            if !self.initialBody.isEmpty {
                let limit = Int(min(Int64(self.initialBody.count), self.expectedLength))
                if limit > 0 {
                    do {
                        try self.fileHandle.write(contentsOf: self.initialBody.prefix(limit))
                        self.bytesWritten += Int64(limit)
                    } catch {
                        self.finish(.failure(UploadReceiveError.writeFailed))
                        return
                    }
                }
            }
            if self.bytesWritten >= self.expectedLength {
                self.finish(.success(()))
                return
            }
            self.armTimeout()
            self.receiveNext()
        }
    }

    private func armTimeout() {
        timeoutWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.finish(.failure(UploadReceiveError.timedOut))
        }
        timeoutWorkItem = item
        queue.asyncAfter(deadline: .now() + idleTimeout, execute: item)
    }

    private func receiveNext() {
        let remaining = expectedLength - bytesWritten
        guard remaining > 0 else {
            finish(.success(()))
            return
        }
        let maxRead = Int(min(Int64(chunkSize), remaining))
        connection.receive(minimumIncompleteLength: 1, maximumLength: maxRead) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                let allowed = Int(min(Int64(data.count), self.expectedLength - self.bytesWritten))
                if allowed > 0 {
                    do {
                        try self.fileHandle.write(contentsOf: data.prefix(allowed))
                        self.bytesWritten += Int64(allowed)
                    } catch {
                        self.finish(.failure(UploadReceiveError.writeFailed))
                        return
                    }
                }
                self.armTimeout()
            }
            if self.bytesWritten >= self.expectedLength {
                self.finish(.success(()))
            } else if error != nil || isComplete {
                self.finish(.failure(UploadReceiveError.incomplete))
            } else {
                self.receiveNext()
            }
        }
    }

    private func finish(_ result: Result<Void, Error>) {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        try? fileHandle.close()
        let pending: CheckedContinuation<Void, Error>? = lock.withLock {
            let current = continuation
            continuation = nil
            activeRetention = nil
            return current
        }
        guard let pending else { return }
        pending.resume(with: result)
    }
}

private final class ListenerBindBox: @unchecked Sendable {
    private let lock = NSLock()
    private weak var listener: NWListener?
    private var continuation: CheckedContinuation<(NWListener, UInt16), Error>?

    init(listener: NWListener, continuation: CheckedContinuation<(NWListener, UInt16), Error>) {
        self.listener = listener
        self.continuation = continuation
    }

    func finish(_ result: Result<(NWListener, UInt16), Error>) {
        let pending: (CheckedContinuation<(NWListener, UInt16), Error>?, NWListener?) = lock.withLock {
            let current = continuation
            let currentListener = listener
            continuation = nil
            listener = nil
            return (current, currentListener)
        }
        guard let continuation = pending.0 else { return }
        switch result {
        case .success(let value):
            continuation.resume(returning: value)
        case .failure(let error):
            pending.1?.cancel()
            continuation.resume(throwing: error)
        }
    }
}
