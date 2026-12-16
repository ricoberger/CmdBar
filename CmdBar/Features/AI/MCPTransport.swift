import Foundation

// MARK: - Transport Protocol

nonisolated protocol MCPTransport: Sendable {
    func sendRequest(method: String, params: [String: JSONValue]?, timeout: TimeInterval) async throws -> JSONValue
    func sendNotification(method: String, params: [String: JSONValue]?) async throws
    func close() async
    nonisolated func terminateSync()
}

extension MCPTransport {
    nonisolated func terminateSync() {}
}

// MARK: - Thread-Safe Helpers

nonisolated final class MCPStderrRingBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private let capacity: Int
    private var buffer = Data()

    init(capacity: Int = 8192) {
        self.capacity = capacity
    }

    func append(_ data: Data) {
        guard !data.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        buffer.append(data)
        if buffer.count > capacity {
            buffer.removeFirst(buffer.count - capacity)
        }
    }

    func snapshot() -> String {
        lock.lock()
        let copy = buffer
        lock.unlock()
        return String(decoding: copy, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

nonisolated final class MCPLineBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func appendAndExtractLines(_ chunk: Data) -> [Data] {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(chunk)
        var completed: [Data] = []
        while let newlineIndex = buffer.firstIndex(of: 0x0A) {
            var line = buffer[..<newlineIndex]
            if line.last == 0x0D {
                line = line.dropLast()
            }
            if !line.isEmpty {
                completed.append(Data(line))
            }
            buffer.removeSubrange(...newlineIndex)
        }
        return completed
    }

    func flushRemaining() -> Data? {
        lock.lock()
        defer { lock.unlock() }
        guard !buffer.isEmpty else { return nil }
        let leftover = buffer
        buffer.removeAll(keepingCapacity: false)
        return leftover
    }
}

nonisolated final class MCPProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutHandle: FileHandle?
    private var stderrHandle: FileHandle?

    func store(process: Process, stdin: FileHandle, stdout: FileHandle, stderr: FileHandle) {
        lock.lock()
        self.process = process
        self.stdinHandle = stdin
        self.stdoutHandle = stdout
        self.stderrHandle = stderr
        lock.unlock()
    }

    func writeToStdin(_ data: Data) throws {
        lock.lock()
        let handle = stdinHandle
        lock.unlock()
        guard let handle else {
            throw MCPError.transportClosed("MCP server stdin is closed.")
        }
        try handle.write(contentsOf: data)
    }

    func closeStdinAndClearHandlers() -> Process? {
        lock.lock()
        let proc = process
        let stdin = stdinHandle
        let stdout = stdoutHandle
        let stderr = stderrHandle
        stdinHandle = nil
        stdoutHandle = nil
        stderrHandle = nil
        lock.unlock()

        stdout?.readabilityHandler = nil
        stderr?.readabilityHandler = nil
        try? stdin?.close()
        return proc
    }

    func terminateSync() {
        let proc = closeStdinAndClearHandlers()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }

    func terminationStatus() -> Int32? {
        lock.lock()
        let proc = process
        lock.unlock()
        guard let proc, !proc.isRunning else { return nil }
        return proc.terminationStatus
    }
}

// MARK: - Stdio Transport

