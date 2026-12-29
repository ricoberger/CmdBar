import Foundation

nonisolated enum TransformDirection: String, CaseIterable, Identifiable, Sendable {
    case encode
    case decode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .encode: return "Encode"
        case .decode: return "Decode"
        }
    }
}

nonisolated enum TransformSubcommand: String, CaseIterable, Identifiable, Sendable {
    case base64
    case url
    case html
    case jwtDecode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .base64: return "Base64 Encode / Decode"
        case .url: return "URL Encode / Decode"
        case .html: return "HTML Encode / Decode"
        case .jwtDecode: return "JWT Decode"
        }
    }

    var subtitle: String {
        switch self {
        case .base64: return "Encode or decode Base64 text"
        case .url: return "Encode or decode URL components"
        case .html: return "Encode or decode HTML entities"
        case .jwtDecode: return "Decode JWT header and payload"
        }
    }

    var symbolName: String {
        switch self {
        case .base64: return "arrow.left.arrow.right"
        case .url: return "link"
        case .html: return "chevron.left.forwardslash.chevron.right"
        case .jwtDecode: return "key"
        }
    }

    var keywords: [String] {
        switch self {
        case .base64: return ["base64", "b64", "encode", "decode", "transform"]
        case .url: return ["url", "uri", "percent", "urlencode", "urldecode", "encode", "decode", "transform"]
        case .html: return ["html", "entity", "entities", "escape", "unescape", "encode", "decode", "xml", "transform"]
        case .jwtDecode: return ["jwt", "token", "bearer", "jws", "decode", "claims", "transform"]
        }
    }

    var supportsDirection: Bool {
        self == .base64 || self == .url || self == .html
    }

    var searchPlaceholder: String {
        switch self {
        case .base64: return "Base64"
        case .url: return "URL"
        case .html: return "HTML"
        case .jwtDecode: return "JWT Decode"
        }
    }
}

nonisolated struct TransformResult: Equatable, Sendable {
    let output: String
    let errorMessage: String?
    let metadataLine: String?

    static let empty = TransformResult(output: "", errorMessage: nil, metadataLine: nil)
}

