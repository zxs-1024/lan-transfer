import Foundation
import Network
import LANTransferCore

@main
struct AppChecks {
    static func main() async throws {
        // Baseline checks
        try checkHTTPRanges()
        try await checkStore()
        try checkPhonePage()
        try checkTokenizedPhoneDownloads()
        try await checkTextAppearsInPhonePayload()
        try await checkRepeatedTextAdds()

        // Core & protocol checks
        try checkHTTPRequestParsing()
        try checkHTTPRangeEdgeCases()
        try checkConstantTimeEqualAndHeaders()
        try checkSafeInlineImageAllowlist()
        try checkFileCategoryClassification()
        try checkURLDetector()
        try await checkLocalStoreFullLifecycle()
        try checkLocalizationParity()
        try checkPhonePageStructureAndEscaping()
        try checkQRCodeGeneration()
        try await checkLANServerIntegration()

        print("LAN Transfer checks passed (17/17)")
    }

    // MARK: - Baseline Checks

    private static func checkHTTPRanges() throws {
        guard HTTPRange.parse("bytes=2-5", total: 10) == 2...5,
              HTTPRange.parse("bytes=-3", total: 10) == 7...9,
              HTTPRange.parse("bytes=8-", total: 10) == 8...9,
              HTTPRange.parse("bytes=12-20", total: 10) == nil,
              HTTPRange.parse("items=0-1", total: 10) == nil else {
            throw CheckError.failed("HTTP Range parsing")
        }
    }

    private static func checkStore() async throws {
        let root = makeTempDir("LANTransferChecks")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalStore(paths: AppPaths(rootURL: root))
        _ = try await store.addText("hello")
        _ = try await store.addText("world")
        let state = await store.currentState()
        guard state.texts.map(\.text) == ["world", "hello"] else {
            throw CheckError.failed("text ordering")
        }
        try await store.removeText(id: state.texts[0].id)
        guard await store.currentState().texts.count == 1 else {
            throw CheckError.failed("text removal")
        }
    }

    private static func checkPhonePage() throws {
        let input = "</script><script>alert(1)</script>"
        let state = SharedState(texts: [SharedText(id: UUID(), text: input, createdAt: Date())])
        let html = PhonePage.html(snapshot: SharedSnapshot(state: state, hostName: "test-host"))
        guard html.contains("<\\/script>") else { throw CheckError.failed("phone page escaping") }
    }

    private static func checkTokenizedPhoneDownloads() throws {
        let file = SharedFile(
            id: UUID(),
            name: "sample.zip",
            storedFileName: "sample.data",
            mimeType: "application/zip",
            size: 1024,
            createdAt: Date()
        )
        let html = PhonePage.html(snapshot: SharedSnapshot(state: SharedState(files: [file])), token: "test-token")
        guard let payloadStart = html.range(of: "type=\"application/json\">"),
              let payloadEnd = html.range(of: "</script>", range: payloadStart.upperBound..<html.endIndex) else {
            throw CheckError.failed("phone JSON payload")
        }
        let json = String(html[payloadStart.upperBound..<payloadEnd.lowerBound])
        struct Payload: Decodable {
            struct File: Decodable { let downloadPath: String }
            let apiStatePath: String
            let files: [File]
        }
        let payload = try JSONDecoder().decode(Payload.self, from: Data(json.utf8))
        guard payload.files.first?.downloadPath == "/s/test-token/download/\(file.id.uuidString)",
              payload.apiStatePath == "/s/test-token/api/state" else {
            throw CheckError.failed("tokenized phone download URL")
        }
    }

    private static func checkTextAppearsInPhonePayload() async throws {
        let root = makeTempDir("LANTransferTextCheck")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalStore(paths: AppPaths(rootURL: root))
        let text = try await store.addText("clipboard text")
        let state = await store.currentState()
        let html = PhonePage.html(snapshot: SharedSnapshot(state: state), token: "token")
        guard html.contains("clipboard text") else {
            throw CheckError.failed("shared text missing from phone payload")
        }
        guard state.texts.first?.id == text.id else {
            throw CheckError.failed("text store did not return saved item")
        }
    }

