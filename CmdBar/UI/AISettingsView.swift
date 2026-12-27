import AppKit
import SwiftUI

struct AISettingsView: View {
    @Bindable var settings: SettingsStore
    let aiManager: AIManager
    let isEnabled: Binding<Bool>

    @State private var editingConnection: AIConnectionEditorState?
    @State private var editingMCPServer: MCPServerEditorState?
    @State private var editingQuickAction: AIQuickActionEditorState?
    @State private var historyCount: Int = 0
    @State private var showClearHistoryConfirmation: Bool = false
    @State private var availableVoices: [AISpeechVoiceOption] = []

    private var appleIntelligenceStatus: AppleIntelligenceStatus {
        AppleIntelligenceProvider.currentStatus()
    }

    private var modelOptions: [AIModelOption] {
        aiManager.availableModelOptions()
    }

    var body: some View {
        Form {
            Section {
                Toggle("Enable AI", isOn: isEnabled)
                Toggle("Show as search fallback", isOn: $settings.aiSearchFallback)
                LabeledContent("Toggle AI: New Chat") {
                    OptionalHotkeyRecorderView(hotkey: $settings.aiNewChatHotkey)
                }
                LabeledContent("Toggle AI: History") {
                    OptionalHotkeyRecorderView(hotkey: $settings.aiHistoryHotkey)
                }
            }

            Section("Models") {
                LabeledContent("Apple Intelligence") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(appleIntelligenceStatus.isAvailable ? Color.green : Color.secondary)
                            .frame(width: 7, height: 7)
                        Text(appleIntelligenceStatus.statusText)
                            .foregroundStyle(.secondary)
                    }
                }

                Picker("Default Chat Model", selection: chatModelBinding) {
                    ForEach(modelOptions) { option in
                        Text(option.fullDisplayName).tag(option.selection)
                    }
                }

                Picker("Quick Actions Model", selection: quickActionsModelBinding) {
                    ForEach(modelOptions) { option in
                        Text(option.fullDisplayName).tag(option.selection)
                    }
                }
            }

