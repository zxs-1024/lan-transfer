import AppKit
import Foundation
import ImageIO
import Network
import UniformTypeIdentifiers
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

        // System telemetry & runner cadence checks
        try checkCPUMetricsAndWrap()
        try checkMemoryAndStorageMetrics()
        try checkBatteryParsingAndDesktopFallback()
        try checkNetworkSpeedAndCounterReset()
        try checkRunnerCadenceAndPaths()
        try checkZodiacRunnerConfigAndMigration()
        try checkCustomRunnerImageProcessorAndStore()
        try await checkPinAndReorderPersistence()
        try await checkLockProtectionAndPersistence()
        try await checkLocalStoreSaveFailureRollback()
        try checkReviewFixRegressions()

        print("LAN Transfer checks passed (28/28)")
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
        let state = SharedState(texts: [SharedText(id: UUID(), text: tricky, createdAt: Date(), isPinned: true)])
        let html = PhonePage.html(snapshot: SharedSnapshot(state: state, hostName: "MacBook-Pro"), token: "tok123")

        guard html.contains("<\\/script>"),
              html.contains("\\u2028"),
              html.contains("\\u2029"),
              html.contains("\"isPinned\":true"),
              html.contains("pin-badge"),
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

    // MARK: - System Telemetry & Runner Cadence Checks

    private static func checkCPUMetricsAndWrap() throws {
        let prev = CPUTicks(user: 100, system: 50, idle: 850, nice: 0)
        let curr = CPUTicks(user: 174, system: 103, idle: 1723, nice: 0)
        guard let metrics = CPUMetrics.compute(previous: prev, current: curr),
              abs(metrics.systemPercent - 5.3) < 0.05,
              abs(metrics.userPercent - 7.4) < 0.05,
              abs(metrics.idlePercent - 87.3) < 0.05,
              abs(metrics.totalPercent - 12.7) < 0.05 else {
            throw CheckError.failed("CPU delta calculation")
        }
        guard CPUMetrics.compute(previous: curr, current: curr) == nil else {
            throw CheckError.failed("CPU zero delta should return nil")
        }
        let reset = CPUTicks(user: 10, system: 5, idle: 100, nice: 0)
        guard CPUMetrics.compute(previous: curr, current: reset) == nil else {
            throw CheckError.failed("CPU counter reset should safely return nil")
        }
    }

    private static func checkMemoryAndStorageMetrics() throws {
        let totalMem: UInt64 = 32 * 1024 * 1024 * 1024
        let pageSize: UInt64 = 4096
        let appPages: UInt64 = (17_300_000_000 / pageSize) + 1000
        let purgeablePages: UInt64 = 1000
        let wiredPages: UInt64 = 4_800_000_000 / pageSize
        let compressedPages: UInt64 = 5_500_000_000 / pageSize

        let mem = MemoryMetrics.compute(
            totalBytes: totalMem,
            pageSize: pageSize,
            activePages: appPages,
            wiredPages: wiredPages,
            compressedPages: compressedPages,
            internalPages: appPages,
            purgeablePages: purgeablePages,
            pressureLevel: 1
        )
        guard mem.appBytes == (appPages - purgeablePages) * pageSize,
              mem.wiredBytes == wiredPages * pageSize,
              mem.compressedBytes == compressedPages * pageSize,
              mem.usedBytes == mem.appBytes + mem.wiredBytes + mem.compressedBytes,
              mem.usedPercent > 80.0 && mem.usedPercent < 81.0,
              mem.pressurePercent >= 25.0 && mem.pressurePercent <= 100.0 else {
            throw CheckError.failed("Memory calculation: \(mem)")
        }

        // Purgeable exceeding internal must never underflow
        let safeMem = MemoryMetrics.compute(
            totalBytes: totalMem,
            pageSize: pageSize,
            activePages: 0,
            wiredPages: 0,
            compressedPages: 0,
            internalPages: 10,
            purgeablePages: 100,
            pressureLevel: 0
        )
        guard safeMem.appBytes == 0, safeMem.usedBytes == 0, safeMem.usedPercent == 0 else {
            throw CheckError.failed("Memory underflow protection")
        }

        let storage = StorageMetrics.compute(totalBytes: 1_000_000_000_000, availableBytes: 411_100_000_000)
        guard abs(storage.usedPercent - 58.89) < 0.05,
              TelemetryFormatter.decimalStorage(storage.usedBytes) == "588.9 GB",
              TelemetryFormatter.decimalStorage(storage.totalBytes) == "1.0 TB" else {
            throw CheckError.failed("Storage metrics/formatting: \(storage)")
        }
    }

    private static func checkBatteryParsingAndDesktopFallback() throws {
        guard let c1 = BatteryMetrics.parseTemperatureCelsius(raw: 30395), abs(c1 - 30.8) < 0.05,
              let c2 = BatteryMetrics.parseTemperatureCelsius(raw: 3080), abs(c2 - 30.8) < 0.05,
              let c3 = BatteryMetrics.parseTemperatureCelsius(raw: 31.2), abs(c3 - 31.2) < 0.05,
              BatteryMetrics.parseTemperatureCelsius(raw: -50) == nil,
              BatteryMetrics.parseTemperatureCelsius(raw: 999_999) == nil else {
            throw CheckError.failed("Battery temperature parsing")
        }
        guard let h1 = BatteryMetrics.computeHealthPercent(rawMaxCapacity: 6803, maxCapacity: 100, designCapacity: 8790),
              abs(h1 - 77.4) < 0.1,
              let h2 = BatteryMetrics.computeHealthPercent(rawMaxCapacity: nil, maxCapacity: 6803, designCapacity: 8790),
              abs(h2 - 77.4) < 0.1,
              let h3 = BatteryMetrics.computeHealthPercent(rawMaxCapacity: nil, maxCapacity: 88, designCapacity: nil),
              abs(h3 - 88.0) < 0.05,
              BatteryMetrics.computeHealthPercent(rawMaxCapacity: nil, maxCapacity: nil, designCapacity: 8790) == nil else {
            throw CheckError.failed("Battery health percent calculation")
        }
        let desktopSnapshot = DeviceTelemetrySnapshot.empty
        guard desktopSnapshot.battery == nil else {
            throw CheckError.failed("Desktop snapshot battery should be nil")
        }
    }

    private static func checkNetworkSpeedAndCounterReset() throws {
        let prev = NetworkByteCounters(receivedBytes: 1_000_000, sentBytes: 500_000)
        let curr = NetworkByteCounters(receivedBytes: 1_051_600, sentBytes: 655_200)
        let speed = NetworkMetrics.computeSpeed(previous: prev, current: curr, elapsedSeconds: 2.0)
        guard abs(speed.download - 25_800) < 0.1,
              abs(speed.upload - 77_600) < 0.1 else {
            throw CheckError.failed("Network speed delta: \(speed)")
        }
        let reset = NetworkByteCounters(receivedBytes: 100, sentBytes: 50)
        let afterReset = NetworkMetrics.computeSpeed(previous: curr, current: reset, elapsedSeconds: 1.0)
        guard afterReset.upload == 0, afterReset.download == 0 else {
            throw CheckError.failed("Network counter reset should yield 0")
        }
        let zeroElapsed = NetworkMetrics.computeSpeed(previous: prev, current: curr, elapsedSeconds: 0)
        guard zeroElapsed.upload == 0, zeroElapsed.download == 0 else {
            throw CheckError.failed("Network zero elapsed should yield 0")
        }
        guard TelemetryFormatter.transferRate(0) == "0 B/s",
              TelemetryFormatter.transferRate(77_600) == "77.6 kB/s",
              TelemetryFormatter.transferRate(12_400_000) == "12.4 MB/s" else {
            throw CheckError.failed("Transfer rate formatting")
        }
    }

    private static func checkRunnerCadenceAndPaths() throws {
        guard RunnerCadence.frameInterval(cpuPercent: 50, mode: .paused) == nil,
              let steady = RunnerCadence.frameInterval(cpuPercent: 90, mode: .steady),
              abs(steady - 0.16) < 0.001,
              let idle = RunnerCadence.frameInterval(cpuPercent: 0, mode: .cpuResponsive),
              let mid = RunnerCadence.frameInterval(cpuPercent: 50, mode: .cpuResponsive),
              let full = RunnerCadence.frameInterval(cpuPercent: 100, mode: .cpuResponsive),
              let neg = RunnerCadence.frameInterval(cpuPercent: -15, mode: .cpuResponsive),
              let over = RunnerCadence.frameInterval(cpuPercent: 180, mode: .cpuResponsive),
              abs(idle - 0.38) < 0.005,
              abs(full - 0.055) < 0.005,
              idle > mid && mid > full,
              abs(neg - idle) < 0.001,
              abs(over - full) < 0.001 else {
            throw CheckError.failed("Runner cadence curve")
        }
        let root = makeTempDir("CustomRunnerPathCheck")
        defer { try? FileManager.default.removeItem(at: root) }
        let paths = AppPaths(rootURL: root)
        guard paths.customRunnerURL.lastPathComponent == "custom-runner" else {
            throw CheckError.failed("AppPaths customRunnerURL")
        }
    }

    private static func checkZodiacRunnerConfigAndMigration() throws {
        let expectedOrder: [RunnerKind] = [
            .rat, .ox, .tiger, .rabbit, .dragon, .snake,
            .horse, .goat, .monkey, .rooster, .dog, .pig
        ]
        guard RunnerKind.zodiacCases == expectedOrder,
              RunnerKind.zodiacCases.count == 12,
              RunnerKind.zodiacCases.allSatisfy({ $0.isZodiac && $0.isAnimatedBuiltIn }),
              RunnerKind.classic.isZodiac == false,
              RunnerKind.custom.isZodiac == false else {
            throw CheckError.failed("RunnerKind 12 zodiac cases & ordering")
        }

        // Legacy raw value migration from v1.0.x ("bunny" -> .rabbit, "cat"/"pulse" -> .rabbit, "dog" -> .dog)
        guard RunnerKind.fromStoredRawValue("bunny") == .rabbit,
              RunnerKind.fromStoredRawValue("cat") == .rabbit,
              RunnerKind.fromStoredRawValue("pulse") == .rabbit,
              RunnerKind.fromStoredRawValue("dog") == .dog,
              RunnerKind.fromStoredRawValue("dragon") == .dragon,
              RunnerKind.fromStoredRawValue("classic") == .classic,
              RunnerKind.fromStoredRawValue("custom") == .custom,
              RunnerKind.fromStoredRawValue(nil) == .rabbit,
              RunnerKind.fromStoredRawValue("unknown") == .rabbit else {
            throw CheckError.failed("RunnerKind legacy migration")
        }

        guard RunnerPalette.allCases == [.paperCutRed, .monochromeTemplate],
              RunnerPalette.paperCutRed.localizedKey.english.isEmpty == false,
              RunnerPalette.monochromeTemplate.localizedKey.chinese.isEmpty == false else {
            throw CheckError.failed("RunnerPalette enum & localization")
        }
    }

    private static func checkPinAndReorderPersistence() async throws {
        let root = makeTempDir("PinReorderPersistenceCheck")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let paths = AppPaths(rootURL: root)
        try paths.prepare()

        // 1. Legacy v1.0.0 state.json (no isPinned, no sortOrder) decodes cleanly sorted by createdAt desc
        let legacyFileID = UUID()
        let legacyFilePath = paths.filesURL.appendingPathComponent("\(legacyFileID.uuidString).data")
        try Data("abc".utf8).write(to: legacyFilePath)
        let legacyJSON = """
        {
          "files": [
            {
              "id": "\(legacyFileID.uuidString)",
              "name": "legacy.txt",
              "storedFileName": "\(legacyFileID.uuidString).data",
              "mimeType": "text/plain",
              "size": 3,
              "createdAt": "2026-12-01T10:00:00Z"
            }
          ],
          "texts": [
            {
              "id": "\(UUID().uuidString)",
              "text": "older",
              "createdAt": "2026-12-01T09:00:00Z"
            },
            {
              "id": "\(UUID().uuidString)",
              "text": "newer",
              "createdAt": "2026-12-01T11:00:00Z"
            }
          ]
        }
        """
        try Data(legacyJSON.utf8).write(to: paths.rootURL.appendingPathComponent("state.json"))

        let legacyStore = LocalStore(paths: paths)
        let migrated = try await legacyStore.load()
        guard migrated.files.count == 1,
              migrated.files[0].isPinned == false,
              migrated.texts.map(\.text) == ["newer", "older"],
              migrated.texts.allSatisfy({ $0.isPinned == false }),
              migrated.texts[0].sortOrder == 0,
              migrated.files[0].sortOrder == 1,
              migrated.texts[1].sortOrder == 2 else {
            throw CheckError.failed("Legacy state.json decode & sortOrder migration")
        }

        // 2. Pin / Unpin placement & new item insertion below pinned items
        let newerID = migrated.texts[0].id
        let olderID = migrated.texts[1].id
        try await legacyStore.setTextPinned(id: olderID, isPinned: true)
        var state = await legacyStore.currentState()
        guard state.texts.map(\.id) == [olderID, newerID],
              state.texts[0].isPinned == true,
              state.texts[1].isPinned == false else {
            throw CheckError.failed("Pinning text should move it to top")
        }

        let freshText = try await legacyStore.addText("fresh-after-pin")
        state = await legacyStore.currentState()
        guard state.texts.map(\.id) == [olderID, freshText.id, newerID],
              state.texts[0].isPinned == true,
              state.texts[1].isPinned == false else {
            throw CheckError.failed("New text must insert directly below pinned items")
        }

        // Pin a file too; verify PublicState reflects exact order & isPinned
        try await legacyStore.setFilePinned(id: legacyFileID, isPinned: true)
        state = await legacyStore.currentState()
        let publicState = PublicState.from(snapshot: SharedSnapshot(state: state), token: "tok")
        guard publicState.files.first?.isPinned == true,
              publicState.texts.first?.id == olderID.uuidString,
              publicState.texts.first?.isPinned == true,
              publicState.texts[1].id == freshText.id.uuidString,
              publicState.texts[1].isPinned == false else {
            throw CheckError.failed("PublicState order and isPinned propagation")
        }

        // 3. Reorder within pinned, within unpinned, cross-boundary clamping, and filtered-subset preservation
        let extraFileURL = root.appendingPathComponent("second.txt")
        try Data("hello".utf8).write(to: extraFileURL)
        let secondFile = try await legacyStore.addFile(from: extraFileURL)
        // Current unified stream: pinned = [legacyFile, olderText], unpinned = [secondFile, freshText, newerText]
        try await legacyStore.reorderItem(source: .text(olderID), target: .file(legacyFileID))
        state = await legacyStore.currentState()
        guard state.texts.first?.sortOrder == 0,
              state.files.first(where: { $0.id == legacyFileID })?.sortOrder == 1 else {
            throw CheckError.failed("Reordering within pinned group failed")
        }

        // Cross-boundary drag: dragging unpinned newerText onto pinned olderText clamps to top of unpinned without pinning
        try await legacyStore.reorderItem(source: .text(newerID), target: .text(olderID))
        state = await legacyStore.currentState()
        guard let movedNewer = state.texts.first(where: { $0.id == newerID }),
              movedNewer.isPinned == false,
              state.texts.map(\.id) == [olderID, newerID, freshText.id] else {
            throw CheckError.failed("Cross-boundary drag should clamp to unpinned edge without flipping isPinned")
        }

        // Cross-boundary drag: dragging pinned olderText downward onto unpinned freshText clamps to bottom of pinned without unpinning
        try await legacyStore.reorderItem(source: .text(olderID), target: .text(freshText.id))
        state = await legacyStore.currentState()
        guard let movedOlder = state.texts.first(where: { $0.id == olderID }),
              let pinnedFile = state.files.first(where: { $0.id == legacyFileID }),
              movedOlder.isPinned == true,
              pinnedFile.sortOrder == 0,
              movedOlder.sortOrder == 1 else {
            throw CheckError.failed("Dragging pinned item onto unpinned item should clamp to bottom of pinned group without flipping isPinned")
        }

        // Filtered-subset reorder via reorderItem directly: moving two unpinned files across an interleaved text preserves text relative order
        let thirdFileURL = root.appendingPathComponent("third.txt")
        try Data("world".utf8).write(to: thirdFileURL)
        let thirdFile = try await legacyStore.addFile(from: thirdFileURL)
        // Current unpinned items include thirdFile (top), secondFile, newerText, freshText
        try await legacyStore.reorderItem(source: .file(thirdFile.id), target: .file(secondFile.id))
        state = await legacyStore.currentState()
        let unpinnedKeysAfterFileSwap = TransferOrdering.unifiedKeys(in: state).filter { key in
            switch key {
            case .file(let id): return state.files.first(where: { $0.id == id })?.isPinned == false
            case .text(let id): return state.texts.first(where: { $0.id == id })?.isPinned == false
            }
        }
        guard let thirdIdx = unpinnedKeysAfterFileSwap.firstIndex(of: .file(thirdFile.id)),
              let secondIdx = unpinnedKeysAfterFileSwap.firstIndex(of: .file(secondFile.id)),
              let newerIdx = unpinnedKeysAfterFileSwap.firstIndex(of: .text(newerID)),
              let freshIdx = unpinnedKeysAfterFileSwap.firstIndex(of: .text(freshText.id)),
              secondIdx < thirdIdx,
              newerIdx < freshIdx else {
            throw CheckError.failed("Direct reorderItem across files must preserve hidden texts' relative order")
        }

        // Filtered-subset reorder: move unpinned secondFile below unpinned freshText using applyOrder
        let unifiedBefore = TransferOrdering.unifiedKeys(in: state)
        guard let sfIdx = unifiedBefore.firstIndex(of: .file(secondFile.id)),
              let ftIdx = unifiedBefore.firstIndex(of: .text(freshText.id)) else {
            throw CheckError.failed("Missing expected keys in unified order")
        }
        var customKeys = unifiedBefore
        let movedKey = customKeys.remove(at: sfIdx)
        customKeys.insert(movedKey, at: ftIdx)
        try await legacyStore.applyOrder(customKeys)
        let reloadedStore = LocalStore(paths: paths)
        let reloaded = try await reloadedStore.load()
        guard TransferOrdering.unifiedKeys(in: reloaded) == customKeys else {
            throw CheckError.failed("applyOrder should persist across store reload")
        }

        // Unpin olderText -> moves to top of unpinned section
        try await reloadedStore.setTextPinned(id: olderID, isPinned: false)
        state = await reloadedStore.currentState()
        guard let unpinnedOlder = state.texts.first(where: { $0.id == olderID }),
              unpinnedOlder.isPinned == false,
              state.texts.first?.id == olderID else {
            throw CheckError.failed("Unpinning should move item to top of unpinned section")
        }

        // 4. 20-text eviction protects pinned texts & never self-evicts newly added 21st text
        let capRoot = makeTempDir("PinCapEvictionCheck")
        try FileManager.default.createDirectory(at: capRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: capRoot) }
        let capStore = LocalStore(paths: AppPaths(rootURL: capRoot))

        var addedIDs: [UUID] = []
        for idx in 1...LocalStore.maximumTextItems {
            let item = try await capStore.addText("item-\(idx)")
            addedIDs.append(item.id)
        }
        // Pin the oldest item (item-1); add item-21 -> item-2 (bottom-most unpinned) must be evicted, item-1 protected
        try await capStore.setTextPinned(id: addedIDs[0], isPinned: true)
        let item21 = try await capStore.addText("item-21")
        let afterPartialCap = await capStore.currentState()
        guard afterPartialCap.texts.count == LocalStore.maximumTextItems,
              afterPartialCap.texts.contains(where: { $0.id == addedIDs[0] && $0.isPinned }),
              afterPartialCap.texts.contains(where: { $0.id == item21.id }),
              !afterPartialCap.texts.contains(where: { $0.id == addedIDs[1] }) else {
            throw CheckError.failed("20-text eviction should evict bottom-most unpinned text and protect pinned text")
        }

        // Now pin ALL 20 texts, then add item-22 -> item-22 MUST NOT self-evict; bottom-most pinned is evicted
        for t in afterPartialCap.texts where !t.isPinned {
            try await capStore.setTextPinned(id: t.id, isPinned: true)
        }
        let allPinnedBefore = await capStore.currentState().texts
        guard allPinnedBefore.count == LocalStore.maximumTextItems,
              allPinnedBefore.allSatisfy(\.isPinned),
              let bottomPinnedID = allPinnedBefore.last?.id else {
            throw CheckError.failed("Expected all 20 texts pinned")
        }
        let item22 = try await capStore.addText("item-22-brand-new")
        let afterFullPinnedCap = await capStore.currentState()
        guard afterFullPinnedCap.texts.count == LocalStore.maximumTextItems,
              afterFullPinnedCap.texts.contains(where: { $0.id == item22.id && !$0.isPinned }),
              !afterFullPinnedCap.texts.contains(where: { $0.id == bottomPinnedID }) else {
            throw CheckError.failed("Adding 21st text when all 20 are pinned must keep new text and evict bottom-most pinned text")
        }

        // 5. LocalStore.load() truncating >20 texts on disk preserves pinned texts
        let oversizeRoot = makeTempDir("OversizeLoadCheck")
        try FileManager.default.createDirectory(at: oversizeRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: oversizeRoot) }
        let oversizePaths = AppPaths(rootURL: oversizeRoot)
        try oversizePaths.prepare()
        let pinnedDiskID = UUID()
        var oversizeTexts: [SharedText] = [
            SharedText(id: pinnedDiskID, text: "pinned-on-disk", createdAt: Date(timeIntervalSince1970: 10), isPinned: true, sortOrder: 0)
        ]
        for idx in 1...25 {
            oversizeTexts.append(
                SharedText(
                    id: UUID(),
                    text: "unpinned-\(idx)",
                    createdAt: Date(timeIntervalSince1970: TimeInterval(100 + idx)),
                    isPinned: false,
                    sortOrder: idx
                )
            )
        }
        let oversizeState = SharedState(files: [], texts: oversizeTexts)
        let oversizeEncoder = JSONEncoder()
        oversizeEncoder.dateEncodingStrategy = .iso8601
        let oversizeData = try oversizeEncoder.encode(oversizeState)
        try oversizeData.write(to: oversizeRoot.appendingPathComponent("state.json"))

        let oversizeStore = LocalStore(paths: oversizePaths)
        let loadedOversize = try await oversizeStore.load()
        guard loadedOversize.texts.count == LocalStore.maximumTextItems,
              loadedOversize.texts.first?.id == pinnedDiskID,
              loadedOversize.texts.first?.isPinned == true else {
            throw CheckError.failed("LocalStore.load() truncating >20 texts must preserve pinned texts at the top")
        }
    }

    private static func checkLockProtectionAndPersistence() async throws {
        let root = makeTempDir("LockProtectionCheck")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let paths = AppPaths(rootURL: root)
        let store = LocalStore(paths: paths)

        let fileAURL = root.appendingPathComponent("locked.txt")
        let fileBURL = root.appendingPathComponent("unlocked.txt")
        try Data("keep-me".utf8).write(to: fileAURL)
        try Data("remove-me".utf8).write(to: fileBURL)

        let fileA = try await store.addFile(from: fileAURL)
        let fileB = try await store.addFile(from: fileBURL)
        let textA = try await store.addText("locked-text")
        let textB = try await store.addText("unlocked-text")

        // 1. Lock fileA & textA; verify order unchanged, persisted across reload, and reflected in PublicState
        let orderBeforeLock = TransferOrdering.unifiedKeys(in: await store.currentState())
        try await store.setFileLocked(id: fileA.id, isLocked: true)
        try await store.setTextLocked(id: textA.id, isLocked: true)

        let reloadedStore = LocalStore(paths: paths)
        let reloaded = try await reloadedStore.load()
        guard TransferOrdering.unifiedKeys(in: reloaded) == orderBeforeLock,
              reloaded.files.first(where: { $0.id == fileA.id })?.isLocked == true,
              reloaded.files.first(where: { $0.id == fileB.id })?.isLocked == false,
              reloaded.texts.first(where: { $0.id == textA.id })?.isLocked == true,
              reloaded.texts.first(where: { $0.id == textB.id })?.isLocked == false else {
            throw CheckError.failed("Lock state should persist without altering order")
        }

        let pub = PublicState.from(snapshot: SharedSnapshot(state: reloaded), token: "tok")
        guard pub.files.first(where: { $0.id == fileA.id.uuidString })?.isLocked == true,
              pub.texts.first(where: { $0.id == textA.id.uuidString })?.isLocked == true else {
            throw CheckError.failed("PublicState should propagate isLocked")
        }

        // 2. Individual removal of locked file or text must fail with StoreError.itemLocked and keep data/disk intact
        var fileRemoveBlocked = false
        do {
            try await reloadedStore.removeFile(id: fileA.id)
        } catch StoreError.itemLocked {
            fileRemoveBlocked = true
        }
        var textRemoveBlocked = false
        do {
            try await reloadedStore.removeText(id: textA.id)
        } catch StoreError.itemLocked {
            textRemoveBlocked = true
        }
        let lockedFileDiskPath = await reloadedStore.fileURL(for: fileA).path
        guard fileRemoveBlocked,
              textRemoveBlocked,
              FileManager.default.fileExists(atPath: lockedFileDiskPath) else {
            throw CheckError.failed("Locked items must reject removeFile/removeText and keep file on disk")
        }

        // 3. clearAllFiles / clearAllTexts must delete only unlocked items and preserve locked items on disk & in state
        let clearedFilesCount = try await reloadedStore.clearAllFiles()
        let clearedTextsCount = try await reloadedStore.clearAllTexts()
        let afterClear = await reloadedStore.currentState()
        let unlockedFileDiskPath = await reloadedStore.fileURL(for: fileB).path
        guard clearedFilesCount == 1,
              clearedTextsCount == 1,
              afterClear.files.map(\.id) == [fileA.id],
              afterClear.texts.map(\.id) == [textA.id],
              FileManager.default.fileExists(atPath: lockedFileDiskPath),
              !FileManager.default.fileExists(atPath: unlockedFileDiskPath) else {
            throw CheckError.failed("clearAllFiles/clearAllTexts must preserve locked items and delete unlocked ones")
        }

        // Repeating clearAll when only locked items remain is a safe 0-removal no-op
        guard try await reloadedStore.clearAllFiles() == 0,
              try await reloadedStore.clearAllTexts() == 0 else {
            throw CheckError.failed("Clearing when only locked items remain should remove 0 items")
        }

        // 4. Unlocking allows removal normally
        try await reloadedStore.setFileLocked(id: fileA.id, isLocked: false)
        try await reloadedStore.setTextLocked(id: textA.id, isLocked: false)
        try await reloadedStore.removeFile(id: fileA.id)
        try await reloadedStore.removeText(id: textA.id)
        let afterUnlockRemove = await reloadedStore.currentState()
        guard afterUnlockRemove.files.isEmpty,
              afterUnlockRemove.texts.isEmpty,
              !FileManager.default.fileExists(atPath: lockedFileDiskPath) else {
            throw CheckError.failed("Unlocking should allow normal removal")
        }

        // 5. 20-text cap never evicts locked texts (even unpinned bottom-most, or when all 20 existing texts are locked)
        let capRoot = makeTempDir("LockCapCheck")
        try FileManager.default.createDirectory(at: capRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: capRoot) }
        let capStore = LocalStore(paths: AppPaths(rootURL: capRoot))

        var ids: [UUID] = []
        for idx in 1...LocalStore.maximumTextItems {
            let item = try await capStore.addText("locked-cap-\(idx)")
            ids.append(item.id)
        }
        // Lock the oldest unpinned text (ids[0]); add #21 -> ids[1] (unlocked) should be evicted, ids[0] kept
        try await capStore.setTextLocked(id: ids[0], isLocked: true)
        let extra21 = try await capStore.addText("extra-21")
        let afterPartialLockCap = await capStore.currentState()
        guard afterPartialLockCap.texts.count == LocalStore.maximumTextItems,
              afterPartialLockCap.texts.contains(where: { $0.id == ids[0] && $0.isLocked }),
              afterPartialLockCap.texts.contains(where: { $0.id == extra21.id }),
              !afterPartialLockCap.texts.contains(where: { $0.id == ids[1] }) else {
            throw CheckError.failed("20-text eviction must skip locked unpinned text")
        }

        // Lock ALL 20 texts, then add #22 -> all 20 locked texts AND #22 must survive
        for t in afterPartialLockCap.texts where !t.isLocked {
            try await capStore.setTextLocked(id: t.id, isLocked: true)
        }
        let extra22 = try await capStore.addText("extra-22-all-locked")
        let afterAllLockedCap = await capStore.currentState()
        guard afterAllLockedCap.texts.count == LocalStore.maximumTextItems + 1,
              afterAllLockedCap.texts.contains(where: { $0.id == extra22.id }),
              afterAllLockedCap.texts.filter(\.isLocked).count == LocalStore.maximumTextItems else {
            throw CheckError.failed("Adding a text when all 20 existing texts are locked must never evict locked texts")
        }

        // Reloading disk state with 20 locked + 1 unlocked must preserve all 20 locked texts
        let reloadedCap = try await LocalStore(paths: AppPaths(rootURL: capRoot)).load()
        guard reloadedCap.texts.filter(\.isLocked).count == LocalStore.maximumTextItems else {
            throw CheckError.failed("LocalStore.load() must never drop locked texts when enforcing text cap")
        }
    }

    private static func checkLocalStoreSaveFailureRollback() async throws {
        let root = makeTempDir("SaveFailureRollbackCheck")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let stateURL = root.appendingPathComponent("state.json")
        defer {
            try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: stateURL.path)
            try? FileManager.default.removeItem(at: root)
        }

        let paths = AppPaths(rootURL: root)
        let store = LocalStore(paths: paths)
        let sourceFile = root.appendingPathComponent("important.bin")
        try Data("precious-bytes".utf8).write(to: sourceFile)

        let addedFile = try await store.addFile(from: sourceFile)
        let addedText = try await store.addText("keep-on-save-failure")
        let storedFilePath = await store.fileURL(for: addedFile).path
        guard FileManager.default.fileExists(atPath: storedFilePath),
              FileManager.default.fileExists(atPath: stateURL.path) else {
            throw CheckError.failed("Expected stored file and state.json to exist before rollback test")
        }

        // Lock state.json with uchg (immutable) so LocalStore.save()'s atomic replace fails
        // while files/ remains writable (exposing premature delete-before-save bugs).
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: stateURL.path)
        defer {
            try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: stateURL.path)
        }

        var removeFileThrew = false
        do { try await store.removeFile(id: addedFile.id) } catch { removeFileThrew = true }

        var removeTextThrew = false
        do { try await store.removeText(id: addedText.id) } catch { removeTextThrew = true }

        var clearFilesThrew = false
        do { _ = try await store.clearAllFiles() } catch { clearFilesThrew = true }

        var clearTextsThrew = false
        do { _ = try await store.clearAllTexts() } catch { clearTextsThrew = true }

        let stateAfterFailures = await store.currentState()
        let leftoverTmp = (try? FileManager.default.contentsOfDirectory(atPath: root.path))?
            .filter { $0.hasPrefix("state.") && $0.hasSuffix(".tmp") } ?? []
        guard removeFileThrew,
              removeTextThrew,
              clearFilesThrew,
              clearTextsThrew,
              leftoverTmp.isEmpty,
              stateAfterFailures.files.map(\.id) == [addedFile.id],
              stateAfterFailures.texts.map(\.id) == [addedText.id],
              FileManager.default.fileExists(atPath: storedFilePath) else {
            throw CheckError.failed("LocalStore delete/clear must roll back state and preserve .data files when save() fails")
        }
    }

    private static func checkCustomRunnerImageProcessorAndStore() throws {
        let root = makeTempDir("CustomRunnerStoreCheck")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storeDir = root.appendingPathComponent("custom-runner", isDirectory: true)
        let store = CustomRunnerStore(directoryURL: storeDir)

        guard store.loadImages() == nil, store.loadMetadata() == nil else {
            throw CheckError.failed("Empty custom runner store should return nil")
        }

        // Helper to draw a test CGImage (either transparent or solid white background with dark center dot)
        func makeTestBitmap(width: Int, height: Int, opaqueBackground: Bool) -> CGImage {
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let ctx = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            if opaqueBackground {
                ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            } else {
                ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            }
            ctx.setFillColor(red: 0.08, green: 0.12, blue: 0.2, alpha: 1)
            ctx.fillEllipse(in: CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
            return ctx.makeImage()!
        }

        func writeImage(_ cgImage: CGImage, to url: URL, fileType: NSBitmapImageRep.FileType) throws {
            let rep = NSBitmapImageRep(cgImage: cgImage)
            guard let data = rep.representation(using: fileType, properties: [:]) else {
                throw CheckError.failed("Failed to encode test image")
            }
            try data.write(to: url)
        }

        func pixelAlpha(_ image: NSImage, xFraction: CGFloat, yFraction: CGFloat) -> UInt8 {
            guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return 0 }
            let w = cg.width
            let h = cg.height
            var pixels = [UInt8](repeating: 0, count: w * h * 4)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: &pixels,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return 0 }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            let px = min(w - 1, max(0, Int(CGFloat(w - 1) * xFraction)))
            let py = min(h - 1, max(0, Int(CGFloat(h - 1) * yFraction)))
            return pixels[(py * w + px) * 4 + 3]
        }

        // 1. Transparent PNG -> hasOriginalAlpha == true, auto-defaults useTemplate == true
        let transparentURL = root.appendingPathComponent("transparent.png")
        try writeImage(makeTestBitmap(width: 64, height: 48, opaqueBackground: false), to: transparentURL, fileType: .png)
        let transMeta = try store.importFrames(from: [transparentURL])
        guard transMeta.frameCount == 1,
              transMeta.hasOriginalAlpha == true,
              transMeta.useTemplate == true,
              let transLoaded = store.loadImages(),
              transLoaded.images.count == 1,
              transLoaded.images[0].isTemplate == true,
              transLoaded.images[0].size.height <= 18.01,
              transLoaded.images[0].size.width <= 28.01 else {
            throw CheckError.failed("Transparent PNG custom runner import")
        }

        // 2. Opaque JPEG -> hasOriginalAlpha == false, auto-defaults useTemplate == false
        let opaqueURL = root.appendingPathComponent("opaque.jpg")
        try writeImage(makeTestBitmap(width: 64, height: 48, opaqueBackground: true), to: opaqueURL, fileType: .jpeg)
        let opaqueMeta = try store.importFrames(from: [opaqueURL])
        guard opaqueMeta.frameCount == 1,
              opaqueMeta.hasOriginalAlpha == false,
              opaqueMeta.useTemplate == false,
              let opaqueLoaded = store.loadImages(),
              opaqueLoaded.images.count == 1,
              opaqueLoaded.images[0].isTemplate == false else {
            throw CheckError.failed("Opaque JPEG should default useTemplate=false")
        }

        // 3. Toggling useTemplate=true derives corner-keyed silhouette without destroying disk PNG
        let toggledOnMeta = try store.updateUseTemplate(true)
        guard toggledOnMeta?.useTemplate == true,
              let maskedLoaded = store.loadImages(),
              maskedLoaded.images[0].isTemplate == true,
              pixelAlpha(maskedLoaded.images[0], xFraction: 0.0, yFraction: 0.0) == 0,
              pixelAlpha(maskedLoaded.images[0], xFraction: 0.5, yFraction: 0.5) > 128 else {
            throw CheckError.failed("Opaque image template mask derivation failed")
        }

        // 4. Toggling useTemplate=false restores original opaque colors from disk
        let toggledOffMeta = try store.updateUseTemplate(false)
        guard toggledOffMeta?.useTemplate == false,
              let restoredLoaded = store.loadImages(),
              restoredLoaded.images[0].isTemplate == false,
              pixelAlpha(restoredLoaded.images[0], xFraction: 0.0, yFraction: 0.0) == 255 else {
            throw CheckError.failed("Toggling template off did not restore original opaque image")
        }

        // 5. Clear removes everything cleanly
        try store.clear()
        guard store.loadImages() == nil, store.loadMetadata() == nil else {
            throw CheckError.failed("Clear custom runner store failed")
        }
    }

    private static func checkReviewFixRegressions() throws {
        // 1. Wide custom runner & 24pt zodiac statusItem length
        guard StatusBarLayout.iconOnlyLength(maxFrameWidth: 18) == 26,
              StatusBarLayout.iconOnlyLength(maxFrameWidth: 24) == 30,
              StatusBarLayout.iconOnlyLength(maxFrameWidth: 28) >= 34 else {
            throw CheckError.failed("StatusBarLayout width calculation")
        }

        // 2. Partial custom-runner corruption (valid meta.json, missing frame PNGs) -> loadValidatedMetadata() == nil
        let root = makeTempDir("CustomRunnerCorruptionCheck")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let corruptDir = root.appendingPathComponent("corrupt", isDirectory: true)
        try FileManager.default.createDirectory(at: corruptDir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let fakeMeta = CustomRunnerMetadata(frameCount: 4, useTemplate: true, hasOriginalAlpha: true)
        try encoder.encode(fakeMeta).write(to: corruptDir.appendingPathComponent("meta.json"))

        let corruptStore = CustomRunnerStore(directoryURL: corruptDir)
        guard corruptStore.loadMetadata() != nil,
              corruptStore.loadValidatedMetadata() == nil,
              corruptStore.loadImages() == nil else {
            throw CheckError.failed("Corrupted custom-runner directory should fail validated metadata check")
        }

        // 3. Multi-frame animated GIF decoding & compositing + invalid file error + atomic preservation
        let gifURL = root.appendingPathComponent("animated.gif")
        guard let dest = CGImageDestinationCreateWithURL(gifURL as CFURL, UTType.gif.identifier as CFString, 2, nil) else {
            throw CheckError.failed("Could not create test GIF destination")
        }
        let gifProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(dest, gifProps)

        let cs = CGColorSpaceCreateDeviceRGB()
        func makeFrame(r: CGFloat, g: CGFloat, b: CGFloat, clearBg: Bool, x: Int) -> CGImage {
            let ctx = CGContext(
                data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 40 * 4,
                space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            if clearBg {
                ctx.clear(CGRect(x: 0, y: 0, width: 40, height: 30))
            } else {
                ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
            }
            ctx.setFillColor(red: r, green: g, blue: b, alpha: 1)
            ctx.fill(CGRect(x: x, y: 8, width: 12, height: 14))
            return ctx.makeImage()!
        }

        // Frame 0: opaque white background + dark square on left; Frame 1: transparent delta frame adding square on right
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.1]] as CFDictionary
        CGImageDestinationAddImage(dest, makeFrame(r: 0.1, g: 0.1, b: 0.1, clearBg: false, x: 4), frameProps)
        CGImageDestinationAddImage(dest, makeFrame(r: 0.1, g: 0.1, b: 0.1, clearBg: true, x: 24), frameProps)
        guard CGImageDestinationFinalize(dest) else {
            throw CheckError.failed("Could not finalize test GIF")
        }

        let decodedGIF = try RunnerImageProcessor.decodeFrames(from: [gifURL])
        guard decodedGIF.frames.count == 2,
              decodedGIF.frames[0].width == decodedGIF.frames[1].width,
              decodedGIF.frames[0].height == decodedGIF.frames[1].height,
              decodedGIF.hasAlpha == false else {
            throw CheckError.failed("Composited opaque animated GIF should keep consistent canvas & opaque alpha")
        }

        // Invalid non-image file must throw .noValidImages and preserve existing saved custom runner
        let atomicDir = root.appendingPathComponent("atomic-store", isDirectory: true)
        let atomicStore = CustomRunnerStore(directoryURL: atomicDir)
        let initialMeta = try atomicStore.importFrames(from: [gifURL])
        guard initialMeta.frameCount == 2 else {
            throw CheckError.failed("Initial atomic store import failed")
        }

        let badFile = root.appendingPathComponent("not-an-image.txt")
        try Data("hello".utf8).write(to: badFile)
        var threwExpected = false
        do {
            _ = try atomicStore.importFrames(from: [badFile])
        } catch let err as CustomRunnerImportError where err == .noValidImages {
            threwExpected = true
        }
        guard threwExpected,
              let preserved = atomicStore.loadImages(),
              preserved.images.count == 2 else {
            throw CheckError.failed("Failed import should throw .noValidImages and preserve existing custom runner")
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
