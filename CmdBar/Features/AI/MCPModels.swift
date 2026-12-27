import Foundation
import Security

// MARK: - Transport & Server Configuration

nonisolated enum MCPTransportKind: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case stdio
    case http

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stdio: return "Command (stdio)"
        case .http: return "HTTP"
        }
    }

    var shortTitle: String {
        switch self {
        case .stdio: return "stdio"
        case .http: return "HTTP"
        }
    }

    var symbolName: String {
        switch self {
        case .stdio: return "terminal"
        case .http: return "globe"
        }
    }
}

nonisolated struct MCPServerConfig: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id: UUID
    var name: String
    var transport: MCPTransportKind
    var isEnabled: Bool
    var command: String
    var args: [String]
    var envKeys: [String]
    var url: String
    var authHeaderName: String

    init(
        id: UUID = UUID(),
        name: String = "",
        transport: MCPTransportKind = .stdio,
        isEnabled: Bool = true,
        command: String = "",
        args: [String] = [],
        envKeys: [String] = [],
        url: String = "",
        authHeaderName: String = ""
    ) {
        self.id = id
        self.name = name
        self.transport = transport
        self.isEnabled = isEnabled
        self.command = command
        self.args = args
        self.envKeys = envKeys
        self.url = url
        self.authHeaderName = authHeaderName
    }
}

// MARK: - Sendable JSON Value

nonisolated enum JSONValue: Codable, Equatable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(any value: Any) {
        switch value {
        case is NSNull:
            self = .null
        case let str as String:
            self = .string(str)
        case let arr as [Any]:
            self = .array(arr.map(JSONValue.init(any:)))
        case let dict as [String: Any]:
            self = .object(dict.mapValues(JSONValue.init(any:)))
        case let num as NSNumber:
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                self = .bool(num.boolValue)
            } else {
                let d = num.doubleValue
                let i = num.int64Value
                if Double(i) == d, !d.isNaN, !d.isInfinite {
                    self = .int(i)
                } else {
                    self = .double(d)
                }
            }
        default:
            self = .string(String(describing: value))
        }
    }

    var anyValue: Any {
        switch self {
        case .null: return NSNull()
        case .bool(let b): return b
        case .int(let i): return i
        case .double(let d): return d
        case .string(let s): return s
        case .array(let a): return a.map(\.anyValue)
        case .object(let o): return o.mapValues(\.anyValue)
        }
    }

    var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let b) = self { return b }
        return nil
    }

    var intValue: Int? {
        if case .int(let i) = self { return Int(i) }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let a) = self { return a }
        return nil
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let o) = self { return o }
        return nil
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let dict) = self {
            return dict[key]
        }
        return nil
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let i = try? container.decode(Int64.self) {
            self = .int(i)
        } else if let d = try? container.decode(Double.self) {
            self = .double(d)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let a = try? container.decode([JSONValue].self) {
            self = .array(a)
        } else if let o = try? container.decode([String: JSONValue].self) {
            self = .object(o)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let b): try container.encode(b)
        case .int(let i): try container.encode(i)
        case .double(let d): try container.encode(d)
        case .string(let s): try container.encode(s)
        case .array(let a): try container.encode(a)
        case .object(let o): try container.encode(o)
        }
    }
}

// MARK: - Tool Definition & Naming

nonisolated struct MCPToolDefinition: Identifiable, Equatable, Sendable {
    var id: String { wireName }

    let serverID: UUID
    let serverName: String
    let wireName: String
    let originalName: String
    let description: String
    let inputSchema: [String: JSONValue]

    var inputSchemaDictionary: [String: Any] {
        var dict = inputSchema.mapValues(\.anyValue)
        if dict["type"] == nil {
            dict["type"] = "object"
        }
        if dict["properties"] == nil {
            dict["properties"] = [String: Any]()
        }
        return dict
    }
}

