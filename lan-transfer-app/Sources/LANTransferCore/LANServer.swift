import Foundation
import Network

public final class LANServer: @unchecked Sendable {
    public static let defaultPort: UInt16 = 34567
    private static let streamChunkSize = 64 * 1024
    private static let maxHeaderSize = 64 * 1024

    private let store: LocalStore
    private let token: String
    private let queue = DispatchQueue(label: "com.lantransfer.server")
    private let lock = NSLock()
    private var listener: NWListener?
    private var boundPort: UInt16 = 0

    public var port: UInt16 {
        lock.lock()
        defer { lock.unlock() }
        return boundPort
    }

    public init(store: LocalStore, token: String) {
        self.store = store
        self.token = token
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

            let headerDelimiter = Data("\r\n\r\n".utf8)
            if buffer.range(of: headerDelimiter) == nil, error == nil, !isComplete, buffer.count < Self.maxHeaderSize {
                self.receiveRequest(on: connection, accumulated: buffer)
                return
            }

            guard error == nil, let request = try? HTTPRequest.parse(buffer) else {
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
                await self.route(request, connection: connection)
            }
        }
    }

    private func route(_ request: HTTPRequest, connection: NWConnection) async {
        let isHead = request.method == "HEAD"
        guard request.method == "GET" || isHead else {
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

        if subPath.isEmpty || subPath == "index.html" {
            let state = await store.currentState()
            let snapshot = SharedSnapshot(state: state)
            let html = PhonePage.html(snapshot: snapshot, token: token)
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
            let body = PublicState.from(snapshot: snapshot, token: token).encodedData()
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