actor MCPStdioTransport: MCPTransport {
    private struct PendingRequest {
        let continuation: CheckedContinuation<JSONValue, Error>
        let timeoutTask: Task<Void, Never>
    }

    private let command: String
    private let args: [String]
    private let envOverrides: [String: String]
    private let shellEnvProvider: @Sendable () -> [String: String]

    private let processBox = MCPProcessBox()
    private let stderrBuffer = MCPStderrRingBuffer()

    private var isStarted = false
    private var isClosed = false
    private var nextRequestID = 1
    private var pendingRequests: [Int: PendingRequest] = [:]
    private var readerTask: Task<Void, Never>?

    init(
        command: String,
        args: [String],
        envOverrides: [String: String],
        shellEnvProvider: @escaping @Sendable () -> [String: String]
    ) {
        self.command = command
        self.args = args
        self.envOverrides = envOverrides
        self.shellEnvProvider = shellEnvProvider
    }

    private func ensureStarted() throws {
        guard !isClosed else {
            throw MCPError.transportClosed("MCP stdio transport is closed.")
        }
        guard !isStarted else { return }

        let trimmedCommand = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCommand.isEmpty else {
            throw MCPError.invalidConfiguration("MCP server command is empty.")
        }

        let expandedCommand = Self.expandTildeIfPath(trimmedCommand)
        let expandedArgs = args.map(Self.expandTildeIfPath)

        var env = shellEnvProvider()
        for (key, value) in envOverrides {
            let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedKey.isEmpty {
                env[trimmedKey] = value
            }
        }

        let process = Process()
        if expandedCommand.contains("/") {
            process.executableURL = URL(fileURLWithPath: expandedCommand)
            process.arguments = expandedArgs
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = [expandedCommand] + expandedArgs
        }
        process.environment = env

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let stderrBuffer = self.stderrBuffer
        let stderrHandle = stderrPipe.fileHandleForReading
        stderrHandle.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
            } else {
                stderrBuffer.append(chunk)
            }
        }

        let lineStream = AsyncStream<Data> { continuation in
            let lineBuffer = MCPLineBuffer()
            let stdoutHandle = stdoutPipe.fileHandleForReading

            stdoutHandle.readabilityHandler = { handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                    if let leftover = lineBuffer.flushRemaining() {
                        continuation.yield(leftover)
                    }
                    continuation.finish()
                    return
                }

                for line in lineBuffer.appendAndExtractLines(chunk) {
                    continuation.yield(line)
                }
            }
        }

        processBox.store(
            process: process,
            stdin: stdinPipe.fileHandleForWriting,
            stdout: stdoutPipe.fileHandleForReading,
            stderr: stderrPipe.fileHandleForReading
        )

        do {
            try process.run()
        } catch {
            _ = processBox.closeStdinAndClearHandlers()
            throw MCPError.launchFailed(error.localizedDescription)
        }

        isStarted = true
        readerTask = Task { [weak self] in
            for await line in lineStream {
                await self?.handleStdoutLine(line)
            }
            // Wait briefly for process exit status and stderr drain after stdout EOF
            if process.isRunning {
                try? await Task.sleep(for: .milliseconds(50))
            }
            await self?.handleStreamEOF(exitStatus: process.isRunning ? nil : process.terminationStatus)
        }
    }

    func sendRequest(method: String, params: [String: JSONValue]?, timeout: TimeInterval) async throws -> JSONValue {
        try ensureStarted()

        let requestID = nextRequestID
        nextRequestID += 1

        var payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": requestID,
            "method": method,
        ]
        if let params {
            payload["params"] = params.mapValues(\.anyValue)
        }

        var lineData = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
        lineData.append(0x0A)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if isClosed {
                    continuation.resume(throwing: MCPError.transportClosed("MCP stdio transport is closed."))
                    return
                }

                let timeoutTask = Task { [weak self] in
                    let nanos = UInt64(max(0.1, timeout) * 1_000_000_000)
                    try? await Task.sleep(nanoseconds: nanos)
                    guard !Task.isCancelled else { return }
                    await self?.failPendingRequest(id: requestID, error: MCPError.timeout(method))
                }

                pendingRequests[requestID] = PendingRequest(
                    continuation: continuation,
                    timeoutTask: timeoutTask
                )

                do {
                    try processBox.writeToStdin(lineData)
                } catch {
                    failPendingRequest(
                        id: requestID,
                        error: MCPError.transportClosed(makeClosedMessage(prefix: "Failed to write to MCP server: \(error.localizedDescription)"))
                    )
                }
            }
        } onCancel: {
            Task { await self.failPendingRequest(id: requestID, error: CancellationError()) }
        }
    }

    func sendNotification(method: String, params: [String: JSONValue]?) async throws {
        try ensureStarted()

        var payload: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
        ]
        if let params {
            payload["params"] = params.mapValues(\.anyValue)
        }

        var lineData = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
        lineData.append(0x0A)
        try processBox.writeToStdin(lineData)
    }

    func close() async {
        guard !isClosed else { return }
        isClosed = true

        readerTask?.cancel()
        readerTask = nil

        failAllPending(error: MCPError.transportClosed("MCP server connection closed."))

        let proc = processBox.closeStdinAndClearHandlers()
        if let proc, proc.isRunning {
            try? await Task.sleep(for: .milliseconds(200))
            if proc.isRunning {
                proc.terminate()
            }
        }
    }

    nonisolated func terminateSync() {
        processBox.terminateSync()
    }

    // MARK: - Message Handling

    private func handleStdoutLine(_ lineData: Data) {
        guard let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else {
            return
        }

        let hasMethod = (json["method"] as? String) != nil
        let rawID = json["id"]

        // Unsolicited server-to-client request -> reply with -32601 Method Not Found
        if hasMethod, let rawID, !(rawID is NSNull) {
            let reply: [String: Any] = [
                "jsonrpc": "2.0",
                "id": rawID,
                "error": [
                    "code": -32601,
                    "message": "Method not found",
                ],
            ]
            if var data = try? JSONSerialization.data(withJSONObject: reply) {
                data.append(0x0A)
                try? processBox.writeToStdin(data)
            }
            return
        }

        // Notification from server -> ignore
        if hasMethod {
            return
        }

        // Response to one of our requests
        guard let idInt = Self.parseRequestID(rawID),
              let pending = pendingRequests.removeValue(forKey: idInt)
        else {
            return
        }

        pending.timeoutTask.cancel()

        if let errorObj = json["error"] as? [String: Any] {
            let code = (errorObj["code"] as? Int) ?? -32000
            let message = (errorObj["message"] as? String) ?? "Unknown RPC error"
            pending.continuation.resume(throwing: MCPError.rpcError(code: code, message: message))
            return
        }

        let resultValue = JSONValue(any: json["result"] ?? NSNull())
        pending.continuation.resume(returning: resultValue)
    }

    private func handleStreamEOF(exitStatus: Int32?) {
        guard !isClosed else { return }
        isClosed = true

        let prefix: String
        if let code = exitStatus ?? processBox.terminationStatus() {
            prefix = "MCP server exited with status \(code)."
        } else {
            prefix = "MCP server closed its output stream unexpectedly."
        }
        failAllPending(error: MCPError.transportClosed(makeClosedMessage(prefix: prefix)))
    }

    private func makeClosedMessage(prefix: String) -> String {
        let stderr = stderrBuffer.snapshot()
        guard !stderr.isEmpty else { return prefix }
        let snippet = stderr.count > 600 ? String(stderr.suffix(600)) : stderr
        return "\(prefix)\nstderr: \(snippet)"
    }

    private func failPendingRequest(id: Int, error: Error) {
        guard let pending = pendingRequests.removeValue(forKey: id) else { return }
        pending.timeoutTask.cancel()
        pending.continuation.resume(throwing: error)
    }

    private func failAllPending(error: Error) {
        let pending = pendingRequests
        pendingRequests.removeAll()
        for (_, item) in pending {
            item.timeoutTask.cancel()
            item.continuation.resume(throwing: error)
        }
    }

    private static func expandTildeIfPath(_ value: String) -> String {
        guard value == "~" || value.hasPrefix("~/") else { return value }
        return (value as NSString).expandingTildeInPath
    }

    private static func parseRequestID(_ raw: Any?) -> Int? {
        if let i = raw as? Int { return i }
        if let n = raw as? NSNumber { return n.intValue }
        if let s = raw as? String, let i = Int(s) { return i }
        return nil
    }
}

