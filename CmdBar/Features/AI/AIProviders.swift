import Foundation
import FoundationModels

// MARK: - Provider Protocol

protocol AIProvider: Sendable {
    func stream(
        messages: [AIChatMessage],
        systemPrompt: String?,
        permissiveGuardrails: Bool
    ) -> AsyncThrowingStream<AIStreamEvent, Error>
}

// MARK: - Apple Intelligence Status & Provider

nonisolated enum AppleIntelligenceStatus: Equatable, Sendable {
    case available
    case deviceNotEligible
    case notEnabled
    case modelNotReady
    case unavailable(String)

    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    var statusText: String {
        switch self {
        case .available:
            return "Available on this Mac"
        case .deviceNotEligible:
            return "This Mac does not support Apple Intelligence."
        case .notEnabled:
            return "Apple Intelligence is turned off in System Settings."
        case .modelNotReady:
            return "Apple Intelligence model is not ready yet."
        case .unavailable(let reason):
            return reason
        }
    }
}

nonisolated struct AppleIntelligenceProvider: AIProvider {
    static func currentStatus() -> AppleIntelligenceStatus {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case .unavailable(.deviceNotEligible):
            return .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            return .notEnabled
        case .unavailable(.modelNotReady):
            return .modelNotReady
        case .unavailable(let other):
            return .unavailable("Apple Intelligence is unavailable (\(other)).")
        }
    }

    func stream(
        messages: [AIChatMessage],
        systemPrompt: String?,
        permissiveGuardrails: Bool
    ) -> AsyncThrowingStream<AIStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let status = Self.currentStatus()
                guard status.isAvailable else {
                    continuation.finish(throwing: AIProviderError.appleIntelligenceUnavailable(status.statusText))
                    return
                }

                let bounded = AIContextBudget.boundedMessages(
                    messages,
                    maxCharacters: AIContextBudget.appleIntelligenceCharacterLimit
                )
                guard let latestUser = bounded.last else {
                    continuation.yield(.finished)
                    continuation.finish()
                    return
                }

                if latestUser.attachments.contains(where: { $0.kind == .image }) {
                    continuation.finish(throwing: AIProviderError.unsupportedAttachment(
                        "Apple Intelligence does not support image attachments. Remove the image or switch to an API model."
                    ))
                    return
                }

                let guardrails: SystemLanguageModel.Guardrails = permissiveGuardrails
                    ? .permissiveContentTransformations
                    : .default
                let model = SystemLanguageModel(useCase: .general, guardrails: guardrails)

                let session: LanguageModelSession
                if let systemPrompt, !systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    session = LanguageModelSession(model: model, instructions: systemPrompt)
                } else {
                    session = LanguageModelSession(model: model)
                }

                let promptText = Self.composePrompt(from: bounded, latestUser: latestUser)

                do {
                    var emittedCount = 0
                    let responseStream = session.streamResponse(to: promptText)
                    for try await snapshot in responseStream {
                        try Task.checkCancellation()
                        let full = snapshot.content
                        if full.count > emittedCount {
                            let start = full.index(full.startIndex, offsetBy: emittedCount)
                            let delta = String(full[start...])
                            emittedCount = full.count
                            if !delta.isEmpty {
                                continuation.yield(.delta(delta))
                            }
                        }
                    }
                    continuation.yield(.finished)
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIProviderError.networkError(Self.friendlyErrorMessage(for: error)))
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    static func composePrompt(from bounded: [AIChatMessage], latestUser: AIChatMessage) -> String {
        let prior = bounded.dropLast()
        let latestBody = formatMessageForAppleIntelligence(
            latestUser,
            attachmentCharLimit: AIContextBudget.maxAppleIntelligenceAttachmentTextCharacters
        )
        guard !prior.isEmpty else { return latestBody }

        var lines: [String] = ["Previous conversation:"]
        for msg in prior {
            let speaker = msg.role == .user ? "User" : "Assistant"
            let body = formatMessageForAppleIntelligence(
                msg,
                attachmentCharLimit: AIContextBudget.maxAppleIntelligenceAttachmentTextCharacters / 2
            )
            lines.append("\(speaker): \(body)")
        }
        lines.append("")
        lines.append("User: \(latestBody)")
        return lines.joined(separator: "\n")
    }

    private static func formatMessageForAppleIntelligence(
        _ message: AIChatMessage,
        attachmentCharLimit: Int
    ) -> String {
        let trimmed = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.attachments.isEmpty else { return message.content }

        let budgeted = AIAttachmentProcessor.applyTotalTextBudget(
            to: message.attachments,
            maxTotalCharacters: attachmentCharLimit
        )
        var parts: [String] = []
        for attachment in budgeted {
            if let block = attachment.formattedTextBlock() {
                parts.append(block)
            } else if attachment.kind == .image {
                parts.append("[Image attachment: \(attachment.filename)]")
            }
        }
        if !trimmed.isEmpty {
            parts.append(trimmed)
        } else if !parts.isEmpty {
            parts.append("Analyze the attached file(s).")
        }
        return parts.joined(separator: "\n\n")
    }

    private static func friendlyErrorMessage(for error: Error) -> String {
        let description = error.localizedDescription
        if description.isEmpty {
            return "Apple Intelligence could not generate a response."
        }
        return description
    }
}

