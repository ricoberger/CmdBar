import AppKit
import Foundation
import Observation

@Observable
final class AIManager {
    private let settings: SettingsStore
    private var historyStore: AIChatHistoryStore?
    let mcpManager: MCPManager
    let builtInTools: AIBuiltInToolRegistry?

    // MARK: - Chat State
    private(set) var activeConversationID: UUID = UUID()
    private(set) var activeConversationTitle: String = "New Chat"
    private(set) var messages: [AIChatMessage] = []
    private(set) var stagedAttachments: [AIChatAttachment] = []
    var attachmentNotice: String?
    var selectedModel: AIModelSelection
    private(set) var isStreaming: Bool = false
    private var activeChatTask: Task<Void, Never>?
    var onAssistantReplyCompleted: ((UUID, String) -> Void)?

    // MARK: - Quick Action State
    private(set) var activeQuickAction: AIQuickAction?
    private(set) var quickActionInputText: String = ""
    private(set) var quickActionResultText: String = ""
    private(set) var quickActionError: String?
    private(set) var isQuickActionStreaming: Bool = false
    private(set) var quickActionNeedsInput: Bool = false
    private var activeQuickActionTask: Task<Void, Never>?

    init(
        settings: SettingsStore,
        historyStore: AIChatHistoryStore? = nil,
        mcpManager: MCPManager? = nil,
        builtInTools: AIBuiltInToolRegistry? = nil
    ) {
        self.settings = settings
        self.historyStore = historyStore
        self.mcpManager = mcpManager ?? MCPManager(settings: settings)
        self.builtInTools = builtInTools
        self.selectedModel = settings.aiDefaultModel
    }

    // MARK: - Lazy History Store

    private func ensureHistoryStore() -> AIChatHistoryStore? {
        guard settings.isCommandEnabled(.ai) else { return nil }
        if historyStore == nil {
            historyStore = AIChatHistoryStore(retentionDays: settings.aiHistoryRetention.retentionDays)
        }
        return historyStore
    }

    func applyRetentionPolicy() {
        guard let days = settings.aiHistoryRetention.retentionDays else { return }
        ensureHistoryStore()?.prune(retentionDays: days)
    }

    func clearHistory() {
        ensureHistoryStore()?.clearAll()
    }

    func historyCount() -> Int {
        ensureHistoryStore()?.conversationCount() ?? 0
    }

    func listHistory(query: String = "") -> [AIConversationSummary] {
        ensureHistoryStore()?.listConversations(query: query) ?? []
    }

    func deleteConversation(id: UUID) {
        ensureHistoryStore()?.deleteConversation(id: id)
        if activeConversationID == id {
            startNewChat()
        }
    }

    // MARK: - Model Catalog & Resolution

    func availableModelOptions() -> [AIModelOption] {
        var options: [AIModelOption] = [
            AIModelOption(
                selection: .appleIntelligence,
                displayName: "Apple Intelligence",
                providerName: "On-Device",
                symbolName: "apple.intelligence"
            )
        ]

        for connection in settings.aiConnections {
            for modelID in connection.models {
                options.append(AIModelOption(
                    selection: .api(connectionID: connection.id, modelID: modelID),
                    displayName: modelID,
                    providerName: connection.name.isEmpty ? connection.kind.shortTitle : connection.name,
                    symbolName: connection.kind.symbolName
                ))
            }
        }
        return options
    }

    func label(for selection: AIModelSelection) -> String {
        switch selection {
        case .appleIntelligence:
            return "Apple Intelligence"
        case .api(let connectionID, let modelID):
            if let conn = settings.aiConnections.first(where: { $0.id == connectionID }) {
                let provider = conn.name.isEmpty ? conn.kind.shortTitle : conn.name
                return "\(modelID) (\(provider))"
            }
            return modelID
        }
    }

    func shortLabel(for selection: AIModelSelection) -> String {
        switch selection {
        case .appleIntelligence:
            return "Apple Intelligence"
        case .api(_, let modelID):
            if modelID.count <= 24 { return modelID }
            return String(modelID.prefix(23)) + "…"
        }
    }