    private static func checkRepeatedTextAdds() async throws {
        let root = makeTempDir("LANTransferRepeatedText")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalStore(paths: AppPaths(rootURL: root))
        _ = try await store.addText("same text")
        _ = try await store.addText("same text")
        let items = await store.currentState().texts
        guard items.count == 2, items.allSatisfy({ $0.text == "same text" }) else {
            throw CheckError.failed("repeated text additions")
        }
    }

    // MARK: - Expanded Unit Checks

    private static func checkHTTPRequestParsing() throws {
        let raw = Data("GET /s/abc123/?lang=zh&inline=1 HTTP/1.1\r\nHost: localhost\r\nRange: bytes=0-9\r\n\r\n".utf8)
        let req = try HTTPRequest.parse(raw)
        guard req.method == "GET",
              req.path == "/s/abc123/",
              req.query == "lang=zh&inline=1",
              req.queryValue(named: "lang") == "zh",
              req.queryValue(named: "inline") == "1",
              req.queryValue(named: "missing") == nil,
              req.headers["host"] == "localhost",
              req.headers["range"] == "bytes=0-9" else {
            throw CheckError.failed("HTTPRequest query splitting")
        }

        let headRaw = Data("head /s/abc123/index.html HTTP/1.1\r\n\r\n".utf8)
        let headReq = try HTTPRequest.parse(headRaw)
        guard headReq.method == "HEAD", headReq.path == "/s/abc123/index.html", headReq.query == nil else {
            throw CheckError.failed("HTTPRequest HEAD parsing")
        }

        for invalid in ["", "BROKEN", "GET relative HTTP/1.1\r\n\r\n", "GET /incomplete HTTP/1.1\r\n"] {
            if (try? HTTPRequest.parse(Data(invalid.utf8))) != nil {
                throw CheckError.failed("HTTPRequest rejected invalid input: \(invalid)")
            }
        }
    }

    private static func checkHTTPRangeEdgeCases() throws {
        guard HTTPRange.parse("bytes=0-0", total: 0) == nil,
              HTTPRange.parse("bytes=-1", total: 0) == nil,
              HTTPRange.parse("bytes=0-1,2-3", total: 10) == nil,
              HTTPRange.parse("bytes=5-2", total: 10) == nil,
              HTTPRange.parse("bytes=5-99", total: 10) == 5...9,
              HTTPRange.parse("bytes=-50", total: 10) == 0...9,
              HTTPRange.parse("bytes=0-0", total: 1) == 0...0 else {
            throw CheckError.failed("HTTP Range edge cases")
        }
    }

    private static func checkConstantTimeEqualAndHeaders() throws {
        guard HTTPHeaders.constantTimeEqual("secret-token-123", "secret-token-123"),
              !HTTPHeaders.constantTimeEqual("secret-token-123", "secret-token-124"),
              !HTTPHeaders.constantTimeEqual("secret", "secret-longer"),
              !HTTPHeaders.constantTimeEqual("", "a"),
              HTTPHeaders.constantTimeEqual("", "") else {
            throw CheckError.failed("constantTimeEqual")
        }

        let cd = HTTPHeaders.contentDisposition(fileName: "测试 \"report\"; v1.pdf")
        guard cd.hasPrefix("attachment; filename=\""),
              !cd.contains("\r"),
              !cd.contains("\n"),
              cd.contains("filename*=UTF-8''"),
              cd.contains("%E6%B5%8B%E8%AF%95"),
              !cd.contains("filename=\"测试") else {
            throw CheckError.failed("RFC 5987 contentDisposition: \(cd)")
        }

        let inlineCD = HTTPHeaders.contentDisposition(fileName: "photo.png", inline: true)
        guard inlineCD.hasPrefix("inline; filename=\"photo.png\"") else {
            throw CheckError.failed("inline contentDisposition: \(inlineCD)")
        }

        let headData = HTTPHeaders.formatResponseHead(
            status: 200,
            contentType: "text/plain; charset=utf-8",
            contentLength: 5,
            cacheControl: "no-store",
            extraHeaders: [("Cache-Control", "private, no-store")]
        )
        let headText = String(data: headData, encoding: .utf8) ?? ""
        let cacheMatches = headText.components(separatedBy: "\r\n").filter { $0.lowercased().hasPrefix("cache-control:") }
        guard cacheMatches.count == 1,
              cacheMatches[0] == "Cache-Control: private, no-store",
              headText.contains("X-Frame-Options: DENY"),
              headText.contains("Permissions-Policy:"),
              headText.contains("X-Content-Type-Options: nosniff"),
              headText.contains("Referrer-Policy: no-referrer") else {
            throw CheckError.failed("HTTP response header deduplication & security headers")
        }
    }

