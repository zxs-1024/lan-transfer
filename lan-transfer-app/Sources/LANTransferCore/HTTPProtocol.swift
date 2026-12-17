import Foundation

public struct HTTPRequest: Sendable, Equatable {
    public let method: String
    public let rawTarget: String
    public let path: String
    public let query: String?
    public let headers: [String: String]

    public init(method: String, rawTarget: String, path: String, query: String?, headers: [String: String]) {
        self.method = method
        self.rawTarget = rawTarget
        self.path = path
        self.query = query
        self.headers = headers
    }

    public func queryValue(named key: String) -> String? {
        guard let query, !query.isEmpty else { return nil }
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard let rawName = parts.first,
                  let decodedName = String(rawName).removingPercentEncoding,
                  decodedName == key else {
                continue
            }
            if parts.count == 2 {
                return String(parts[1]).removingPercentEncoding ?? String(parts[1])
            }
            return ""
        }
        return nil
    }

    public static func parse(_ data: Data) throws -> HTTPRequest {
        let delimiter = Data("\r\n\r\n".utf8)
        guard let headerEnd = data.range(of: delimiter),
              let headerSection = String(data: data[..<headerEnd.lowerBound], encoding: .utf8) else {
            throw HTTPError.invalidRequest
        }
        let lines = headerSection.components(separatedBy: "\r\n")
        guard let firstLine = lines.first, !firstLine.isEmpty else {
            throw HTTPError.invalidRequest
        }
        let parts = firstLine.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2 else { throw HTTPError.invalidRequest }

        let method = String(parts[0]).uppercased()
        let rawTarget = String(parts[1])
        guard rawTarget.hasPrefix("/") else { throw HTTPError.invalidRequest }

        let path: String
        let query: String?
        if let questionIndex = rawTarget.firstIndex(of: "?") {
            path = String(rawTarget[..<questionIndex])
            query = String(rawTarget[rawTarget.index(after: questionIndex)...])
        } else {
            path = rawTarget
            query = nil
        }

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let separator = line.firstIndex(of: ":") else { continue }
            let key = line[..<separator].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty {
                headers[key] = value
            }
        }
        return HTTPRequest(method: method, rawTarget: rawTarget, path: path, query: query, headers: headers)
    }

    public static func splitHeaderAndInitialBody(_ data: Data) -> (headerData: Data, initialBody: Data)? {
        let delimiter = Data("\r\n\r\n".utf8)
        guard let range = data.range(of: delimiter) else { return nil }
        return (Data(data[..<range.upperBound]), Data(data[range.upperBound...]))
    }

    public var contentLength: Int64? {
        guard let raw = headers["content-length"]?.trimmingCharacters(in: .whitespaces),
              !raw.isEmpty,
              let value = Int64(raw),
              value >= 0 else {
            return nil
        }
        return value
    }
}

public enum HTTPError: Error, Equatable, Sendable {
    case invalidRequest
}

public enum HTTPStatus {
    public static func reason(_ status: Int) -> String {
        switch status {
        case 200: "OK"
        case 201: "Created"
        case 206: "Partial Content"
        case 400: "Bad Request"
        case 403: "Forbidden"
        case 404: "Not Found"
        case 405: "Method Not Allowed"
        case 408: "Request Timeout"
        case 411: "Length Required"
        case 413: "Payload Too Large"
        case 415: "Unsupported Media Type"
        case 416: "Range Not Satisfiable"
        case 422: "Unprocessable Entity"
        case 507: "Insufficient Storage"
        default: "Internal Server Error"
        }
    }
}

public enum HTTPRange {
    public static func parse(_ value: String, total: Int64) -> ClosedRange<Int64>? {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("bytes="), total > 0 else { return nil }
        let spec = trimmed.dropFirst(6)
        guard !spec.contains(",") else { return nil }
        let parts = spec.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }

        if parts[0].isEmpty {
            guard let suffix = Int64(parts[1]), suffix > 0 else { return nil }
            let start = max(0, total - suffix)
            return start...(total - 1)
        }
        guard let start = Int64(parts[0]), start >= 0, start < total else { return nil }
        if parts[1].isEmpty {
            return start...(total - 1)
        }
        guard let end = Int64(parts[1]), end >= start else { return nil }
        return start...min(end, total - 1)
    }
}