    func makeProvider(
        for selection: AIModelSelection,
        tools: [MCPToolDefinition] = [],
        toolInvoker: AIToolInvoker? = nil
    ) throws -> any AIProvider {
        switch selection {
        case .appleIntelligence:
            return AppleIntelligenceProvider()
        case .api(let connectionID, let modelID):
            guard let connection = settings.aiConnections.first(where: { $0.id == connectionID }) else {
                throw AIProviderError.connectionNotFound
            }
            _ = try AIURLPolicy.validateBaseURL(connection.baseURL)
            let apiKey = AIKeychain.loadAPIKey(for: connectionID)
            return HTTPAIProvider(
                connection: connection,
                modelID: modelID,
                apiKey: apiKey,
                tools: tools,
                toolInvoker: toolInvoker
            )
        }
    }

    // MARK: - Chat Lifecycle

    func startNewChat() {
        // Let any previous chat finish in the background if still streaming?
        // If we start a brand new chat, we detach the old conversation state so it finishes saving cleanly.
        activeConversationID = UUID()
        activeConversationTitle = "New Chat"
        messages = []
        stagedAttachments = []
        attachmentNotice = nil
        selectedModel = resolvedSelection(settings.aiDefaultModel)
        isStreaming = false
    }

    func openConversation(_ summary: AIConversationSummary) {
        activeConversationID = summary.id
        activeConversationTitle = summary.title
        messages = ensureHistoryStore()?.loadMessages(conversationID: summary.id) ?? []
        stagedAttachments = []
        attachmentNotice = nil
        selectedModel = resolvedSelection(summary.modelSelection)
        isStreaming = false
    }

    // MARK: - Attachments

    var hasUnsupportedStagedAttachmentsForSelectedModel: Bool {
        resolvedSelection(selectedModel) == .appleIntelligence
            && stagedAttachments.contains { $0.kind == .image }
    }

    var effectiveAttachmentNotice: String? {
        if hasUnsupportedStagedAttachmentsForSelectedModel {
            return "Apple Intelligence does not support images. Remove the image or press ⇥ to switch models."
        }
        return attachmentNotice
    }

    func stageFiles(urls: [URL]) {
        guard !urls.isEmpty else { return }
        attachmentNotice = nil
        var errors: [String] = []
        var hitLimit = false

        for url in urls {
            if stagedAttachments.count >= AIContextBudget.maxAttachmentsPerMessage {
                hitLimit = true
                break
            }
            do {
                let attachment = try AIAttachmentProcessor.loadAttachment(from: url)
                stagedAttachments.append(attachment)
            } catch {
                errors.append(error.localizedDescription)
            }
        }

        if hitLimit {
            errors.append("You can attach up to \(AIContextBudget.maxAttachmentsPerMessage) files per message.")
        }
        if !errors.isEmpty {
            attachmentNotice = errors.first
        }
    }

    func stageImage(_ image: NSImage, filename: String = "Pasted Image.png") {
        attachmentNotice = nil
        guard stagedAttachments.count < AIContextBudget.maxAttachmentsPerMessage else {
            attachmentNotice = "You can attach up to \(AIContextBudget.maxAttachmentsPerMessage) files per message."
            return
        }
        do {
            let attachment = try AIAttachmentProcessor.encodeImage(image, filename: filename)
            stagedAttachments.append(attachment)
        } catch {
            attachmentNotice = error.localizedDescription
        }
    }

    @discardableResult
    func stagePasteboardAttachments(_ pasteboard: NSPasteboard = .general) -> Bool {
        guard let payload = AIAttachmentProcessor.readPasteboardPayload(pasteboard) else {
            return false
        }
        switch payload {
        case .fileURLs(let urls):
            stageFiles(urls: urls)
            return true
        case .image(let image, let filename):
            stageImage(image, filename: filename)
            return true
        }
    }

    func removeStagedAttachment(id: UUID) {
        stagedAttachments.removeAll { $0.id == id }
        if stagedAttachments.isEmpty {
            attachmentNotice = nil
        }
    }

    func clearStagedAttachments() {
        stagedAttachments = []
        attachmentNotice = nil
    }

    func selectChatModel(_ selection: AIModelSelection) {
        selectedModel = selection
        settings.aiDefaultModel = selection
    }