nonisolated enum Transform {
    private static let rfc3986Unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
    )

    static func run(
        _ subcommand: TransformSubcommand,
        input: String,
        direction: TransformDirection = .encode,
        now: Date = Date()
    ) -> TransformResult {
        guard !input.isEmpty else { return .empty }

        switch subcommand {
        case .base64:
            switch direction {
            case .encode:
                return TransformResult(
                    output: Data(input.utf8).base64EncodedString(),
                    errorMessage: nil,
                    metadataLine: nil
                )
            case .decode:
                return decodeBase64(input)
            }

        case .url:
            switch direction {
            case .encode:
                let encoded = input.addingPercentEncoding(withAllowedCharacters: rfc3986Unreserved) ?? input
                return TransformResult(output: encoded, errorMessage: nil, metadataLine: nil)
            case .decode:
                guard let decoded = input.removingPercentEncoding else {
                    return TransformResult(output: "", errorMessage: "Invalid percent-encoded URL", metadataLine: nil)
                }
                return TransformResult(output: decoded, errorMessage: nil, metadataLine: nil)
            }

        case .html:
            switch direction {
            case .encode:
                return TransformResult(output: encodeHTML(input), errorMessage: nil, metadataLine: nil)
            case .decode:
                return TransformResult(output: decodeHTML(input), errorMessage: nil, metadataLine: nil)
            }

        case .jwtDecode:
            return decodeJWT(input, now: now)
        }
    }

    private static let htmlNamedEntities: [String: String] = [
        "amp": "&",
        "lt": "<",
        "gt": ">",
        "quot": "\"",
        "apos": "'",
        "nbsp": "\u{00A0}",
        "copy": "©",
        "reg": "®",
        "trade": "™",
        "mdash": "—",
        "ndash": "–",
        "hellip": "…",
        "lsquo": "‘",
        "rsquo": "’",
        "ldquo": "“",
        "rdquo": "”",
        "laquo": "«",
        "raquo": "»",
        "bull": "•",
        "middot": "·",
        "times": "×",
        "divide": "÷",
        "plusmn": "±",
        "deg": "°",
        "euro": "€",
        "pound": "£",
        "yen": "¥",
        "cent": "¢",
        "sect": "§",
        "para": "¶",
        "larr": "←",
        "rarr": "→",
        "uarr": "↑",
        "darr": "↓",
        "harr": "↔",
        "frac12": "½",
        "frac14": "¼",
        "frac34": "¾",
        "neq": "≠",
        "le": "≤",
        "ge": "≥",
        "infin": "∞",
        "micro": "µ",
        "alpha": "α",
        "beta": "β",
        "gamma": "γ",
        "delta": "δ",
        "pi": "π",
        "sigma": "σ",
        "omega": "ω",
    ]

    private static func encodeHTML(_ input: String) -> String {
        var result = ""
        result.reserveCapacity(input.count)
        for ch in input {
            switch ch {
            case "&": result.append("&amp;")
            case "<": result.append("&lt;")
            case ">": result.append("&gt;")
            case "\"": result.append("&quot;")
            case "'": result.append("&#39;")
            default: result.append(ch)
            }
        }
        return result
    }

    private static func decodeHTML(_ input: String) -> String {
        guard input.contains("&") else { return input }
        var result = ""
        result.reserveCapacity(input.count)

        var index = input.startIndex
        while index < input.endIndex {
            if input[index] == "&",
               let semicolon = input[index...].firstIndex(of: ";") {
                let entityStart = input.index(after: index)
                let entity = String(input[entityStart..<semicolon])
                if let decoded = decodeHTMLEntity(entity) {
                    result.append(decoded)
                    index = input.index(after: semicolon)
                    continue
                }
            }
            result.append(input[index])
            index = input.index(after: index)
        }
        return result
    }

    private static func decodeHTMLEntity(_ entity: String) -> String? {
        guard !entity.isEmpty, entity.count <= 16 else { return nil }
        if entity.hasPrefix("#") {
            let body = entity.dropFirst()
            let codePoint: UInt32?
            if body.hasPrefix("x") || body.hasPrefix("X") {
                codePoint = UInt32(body.dropFirst(), radix: 16)
            } else {
                codePoint = UInt32(body, radix: 10)
            }
            guard let value = codePoint, value > 0, let scalar = UnicodeScalar(value) else {
                return nil
            }
            return String(scalar)
        }
        return htmlNamedEntities[entity]
    }

    private static func decodeBase64Data(_ input: String) -> Data? {
        let stripped = input.filter { !$0.isWhitespace && !$0.isNewline }
        guard !stripped.isEmpty else { return nil }

        var normalized = stripped
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        let remainder = normalized.count % 4
        if remainder == 1 { return nil }
        if remainder > 0 {
            normalized.append(String(repeating: "=", count: 4 - remainder))
        }

        return Data(base64Encoded: normalized)
    }

    private static func decodeBase64(_ input: String) -> TransformResult {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        guard let data = decodeBase64Data(trimmed) else {
            return TransformResult(output: "", errorMessage: "Invalid Base64 string", metadataLine: nil)
        }

        guard let text = String(data: data, encoding: .utf8) else {
            return TransformResult(output: "", errorMessage: "Decoded bytes are not valid UTF-8", metadataLine: nil)
        }

        return TransformResult(output: text, errorMessage: nil, metadataLine: nil)
    }

    private static func decodeJWT(_ input: String, now: Date) -> TransformResult {
        var token = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return .empty }

        if token.lowercased().hasPrefix("bearer ") {
            token = String(token.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, !parts[0].isEmpty, !parts[1].isEmpty else {
            return TransformResult(
                output: "",
                errorMessage: "Invalid JWT format (expected header.payload.signature)",
                metadataLine: nil
            )
        }

        guard let headerData = decodeBase64Data(String(parts[0])),
              let headerJSON = try? JSONSerialization.jsonObject(with: headerData) as? [String: Any] else {
            return TransformResult(output: "", errorMessage: "Invalid JWT header", metadataLine: nil)
        }

        guard let payloadData = decodeBase64Data(String(parts[1])),
              let payloadJSON = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any] else {
            return TransformResult(output: "", errorMessage: "Invalid JWT payload", metadataLine: nil)
        }

        let combined: [String: Any] = [
            "header": headerJSON,
            "payload": payloadJSON,
        ]

        guard let formattedData = try? JSONSerialization.data(
            withJSONObject: combined,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ),
              let formatted = String(data: formattedData, encoding: .utf8) else {
            return TransformResult(output: "", errorMessage: "Unable to format JWT JSON", metadataLine: nil)
        }

        let metadata = formatJWTExpiry(payload: payloadJSON, now: now)
        return TransformResult(output: formatted, errorMessage: nil, metadataLine: metadata)
    }

    private static func formatJWTExpiry(payload: [String: Any], now: Date) -> String? {
        guard let expValue = payload["exp"] else { return nil }
        let expSeconds: Double
        if let num = expValue as? NSNumber {
            // Avoid treating JSON booleans as numbers
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return nil }
            expSeconds = num.doubleValue
        } else {
            return nil
        }

        let expDate = Date(timeIntervalSince1970: expSeconds)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss 'UTC'"
        let formattedDate = formatter.string(from: expDate)

        let delta = expDate.timeIntervalSince(now)
        let relative = formatRelativeInterval(abs(delta))
        if delta >= 0 {
            return "Expires \(formattedDate) (in \(relative))"
        } else {
            return "Expired \(formattedDate) (\(relative) ago)"
        }
    }

    private static func formatRelativeInterval(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int(seconds / 60)
        if totalMinutes < 1 { return "<1m" }
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let minutes = totalMinutes % 60

        if days > 0 {
            return hours > 0 ? "\(days)d \(hours)h" : "\(days)d"
        }
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        return "\(minutes)m"
    }
}
