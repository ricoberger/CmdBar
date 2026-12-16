import Foundation
import os

// MARK: - MCP Client

actor MCPClient {
    static let initializeTimeout: TimeInterval = 15
    static let listToolsTimeout: TimeInterval = 15
    static let callToolTimeout: TimeInterval = 60
    static let protocolVersion = "2025-03-26"

    let config: MCPServerConfig
    private let transport: any MCPTransport
    private(set) var isInitialized = false
    private(set) var lastUsedAt = Date()

    init(config: MCPServerConfig, transport: any MCPTransport) {
        self.config = config
        self.transport = transport
    }

    func initialize() async throws {
        let appVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        let params: [String: JSONValue] = [
            "protocolVersion": .string(Self.protocolVersion),
            "capabilities": .object([:]),
            "clientInfo": .object([
                "name": .string("CmdBar"),
                "version": .string(appVersion),
            ]),
        ]

        _ = try await transport.sendRequest(
            method: "initialize",
            params: params,
            timeout: Self.initializeTimeout
        )
        try await transport.sendNotification(method: "notifications/initialized", params: nil)
        isInitialized = true
        lastUsedAt = Date()
    }

    func listTools(serverSlug: String) async throws -> [MCPToolDefinition] {
        var collected: [MCPToolDefinition] = []
        var usedWireNames: Set<String> = []
        var cursor: String?
        let maxPages = 50

        for _ in 0..<maxPages {
            let params: [String: JSONValue]? = cursor.map { ["cursor": .string($0)] }
            let result = try await transport.sendRequest(
                method: "tools/list",
                params: params,
                timeout: Self.listToolsTimeout
            )
            lastUsedAt = Date()

            let rawTools = result["tools"]?.arrayValue ?? []
            for item in rawTools {
                guard let name = item["name"]?.stringValue, !name.isEmpty else { continue }
                let description = item["description"]?.stringValue ?? ""
                let inputSchema = item["inputSchema"]?.objectValue ?? [:]
                let wireName = MCPToolName.uniqueWireName(
                    serverSlug: serverSlug,
                    toolName: name,
                    used: &usedWireNames
                )
                collected.append(MCPToolDefinition(
                    serverID: config.id,
                    serverName: config.name.isEmpty ? serverSlug : config.name,
                    wireName: wireName,
                    originalName: name,
                    description: description,
                    inputSchema: inputSchema
                ))
            }

            if let next = result["nextCursor"]?.stringValue, !next.isEmpty {
                cursor = next
            } else {
                break
            }
        }

        return collected
    }

    func callTool(name: String, arguments: [String: JSONValue]) async throws -> (output: String, isError: Bool) {
        let params: [String: JSONValue] = [
            "name": .string(name),
            "arguments": .object(arguments),
        ]

        let result = try await transport.sendRequest(
            method: "tools/call",
            params: params,
            timeout: Self.callToolTimeout
        )
        lastUsedAt = Date()

        let isError = result["isError"]?.boolValue ?? false
        let output = Self.flattenContent(from: result)
        return (output, isError)
    }

    func close() async {
        await transport.close()
    }

    nonisolated func terminateSync() {
        transport.terminateSync()
    }

    static func flattenContent(from result: JSONValue) -> String {
        guard let blocks = result["content"]?.arrayValue else {
            if let text = result["text"]?.stringValue {
                return text
            }
            return ""
        }

        var parts: [String] = []
        for block in blocks {
            let type = block["type"]?.stringValue ?? "text"
            switch type {
            case "text":
                if let text = block["text"]?.stringValue {
                    parts.append(text)
                }
            case "resource":
                if let resource = block["resource"]?.objectValue {
                    if let text = resource["text"]?.stringValue {
                        parts.append(text)
                    } else if let uri = resource["uri"]?.stringValue {
                        parts.append("[resource: \(uri)]")
                    }
                }
            case "image":
                let mime = block["mimeType"]?.stringValue ?? "image"
                parts.append("[\(mime) content omitted]")
            case "audio":
                let mime = block["mimeType"]?.stringValue ?? "audio"
                parts.append("[\(mime) content omitted]")
            default:
                if let text = block["text"]?.stringValue {
                    parts.append(text)
                }
            }
        }
        return parts.joined(separator: "\n")
    }
}