    private static func checkSafeInlineImageAllowlist() throws {
        for safe in ["image/png", "image/jpeg", "image/gif", "image/webp", "image/avif", "IMAGE/PNG; charset=binary"] {
            guard HTTPHeaders.isSafeInlineImage(mimeType: safe) else {
                throw CheckError.failed("expected safe inline image MIME: \(safe)")
            }
        }
        for unsafe in ["image/svg+xml", "text/html", "application/pdf", "application/octet-stream", ""] {
            guard !HTTPHeaders.isSafeInlineImage(mimeType: unsafe) else {
                throw CheckError.failed("expected unsafe inline MIME rejected: \(unsafe)")
            }
        }
    }

    private static func checkFileCategoryClassification() throws {
        guard FileCategory.classify(mimeType: "image/png", fileName: "a.bin") == .image,
              FileCategory.classify(mimeType: "application/octet-stream", fileName: "clip.MOV") == .video,
              FileCategory.classify(mimeType: "audio/mpeg", fileName: "track.mp3") == .audio,
              FileCategory.classify(mimeType: "application/octet-stream", fileName: "bundle.tar.gz") == .archive,
              FileCategory.classify(mimeType: "application/pdf", fileName: "notes.pdf") == .document,
              FileCategory.classify(mimeType: "application/octet-stream", fileName: "unknown.xyz") == .other else {
            throw CheckError.failed("FileCategory classification")
        }
    }

    private static func checkURLDetector() throws {
        let sample = "Check https://example.com/docs, also (http://192.168.1.5:8080/test). Ignore javascript:alert(1) and dup https://example.com/docs!"
        let urls = URLDetector.extractHTTPURLs(from: sample)
        guard urls.map(\.absoluteString) == ["https://example.com/docs", "http://192.168.1.5:8080/test"] else {
            throw CheckError.failed("URLDetector extraction: \(urls.map(\.absoluteString))")
        }
    }