public enum HTTPHeaders {
    public static let safeInlineImageMIMETypes: Set<String> = [
        "image/png",
        "image/jpeg",
        "image/gif",
        "image/webp",
        "image/avif"
    ]

    public static func isSafeInlineImage(mimeType: String) -> Bool {
        let normalized = mimeType
            .split(separator: ";")
            .first
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() } ?? ""
        return safeInlineImageMIMETypes.contains(normalized)
    }

    private static let rfc5987AttrChars: Set<UInt8> = {
        var allowed = Set<UInt8>()
        for byte in UInt8(ascii: "A")...UInt8(ascii: "Z") { allowed.insert(byte) }
        for byte in UInt8(ascii: "a")...UInt8(ascii: "z") { allowed.insert(byte) }
        for byte in UInt8(ascii: "0")...UInt8(ascii: "9") { allowed.insert(byte) }
        for scalar in "!#$&+-.^_`|~".utf8 { allowed.insert(scalar) }
        return allowed
    }()

    public static func constantTimeEqual(_ lhs: String, _ rhs: String) -> Bool {
        let left = Array(lhs.utf8)
        let right = Array(rhs.utf8)
        let maxCount = max(left.count, right.count)
        var diff: UInt8 = left.count == right.count ? 0 : 1
        for i in 0..<maxCount {
            let a: UInt8 = i < left.count ? left[i] : 0
            let b: UInt8 = i < right.count ? right[i] : 0
            diff |= a ^ b
        }
        return diff == 0
    }

    public static func contentDisposition(fileName: String, inline: Bool = false) -> String {
        let cleanedName = fileName
            .replacingOccurrences(of: "\r", with: "_")
            .replacingOccurrences(of: "\n", with: "_")
        let fallbackRaw = cleanedName.unicodeScalars.map { scalar -> String in
            let v = scalar.value
            let safe = v >= 32 && v <= 126 && scalar != "\"" && scalar != "\\" && scalar != "/" && scalar != ";"
            return safe ? String(scalar) : "_"
        }.joined().trimmingCharacters(in: .whitespaces)
        let fallback = fallbackRaw.isEmpty ? "download" : fallbackRaw

        var encoded = ""
        encoded.reserveCapacity(cleanedName.utf8.count * 2)
        for byte in cleanedName.utf8 {
            if rfc5987AttrChars.contains(byte) {
                encoded.append(Character(UnicodeScalar(byte)))
            } else {
                encoded.append(String(format: "%%%02X", byte))
            }
        }
        let disposition = inline ? "inline" : "attachment"
        return "\(disposition); filename=\"\(fallback)\"; filename*=UTF-8''\(encoded)"
    }

    public static func formatResponseHead(
        status: Int,
        contentType: String,
        contentLength: Int64,
        cacheControl: String = "no-store",
        extraHeaders: [(String, String)] = []
    ) -> Data {
        var headerOrder: [String] = []
        var headerMap: [String: (String, String)] = [:]

        func setHeader(_ name: String, _ value: String) {
            let key = name.lowercased()
            if headerMap[key] == nil {
                headerOrder.append(key)
            }
            headerMap[key] = (name, value)
        }

        setHeader("Content-Type", contentType)
        setHeader("Content-Length", String(contentLength))
        setHeader("Cache-Control", cacheControl)
        setHeader("X-Content-Type-Options", "nosniff")
        setHeader("Referrer-Policy", "no-referrer")
        setHeader("X-Frame-Options", "DENY")
        setHeader("Permissions-Policy", "camera=(), microphone=(), geolocation=()")
        setHeader("Connection", "close")

        for (name, value) in extraHeaders {
            setHeader(name, value)
        }

        var lines = ["HTTP/1.1 \(status) \(HTTPStatus.reason(status))"]
        for key in headerOrder {
            if let (name, value) = headerMap[key] {
                lines.append("\(name): \(value)")
            }
        }
        return Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
    }
}