// MARK: - SSE Line Parser & HTTP Provider

nonisolated enum AISSEParser {
    static func extractOpenAIDelta(from dataLine: String) -> String? {
        guard let data = dataLine.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first
        else {
            return nil
        }

        if let delta = first["delta"] as? [String: Any],
           let content = delta["content"] as? String,
           !content.isEmpty {
            return content
        }
        if let message = first["message"] as? [String: Any],
           let content = message["content"] as? String,
           !content.isEmpty {
            return content
        }
        return nil
    }

    static func extractAnthropicDelta(from dataLine: String) throws -> String? {
        guard let data = dataLine.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String
        else {
            return nil
        }

        if type == "content_block_delta",
           let delta = json["delta"] as? [String: Any],
           let text = delta["text"] as? String,
           !text.isEmpty {
            return text
        }

        if type == "error",
           let err = json["error"] as? [String: Any],
           let message = err["message"] as? String {
            throw AIProviderError.networkError(message)
        }

        return nil
    }

    static func extractErrorMessage(from bodyData: Data, redactKey: String?) -> String? {
        func extractMessage(from dict: [String: Any]) -> String? {
            if let errorObj = dict["error"] as? [String: Any],
               let msg = errorObj["message"] as? String {
                return msg
            }
            if let errorStr = dict["error"] as? String {
                return errorStr
            }
            if let msg = dict["message"] as? String {
                return msg
            }
            return nil
        }

        var message: String?
        if let parsed = try? JSONSerialization.jsonObject(with: bodyData) {
            if let dict = parsed as? [String: Any] {
                message = extractMessage(from: dict)
            } else if let array = parsed as? [[String: Any]] {
                message = array.compactMap(extractMessage(from:)).first
            }
        }
        if message == nil, let raw = String(data: bodyData, encoding: .utf8) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !trimmed.lowercased().contains("<html") {
                message = trimmed
            }
        }
        guard var result = message else { return nil }
        if let key = redactKey, key.count >= 8 {
            result = result.replacingOccurrences(of: key, with: "[redacted]")
        }
        if result.count > 500 {
            result = String(result.prefix(499)) + "…"
        }
        return result
    }
}

// MARK: - Tool Calling Accumulators

typealias AIToolInvoker = @Sendable (_ wireName: String, _ argumentsJSON: String) async -> (output: String, isError: Bool)

nonisolated struct AIToolCallRequest: Equatable, Sendable {
    let id: String
    let name: String
    let argumentsJSON: String
    let extraContent: [String: JSONValue]?

    init(
        id: String,
        name: String,
        argumentsJSON: String,
        extraContent: [String: JSONValue]? = nil
    ) {
        self.id = id
        self.name = name
        self.argumentsJSON = argumentsJSON
        self.extraContent = extraContent
    }
}

