import AppKit
import SwiftUI

struct AISettingsView: View {
    @Bindable var settings: SettingsStore
    let aiManager: AIManager
    let isEnabled: Binding<Bool>

    @State private var editingConnection: AIConnectionEditorState?
    @State private var editingQuickAction: AIQuickActionEditorState?
    @State private var historyCount: Int = 0
    @State private var showClearHistoryConfirmation: Bool = false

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
                Toggle("Show as Search Fallback", isOn: $settings.aiSearchFallback)
                LabeledContent("Toggle New Chat") {
                    OptionalHotkeyRecorderView(hotkey: $settings.aiNewChatHotkey)
                }
                LabeledContent("Toggle AI History") {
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
                    Text("No API connections configured.")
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

                Button("Add Quick Action") {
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

            Section("History") {
                Picker("Keep Conversations", selection: $settings.aiHistoryRetention) {
                    ForEach(AIHistoryRetention.allCases) { retention in
                        Text(retention.title).tag(retention)
                    }
                }

                LabeledContent("Saved Conversations") {
                    HStack(spacing: 10) {
                        Text("\(historyCount)")
                            .foregroundStyle(.secondary)
                        Button("Clear History", role: .destructive) {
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
                    Button("Reset to Default") {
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