// MARK: - MCP Manager

final class MCPManager {
    nonisolated private static let logger = Logger(subsystem: "com.ricoberger.CmdBar", category: "MCP")
    static let stdioIdleTimeout: TimeInterval = 10 * 60

    private struct LiveSession {
        let config: MCPServerConfig
        let slug: String
        let client: MCPClient
        let tools: [MCPToolDefinition]
        var lastUsedAt: Date
    }

    private let settings: SettingsStore
    private let envCache = ShellEnvironmentCache()
    private var sessions: [UUID: LiveSession] = [:]
    private var wireNameMap: [String: (serverID: UUID, tool: MCPToolDefinition)] = [:]
    private var idleCheckTask: Task<Void, Never>?

    init(settings: SettingsStore) {
        self.settings = settings
    }

    deinit {
        idleCheckTask?.cancel()
    }

    // MARK: - Lifecycle

    func stopServer(id: UUID) {
        if let session = sessions.removeValue(forKey: id) {
            wireNameMap = wireNameMap.filter { $0.value.serverID != id }
            Task {
                await session.client.close()
            }
        }
        updateIdleMonitor()
    }

    func stopAll() {
        let current = sessions
        sessions.removeAll()
        wireNameMap.removeAll()
        updateIdleMonitor()
        for (_, session) in current {
            Task {
                await session.client.close()
            }
        }
    }

    func terminateAllSync() {
        idleCheckTask?.cancel()
        idleCheckTask = nil
        let current = sessions
        sessions.removeAll()
        wireNameMap.removeAll()
        for (_, session) in current {
            session.client.terminateSync()
        }
    }

    // MARK: - Test Connection

    func testConnection(config: MCPServerConfig, secrets: MCPServerSecrets) async throws -> [String] {
        let transport = try makeTransport(config: config, secrets: secrets)
        let client = MCPClient(config: config, transport: transport)
        do {
            try await client.initialize()
            let tools = try await client.listTools(serverSlug: "test")
            await client.close()
            return tools.map(\.originalName)
        } catch {
            await client.close()
            throw error
        }
    }

    // MARK: - Chat Tool Discovery & Execution

    func prepareToolsForChat() async -> [MCPToolDefinition] {
        guard settings.isCommandEnabled(.ai) else {
            stopAll()
            return []
        }

        let enabledServers = settings.mcpServers.filter(\.isEnabled)
        let enabledIDs = Set(enabledServers.map(\.id))

        // Tear down sessions that were disabled or removed
        for existingID in Array(sessions.keys) where !enabledIDs.contains(existingID) {
            stopServer(id: existingID)
        }

        guard !enabledServers.isEmpty else {
            wireNameMap.removeAll()
            return []
        }

        let slugs = MCPToolName.uniqueSlugs(for: enabledServers)

        // Identify which servers can reuse a live session vs need initialization
        var reusable: [UUID: LiveSession] = [:]
        var toConnect: [(MCPServerConfig, String, MCPServerSecrets)] = []

        for server in enabledServers {
            let slug = slugs[server.id] ?? "mcp"
            if let existing = sessions[server.id],
               existing.config == server,
               existing.slug == slug {
                reusable[server.id] = existing
            } else {
                if sessions[server.id] != nil {
                    stopServer(id: server.id)
                }
                let secrets = MCPKeychain.loadSecrets(for: server.id)
                toConnect.append((server, slug, secrets))
            }
        }

        // Connect all needed servers in parallel; failures are logged and skipped
        if !toConnect.isEmpty {
            let envCache = self.envCache
            let connected: [UUID: LiveSession] = await withTaskGroup(of: (UUID, LiveSession?).self) { group in
                for (server, slug, secrets) in toConnect {
                    group.addTask {
                        do {
                            let transport = try Self.buildTransport(
                                config: server,
                                secrets: secrets,
                                envCache: envCache
                            )
                            let client = MCPClient(config: server, transport: transport)
                            do {
                                try await client.initialize()
                                let tools = try await client.listTools(serverSlug: slug)
                                let session = LiveSession(
                                    config: server,
                                    slug: slug,
                                    client: client,
                                    tools: tools,
                                    lastUsedAt: Date()
                                )
                                return (server.id, session)
                            } catch {
                                await client.close()
                                throw error
                            }
                        } catch {
                            Self.logger.error("Failed to connect MCP server '\(server.name, privacy: .public)': \(error.localizedDescription, privacy: .public)")
                            return (server.id, nil)
                        }
                    }
                }

                var results: [UUID: LiveSession] = [:]
                for await (id, session) in group {
                    if let session {
                        results[id] = session
                    }
                }
                return results
            }

            for (id, session) in connected {
                sessions[id] = session
                reusable[id] = session
            }
        }

        // Flatten tools in configured server order and update wireNameMap
        var allTools: [MCPToolDefinition] = []
        var newWireMap: [String: (serverID: UUID, tool: MCPToolDefinition)] = [:]

        for server in enabledServers {
            guard var session = reusable[server.id] else { continue }
            session.lastUsedAt = Date()
            sessions[server.id] = session
            for tool in session.tools {
                allTools.append(tool)
                newWireMap[tool.wireName] = (server.id, tool)
            }
        }

        wireNameMap = newWireMap
        updateIdleMonitor()
        return allTools
    }

