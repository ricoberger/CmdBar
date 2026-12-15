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
        guard !prior.isEmpty else { return latestUser.content }

        var lines: [String] = ["Previous conversation:"]
        for msg in prior {
            let speaker = msg.role == .user ? "User" : "Assistant"
            lines.append("\(speaker): \(msg.content)")
        }
        lines.append("")
        lines.append("User: \(latestUser.content)")
        return lines.joined(separator: "\n")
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
        var message: String?
        if let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any] {
            if let errorObj = json["error"] as? [String: Any],
               let msg = errorObj["message"] as? String {
                message = msg
            } else if let errorStr = json["error"] as? String {
                message = errorStr
            } else if let msg = json["message"] as? String {
                message = msg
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

nonisolated struct HTTPAIProvider: AIProvider {
    let connection: AIConnection
    let modelID: String
    let apiKey: String?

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
                    let request = try buildStreamRequest(messages: messages, systemPrompt: systemPrompt)
                    let session = Self.makeEphemeralSession()
                    defer { session.invalidateAndCancel() }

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

                    for try await line in bytes.lines {
                        try Task.checkCancellation()
                        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard trimmed.hasPrefix("data:") else { continue }
                        let payload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload.isEmpty || payload == "[DONE]" { continue }

                        switch connection.kind.wireFormat {
                        case .openAICompatible:
                            if let delta = AISSEParser.extractOpenAIDelta(from: payload) {
                                continuation.yield(.delta(delta))
                            }
                        case .anthropicMessages:
                            if let delta = try AISSEParser.extractAnthropicDelta(from: payload) {
                                continuation.yield(.delta(delta))
                            }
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
        let url = try AIURLPolicy.completionURL(baseURL: connection.baseURL, wireFormat: connection.kind.wireFormat)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        let bounded = AIContextBudget.boundedMessages(messages, maxCharacters: AIContextBudget.httpCharacterLimit)
        let trimmedSystem = systemPrompt?.trimmingCharacters(in: .whitespacesAndNewlines)

        switch connection.kind.wireFormat {
        case .openAICompatible:
            if let apiKey, !apiKey.isEmpty {
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            }
            if connection.kind == .openRouter {
                request.setValue("CmdBar", forHTTPHeaderField: "X-Title")
            }
            var apiMessages: [[String: String]] = []
            if let trimmedSystem, !trimmedSystem.isEmpty {
                apiMessages.append(["role": "system", "content": trimmedSystem])
            }
            for msg in bounded {
                apiMessages.append(["role": msg.role.rawValue, "content": msg.content])
            }
            let body: [String: Any] = [
                "model": modelID,
                "stream": true,
                "messages": apiMessages,
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

        case .anthropicMessages:
            if let apiKey, !apiKey.isEmpty {
                request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            }
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let apiMessages: [[String: String]] = bounded
                .filter { $0.role != .system }
                .map { ["role": $0.role.rawValue, "content": $0.content] }
            var body: [String: Any] = [
                "model": modelID,
                "max_tokens": 4096,
                "stream": true,
                "messages": apiMessages,
            ]
            if let trimmedSystem, !trimmedSystem.isEmpty {
                body["system"] = trimmedSystem
            }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        return request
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