    func cycleChatModel(by delta: Int) {
        let options = availableModelOptions()
        guard options.count > 1 else { return }
        let currentIndex = options.firstIndex(where: { $0.selection == selectedModel }) ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        selectChatModel(options[nextIndex].selection)
    }

    var lastAssistantMessage: AIChatMessage? {
        messages.last(where: { $0.role == .assistant && !$0.isError && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    var lastAssistantReply: String? {
        lastAssistantMessage?.content
    }

    func stopChatStreaming() {
        activeChatTask?.cancel()
        activeChatTask = nil
        isStreaming = false
    }

    func sendMessage(_ rawText: String) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !stagedAttachments.isEmpty else { return }

        if hasUnsupportedStagedAttachmentsForSelectedModel {
            return
        }

        // If already streaming in this conversation, cancel the active stream before sending a new message
        if isStreaming {
            stopChatStreaming()
        }

        let selection = resolvedSelection(selectedModel)
        let textBudget = (selection == .appleIntelligence)
            ? AIContextBudget.maxAppleIntelligenceAttachmentTextCharacters
            : AIContextBudget.maxHTTPAttachmentTextCharacters
        let attachments = AIAttachmentProcessor.applyTotalTextBudget(
            to: stagedAttachments,
            maxTotalCharacters: textBudget
        )
        stagedAttachments = []
        attachmentNotice = nil

        let conversationID = activeConversationID
        if messages.isEmpty {
            activeConversationTitle = AIContextBudget.makeConversationTitle(from: text, attachments: attachments)
        }
        let title = activeConversationTitle
        let modelLabel = label(for: selection)

        let userMessage = AIChatMessage(role: .user, content: text, attachments: attachments)
        let assistantMessageID = UUID()
        let assistantPlaceholder = AIChatMessage(id: assistantMessageID, role: .assistant, content: "")

        messages.append(userMessage)
        let historyForRequest = messages
        messages.append(assistantPlaceholder)
        isStreaming = true

        // Snapshot local messages array for background persistence even if user switches conversations
        var backgroundMessages = messages

        let baseSystemPrompt: String? = {
            if case .appleIntelligence = selection {
                return nil
            }
            let prompt = settings.aiSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
            return prompt.isEmpty ? nil : prompt
        }()

        let retentionDays = settings.aiHistoryRetention.retentionDays

        activeChatTask = Task { [weak self] in
            guard let self else { return }

            func markRunningToolsFailed(in list: inout [AIChatMessage]) {
                guard let idx = list.firstIndex(where: { $0.id == assistantMessageID }) else { return }
                for tIdx in list[idx].toolUses.indices where list[idx].toolUses[tIdx].status == .running {
                    list[idx].toolUses[tIdx].status = .failed
                }
            }

            do {
                let tools: [MCPToolDefinition]
                let toolInvoker: AIToolInvoker?
                let systemPrompt: String?
                if case .api = selection {
                    let mcpTools = await self.mcpManager.prepareToolsForChat()
                    let mcpWireNames = Set(mcpTools.map(\.wireName))
                    let builtInPrepared = self.builtInTools?.prepareToolsForChat(existingWireNames: mcpWireNames)
                        ?? (tools: [], dispatchMap: [:])
                    let builtInDefs = builtInPrepared.tools
                    let builtInDispatch = builtInPrepared.dispatchMap

                    tools = builtInDefs + mcpTools
                    if !tools.isEmpty {
                        let mcpManager = self.mcpManager
                        let builtInRegistry = self.builtInTools
                        toolInvoker = { wireName, argsJSON in
                            if let spec = builtInDispatch[wireName], let builtInRegistry {
                                return await builtInRegistry.execute(spec: spec, argumentsJSON: argsJSON)
                            }
                            return await mcpManager.callTool(wireName: wireName, argumentsJSON: argsJSON)
                        }
                    } else {
                        toolInvoker = nil
                    }
                    systemPrompt = AIBuiltInToolHelpers.composeSystemPrompt(
                        base: baseSystemPrompt,
                        includeRuntimeContext: !builtInDefs.isEmpty
                    )
                } else {
                    tools = []
                    toolInvoker = nil
                    systemPrompt = baseSystemPrompt
                }

                try Task.checkCancellation()
                let provider = try self.makeProvider(for: selection, tools: tools, toolInvoker: toolInvoker)
                let stream = provider.stream(
                    messages: historyForRequest,
                    systemPrompt: systemPrompt,
                    permissiveGuardrails: false
                )

                var accumulated = ""
                for try await event in stream {
                    try Task.checkCancellation()
                    switch event {
                    case .delta(let chunk):
                        accumulated += chunk
                        if let idx = backgroundMessages.firstIndex(where: { $0.id == assistantMessageID }) {
                            backgroundMessages[idx].content = accumulated
                        }
                        if self.activeConversationID == conversationID,
                           let idx = self.messages.firstIndex(where: { $0.id == assistantMessageID }) {
                            self.messages[idx].content = accumulated
                        }
                    case .toolCallStarted(let toolUse):
                        if let idx = backgroundMessages.firstIndex(where: { $0.id == assistantMessageID }) {
                            backgroundMessages[idx].toolUses.append(toolUse)
                        }
                        if self.activeConversationID == conversationID,
                           let idx = self.messages.firstIndex(where: { $0.id == assistantMessageID }) {
                            self.messages[idx].toolUses.append(toolUse)
                        }
                    case .toolCallFinished(let toolID, let succeeded):
                        let finalStatus: AIChatToolUse.Status = succeeded ? .succeeded : .failed
                        if let idx = backgroundMessages.firstIndex(where: { $0.id == assistantMessageID }),
                           let tIdx = backgroundMessages[idx].toolUses.firstIndex(where: { $0.id == toolID }) {
                            backgroundMessages[idx].toolUses[tIdx].status = finalStatus
                        }
                        if self.activeConversationID == conversationID,
                           let idx = self.messages.firstIndex(where: { $0.id == assistantMessageID }),
                           let tIdx = self.messages[idx].toolUses.firstIndex(where: { $0.id == toolID }) {
                            self.messages[idx].toolUses[tIdx].status = finalStatus
                        }
                    case .finished:
                        break
                    }
                }

                markRunningToolsFailed(in: &backgroundMessages)
                if self.activeConversationID == conversationID {
                    markRunningToolsFailed(in: &self.messages)
                }

                let hasTools = backgroundMessages
                    .first(where: { $0.id == assistantMessageID })?
                    .toolUses.isEmpty == false
                if accumulated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasTools {
                    backgroundMessages.removeAll { $0.id == assistantMessageID }
                    if self.activeConversationID == conversationID {
                        self.messages.removeAll { $0.id == assistantMessageID }
                    }
                }

                if self.activeConversationID == conversationID {
                    self.isStreaming = false
                }
                self.ensureHistoryStore()?.saveConversation(
                    id: conversationID,
                    title: title,
                    modelSelection: selection,
                    modelLabel: modelLabel,
                    messages: backgroundMessages,
                    retentionDays: retentionDays
                )
                if self.activeConversationID == conversationID,
                   !accumulated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.onAssistantReplyCompleted?(assistantMessageID, accumulated)
                }
            } catch is CancellationError {
                markRunningToolsFailed(in: &backgroundMessages)
                if self.activeConversationID == conversationID {
                    markRunningToolsFailed(in: &self.messages)
                }
                if let idx = backgroundMessages.firstIndex(where: { $0.id == assistantMessageID }),
                   backgroundMessages[idx].content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   backgroundMessages[idx].toolUses.isEmpty {
                    backgroundMessages.remove(at: idx)
                    if self.activeConversationID == conversationID {
                        self.messages.removeAll { $0.id == assistantMessageID }
                    }
                }
                if self.activeConversationID == conversationID {
                    self.isStreaming = false
                }
                if !backgroundMessages.isEmpty {
                    self.ensureHistoryStore()?.saveConversation(
                        id: conversationID,
                        title: title,
                        modelSelection: selection,
                        modelLabel: modelLabel,
                        messages: backgroundMessages,
                        retentionDays: retentionDays
                    )
                }
            } catch {
                let errorMsg = error.localizedDescription
                markRunningToolsFailed(in: &backgroundMessages)
                if self.activeConversationID == conversationID {
                    markRunningToolsFailed(in: &self.messages)
                }
                if let idx = backgroundMessages.firstIndex(where: { $0.id == assistantMessageID }) {
                    if backgroundMessages[idx].content.isEmpty {
                        backgroundMessages[idx].content = errorMsg
                        backgroundMessages[idx].isError = true
                    } else {
                        backgroundMessages[idx].content += "\n\n\(errorMsg)"
                    }
                }
                if self.activeConversationID == conversationID,
                   let idx = self.messages.firstIndex(where: { $0.id == assistantMessageID }) {
                    if self.messages[idx].content.isEmpty {
                        self.messages[idx].content = errorMsg
                        self.messages[idx].isError = true
                    } else {
                        self.messages[idx].content += "\n\n\(errorMsg)"
                    }
                    self.isStreaming = false
                }
                self.ensureHistoryStore()?.saveConversation(
                    id: conversationID,
                    title: title,
                    modelSelection: selection,
                    modelLabel: modelLabel,
                    messages: backgroundMessages,
                    retentionDays: retentionDays
                )
            }
        }
    }

    // MARK: - Quick Actions

    func cancelQuickAction() {
        activeQuickActionTask?.cancel()
        activeQuickActionTask = nil
        isQuickActionStreaming = false
    }

    func resetQuickActionState() {
        cancelQuickAction()
        activeQuickAction = nil
        quickActionInputText = ""
        quickActionResultText = ""
        quickActionError = nil
        quickActionNeedsInput = false
    }

    func prepareQuickAction(_ action: AIQuickAction, inputText: String?) {
        cancelQuickAction()
        activeQuickAction = action
        quickActionResultText = ""
        quickActionError = nil

        let trimmed = inputText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        quickActionInputText = trimmed
        if trimmed.isEmpty {
            quickActionNeedsInput = true
            isQuickActionStreaming = false
        } else {
            quickActionNeedsInput = false
            runQuickAction(action, inputText: trimmed)
        }
    }

    func submitQuickActionInput(_ text: String) {
        guard let action = activeQuickAction else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        quickActionInputText = trimmed
        quickActionNeedsInput = false
        runQuickAction(action, inputText: trimmed)
    }

    private func runQuickAction(_ action: AIQuickAction, inputText: String) {
        cancelQuickAction()
        quickActionResultText = ""
        quickActionError = nil
        isQuickActionStreaming = true

        let selection = resolvedSelection(action.modelOverride ?? settings.aiQuickActionsModel)
        let userContent = AIQuickActionPrompt.buildUserMessage(taskPrompt: action.prompt, inputText: inputText)
        let promptMessages = [AIChatMessage(role: .user, content: userContent)]

        activeQuickActionTask = Task { [weak self] in
            guard let self else { return }
            do {
                let provider = try self.makeProvider(for: selection)
                let stream = provider.stream(
                    messages: promptMessages,
                    systemPrompt: AIQuickActionPrompt.systemInstruction,
                    permissiveGuardrails: true
                )

                var accumulated = ""
                for try await event in stream {
                    try Task.checkCancellation()
                    switch event {
                    case .delta(let chunk):
                        accumulated += chunk
                        self.quickActionResultText = accumulated
                    case .toolCallStarted, .toolCallFinished, .finished:
                        break
                    }
                }

                self.isQuickActionStreaming = false
            } catch is CancellationError {
                self.isQuickActionStreaming = false
            } catch {
                self.quickActionError = error.localizedDescription
                self.isQuickActionStreaming = false
            }
        }
    }

    func resolvedSelection(_ preferred: AIModelSelection) -> AIModelSelection {
        switch preferred {
        case .appleIntelligence:
            return .appleIntelligence
        case .api(let connectionID, let modelID):
            if let conn = settings.aiConnections.first(where: { $0.id == connectionID }),
               conn.models.contains(modelID) {
                return preferred
            }
            // Fall forward to Apple Intelligence if available, else first configured model
            if AppleIntelligenceProvider.currentStatus().isAvailable {
                return .appleIntelligence
            }
            if let firstConn = settings.aiConnections.first(where: { !$0.models.isEmpty }),
               let firstModel = firstConn.models.first {
                return .api(connectionID: firstConn.id, modelID: firstModel)
            }
            return .appleIntelligence
        }
    }
}