nonisolated struct OpenAIStreamAccumulator: Sendable {
    private struct PartialCall: Sendable {
        var id: String = ""
        var name: String = ""
        var arguments: String = ""
        var extraContent: [String: JSONValue]?
    }

    private(set) var text: String = ""
    private(set) var finishReason: String?
    private(set) var messageExtraContent: [String: JSONValue]?
    private var calls: [PartialCall] = []
    private var indexToSlot: [Int: Int] = [:]
    private var idToSlot: [String: Int] = [:]

    private mutating func resolveSlot(
        explicitIndex: Int?,
        incomingID: String?,
        incomingName: String?,
        offset: Int,
        batchCount: Int
    ) -> Int {
        if let incomingID, let existing = idToSlot[incomingID] {
            return existing
        }

        if let incomingID {
            if let explicitIndex,
               let existing = indexToSlot[explicitIndex],
               calls[existing].id.isEmpty {
                idToSlot[incomingID] = existing
                return existing
            }
            let slot = calls.count
            calls.append(PartialCall())
            idToSlot[incomingID] = slot
            if let explicitIndex {
                indexToSlot[explicitIndex] = slot
            }
            return slot
        }

        if let explicitIndex, let existing = indexToSlot[explicitIndex] {
            if let incomingName, !incomingName.isEmpty,
               !calls[existing].name.isEmpty,
               calls[existing].arguments.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("}") {
                let slot = calls.count
                calls.append(PartialCall())
                indexToSlot[explicitIndex] = slot
                return slot
            }
            return existing
        }

        if explicitIndex == nil, batchCount == 1, !calls.isEmpty {
            let lastSlot = calls.count - 1
            if let incomingName, !incomingName.isEmpty, !calls[lastSlot].name.isEmpty {
                let slot = calls.count
                calls.append(PartialCall())
                return slot
            }
            return lastSlot
        }

        if explicitIndex == nil, offset < calls.count {
            if let incomingName, !incomingName.isEmpty, !calls[offset].name.isEmpty {
                let slot = calls.count
                calls.append(PartialCall())
                return slot
            }
            return offset
        }

        let slot = calls.count
        calls.append(PartialCall())
        if let explicitIndex {
            indexToSlot[explicitIndex] = slot
        }
        return slot
    }

    mutating func ingest(dataLine: String) -> String? {
        guard let data = dataLine.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let first = choices.first
        else {
            return nil
        }

        if let reason = first["finish_reason"] as? String, !reason.isEmpty {
            finishReason = reason
        }

        var textDelta: String?
        if let delta = first["delta"] as? [String: Any] {
            if let content = delta["content"] as? String, !content.isEmpty {
                text += content
                textDelta = content
            }
            if let extra = delta["extra_content"] as? [String: Any], !extra.isEmpty {
                messageExtraContent = extra.mapValues(JSONValue.init(any:))
            }
            if let toolCalls = delta["tool_calls"] as? [[String: Any]] {
                for (offset, item) in toolCalls.enumerated() {
                    let explicitIndex = (item["index"] as? Int) ?? (item["index"] as? NSNumber)?.intValue
                    let incomingID = (item["id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                    let fn = item["function"] as? [String: Any]
                    let incomingName = (fn?["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }

                    let slot = resolveSlot(
                        explicitIndex: explicitIndex,
                        incomingID: incomingID,
                        incomingName: incomingName,
                        offset: offset,
                        batchCount: toolCalls.count
                    )

                    if let incomingID {
                        calls[slot].id = incomingID
                    }
                    if let incomingName {
                        calls[slot].name += incomingName
                    }
                    if let args = fn?["arguments"] as? String, !args.isEmpty {
                        calls[slot].arguments += args
                    }
                    if let extra = item["extra_content"] as? [String: Any], !extra.isEmpty {
                        calls[slot].extraContent = extra.mapValues(JSONValue.init(any:))
                    }
                }
            }
        } else if let message = first["message"] as? [String: Any] {
            if let content = message["content"] as? String, !content.isEmpty {
                text += content
                textDelta = content
            }
            if let extra = message["extra_content"] as? [String: Any], !extra.isEmpty {
                messageExtraContent = extra.mapValues(JSONValue.init(any:))
            }
            if let toolCalls = message["tool_calls"] as? [[String: Any]] {
                for item in toolCalls {
                    var partial = PartialCall()
                    if let id = item["id"] as? String, !id.isEmpty {
                        partial.id = id
                    }
                    if let fn = item["function"] as? [String: Any] {
                        if let name = fn["name"] as? String, !name.isEmpty {
                            partial.name = name
                        }
                        if let args = fn["arguments"] as? String {
                            partial.arguments = args
                        }
                    }
                    if let extra = item["extra_content"] as? [String: Any], !extra.isEmpty {
                        partial.extraContent = extra.mapValues(JSONValue.init(any:))
                    }
                    calls.append(partial)
                }
            }
        }

        return textDelta
    }

    var finalizedToolCalls: [AIToolCallRequest] {
        calls.enumerated().compactMap { index, partial in
            guard !partial.name.isEmpty else { return nil }
            let callID = partial.id.isEmpty ? "call_\(index)" : partial.id
            let args = partial.arguments.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "{}" : partial.arguments
            return AIToolCallRequest(
                id: callID,
                name: partial.name,
                argumentsJSON: args,
                extraContent: partial.extraContent
            )
        }
    }
}

nonisolated struct AnthropicStreamAccumulator: Sendable {
    private struct PartialToolBlock: Sendable {
        var id: String
        var name: String
        var inputJSON: String = ""
    }

    private(set) var text: String = ""
    private(set) var stopReason: String?
    private var toolBlocks: [Int: PartialToolBlock] = [:]

    mutating func ingest(dataLine: String) throws -> String? {
        guard let data = dataLine.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String
        else {
            return nil
        }

        switch type {
        case "content_block_start":
            if let block = json["content_block"] as? [String: Any],
               (block["type"] as? String) == "tool_use",
               let id = block["id"] as? String,
               let name = block["name"] as? String {
                let index = (json["index"] as? Int) ?? (json["index"] as? NSNumber)?.intValue ?? toolBlocks.count
                var initialJSON = ""
                if let inputObj = block["input"] as? [String: Any], !inputObj.isEmpty,
                   let data = try? JSONSerialization.data(withJSONObject: inputObj),
                   let str = String(data: data, encoding: .utf8) {
                    initialJSON = str
                }
                toolBlocks[index] = PartialToolBlock(id: id, name: name, inputJSON: initialJSON)
            }
            return nil

        case "content_block_delta":
            guard let delta = json["delta"] as? [String: Any] else { return nil }
            let deltaType = delta["type"] as? String
            if deltaType == "input_json_delta" {
                let index = (json["index"] as? Int) ?? (json["index"] as? NSNumber)?.intValue ?? (toolBlocks.keys.max() ?? 0)
                if let partial = delta["partial_json"] as? String, var existing = toolBlocks[index] {
                    existing.inputJSON += partial
                    toolBlocks[index] = existing
                }
                return nil
            }
            if let chunk = delta["text"] as? String, !chunk.isEmpty {
                text += chunk
                return chunk
            }
            return nil

        case "message_delta":
            if let delta = json["delta"] as? [String: Any],
               let reason = delta["stop_reason"] as? String,
               !reason.isEmpty {
                stopReason = reason
            }
            return nil

        case "error":
            if let err = json["error"] as? [String: Any],
               let message = err["message"] as? String {
                throw AIProviderError.networkError(message)
            }
            return nil

        default:
            return nil
        }
    }

    var finalizedToolCalls: [AIToolCallRequest] {
        toolBlocks.keys.sorted().compactMap { index in
            guard let block = toolBlocks[index], !block.name.isEmpty else { return nil }
            let args = block.inputJSON.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "{}" : block.inputJSON
            return AIToolCallRequest(id: block.id, name: block.name, argumentsJSON: args)
        }
    }
}

nonisolated struct HTTPAIProvider: AIProvider {
    static let maxToolRounds = 10

    let connection: AIConnection
    let modelID: String
    let apiKey: String?
    let tools: [MCPToolDefinition]
    let toolInvoker: AIToolInvoker?

    init(
        connection: AIConnection,
        modelID: String,
        apiKey: String?,
        tools: [MCPToolDefinition] = [],
        toolInvoker: AIToolInvoker? = nil
    ) {
        self.connection = connection
        self.modelID = modelID
        self.apiKey = apiKey
        self.tools = tools
        self.toolInvoker = toolInvoker
    }

    private static func makeEphemeralSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 300
        return URLSession(configuration: config)
    }

    func stream(
        messages: [AIChatMessage],
        systemPrompt: String?,
        permissiveGuardrails: Bool
    ) -> AsyncThrowingStream<AIStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let session = Self.makeEphemeralSession()
                    defer { session.invalidateAndCancel() }

                    let toolsByWireName = Dictionary(uniqueKeysWithValues: tools.map { ($0.wireName, $0) })
                    var apiMessages = buildInitialAPIMessages(messages: messages, systemPrompt: systemPrompt)
                    var emittedAnyText = false
                    var lastEmittedEndedWithNewline = true

                    for round in 0..<Self.maxToolRounds {
                        try Task.checkCancellation()
                        let request = try buildStreamRequest(apiMessages: apiMessages, systemPrompt: systemPrompt)

                        let (bytes, response) = try await session.bytes(for: request)
                        guard let httpResponse = response as? HTTPURLResponse else {
                            throw AIProviderError.networkError("Invalid response from server.")
                        }

                        guard (200..<300).contains(httpResponse.statusCode) else {
                            var errorData = Data()
                            for try await byte in bytes {
                                errorData.append(byte)
                                if errorData.count >= 8192 { break }
                            }
                            let msg = AISSEParser.extractErrorMessage(from: errorData, redactKey: apiKey)
                            throw AIProviderError.httpError(statusCode: httpResponse.statusCode, message: msg)
                        }

                        var openAIAccumulator = OpenAIStreamAccumulator()
                        var anthropicAccumulator = AnthropicStreamAccumulator()
                        var emittedTextThisRound = false

                        func emitTextDelta(_ delta: String) {
                            if round > 0 && !emittedTextThisRound && emittedAnyText && !lastEmittedEndedWithNewline {
                                continuation.yield(.delta("\n\n"))
                            }
                            continuation.yield(.delta(delta))
                            emittedAnyText = true
                            emittedTextThisRound = true
                            lastEmittedEndedWithNewline = delta.hasSuffix("\n")
                        }

                        for try await line in bytes.lines {
                            try Task.checkCancellation()
                            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard trimmed.hasPrefix("data:") else { continue }
                            let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                            if payload.isEmpty || payload == "[DONE]" { continue }

                            switch connection.kind.wireFormat {
                            case .openAICompatible:
                                if let delta = openAIAccumulator.ingest(dataLine: payload) {
                                    emitTextDelta(delta)
                                }
                            case .anthropicMessages:
                                if let delta = try anthropicAccumulator.ingest(dataLine: payload) {
                                    emitTextDelta(delta)
                                }
                            }
                        }

                        let requestedCalls: [AIToolCallRequest]
                        switch connection.kind.wireFormat {
                        case .openAICompatible:
                            requestedCalls = openAIAccumulator.finalizedToolCalls
                        case .anthropicMessages:
                            let calls = anthropicAccumulator.finalizedToolCalls
                            if anthropicAccumulator.stopReason == "tool_use" || !calls.isEmpty {
                                requestedCalls = calls
                            } else {
                                requestedCalls = []
                            }
                        }

                        guard !requestedCalls.isEmpty, let invoker = toolInvoker else {
                            break
                        }

                        if round == Self.maxToolRounds - 1 {
                            let prefix = (emittedAnyText && !lastEmittedEndedWithNewline) ? "\n\n" : ""
                            continuation.yield(.delta("\(prefix)*(Stopped after reaching the maximum of \(Self.maxToolRounds) tool-calling rounds.)*"))
                            break
                        }

                        var toolResults: [(call: AIToolCallRequest, output: String, isError: Bool)] = []
                        for call in requestedCalls {
                            try Task.checkCancellation()
                            let def = toolsByWireName[call.name]
                            let toolUse = AIChatToolUse(
                                id: UUID(),
                                serverName: def?.serverName ?? "MCP",
                                toolName: def?.originalName ?? call.name,
                                summary: AIChatToolUse.makeSummary(fromArgumentsJSON: call.argumentsJSON),
                                status: .running
                            )
                            continuation.yield(.toolCallStarted(toolUse))
                            let result = await invoker(call.name, call.argumentsJSON)
                            continuation.yield(.toolCallFinished(id: toolUse.id, succeeded: !result.isError))
                            toolResults.append((call: call, output: result.output, isError: result.isError))
                        }

                        switch connection.kind.wireFormat {
                        case .openAICompatible:
                            let assistantMsg = Self.buildOpenAIAssistantToolCallMessage(
                                text: openAIAccumulator.text,
                                toolCalls: requestedCalls,
                                extraContent: openAIAccumulator.messageExtraContent
                            )
                            apiMessages.append(assistantMsg)
                            for entry in toolResults {
                                apiMessages.append([
                                    "role": "tool",
                                    "tool_call_id": entry.call.id,
                                    "content": entry.output,
                                ])
                            }

                        case .anthropicMessages:
                            var assistantBlocks: [[String: Any]] = []
                            if !anthropicAccumulator.text.isEmpty {
                                assistantBlocks.append([
                                    "type": "text",
                                    "text": anthropicAccumulator.text,
                                ])
                            }
                            for call in requestedCalls {
                                let inputObj: [String: Any]
                                if let data = call.argumentsJSON.data(using: .utf8),
                                   let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                    inputObj = parsed
                                } else {
                                    inputObj = [:]
                                }
                                assistantBlocks.append([
                                    "type": "tool_use",
                                    "id": call.id,
                                    "name": call.name,
                                    "input": inputObj,
                                ])
                            }
                            apiMessages.append([
                                "role": "assistant",
                                "content": assistantBlocks,
                            ])

                            let resultBlocks: [[String: Any]] = toolResults.map { entry in
                                [
                                    "type": "tool_result",
                                    "tool_use_id": entry.call.id,
                                    "content": entry.output,
                                    "is_error": entry.isError,
                                ]
                            }
                            apiMessages.append([
                                "role": "user",
                                "content": resultBlocks,
                            ])
                        }
                    }

                    continuation.yield(.finished)
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch let error as AIProviderError {
                    continuation.finish(throwing: error)
                } catch {
                    continuation.finish(throwing: AIProviderError.networkError(error.localizedDescription))
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func buildStreamRequest(messages: [AIChatMessage], systemPrompt: String?) throws -> URLRequest {
        let apiMessages = buildInitialAPIMessages(messages: messages, systemPrompt: systemPrompt)
        return try buildStreamRequest(apiMessages: apiMessages, systemPrompt: systemPrompt)
    }

    private func buildInitialAPIMessages(messages: [AIChatMessage], systemPrompt: String?) -> [[String: Any]] {
        let bounded = AIContextBudget.boundedMessages(messages, maxCharacters: AIContextBudget.httpCharacterLimit)
        let trimmedSystem = systemPrompt?.trimmingCharacters(in: .whitespacesAndNewlines)

        switch connection.kind.wireFormat {
        case .openAICompatible:
            var apiMessages: [[String: Any]] = []
            if let trimmedSystem, !trimmedSystem.isEmpty {
                apiMessages.append(["role": "system", "content": trimmedSystem])
            }
            for msg in bounded {
                apiMessages.append(Self.buildOpenAIMessagePayload(for: msg))
            }
            return apiMessages

        case .anthropicMessages:
            return bounded
                .filter { $0.role != .system }
                .map { Self.buildAnthropicMessagePayload(for: $0) }
        }
    }

    static func buildOpenAIMessagePayload(for msg: AIChatMessage) -> [String: Any] {
        guard !msg.attachments.isEmpty else {
            return ["role": msg.role.rawValue, "content": msg.content]
        }

        let textBody = composeHTTPTextBody(for: msg)
        let images = msg.attachments.filter { $0.kind == .image && $0.base64DataURL != nil }
        guard !images.isEmpty else {
            return ["role": msg.role.rawValue, "content": textBody]
        }

        var parts: [[String: Any]] = []
        if !textBody.isEmpty {
            parts.append(["type": "text", "text": textBody])
        }
        for image in images {
            if let dataURL = image.base64DataURL {
                parts.append([
                    "type": "image_url",
                    "image_url": ["url": dataURL],
                ])
            }
        }
        return ["role": msg.role.rawValue, "content": parts]
    }

    static func buildAnthropicMessagePayload(for msg: AIChatMessage) -> [String: Any] {
        guard !msg.attachments.isEmpty else {
            return ["role": msg.role.rawValue, "content": msg.content]
        }

        let textBody = composeHTTPTextBody(for: msg)
        let images = msg.attachments.filter { $0.kind == .image && ($0.imageData?.isEmpty == false) }
        guard !images.isEmpty else {
            return ["role": msg.role.rawValue, "content": textBody]
        }

        var blocks: [[String: Any]] = []
        for image in images {
            if let data = image.imageData, !data.isEmpty {
                blocks.append([
                    "type": "image",
                    "source": [
                        "type": "base64",
                        "media_type": image.mimeType,
                        "data": data.base64EncodedString(),
                    ],
                ])
            }
        }
        if !textBody.isEmpty {
            blocks.append(["type": "text", "text": textBody])
        }
        return ["role": msg.role.rawValue, "content": blocks]
    }

    private static func composeHTTPTextBody(for msg: AIChatMessage) -> String {
        let trimmed = msg.content.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts: [String] = []
        for attachment in msg.attachments {
            if let block = attachment.formattedTextBlock() {
                parts.append(block)
            }
        }
        if !trimmed.isEmpty {
            parts.append(trimmed)
        } else if parts.isEmpty {
            let hasImages = msg.attachments.contains { $0.kind == .image }
            parts.append(hasImages ? "Analyze the attached image(s)." : "Analyze the attached file(s).")
        } else {
            parts.append("Analyze the attached file(s).")
        }
        return parts.joined(separator: "\n\n")
    }

    private func buildStreamRequest(apiMessages: [[String: Any]], systemPrompt: String?) throws -> URLRequest {
        let url = try AIURLPolicy.completionURL(baseURL: connection.baseURL, wireFormat: connection.kind.wireFormat)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        let trimmedSystem = systemPrompt?.trimmingCharacters(in: .whitespacesAndNewlines)

        switch connection.kind.wireFormat {
        case .openAICompatible:
            if let apiKey, !apiKey.isEmpty {
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            }
            if connection.kind == .openRouter {
                request.setValue("CmdBar", forHTTPHeaderField: "X-Title")
            }
            var body: [String: Any] = [
                "model": modelID,
                "stream": true,
                "messages": apiMessages,
            ]
            if !tools.isEmpty {
                body["tools"] = Self.buildOpenAIToolsPayload(tools)
            }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

        case .anthropicMessages:
            if let apiKey, !apiKey.isEmpty {
                request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            var body: [String: Any] = [
                "model": modelID,
                "max_tokens": 4096,
                "stream": true,
                "messages": apiMessages,
            ]
            if let trimmedSystem, !trimmedSystem.isEmpty {
                body["system"] = trimmedSystem
            }
            if !tools.isEmpty {
                body["tools"] = Self.buildAnthropicToolsPayload(tools)
            }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        return request
    }

    static func buildOpenAIAssistantToolCallMessage(
        text: String,
        toolCalls: [AIToolCallRequest],
        extraContent: [String: JSONValue]? = nil
    ) -> [String: Any] {
        let wireToolCalls: [[String: Any]] = toolCalls.map { call in
            var entry: [String: Any] = [
                "id": call.id,
                "type": "function",
                "function": [
                    "name": call.name,
                    "arguments": call.argumentsJSON,
                ],
            ]
            if let callExtra = call.extraContent, !callExtra.isEmpty {
                entry["extra_content"] = callExtra.mapValues(\.anyValue)
            }
            return entry
        }
        var assistantMsg: [String: Any] = [
            "role": "assistant",
            "content": text.isEmpty ? NSNull() : text,
            "tool_calls": wireToolCalls,
        ]
        if let extraContent, !extraContent.isEmpty {
            assistantMsg["extra_content"] = extraContent.mapValues(\.anyValue)
        }
        return assistantMsg
    }

    static func buildOpenAIToolsPayload(_ tools: [MCPToolDefinition]) -> [[String: Any]] {
        tools.map { tool in
            [
                "type": "function",
                "function": [
                    "name": tool.wireName,
                    "description": tool.description,
                    "parameters": tool.inputSchemaDictionary,
                ],
            ]
        }
    }

    static func buildAnthropicToolsPayload(_ tools: [MCPToolDefinition]) -> [[String: Any]] {
        tools.map { tool in
            [
                "name": tool.wireName,
                "description": tool.description,
                "input_schema": tool.inputSchemaDictionary,
            ]
        }
    }

    static func fetchModels(baseURL: String, kind: AIProviderKind, apiKey: String?) async throws -> [String] {
        let url = try AIURLPolicy.modelsURL(baseURL: baseURL, wireFormat: kind.wireFormat)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        switch kind.wireFormat {
        case .openAICompatible:
            if let apiKey, !apiKey.isEmpty {
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            }
        case .anthropicMessages:
            if let apiKey, !apiKey.isEmpty {
                request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        }

        let session = makeEphemeralSession()
        defer { session.invalidateAndCancel() }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AIProviderError.networkError("Invalid response from server.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let msg = AISSEParser.extractErrorMessage(from: data, redactKey: apiKey)
            throw AIProviderError.httpError(statusCode: http.statusCode, message: msg)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["data"] as? [[String: Any]]
        else {
            throw AIProviderError.decodingError("Expected a 'data' array of models.")
        }

        let ids = items.compactMap { $0["id"] as? String }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return Array(Set(ids)).sorted()
    }
}