    private static func checkLocalStoreFullLifecycle() async throws {
        let root = makeTempDir("LANTransferStoreLifecycle")
        defer { try? FileManager.default.removeItem(at: root) }
        let paths = AppPaths(rootURL: root)
        try paths.prepare()

        // Create a stale legacy state.json.tmp file to verify atomic save recovers cleanly
        let staleTmp = paths.rootURL.appendingPathComponent("state.json.tmp")
        try Data("stale".utf8).write(to: staleTmp)

        let store = LocalStore(paths: paths)
        _ = try await store.load()
        guard !FileManager.default.fileExists(atPath: staleTmp.path) else {
            throw CheckError.failed("stale temp file cleanup on load")
        }

        // Validation errors
        do {
            _ = try await store.addText("   \n\t ")
            throw CheckError.failed("expected emptyText error")
        } catch let error as StoreError where error == .emptyText {}

        do {
            _ = try await store.addText(String(repeating: "a", count: LocalStore.maximumTextLength + 1))
            throw CheckError.failed("expected textTooLong error")
        } catch let error as StoreError where error == .textTooLong {}

        // Directory rejected cleanly
        let folderURL = root.appendingPathComponent("some-dir", isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        do {
            _ = try await store.addFile(from: folderURL)
            throw CheckError.failed("expected unsupportedFileType error")
        } catch let error as StoreError where error == .unsupportedFileType {}

        // 20-item text cap
        for i in 1...25 {
            _ = try await store.addText("msg-\(i)")
        }
        let cappedTexts = await store.currentState().texts
        guard cappedTexts.count == LocalStore.maximumTextItems,
              cappedTexts.first?.text == "msg-25",
              cappedTexts.last?.text == "msg-6" else {
            throw CheckError.failed("20-item text pruning")
        }

        // Add file + reload persistence + clearAllFiles removes disk copy
        let sampleSource = root.appendingPathComponent("sample-中文.txt")
        let sampleBytes = Data("hello lan transfer".utf8)
        try sampleBytes.write(to: sampleSource)

        let addedFile = try await store.addFile(from: sampleSource)
        let storedURL = await store.fileURL(for: addedFile)
        guard FileManager.default.fileExists(atPath: storedURL.path),
              try Data(contentsOf: storedURL) == sampleBytes else {
            throw CheckError.failed("stored file copy verification")
        }

        let reloadedStore = LocalStore(paths: paths)
        let reloaded = try await reloadedStore.load()
        guard reloaded.files.count == 1,
              reloaded.files[0].id == addedFile.id,
              reloaded.texts.count == LocalStore.maximumTextItems else {
            throw CheckError.failed("LocalStore reload persistence")
        }

        try await reloadedStore.clearAllFiles()
        try await reloadedStore.clearAllTexts()
        let cleared = await reloadedStore.currentState()
        guard cleared.files.isEmpty,
              cleared.texts.isEmpty,
              !FileManager.default.fileExists(atPath: storedURL.path) else {
            throw CheckError.failed("clearAllFiles / clearAllTexts")
        }
    }

    private static func checkLocalizationParity() throws {
        for key in LocalizedKey.allCases {
            guard !key.english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !key.chinese.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CheckError.failed("empty localization for \(key)")
            }
        }
        guard LocalizedKey.filesAddedToast(count: 1, language: .en) == "Added 1 file",
              LocalizedKey.filesAddedToast(count: 3, language: .en) == "Added 3 files",
              LocalizedKey.filesAddedToast(count: 3, language: .zh) == "已添加 3 个文件",
              LocalizedKey.countLabel(count: 1, files: true, language: .en) == "1 file",
              LocalizedKey.countLabel(count: 2, files: false, language: .zh) == "2 条文本" else {
            throw CheckError.failed("localization formatting helpers")
        }
    }

    private static func checkPhonePageStructureAndEscaping() throws {
        let tricky = "</script>\u{2028}line-sep\u{2029}para-sep"
        let state = SharedState(texts: [SharedText(id: UUID(), text: tricky, createdAt: Date())])
        let html = PhonePage.html(snapshot: SharedSnapshot(state: state, hostName: "MacBook-Pro"), token: "tok123")

        guard html.contains("<\\/script>"),
              html.contains("\\u2028"),
              html.contains("\\u2029"),
              html.contains("viewport-fit=cover"),
              html.contains("[hidden]"),
              html.contains("display: none !important;"),
              html.contains("prefers-color-scheme: dark"),
              html.contains("--accent: #0B6BCB"),
              html.contains("--accent: #38BDF8"),
              html.contains("id=\"airbeam-bg\""),
              html.contains("rel=\"icon\" type=\"image/svg+xml\""),
              html.contains("backdrop-filter: blur(16px)"),
              html.contains("id=\"lightbox\""),
              html.contains("id=\"searchInput\""),
              html.contains("url-chip"),
              html.contains("inline=1"),
              html.contains("area.readOnly = true"),
              html.contains("env(safe-area-inset-bottom)"),
              html.contains("role=\"list\""),
              html.contains("setAttribute('role', 'listitem')"),
              html.contains("setAttribute('aria-expanded'"),
              html.contains("/s/tok123/api/state"),
              !html.contains("▣"),
              !html.contains("⧉") else {
            throw CheckError.failed("PhonePage parity structure & escaping")
        }
    }