            Section("API Connections") {
                if settings.aiConnections.isEmpty {
                    Text("No API connections configured")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(settings.aiConnections) { connection in
                        HStack(spacing: 10) {
                            Image(systemName: connection.kind.symbolName)
                                .foregroundStyle(.secondary)
                                .frame(width: 16)
                            Text(connection.name.isEmpty ? connection.kind.title : connection.name)
                            Spacer()
                            Text("\(connection.models.count) \(connection.models.count == 1 ? "model" : "models")")
                                .foregroundStyle(.secondary)
                            Button("Edit") {
                                editingConnection = AIConnectionEditorState(
                                    connection: connection,
                                    isNew: false,
                                    existingKey: AIKeychain.loadAPIKey(for: connection.id) ?? ""
                                )
                            }
                            Button(role: .destructive) {
                                deleteConnection(connection)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Menu("Add Connection") {
                    ForEach(AIProviderKind.allCases) { kind in
                        Button(kind.title) {
                            let newConn = AIConnection(name: kind.shortTitle, kind: kind)
                            editingConnection = AIConnectionEditorState(
                                connection: newConn,
                                isNew: true,
                                existingKey: ""
                            )
                        }
                    }
                }
            }

            Section("Built-in Tools") {
                Toggle("Allow write actions", isOn: $settings.aiAllowBuiltInToolWrites)
                    .help("Allow Calendar, Reminders, Notes, and Timer tools to create or modify items.")

                ForEach(AIBuiltInToolFeature.allCases) { feature in
                    let featureEnabled = settings.isCommandEnabled(feature.rootCommand)
                    Toggle(feature.title, isOn: builtInToolBinding(for: feature))
                        .disabled(!featureEnabled)
                        .help(featureEnabled ? "" : "Enable \(feature.title) in Settings to use its built-in AI tools.")
                }
            }

            Section("MCP Servers") {
                if settings.mcpServers.isEmpty {
                    Text("No MCP servers configured")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(settings.mcpServers) { server in
                        HStack(spacing: 10) {
                            Image(systemName: server.transport.symbolName)
                                .foregroundStyle(.secondary)
                                .frame(width: 16)
                            Text(server.name.isEmpty ? server.transport.shortTitle : server.name)
                            Spacer()
                            Text(server.transport.shortTitle)
                                .foregroundStyle(.secondary)
                            Toggle("", isOn: mcpServerEnabledBinding(for: server))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)
                            Button("Edit") {
                                editingMCPServer = MCPServerEditorState(
                                    server: server,
                                    isNew: false,
                                    existingSecrets: MCPKeychain.loadSecrets(for: server.id)
                                )
                            }
                            Button(role: .destructive) {
                                deleteMCPServer(server)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Button("Add MCP Server…") {
                    let newServer = MCPServerConfig(name: "", transport: .stdio, isEnabled: true)
                    editingMCPServer = MCPServerEditorState(
                        server: newServer,
                        isNew: true,
                        existingSecrets: MCPServerSecrets()
                    )
                }
            }

            Section("Quick Actions") {
                ForEach(settings.aiQuickActions) { action in
                    HStack(spacing: 10) {
                        Image(systemName: action.symbolName)
                            .foregroundStyle(.secondary)
                            .frame(width: 16)
                        Text(action.name)
                        Spacer()
                        OptionalHotkeyRecorderView(hotkey: quickActionHotkeyBinding(for: action))
                        Button("Edit") {
                            editingQuickAction = AIQuickActionEditorState(action: action, isNew: false)
                        }
                        if !action.isBuiltIn {
                            Button(role: .destructive) {
                                deleteQuickAction(action)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Button("Add Quick Action…") {
                    let action = AIQuickAction(
                        id: UUID(),
                        builtInKind: nil,
                        name: "Custom Action",
                        symbolName: "wand.and.sparkles",
                        prompt: "",
                        modelOverride: nil,
                        hotkey: nil
                    )
                    editingQuickAction = AIQuickActionEditorState(action: action, isNew: true)
                }
            }

            Section("System Prompt (HTTP Connections)") {
                TextEditor(text: $settings.aiSystemPrompt)
                    .font(.system(size: 12.5))
                    .frame(minHeight: 70, maxHeight: 120)
            }

            Section("Speech") {
                Picker("Auto-Speak Replies", selection: $settings.aiAutoSpeak) {
                    ForEach(AIAutoSpeakMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }

                Picker("Voice", selection: $settings.aiSpeechVoiceIdentifier) {
                    Text("Automatic (Match Language)").tag("")
                    if !availableVoices.isEmpty {
                        Divider()
                        ForEach(availableVoices) { voice in
                            Text(voice.displayName).tag(voice.identifier)
                        }
                    }
                }

                Picker("Speech Rate", selection: $settings.aiSpeechRate) {
                    ForEach(AISpeechRate.allCases) { rate in
                        Text(rate.title).tag(rate)
                    }
                }
            }

            Section("History") {
                Picker("Keep Conversations", selection: $settings.aiHistoryRetention) {
                    ForEach(AIHistoryRetention.allCases) { retention in
                        Text(retention.title).tag(retention)
                    }
                }

                LabeledContent("Saved Conversations") {
                    HStack(spacing: 10) {
                        Text("\(historyCount) \(historyCount == 1 ? "conversation" : "conversations")")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Clear", role: .destructive) {
                            showClearHistoryConfirmation = true
                        }
                        .disabled(historyCount == 0)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            historyCount = aiManager.historyCount()
            if availableVoices.isEmpty {
                availableVoices = AISpeechService.availableVoices()
            }
        }
        .confirmationDialog(
            "Clear all AI chat history?",
            isPresented: $showClearHistoryConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear History", role: .destructive) {
                aiManager.clearHistory()
                historyCount = 0
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $editingConnection) { state in
            AIConnectionEditorSheet(state: state) { savedConnection, apiKey in
                saveConnection(savedConnection, apiKey: apiKey, isNew: state.isNew)
                editingConnection = nil
            } onCancel: {
                editingConnection = nil
            }
        }
        .sheet(item: $editingMCPServer) { state in
            MCPServerEditorSheet(
                state: state,
                mcpManager: aiManager.mcpManager
            ) { savedServer, secrets in
                saveMCPServer(savedServer, secrets: secrets, isNew: state.isNew)
                editingMCPServer = nil
            } onCancel: {
                editingMCPServer = nil
            }
        }
        .sheet(item: $editingQuickAction) { state in
            AIQuickActionEditorSheet(
                state: state,
                modelOptions: modelOptions
            ) { savedAction in
                saveQuickAction(savedAction, isNew: state.isNew)
                editingQuickAction = nil
            } onCancel: {
                editingQuickAction = nil
            }
        }
    }

    private var chatModelBinding: Binding<AIModelSelection> {
        Binding(
            get: { aiManager.resolvedSelection(settings.aiDefaultModel) },
            set: { settings.aiDefaultModel = $0 }
        )
    }

    private var quickActionsModelBinding: Binding<AIModelSelection> {
        Binding(
            get: { aiManager.resolvedSelection(settings.aiQuickActionsModel) },
            set: { settings.aiQuickActionsModel = $0 }
        )
    }

    private func quickActionHotkeyBinding(for action: AIQuickAction) -> Binding<HotkeyCombo?> {
        Binding(
            get: {
                settings.aiQuickActions.first(where: { $0.id == action.id })?.hotkey
            },
            set: { newValue in
                var list = settings.aiQuickActions
                if let idx = list.firstIndex(where: { $0.id == action.id }) {
                    list[idx].hotkey = newValue
                    settings.aiQuickActions = list
                }
            }
        )
    }

    private func saveConnection(_ connection: AIConnection, apiKey: String, isNew: Bool) {
        AIKeychain.saveAPIKey(apiKey, for: connection.id)
        var list = settings.aiConnections
        if isNew {
            list.append(connection)
        } else if let idx = list.firstIndex(where: { $0.id == connection.id }) {
            list[idx] = connection
        } else {
            list.append(connection)
        }
        settings.aiConnections = list
    }

    private func deleteConnection(_ connection: AIConnection) {
        AIKeychain.deleteAPIKey(for: connection.id)
        settings.aiConnections = settings.aiConnections.filter { $0.id != connection.id }
    }

    private func builtInToolBinding(for feature: AIBuiltInToolFeature) -> Binding<Bool> {
        Binding(
            get: {
                settings.isCommandEnabled(feature.rootCommand) && settings.isBuiltInAIToolEnabled(feature)
            },
            set: { newValue in
                settings.setBuiltInAITool(feature, enabled: newValue)
            }
        )
    }

    private func mcpServerEnabledBinding(for server: MCPServerConfig) -> Binding<Bool> {
        Binding(
            get: {
                settings.mcpServers.first(where: { $0.id == server.id })?.isEnabled ?? server.isEnabled
            },
            set: { newValue in
                var list = settings.mcpServers
                if let idx = list.firstIndex(where: { $0.id == server.id }) {
                    list[idx].isEnabled = newValue
                    settings.mcpServers = list
                    if !newValue {
                        aiManager.mcpManager.stopServer(id: server.id)
                    }
                }
            }
        )
    }

    private func saveMCPServer(_ server: MCPServerConfig, secrets: MCPServerSecrets, isNew: Bool) {
        MCPKeychain.saveSecrets(secrets, for: server.id)
        var list = settings.mcpServers
        if isNew {
            list.append(server)
        } else if let idx = list.firstIndex(where: { $0.id == server.id }) {
            list[idx] = server
        } else {
            list.append(server)
        }
        settings.mcpServers = list
        aiManager.mcpManager.stopServer(id: server.id)
    }

    private func deleteMCPServer(_ server: MCPServerConfig) {
        MCPKeychain.deleteSecrets(for: server.id)
        aiManager.mcpManager.stopServer(id: server.id)
        settings.mcpServers = settings.mcpServers.filter { $0.id != server.id }
    }

    private func saveQuickAction(_ action: AIQuickAction, isNew: Bool) {
        var list = settings.aiQuickActions
        if isNew {
            list.append(action)
        } else if let idx = list.firstIndex(where: { $0.id == action.id }) {
            list[idx] = action
        } else {
            list.append(action)
        }
        settings.aiQuickActions = list
    }

    private func deleteQuickAction(_ action: AIQuickAction) {
        settings.aiQuickActions = settings.aiQuickActions.filter { $0.id != action.id }
    }
}

// MARK: - Connection Editor Sheet

private struct AIConnectionEditorState: Identifiable {
    let id = UUID()
    let connection: AIConnection
    let isNew: Bool
    let existingKey: String
}

private struct AIConnectionEditorSheet: View {
    let state: AIConnectionEditorState
    let onSave: (AIConnection, String) -> Void
    let onCancel: () -> Void

    @State private var name: String
    @State private var kind: AIProviderKind
    @State private var baseURL: String
    @State private var apiKey: String
    @State private var models: [String]
    @State private var manualModelID: String = ""
    @State private var fetchedModels: [String] = []
    @State private var modelFilter: String = ""
    @State private var isFetchingModels: Bool = false
    @State private var errorMessage: String?

    init(
        state: AIConnectionEditorState,
        onSave: @escaping (AIConnection, String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: state.connection.name)
        _kind = State(initialValue: state.connection.kind)
        _baseURL = State(initialValue: state.connection.baseURL)
        _apiKey = State(initialValue: state.existingKey)
        _models = State(initialValue: state.connection.models)
    }

    private var filteredFetchedModels: [String] {
        let q = modelFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let unselected = fetchedModels.filter { !models.contains($0) }
        if q.isEmpty {
            return Array(unselected.prefix(20))
        }
        return Array(unselected.filter { $0.lowercased().contains(q) }.prefix(20))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(state.isNew ? "New API Connection" : "Edit API Connection")
                .font(.headline)

            Form {
                TextField("Name", text: $name, prompt: Text(verbatim: "e.g. OpenAI or Local Ollama"))
                Picker("Provider", selection: $kind) {
                    ForEach(AIProviderKind.allCases) { k in
                        Text(k.title).tag(k)
                    }
                }
                .onChange(of: kind) { oldKind, newKind in
                    if baseURL == oldKind.defaultBaseURL || baseURL.isEmpty {
                        baseURL = newKind.defaultBaseURL
                    }
                    if name == oldKind.shortTitle || name.isEmpty {
                        name = newKind.shortTitle
                    }
                }
                TextField("Base URL", text: $baseURL, prompt: Text(verbatim: kind.defaultBaseURL))
                SecureField("API Key", text: $apiKey, prompt: Text(verbatim: "Optional for local servers"))

                LabeledContent("Add Model") {
                    HStack(spacing: 6) {
                        TextField("", text: $manualModelID, prompt: Text(verbatim: "e.g. gpt-4o-mini"))
                            .labelsHidden()
                            .onSubmit { addManualModel() }
                        Button("Add") { addManualModel() }
                            .disabled(manualModelID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button {
                            fetchModels()
                        } label: {
                            if isFetchingModels {
                                ProgressView().controlSize(.small)
                            } else {
                                Text("Fetch")
                            }
                        }
                        .disabled(isFetchingModels)
                    }
                }

                if !models.isEmpty {
                    LabeledContent("Models") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(models, id: \.self) { modelID in
                                HStack {
                                    Text(modelID)
                                        .font(.system(size: 12))
                                    Spacer()
                                    Button {
                                        models.removeAll { $0 == modelID }
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                        .padding(8)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }

                if !fetchedModels.isEmpty {
                    LabeledContent("Available") {
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("", text: $modelFilter, prompt: Text(verbatim: "Filter fetched models…"))
                                .labelsHidden()
                            if filteredFetchedModels.isEmpty {
                                Text("No matching models")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 4)
                            } else {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 6) {
                                        ForEach(filteredFetchedModels, id: \.self) { modelID in
                                            HStack {
                                                Text(modelID)
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                                    .truncationMode(.middle)
                                                Spacer()
                                                Button("Add") {
                                                    if !models.contains(modelID) {
                                                        models.append(modelID)
                                                    }
                                                }
                                                .controlSize(.small)
                                            }
                                        }
                                    }
                                    .padding(.trailing, 4)
                                }
                                .frame(height: min(CGFloat(filteredFetchedModels.count) * 28, 150))
                            }
                        }
                        .padding(8)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
            }
            .formStyle(.columns)
            .textFieldStyle(.roundedBorder)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel") { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(state.isNew ? "Add" : "Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private func addManualModel() {
        let trimmed = manualModelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !models.contains(trimmed) {
            models.append(trimmed)
        }
        manualModelID = ""
    }

    private func fetchModels() {
        errorMessage = nil
        isFetchingModels = true
        let urlStr = baseURL
        let providerKind = kind
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            do {
                let list = try await HTTPAIProvider.fetchModels(
                    baseURL: urlStr,
                    kind: providerKind,
                    apiKey: key.isEmpty ? nil : key
                )
                await MainActor.run {
                    fetchedModels = list
                    isFetchingModels = false
                    if list.isEmpty {
                        errorMessage = "Server returned an empty model list."
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isFetchingModels = false
                }
            }
        }
    }

    private func save() {
        do {
            _ = try AIURLPolicy.validateBaseURL(baseURL)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        var updated = state.connection
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? kind.shortTitle
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.kind = kind
        updated.baseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.models = models
        onSave(updated, apiKey)
    }
}

// MARK: - Quick Action Editor Sheet

private struct AIQuickActionEditorState: Identifiable {
    let id = UUID()
    let action: AIQuickAction
    let isNew: Bool
}

private struct AIQuickActionEditorSheet: View {
    let state: AIQuickActionEditorState
    let modelOptions: [AIModelOption]
    let onSave: (AIQuickAction) -> Void
    let onCancel: () -> Void

    @State private var name: String
    @State private var symbolName: String
    @State private var prompt: String
    @State private var modelOverride: AIModelSelection?
    @State private var hotkey: HotkeyCombo?

    init(
        state: AIQuickActionEditorState,
        modelOptions: [AIModelOption],
        onSave: @escaping (AIQuickAction) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.modelOptions = modelOptions
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: state.action.name)
        _symbolName = State(initialValue: state.action.symbolName)
        _prompt = State(initialValue: state.action.prompt)
        _modelOverride = State(initialValue: state.action.modelOverride)
        _hotkey = State(initialValue: state.action.hotkey)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(state.isNew ? "New Quick Action" : "Edit Quick Action")
                .font(.headline)

            Form {
                TextField("Name", text: $name, prompt: Text(verbatim: "e.g. Make Concise"))
                TextField("SF Symbol", text: $symbolName, prompt: Text(verbatim: "e.g. wand.and.sparkles"))
                Picker("Model", selection: $modelOverride) {
                    Text("Same as Quick Actions").tag(Optional<AIModelSelection>.none)
                    ForEach(modelOptions) { option in
                        Text(option.fullDisplayName).tag(Optional(option.selection))
                    }
                }
                LabeledContent("Prompt") {
                    TextEditor(text: $prompt)
                        .font(.system(size: 12.5))
                        .frame(height: 96)
                        .padding(4)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                        )
                }
                LabeledContent("Shortcut") {
                    OptionalHotkeyRecorderView(hotkey: $hotkey)
                }
            }
            .formStyle(.columns)
            .textFieldStyle(.roundedBorder)

            Divider()

            HStack {
                if let builtIn = state.action.builtInKind {
                    Button("Reset") {
                        name = builtIn.defaultName
                        symbolName = builtIn.defaultSymbolName
                        prompt = builtIn.defaultPrompt
                        modelOverride = nil
                    }
                }
                Spacer()
                Button("Cancel") { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(state.isNew ? "Add" : "Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(
                        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private func save() {
        var updated = state.action
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let sym = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.symbolName = sym.isEmpty ? "wand.and.sparkles" : sym
        updated.prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.modelOverride = modelOverride
        updated.hotkey = hotkey
        onSave(updated)
    }
}

// MARK: - MCP Server Editor Sheet

private struct MCPServerEditorState: Identifiable {
    let id = UUID()
    let server: MCPServerConfig
    let isNew: Bool
    let existingSecrets: MCPServerSecrets
}

private struct MCPEnvEntry: Identifiable {
    let id = UUID()
    var key: String
    var value: String
}

private struct MCPServerEditorSheet: View {
    let state: MCPServerEditorState
    let mcpManager: MCPManager
    let onSave: (MCPServerConfig, MCPServerSecrets) -> Void
    let onCancel: () -> Void

    @State private var name: String
    @State private var transport: MCPTransportKind
    @State private var command: String
    @State private var argsText: String
    @State private var envEntries: [MCPEnvEntry]
    @State private var url: String
    @State private var authHeaderName: String
    @State private var authHeaderValue: String

    @State private var isTesting: Bool = false
    @State private var testStatusMessage: String?
    @State private var testStatusIsError: Bool = false

    init(
        state: MCPServerEditorState,
        mcpManager: MCPManager,
        onSave: @escaping (MCPServerConfig, MCPServerSecrets) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.mcpManager = mcpManager
        self.onSave = onSave
        self.onCancel = onCancel

        _name = State(initialValue: state.server.name)
        _transport = State(initialValue: state.server.transport)
        _command = State(initialValue: state.server.command)
        _argsText = State(initialValue: state.server.args.joined(separator: "\n"))
        _url = State(initialValue: state.server.url)
        _authHeaderName = State(initialValue: state.server.authHeaderName)
        _authHeaderValue = State(initialValue: state.existingSecrets.authHeaderValue ?? "")

        var keys = state.server.envKeys
        for k in state.existingSecrets.envValues.keys.sorted() where !keys.contains(k) {
            keys.append(k)
        }
        _envEntries = State(initialValue: keys.map { key in
            MCPEnvEntry(key: key, value: state.existingSecrets.envValues[key] ?? "")
        })
    }

    private var canSubmit: Bool {
        switch transport {
        case .stdio:
            return !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .http:
            return !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(state.isNew ? "New MCP Server" : "Edit MCP Server")
                .font(.headline)

            Form {
                TextField("Name", text: $name, prompt: Text(verbatim: "e.g. GitHub or Filesystem"))

                Picker("Transport", selection: $transport) {
                    ForEach(MCPTransportKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .onChange(of: transport) { _, _ in
                    testStatusMessage = nil
                    testStatusIsError = false
                }

                if transport == .stdio {
                    TextField("Command", text: $command, prompt: Text(verbatim: "e.g. npx or /usr/local/bin/mcp-server"))

                    LabeledContent("Arguments") {
                        TextEditor(text: $argsText)
                            .font(.system(size: 12.5, design: .monospaced))
                            .frame(height: 70)
                            .padding(4)
                            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                            )
                    }

                    LabeledContent("Environment") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach($envEntries) { $entry in
                                HStack(spacing: 6) {
                                    TextField("", text: $entry.key, prompt: Text(verbatim: "KEY"))
                                        .labelsHidden()
                                        .frame(width: 120)
                                    SecureField("", text: $entry.value, prompt: Text(verbatim: "Value"))
                                        .labelsHidden()
                                    Button {
                                        envEntries.removeAll { $0.id == entry.id }
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                            Button("Add Variable") {
                                envEntries.append(MCPEnvEntry(key: "", value: ""))
                            }
                        }
                    }
                } else {
                    TextField("URL", text: $url, prompt: Text(verbatim: "https://example.com/mcp"))

                    LabeledContent("Auth Header") {
                        HStack(spacing: 6) {
                            TextField("", text: $authHeaderName, prompt: Text(verbatim: "Authorization"))
                                .labelsHidden()
                                .frame(width: 120)
                            SecureField("", text: $authHeaderValue, prompt: Text(verbatim: "Bearer …"))
                                .labelsHidden()
                        }
                    }
                }
            }
            .formStyle(.columns)
            .textFieldStyle(.roundedBorder)

            HStack(spacing: 10) {
                Button {
                    testConnection()
                } label: {
                    if isTesting {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Testing…")
                        }
                    } else {
                        Text("Test Connection")
                    }
                }
                .disabled(isTesting || !canSubmit)

                if let testStatusMessage {
                    Text(testStatusMessage)
                        .font(.caption)
                        .foregroundStyle(testStatusIsError ? Color.red : Color.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel") { onCancel() }
                    .keyboardShortcut(.cancelAction)
                Button(state.isNew ? "Add" : "Save") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSubmit)
            }
        }
        .padding(20)
        .frame(width: 480)
    }

    private func buildConfigAndSecrets() -> (MCPServerConfig, MCPServerSecrets) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedArgs = argsText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var envKeys: [String] = []
        var envValues: [String: String] = [:]
        for entry in envEntries {
            let key = entry.key.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty else { continue }
            if !envKeys.contains(key) {
                envKeys.append(key)
            }
            envValues[key] = entry.value
        }

        let trimmedAuthName = authHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAuthValue = authHeaderValue.trimmingCharacters(in: .whitespacesAndNewlines)

        var updated = state.server
        updated.name = trimmedName.isEmpty ? transport.shortTitle : trimmedName
        updated.transport = transport
        updated.command = command.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.args = parsedArgs
        updated.envKeys = envKeys
        updated.url = url.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.authHeaderName = trimmedAuthName

        let secrets = MCPServerSecrets(
            envValues: envValues,
            authHeaderValue: trimmedAuthValue.isEmpty ? nil : trimmedAuthValue
        )
        return (updated, secrets)
    }

    private func testConnection() {
        let (config, secrets) = buildConfigAndSecrets()
        if config.transport == .http {
            do {
                _ = try AIURLPolicy.validateBaseURL(config.url)
            } catch {
                testStatusMessage = error.localizedDescription
                testStatusIsError = true
                return
            }
        }

        isTesting = true
        testStatusMessage = nil
        testStatusIsError = false

        Task {
            do {
                let toolNames = try await mcpManager.testConnection(config: config, secrets: secrets)
                await MainActor.run {
                    isTesting = false
                    testStatusIsError = false
                    let countLabel = "\(toolNames.count) \(toolNames.count == 1 ? "tool" : "tools")"
                    if toolNames.isEmpty {
                        testStatusMessage = "Connected · 0 tools"
                    } else {
                        let preview = toolNames.prefix(4).joined(separator: ", ")
                        let suffix = toolNames.count > 4 ? ", …" : ""
                        testStatusMessage = "Connected · \(countLabel) (\(preview)\(suffix))"
                    }
                }
            } catch {
                await MainActor.run {
                    isTesting = false
                    testStatusIsError = true
                    testStatusMessage = error.localizedDescription
                }
            }
        }
    }

    private func save() {
        let (config, secrets) = buildConfigAndSecrets()
        if config.transport == .http {
            do {
                _ = try AIURLPolicy.validateBaseURL(config.url)
            } catch {
                testStatusMessage = error.localizedDescription
                testStatusIsError = true
                return
            }
        }
        onSave(config, secrets)
    }
}