// MARK: - Streamable HTTP Transport

actor MCPHTTPTransport: MCPTransport {
    private let endpointURL: URL
    private let authHeaderName: String
    private let authHeaderValue: String?
    private let session: URLSession

    private var sessionID: String?
    private var nextRequestID = 1
    private var isClosed = false

    init(urlString: String, authHeaderName: String, authHeaderValue: String?) throws {
        self.endpointURL = try AIURLPolicy.validateBaseURL(urlString)
        self.authHeaderName = authHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedVal = authHeaderValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.authHeaderValue = (trimmedVal?.isEmpty == false) ? trimmedVal : nil

        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        self.session = URLSession(configuration: config)
    }

    func sendRequest(method: String, params: [String: JSONValue]?, timeout: TimeInterval) async throws -> JSONValue {
        guard !isClosed else {
            throw MCPError.transportClosed("MCP HTTP transport is closed.")
        }

        let requestID = nextRequestID
        nextRequestID += 1

        var payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": requestID,
            "method": method,
        ]
        if let params {
            payload["params"] = params.mapValues(\.anyValue)
        }

        let request = try buildPOSTRequest(bodyObject: payload, timeout: timeout)

        let (bytes, response) = try await session.bytes(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw MCPError.protocolError("Invalid HTTP response from MCP server.")
        }

        if let newSessionID = httpResponse.value(forHTTPHeaderField: "Mcp-Session-Id"),
           !newSessionID.isEmpty {
            sessionID = newSessionID
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            var errorData = Data()
            for try await byte in bytes {
                errorData.append(byte)
                if errorData.count >= 8192 { break }
            }
            let message = AISSEParser.extractErrorMessage(from: errorData, redactKey: authHeaderValue)
            throw MCPError.httpError(statusCode: httpResponse.statusCode, message: message)
        }

        let contentType = (httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        if contentType.contains("text/event-stream") {
            return try await parseSSEResponse(bytes: bytes, expectedID: requestID)
        }

        var bodyData = Data()
        for try await byte in bytes {
            try Task.checkCancellation()
            bodyData.append(byte)
        }
        return try parseJSONRPCResponseData(bodyData, expectedID: requestID)
    }

    func sendNotification(method: String, params: [String: JSONValue]?) async throws {
        guard !isClosed else {
            throw MCPError.transportClosed("MCP HTTP transport is closed.")
        }

        var payload: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method,
        ]
        if let params {
            payload["params"] = params.mapValues(\.anyValue)
        }

        let request = try buildPOSTRequest(bodyObject: payload, timeout: 15)
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw MCPError.protocolError("Invalid HTTP response from MCP server.")
        }

        if let newSessionID = httpResponse.value(forHTTPHeaderField: "Mcp-Session-Id"),
           !newSessionID.isEmpty {
            sessionID = newSessionID
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = AISSEParser.extractErrorMessage(from: data, redactKey: authHeaderValue)
            throw MCPError.httpError(statusCode: httpResponse.statusCode, message: message)
        }
    }

    func close() async {
        guard !isClosed else { return }
        isClosed = true
        session.invalidateAndCancel()
    }

    // MARK: - Helpers

    private func buildPOSTRequest(bodyObject: [String: Any], timeout: TimeInterval) throws -> URLRequest {
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")

        if let sessionID, !sessionID.isEmpty {
            request.setValue(sessionID, forHTTPHeaderField: "Mcp-Session-Id")
        }
        if !authHeaderName.isEmpty, let authHeaderValue, !authHeaderValue.isEmpty {
            request.setValue(authHeaderValue, forHTTPHeaderField: authHeaderName)
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: bodyObject)
        return request
    }

    private func parseSSEResponse(bytes: URLSession.AsyncBytes, expectedID: Int) async throws -> JSONValue {
        var bufferedDataLines: [String] = []

        func flushBuffer() throws -> JSONValue? {
            guard !bufferedDataLines.isEmpty else { return nil }
            let joined = bufferedDataLines.joined(separator: "\n")
            bufferedDataLines.removeAll(keepingCapacity: true)
            guard let data = joined.data(using: .utf8) else { return nil }
            return try matchJSONRPCMessage(data, expectedID: expectedID)
        }

        for try await line in bytes.lines {
            try Task.checkCancellation()
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmed.isEmpty {
                if let result = try flushBuffer() {
                    return result
                }
                continue
            }

            if trimmed.hasPrefix("data:") {
                let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                if payload.isEmpty || payload == "[DONE]" { continue }
                bufferedDataLines.append(payload)

                // Fast path: single-line JSON object in data: frame
                if let data = payload.data(using: .utf8),
                   let result = try matchJSONRPCMessage(data, expectedID: expectedID) {
                    return result
                }
            }
        }

        if let result = try flushBuffer() {
            return result
        }

        throw MCPError.protocolError("SSE stream ended without a matching JSON-RPC response.")
    }

    private func parseJSONRPCResponseData(_ data: Data, expectedID: Int) throws -> JSONValue {
        if let result = try matchJSONRPCMessage(data, expectedID: expectedID) {
            return result
        }
        throw MCPError.protocolError("Invalid JSON-RPC response from MCP server.")
    }

    private func matchJSONRPCMessage(_ data: Data, expectedID: Int) throws -> JSONValue? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        // Ignore server notifications or unsolicited requests
        if json["method"] != nil {
            return nil
        }

        let idMatch: Bool = {
            if let i = json["id"] as? Int { return i == expectedID }
            if let n = json["id"] as? NSNumber { return n.intValue == expectedID }
            if let s = json["id"] as? String { return Int(s) == expectedID }
            return false
        }()
        guard idMatch else { return nil }

        if let errorObj = json["error"] as? [String: Any] {
            let code = (errorObj["code"] as? Int) ?? -32000
            let message = (errorObj["message"] as? String) ?? "Unknown RPC error"
            throw MCPError.rpcError(code: code, message: message)
        }

        return JSONValue(any: json["result"] ?? NSNull())
    }
}