    private static func checkQRCodeGeneration() throws {
        guard QRCode.image(from: "") == nil,
              let image = QRCode.image(from: "http://192.168.1.10:34567/s/token/", size: 200),
              image.size.width == 200,
              image.size.height == 200 else {
            throw CheckError.failed("QRCode generation")
        }
    }

    // MARK: - Live Loopback Integration Check

    private static func checkLANServerIntegration() async throws {
        let root = makeTempDir("LANTransferServerCheck")
        defer { try? FileManager.default.removeItem(at: root) }
        let paths = AppPaths(rootURL: root)
        try paths.prepare()
        let store = LocalStore(paths: paths)

        // Create a 150 KB binary file (exceeds 64 KB chunk size), 0-byte file, PNG file, and SVG file
        let bigFileSource = root.appendingPathComponent("测试-archive.bin")
        var bigBytes = Data(count: 150 * 1024)
        for i in 0..<bigBytes.count {
            bigBytes[i] = UInt8(i % 251)
        }
        try bigBytes.write(to: bigFileSource)

        let emptyFileSource = root.appendingPathComponent("empty.txt")
        try Data().write(to: emptyFileSource)

        let pngFileSource = root.appendingPathComponent("preview.png")
        let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        try pngBytes.write(to: pngFileSource)

        let svgFileSource = root.appendingPathComponent("vector.svg")
        let svgBytes = Data("<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>".utf8)
        try svgBytes.write(to: svgFileSource)

        let addedBig = try await store.addFile(from: bigFileSource)
        let addedEmpty = try await store.addFile(from: emptyFileSource)
        let addedPNG = try await store.addFile(from: pngFileSource)
        let addedSVG = try await store.addFile(from: svgFileSource)
        _ = try await store.addText("integration-hello https://example.com")

        let token = "integration_token_0123456789abcdef"
        let server = LANServer(store: store, token: token)
        let port = try await server.start(preferredPort: 0)
        defer { server.stop() }

        // 1. GET with ?lang=zh returns 200 HTML + V2 CSP img-src 'self' data:
        let pageResp = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/?lang=zh HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard pageResp.status == 200,
              pageResp.header("x-frame-options") == "DENY",
              pageResp.header("permissions-policy") != nil,
              (pageResp.header("content-security-policy") ?? "").contains("img-src 'self' data:"),
              pageResp.bodyString.contains("integration-hello") else {
            throw CheckError.failed("GET /s/<token>/?lang=zh (status=\(pageResp.status))")
        }

        // 2. HEAD on share page returns 200 with Content-Length > 0 and empty body
        let headPage = try await sendRawHTTP(port: port, raw: "HEAD /s/\(token)/?lang=zh HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard headPage.status == 200,
              (Int(headPage.header("content-length") ?? "0") ?? 0) > 0,
              headPage.body.isEmpty else {
            throw CheckError.failed("HEAD /s/<token>/?lang=zh (status=\(headPage.status), body=\(headPage.body.count))")
        }

        // 3. Invalid token returns 404
        let badToken = try await sendRawHTTP(port: port, raw: "GET /s/wrong-token/ HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard badToken.status == 404 else {
            throw CheckError.failed("bad token 404 (status=\(badToken.status))")
        }

        // 4. POST returns 405 with Allow: GET, HEAD
        let postResp = try await sendRawHTTP(port: port, raw: "POST /s/\(token)/ HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: 0\r\n\r\n")
        guard postResp.status == 405,
              postResp.header("allow") == "GET, HEAD" else {
            throw CheckError.failed("POST 405 (status=\(postResp.status))")
        }

        // 5. GET /api/state returns valid JSON
        let apiResp = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/api/state HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard apiResp.status == 200,
              let decoded = try? JSONDecoder.isoDecoder.decode(PublicState.self, from: apiResp.body),
              decoded.files.count == 4,
              decoded.texts.count == 1 else {
            throw CheckError.failed("GET /s/<token>/api/state (status=\(apiResp.status))")
        }

        // 6. Full chunked download of 150 KB file + ?inline=1 ignored for non-image
        let dlResp = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedBig.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        let binInlineResp = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedBig.id.uuidString)?inline=1 HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard dlResp.status == 200,
              dlResp.body == bigBytes,
              dlResp.header("accept-ranges") == "bytes",
              dlResp.headerCount("cache-control") == 1,
              (dlResp.header("content-disposition") ?? "").hasPrefix("attachment;"),
              (dlResp.header("content-disposition") ?? "").contains("filename*=UTF-8''"),
              binInlineResp.status == 200,
              (binInlineResp.header("content-disposition") ?? "").hasPrefix("attachment;") else {
            throw CheckError.failed("chunked file download (status=\(dlResp.status), bytes=\(dlResp.body.count))")
        }

        // 7. Safe ?inline=1 image preview: PNG -> inline, PNG default -> attachment, SVG ?inline=1 -> attachment!
        let pngDefault = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedPNG.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        let pngInline = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedPNG.id.uuidString)?inline=1 HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        let svgInline = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedSVG.id.uuidString)?inline=1 HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard pngDefault.status == 200,
              (pngDefault.header("content-disposition") ?? "").hasPrefix("attachment;"),
              pngInline.status == 200,
              pngInline.body == pngBytes,
              (pngInline.header("content-disposition") ?? "").hasPrefix("inline;"),
              pngInline.header("x-content-type-options") == "nosniff",
              svgInline.status == 200,
              svgInline.body == svgBytes,
              (svgInline.header("content-disposition") ?? "").hasPrefix("attachment;"),
              svgInline.header("x-content-type-options") == "nosniff" else {
            throw CheckError.failed("?inline=1 safe raster image allowlist enforcement")
        }

        // 8. HEAD on file download returns Content-Length and 0 body bytes
        let headFile = try await sendRawHTTP(port: port, raw: "HEAD /s/\(token)/download/\(addedBig.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        guard headFile.status == 200,
              headFile.header("content-length") == "\(bigBytes.count)",
              headFile.body.isEmpty else {
            throw CheckError.failed("HEAD file download (status=\(headFile.status), body=\(headFile.body.count))")
        }

        // 9. Range 206 Partial Content
        let rangeResp = try await sendRawHTTP(
            port: port,
            raw: "GET /s/\(token)/download/\(addedBig.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\nRange: bytes=100-199\r\n\r\n"
        )
        guard rangeResp.status == 206,
              rangeResp.header("content-range") == "bytes 100-199/\(bigBytes.count)",
              rangeResp.body == bigBytes[100...199] else {
            throw CheckError.failed("Range 206 download (status=\(rangeResp.status))")
        }

        // 10. Range 416 Out of Bounds
        let badRange = try await sendRawHTTP(
            port: port,
            raw: "GET /s/\(token)/download/\(addedBig.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\nRange: bytes=999999-1000000\r\n\r\n"
        )
        guard badRange.status == 416,
              badRange.header("content-range") == "bytes */\(bigBytes.count)" else {
            throw CheckError.failed("Range 416 (status=\(badRange.status))")
        }

        // 11. 0-byte file GET 200 + Range 416
        let emptyGet = try await sendRawHTTP(port: port, raw: "GET /s/\(token)/download/\(addedEmpty.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
        let emptyRange = try await sendRawHTTP(
            port: port,
            raw: "GET /s/\(token)/download/\(addedEmpty.id.uuidString) HTTP/1.1\r\nHost: 127.0.0.1\r\nRange: bytes=0-0\r\n\r\n"
        )
        guard emptyGet.status == 200,
              emptyGet.body.isEmpty,
              emptyRange.status == 416,
              emptyRange.header("content-range") == "bytes */0" else {
            throw CheckError.failed("0-byte file GET/Range handling")
        }
    }

    // MARK: - Helpers

    private static func makeTempDir(_ prefix: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)-\(UUID().uuidString)")
    }

    private struct RawHTTPResponse {
        let status: Int
        let headers: [(String, String)]
        let body: Data

        var bodyString: String { String(data: body, encoding: .utf8) ?? "" }

        func header(_ lowerName: String) -> String? {
            headers.first { $0.0 == lowerName }?.1
        }

        func headerCount(_ lowerName: String) -> Int {
            headers.filter { $0.0 == lowerName }.count
        }
    }

    private static func sendRawHTTP(port: UInt16, raw: String) async throws -> RawHTTPResponse {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw CheckError.failed("invalid port")
        }
        return try await withCheckedThrowingContinuation { continuation in
            let session = RawHTTPClientSession(port: nwPort, rawRequest: raw, continuation: continuation)
            session.start()
        }
    }

    private final class RawHTTPClientSession: @unchecked Sendable {
        private let lock = NSLock()
        private let connection: NWConnection
        private let queue = DispatchQueue(label: "com.lantransfer.testclient")
        private let rawRequest: Data
        private var accumulated = Data()
        private var continuation: CheckedContinuation<RawHTTPResponse, Error>?

        init(port: NWEndpoint.Port, rawRequest: String, continuation: CheckedContinuation<RawHTTPResponse, Error>) {
            self.connection = NWConnection(host: .ipv4(.loopback), port: port, using: .tcp)
            self.rawRequest = Data(rawRequest.utf8)
            self.continuation = continuation
        }

        func start() {
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    self.connection.send(content: self.rawRequest, completion: .contentProcessed { error in
                        if let error {
                            self.complete(.failure(error))
                        } else {
                            self.receiveLoop()
                        }
                    })
                case .failed(let error):
                    self.complete(.failure(error))
                case .cancelled:
                    self.complete(.failure(CheckError.failed("connection cancelled")))
                default:
                    break
                }
            }

            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + 5.0) {
                self.complete(.failure(CheckError.failed("HTTP test client timeout")))
            }
        }

        private func receiveLoop() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
                if let data {
                    self.lock.withLock { self.accumulated.append(data) }
                }
                if isComplete || error != nil {
                    self.parseAndComplete()
                } else {
                    self.receiveLoop()
                }
            }
        }

        private func parseAndComplete() {
            let rawData = lock.withLock { accumulated }
            let delimiter = Data("\r\n\r\n".utf8)
            guard let range = rawData.range(of: delimiter),
                  let headText = String(data: rawData[..<range.lowerBound], encoding: .utf8) else {
                complete(.failure(CheckError.failed("malformed HTTP response")))
                return
            }
            let lines = headText.components(separatedBy: "\r\n")
            guard let statusLine = lines.first else {
                complete(.failure(CheckError.failed("missing status line")))
                return
            }
            let parts = statusLine.split(separator: " ")
            guard parts.count >= 2, let status = Int(parts[1]) else {
                complete(.failure(CheckError.failed("invalid status line: \(statusLine)")))
                return
            }
            var headers: [(String, String)] = []
            for line in lines.dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let val = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers.append((key, val))
            }
            let body = Data(rawData[range.upperBound...])
            complete(.success(RawHTTPResponse(status: status, headers: headers, body: body)))
        }

        private func complete(_ result: Result<RawHTTPResponse, Error>) {
            let pending: CheckedContinuation<RawHTTPResponse, Error>? = lock.withLock {
                let current = continuation
                continuation = nil
                return current
            }
            guard let pending else { return }
            connection.stateUpdateHandler = nil
            connection.cancel()
            pending.resume(with: result)
        }
    }
}

private extension JSONDecoder {
    static var isoDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

enum CheckError: Error, CustomStringConvertible {
    case failed(String)
    var description: String {
        switch self {
        case .failed(let name): "Check failed: \(name)"
        }
    }
}