nonisolated enum MCPToolName {
    static let maxLength = 64
    private static let maxSlugLength = 24

    static func sanitize(_ raw: String, lowercase: Bool = false) -> String {
        let source = lowercase ? raw.lowercased() : raw
        var result = ""
        result.reserveCapacity(source.count)
        var lastWasUnderscore = false

        for scalar in source.unicodeScalars {
            let isAllowed =
                (scalar.value >= 48 && scalar.value <= 57) ||  // 0-9
                (scalar.value >= 65 && scalar.value <= 90) ||  // A-Z
                (scalar.value >= 97 && scalar.value <= 122) || // a-z
                scalar.value == 95 ||                          // _
                scalar.value == 45                             // -

            if isAllowed {
                if scalar.value == 95 {
                    if !lastWasUnderscore && !result.isEmpty {
                        result.append("_")
                        lastWasUnderscore = true
                    }
                } else {
                    result.append(Character(scalar))
                    lastWasUnderscore = false
                }
            } else if !lastWasUnderscore && !result.isEmpty {
                result.append("_")
                lastWasUnderscore = true
            }
        }

        while result.hasSuffix("_") || result.hasSuffix("-") {
            result.removeLast()
        }
        while result.hasPrefix("_") || result.hasPrefix("-") {
            result.removeFirst()
        }
        return result
    }

    static func uniqueSlugs(for servers: [MCPServerConfig]) -> [UUID: String] {
        var used: Set<String> = []
        var result: [UUID: String] = [:]

        for server in servers {
            var base = sanitize(server.name, lowercase: true)
            if base.isEmpty {
                base = "mcp"
            }
            if base.count > maxSlugLength {
                base = String(base.prefix(maxSlugLength))
                while base.hasSuffix("_") || base.hasSuffix("-") {
                    base.removeLast()
                }
                if base.isEmpty { base = "mcp" }
            }

            var candidate = base
            var counter = 2
            while used.contains(candidate) {
                let suffix = "_\(counter)"
                let prefixLimit = max(1, maxSlugLength - suffix.count)
                candidate = String(base.prefix(prefixLimit)) + suffix
                counter += 1
            }

            used.insert(candidate)
            result[server.id] = candidate
        }
        return result
    }

    static func makeWireName(serverSlug: String, toolName: String) -> String {
        var cleanSlug = sanitize(serverSlug, lowercase: true)
        if cleanSlug.isEmpty { cleanSlug = "mcp" }
        if cleanSlug.count > maxSlugLength {
            cleanSlug = String(cleanSlug.prefix(maxSlugLength))
        }

        var cleanTool = sanitize(toolName, lowercase: false)
        if cleanTool.isEmpty { cleanTool = "tool" }

        let prefix = "\(cleanSlug)__"
        let remaining = max(1, maxLength - prefix.count)
        if cleanTool.count > remaining {
            cleanTool = String(cleanTool.prefix(remaining))
            while cleanTool.hasSuffix("_") && cleanTool.count > 1 {
                cleanTool.removeLast()
            }
        }
        return prefix + cleanTool
    }

    static func uniqueWireName(serverSlug: String, toolName: String, used: inout Set<String>) -> String {
        let base = makeWireName(serverSlug: serverSlug, toolName: toolName)
        if !used.contains(base) {
            used.insert(base)
            return base
        }

        var counter = 2
        while true {
            let suffix = "_\(counter)"
            let limit = max(1, maxLength - suffix.count)
            let candidate = String(base.prefix(limit)) + suffix
            if !used.contains(candidate) {
                used.insert(candidate)
                return candidate
            }
            counter += 1
        }
    }
}

// MARK: - Chat Tool Use Transcript Model