    func callTool(wireName: String, argumentsJSON: String) async -> (output: String, isError: Bool) {
        guard let entry = wireNameMap[wireName],
              var session = sessions[entry.serverID]
        else {
            return ("MCP tool '\(wireName)' is not available.", true)
        }

        let arguments: [String: JSONValue]
        let trimmedArgs = argumentsJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedArgs.isEmpty {
            arguments = [:]
        } else if let data = trimmedArgs.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            arguments = parsed.mapValues(JSONValue.init(any:))
        } else {
            return ("Invalid JSON arguments for tool '\(entry.tool.originalName)'.", true)
        }

        session.lastUsedAt = Date()
        sessions[entry.serverID] = session

        do {
            let (rawOutput, isError) = try await session.client.callTool(
                name: entry.tool.originalName,
                arguments: arguments
            )
            if var updated = sessions[entry.serverID] {
                updated.lastUsedAt = Date()
                sessions[entry.serverID] = updated
            }
            return (MCPOutputTruncator.truncate(rawOutput), isError)
        } catch {
            Self.logger.error("MCP tool '\(entry.tool.originalName, privacy: .public)' failed: \(error.localizedDescription, privacy: .public)")
            if case MCPError.transportClosed = error {
                stopServer(id: entry.serverID)
            }
            return (MCPOutputTruncator.truncate("Tool '\(entry.tool.originalName)' failed: \(error.localizedDescription)"), true)
        }
    }

    // MARK: - Transport Factory & Idle Shutdown

    private func makeTransport(config: MCPServerConfig, secrets: MCPServerSecrets) throws -> any MCPTransport {
        try Self.buildTransport(config: config, secrets: secrets, envCache: envCache)
    }

    nonisolated private static func buildTransport(
        config: MCPServerConfig,
        secrets: MCPServerSecrets,
        envCache: ShellEnvironmentCache
    ) throws -> any MCPTransport {
        switch config.transport {
        case .stdio:
            let command = config.command.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !command.isEmpty else {
                throw MCPError.invalidConfiguration("MCP stdio server command is required.")
            }
            return MCPStdioTransport(
                command: command,
                args: config.args,
                envOverrides: secrets.envValues,
                shellEnvProvider: { envCache.resolve() }
            )

        case .http:
            return try MCPHTTPTransport(
                urlString: config.url,
                authHeaderName: config.authHeaderName,
                authHeaderValue: secrets.authHeaderValue
            )
        }
    }

    private func updateIdleMonitor() {
        let hasStdioSessions = sessions.values.contains { $0.config.transport == .stdio }
        if !hasStdioSessions {
            idleCheckTask?.cancel()
            idleCheckTask = nil
            return
        }

        guard idleCheckTask == nil else { return }
        idleCheckTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled, let self else { break }
                self.evictIdleStdioSessions()
            }
        }
    }

    private func evictIdleStdioSessions() {
        let now = Date()
        let idleIDs = sessions.compactMap { id, session -> UUID? in
            guard session.config.transport == .stdio else { return nil }
            return now.timeIntervalSince(session.lastUsedAt) >= Self.stdioIdleTimeout ? id : nil
        }
        for id in idleIDs {
            stopServer(id: id)
        }
    }
}