nonisolated struct AIChatToolUse: Identifiable, Codable, Equatable, Sendable {
    nonisolated enum Status: String, Codable, Equatable, Sendable {
        case running
        case succeeded
        case failed
    }

    var id: UUID
    var serverName: String
    var toolName: String
    var summary: String
    var status: Status

    init(
        id: UUID = UUID(),
        serverName: String,
        toolName: String,
        summary: String = "",
        status: Status = .running
    ) {
        self.id = id
        self.serverName = serverName
        self.toolName = toolName
        self.summary = summary
        self.status = status
    }

    private static let priorityKeys = [
        "script", "query", "q", "url", "uri", "path", "file", "file_path", "filename",
        "command", "cmd", "name", "title", "duration", "start_date", "filter",
        "topic", "search", "id", "text", "prompt", "message",
    ]

    static func makeSummary(fromArgumentsJSON rawJSON: String, maxLength: Int = 60) -> String {
        guard let data = rawJSON.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              !dict.isEmpty
        else {
            return ""
        }

        var rawCandidate: String?
        var matchedKey: String?

        func nonEmptyString(_ key: String) -> String? {
            guard let str = (dict[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !str.isEmpty
            else {
                return nil
            }
            return str
        }

        func cleanDateSummary(_ value: String) -> String {
            if value.count >= 19,
               value.dropFirst(10).hasPrefix("T00:00:00") || value.dropFirst(10).hasPrefix("T23:59:59") {
                return String(value.prefix(10))
            }
            return value
        }

        if let script = nonEmptyString("script") {
            var parts = [script]
            if let filter = nonEmptyString("filter") {
                parts.append(filter)
            }
            if let query = nonEmptyString("query") {
                parts.append(query)
            }
            rawCandidate = parts.joined(separator: " · ")
            matchedKey = "script"
        } else if let duration = nonEmptyString("duration") {
            if let label = nonEmptyString("label") {
                rawCandidate = "\(duration) · \(label)"
            } else {
                rawCandidate = duration
            }
            matchedKey = "duration"
        } else if let startDate = nonEmptyString("start_date"), nonEmptyString("title") == nil {
            let cleanStart = cleanDateSummary(startDate)
            if let endDate = nonEmptyString("end_date") {
                let cleanEnd = cleanDateSummary(endDate)
                rawCandidate = (cleanEnd != cleanStart) ? "\(cleanStart) → \(cleanEnd)" : cleanStart
            } else {
                rawCandidate = cleanStart
            }
            matchedKey = "start_date"
        }

        if rawCandidate == nil {
            for key in priorityKeys {
                if let trimmed = nonEmptyString(key) {
                    rawCandidate = trimmed
                    matchedKey = key
                    break
                }
            }
        }

        if rawCandidate == nil {
            for key in dict.keys.sorted() {
                if let str = dict[key] as? String {
                    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        rawCandidate = trimmed
                        matchedKey = key
                        break
                    }
                }
            }
        }

        guard var candidate = rawCandidate else { return "" }

        if matchedKey == "url" || matchedKey == "uri",
           let parsed = URL(string: candidate),
           let host = parsed.host, !host.isEmpty {
            let path = parsed.path == "/" ? "" : parsed.path
            candidate = host + path
        }

        let singleLine = candidate
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        if singleLine.count <= maxLength {
            return singleLine
        }
        return String(singleLine.prefix(max(1, maxLength - 1))) + "…"
    }
}

// MARK: - Keychain Secrets

nonisolated struct MCPServerSecrets: Codable, Equatable, Sendable {
    var envValues: [String: String]
    var authHeaderValue: String?

    init(envValues: [String: String] = [:], authHeaderValue: String? = nil) {
        self.envValues = envValues
        self.authHeaderValue = authHeaderValue
    }

    var isEmpty: Bool {
        let hasEnv = envValues.values.contains { !$0.isEmpty }
        let hasAuth = !(authHeaderValue?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        return !hasEnv && !hasAuth
    }
}

nonisolated enum MCPKeychain {
    private static let service = "com.ricoberger.CmdBar.mcp-secrets"

    static func saveSecrets(_ secrets: MCPServerSecrets, for serverID: UUID) {
        if secrets.isEmpty {
            deleteSecrets(for: serverID)
            return
        }

        guard let data = try? JSONEncoder().encode(secrets) else { return }
        let account = serverID.uuidString

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    static func loadSecrets(for serverID: UUID) -> MCPServerSecrets {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: serverID.uuidString,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let decoded = try? JSONDecoder().decode(MCPServerSecrets.self, from: data)
        else {
            return MCPServerSecrets()
        }
        return decoded
    }

    static func deleteSecrets(for serverID: UUID) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: serverID.uuidString,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Output Truncation & Errors

nonisolated enum MCPOutputTruncator {
    static let maxBytes = 32 * 1024
    static let suffix = "\n[truncated]"

    static func truncate(_ text: String, maxBytes: Int = maxBytes) -> String {
        let utf8 = text.utf8
        guard utf8.count > maxBytes else { return text }

        let suffixBytes = suffix.utf8.count
        let budget = max(0, maxBytes - suffixBytes)
        if budget == 0 {
            return String(suffix.prefix(maxBytes))
        }

        var endIndex = text.startIndex
        var byteCount = 0
        for char in text {
            let charBytes = String(char).utf8.count
            if byteCount + charBytes > budget {
                break
            }
            byteCount += charBytes
            endIndex = text.index(after: endIndex)
        }

        return String(text[..<endIndex]) + suffix
    }
}

nonisolated enum MCPError: LocalizedError, Sendable {
    case invalidConfiguration(String)
    case launchFailed(String)
    case transportClosed(String)
    case timeout(String)
    case protocolError(String)
    case rpcError(code: Int, message: String)
    case httpError(statusCode: Int, message: String?)
    case toolNotFound(String)

    var errorDescription: String? {
        switch self {
        case .invalidConfiguration(let detail):
            return detail
        case .launchFailed(let detail):
            return "Failed to launch MCP server: \(detail)"
        case .transportClosed(let detail):
            return detail
        case .timeout(let method):
            return "MCP request '\(method)' timed out."
        case .protocolError(let detail):
            return "MCP protocol error: \(detail)"
        case .rpcError(let code, let message):
            return "MCP error (\(code)): \(message)"
        case .httpError(let statusCode, let message):
            if let message, !message.isEmpty {
                return "HTTP \(statusCode): \(message)"
            }
            return "MCP HTTP request failed with status \(statusCode)."
        case .toolNotFound(let name):
            return "MCP tool '\(name)' is not available."
        }
    }
}
