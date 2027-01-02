import AppKit
import Observation
import ServiceManagement
import SwiftUI
import Translation
import UniformTypeIdentifiers

enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case ai
    case apps
    case calendar
    case clipboard
    case contacts
    case developerTools
    case dictation
    case emoji
    case files
    case mail
    case maps
    case menuBar
    case music
    case notes
    case podcasts
    case quicklinks
    case reminders
    case safari
    case scripts
    case stocks
    case system
    case timer
    case translator
    case weather
    case windows

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .ai: return "AI"
        case .apps: return "Apps"
        case .calendar: return "Calendar"
        case .contacts: return "Contacts"
        case .developerTools: return "Developer Tools"
        case .files: return "Files"
        case .mail: return "Mail"
        case .maps: return "Maps"
        case .menuBar: return "Menu Bar"
        case .music: return "Music"
        case .notes: return "Notes"
        case .podcasts: return "Podcasts"
        case .reminders: return "Reminders"
        case .clipboard: return "Clipboard"
        case .dictation: return "Dictation"
        case .windows: return "Windows"
        case .safari: return "Safari"
        case .timer: return "Timer"
        case .translator: return "Translator"
        case .weather: return "Weather"
        case .quicklinks: return "Quicklinks"
        case .emoji: return "Emoji"
        case .scripts: return "Scripts"
        case .stocks: return "Stocks"
        case .system: return "System"
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape"
        case .ai: return "sparkles"
        case .apps: return "square.grid.2x2"
        case .calendar: return "calendar"
        case .contacts: return "person.crop.circle"
        case .developerTools: return "wrench.and.screwdriver"
        case .files: return "folder"
        case .mail: return "envelope"
        case .maps: return "map"
        case .menuBar: return "menubar.rectangle"
        case .music: return "music.note"
        case .notes: return "note.text"
        case .podcasts: return "antenna.radiowaves.left.and.right"
        case .reminders: return "checklist"
        case .clipboard: return "clipboard"
        case .dictation: return "microphone"
        case .windows: return "macwindow.on.rectangle"
        case .safari: return "safari"
        case .timer: return "timer"
        case .translator: return "translate"
        case .weather: return "cloud.sun"
        case .quicklinks: return "link"
        case .emoji: return "face.smiling"
        case .scripts: return "terminal"
        case .stocks: return "chart.line.uptrend.xyaxis"
        case .system: return "macbook"
        }
    }

    var keywords: [String] {
        switch self {
        case .general: return ["general", "hotkey", "shortcut", "launch", "login", "startup", "update", "version", "accessibility", "full disk access", "permissions", "paste", "auto-paste", "display", "screen", "monitor", "export", "import", "backup", "top commands", "recent", "most used", "suggested", "favorites"]
        case .ai: return ["ai", "chat", "llm", "apple intelligence", "openai", "anthropic", "claude", "gemini", "openrouter", "ollama", "api", "key", "model", "quick actions", "grammar", "rewrite", "summarize", "history", "system prompt", "shortcut", "hotkey"]
        case .apps: return ["app", "apps", "applications", "index", "refresh", "paths", "folders", "shortcut", "hotkey"]
        case .calendar: return ["calendar", "events", "meetings", "schedule", "range", "today", "shortcut", "hotkey"]
        case .contacts: return ["contacts", "contact", "people", "address", "addressbook", "phone", "email", "shortcut", "hotkey"]
        case .developerTools: return ["developer", "dev", "dev tools", "tools", "generator", "generate", "random", "string", "password", "hex", "pin", "lorem", "ipsum", "words", "lowercase", "uppercase", "digits", "symbols", "ambiguous", "shell", "terminal", "length", "transform", "encode", "decode", "base64", "b64", "url", "hash", "md5", "sha256", "jwt", "case", "camel", "snake", "kebab", "pascal", "auto-fill", "shortcut", "hotkey"]
        case .files: return ["files", "file", "folder", "folders", "find", "fzf", "fd", "paths", "exclude", "exclusions", "index", "refresh", "shortcut", "hotkey"]
        case .mail: return ["mail", "email", "emails", "inbox", "unread", "flagged", "apple mail", "filter", "menu bar", "shortcut", "hotkey"]
        case .maps: return ["maps", "map", "places", "directions", "route", "transport", "driving", "walking", "transit", "cycling", "location", "shortcut", "hotkey"]
        case .menuBar: return ["menu", "menubar", "actions", "commands", "app", "shortcut", "hotkey"]
        case .music: return ["music", "apple music", "songs", "tracks", "playlists", "albums", "artists", "library", "mediathek", "shortcut", "hotkey"]
        case .notes: return ["notes", "note", "memo", "apple notes", "shortcut", "hotkey"]
        case .podcasts: return ["podcasts", "podcast", "apple podcasts", "shows", "episodes", "shortcut", "hotkey"]
        case .reminders: return ["reminders", "reminder", "tasks", "todo", "checklist", "filter", "shortcut", "hotkey", "menu bar"]
        case .clipboard: return ["clipboard", "history", "retention", "database", "clear", "days", "shortcut", "hotkey"]
        case .dictation: return ["dictation", "dictate", "speech", "voice", "microphone", "mic", "transcribe", "language", "model", "download", "mute", "shortcut", "hotkey"]
        case .windows: return ["window", "windows", "switch", "switcher", "layout", "tile", "snap", "center", "width", "height", "half", "third", "maximize", "shortcut", "hotkey"]
        case .safari: return ["safari", "tabs", "bookmarks", "reading list", "browser", "shortcut", "hotkey"]
        case .timer: return ["timer", "countdown", "alarm", "clock", "presets", "menu bar", "shortcut", "hotkey"]
        case .translator: return ["translate", "translator", "translation", "language", "languages", "pack", "packs", "download", "shortcut", "hotkey"]
        case .weather: return ["weather", "forecast", "temperature", "units", "celsius", "fahrenheit", "metric", "imperial", "cities", "locations", "menu bar", "open-meteo", "shortcut", "hotkey"]
        case .quicklinks: return ["quicklinks", "quicklink", "links", "link", "web", "search", "google", "duckduckgo", "bing", "kagi", "github", "custom", "url", "folder", "alias", "fallback", "shortcut", "hotkey"]
        case .emoji: return ["emoji", "emojis", "smiley", "skin", "tone", "recent", "shortcut", "hotkey"]
        case .scripts: return ["scripts", "script", "commands", "custom", "extensions", "folder", "directory", "shortcut", "hotkey"]
        case .stocks: return ["stocks", "stock", "shares", "share", "ticker", "quote", "quotes", "watchlist", "market", "etf", "crypto", "yahoo", "shortcut", "hotkey"]
        case .system: return ["system", "lock", "sleep", "display", "dark", "trash", "audio", "output", "input", "mute", "microphone", "volume", "media", "play", "track", "bluetooth", "devices", "airpods", "keep awake", "caffeinate", "awake", "processes", "activity", "kill", "force quit", "ocr", "extract text", "stage manager", "desktop", "notifications", "hidden files", "quit", "hide", "eject", "restart", "shutdown", "shortcut", "hotkey"]
        }
    }
}

@Observable
final class SettingsRouter {
    var selectedSection: SettingsSection? = .general
}

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    @Bindable var router: SettingsRouter
    let apps: Apps
    let files: Files
    let scripts: Scripts
    let clipboardStore: ClipboardStore
    let updateCheckService: UpdateCheckService
    let calendarManager: CalendarManager
    let contactsManager: ContactsManager
    let mapsManager: MapsManager
    let remindersManager: RemindersManager
    let translatorManager: TranslatorManager
    let dictationManager: DictationManager
    let stocksService: StocksService
    let weatherService: WeatherService
    let aiManager: AIManager

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var searchText: String = ""
    @State private var stockSearchQuery: String = ""
    @State private var stockSearchMatches: [StockSearchMatch] = []
    @State private var isSearchingStockWatchlist: Bool = false
    @State private var editingQuicklinkSheet: QuicklinkSheetMode?
    @State private var stockSearchError: String?
    @State private var stockSearchTask: Task<Void, Never>?
    @State private var weatherSearchQuery: String = ""
    @State private var weatherSearchMatches: [WeatherSavedLocation] = []
    @State private var isSearchingWeatherLocations: Bool = false
    @State private var weatherSearchError: String?
    @State private var weatherSearchTask: Task<Void, Never>?
    @State private var translationDownloadConfig: TranslationSession.Configuration?
    @State private var downloadingLanguageID: String?
    @State private var newQuickSwitchLanguageID: String = ""
    @State private var newDictationQuickSwitchLanguageID: String = ""
    @State private var availableMicrophones: [AudioDevice] = []
    @State private var dictationDownloadError: String?
    @State private var newTimerPreset: String = ""
    @State private var newFileExclusion: String = ""
    @State private var sampleString: String = ""
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    @State private var accessibilityGranted: Bool = Windows.isAccessibilityTrusted()
    @State private var fullDiskAccessGranted: Bool = Safari.hasFullDiskAccessForBookmarks()
    @State private var calendarAccessState: CalendarAccessState = CalendarManager.currentAccessState()
    @State private var contactsAccessState: ContactsAccessState = ContactsManager.currentAccessState()
    @State private var remindersAccessState: CalendarAccessState = RemindersManager.currentAccessState()
    @State private var microphoneAccessState: DictationPermissionStatus = DictationManager.microphonePermissionStatus()
    @State private var speechAccessState: DictationPermissionStatus = DictationManager.speechRecognitionPermissionStatus()
    @State private var locationAccessState: LocationAccessState = MapsManager.currentLocationAccessState()
    @State private var bluetoothAccessState: BluetoothAccessState = SystemCommands.currentBluetoothAccessState()
    @State private var backupStatusMessage: String?
    @State private var backupStatusIsError: Bool = false

    private var filteredSections: [SettingsSection] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return SettingsSection.allCases }
        return SettingsSection.allCases.filter { section in
            section.title.lowercased().contains(trimmed)
                || section.keywords.contains { $0.contains(trimmed) }
        }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 215, max: 250)
        } detail: {
            detailView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle((router.selectedSection ?? .general).title)
        }
        .frame(minWidth: 740, minHeight: 420)
        .onAppear {
            refreshSample()
            launchAtLogin = SMAppService.mainApp.status == .enabled
            refreshPermissions()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermissions()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            refreshPermissions()
        }
    }

    private func refreshPermissions() {
        accessibilityGranted = Windows.isAccessibilityTrusted()
        fullDiskAccessGranted = Safari.hasFullDiskAccessForBookmarks()
        calendarAccessState = CalendarManager.currentAccessState()
        contactsAccessState = ContactsManager.currentAccessState()
        remindersAccessState = RemindersManager.currentAccessState()
        microphoneAccessState = DictationManager.microphonePermissionStatus()
        speechAccessState = DictationManager.speechRecognitionPermissionStatus()
        locationAccessState = MapsManager.currentLocationAccessState()
        bluetoothAccessState = SystemCommands.currentBluetoothAccessState()
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(filteredSections, selection: $router.selectedSection) { section in
            Label {
                Text(section.title)
            } icon: {
                Image(systemName: section.symbolName)
                    .foregroundStyle(.primary)
            }
            .tag(section)
        }
        .listStyle(.sidebar)
        .searchable(text: $searchText, placement: .sidebar, prompt: "Search")
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailView: some View {
        switch router.selectedSection ?? .general {
        case .general:
            generalPane
        case .ai:
            AISettingsView(
                settings: settings,
                aiManager: aiManager,
                isEnabled: commandEnabledBinding(.ai)
            )
        case .apps:
            appsPane
        case .calendar:
            calendarPane
        case .contacts:
            contactsPane
        case .developerTools:
            developerToolsPane
        case .files:
            filesPane
        case .mail:
            mailPane
        case .maps:
            mapsPane
        case .menuBar:
            menuBarPane
        case .music:
            musicPane
        case .notes:
            notesPane
        case .podcasts:
            podcastsPane
        case .reminders:
            remindersPane
        case .clipboard:
            clipboardPane
        case .dictation:
            dictationPane
        case .windows:
            windowsPane
        case .safari:
            safariPane
        case .timer:
            timerPane
        case .translator:
            translatorPane
        case .emoji:
            emojiPane
        case .scripts:
            scriptsPane
        case .stocks:
            stocksPane
        case .weather:
            weatherPane
        case .system:
            systemPane
        case .quicklinks:
            quicklinksPane
        }
    }

    private func commandEnabledBinding(_ command: RootCommand) -> Binding<Bool> {
        Binding(
            get: { settings.isCommandEnabled(command) },
            set: { settings.setCommandEnabled(command, $0) }
        )
    }

    private func commandSettingsForm<Content: View>(
        _ command: RootCommand,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Form {
            Section {
                Toggle("Enable \(command.title)", isOn: commandEnabledBinding(command))
            }

            Group {
                content()
            }
            .disabled(!settings.isCommandEnabled(command))
        }
        .formStyle(.grouped)
    }

    private var calendarPane: some View {
        commandSettingsForm(.calendar) {
            Section {
                LabeledContent("Toggle Calendar") {
                    OptionalHotkeyRecorderView(hotkey: $settings.calendarHotkey)
                }

                Picker("Default Range", selection: $settings.calendarRange) {
                    ForEach(CalendarRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }

                Toggle("Show in menu bar", isOn: $settings.showCalendarInMenuBar)
            }
        }
    }

    private var contactsPane: some View {
        commandSettingsForm(.contacts) {
            Section {
                LabeledContent("Toggle Contacts") {
                    OptionalHotkeyRecorderView(hotkey: $settings.contactsHotkey)
                }
            }
        }
    }

    private var mailPane: some View {
        commandSettingsForm(.mail) {
            Section {
                LabeledContent("Toggle Mail") {
                    OptionalHotkeyRecorderView(hotkey: $settings.mailHotkey)
                }

                Picker("Default Filter", selection: $settings.mailFilter) {
                    ForEach(MailFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }

                Toggle("Show in menu bar", isOn: $settings.showMailInMenuBar)
            }
        }
    }

    private var mapsPane: some View {
        commandSettingsForm(.maps) {
            Section {
                LabeledContent("Toggle Maps") {
                    OptionalHotkeyRecorderView(hotkey: $settings.mapsHotkey)
                }

                Picker("Default View", selection: $settings.mapsDefaultView) {
                    ForEach(MapsViewMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }

                Picker("Default Transport", selection: $settings.mapsDefaultTransport) {
                    ForEach(MapsTransportMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }
        }
    }

    private var menuBarPane: some View {
        commandSettingsForm(.menuBar) {
            Section {
                LabeledContent("Toggle Menu Bar") {
                    OptionalHotkeyRecorderView(hotkey: $settings.menuBarHotkey)
                }
            }
        }
    }

    private var musicPane: some View {
        commandSettingsForm(.music) {
            Section {
                LabeledContent("Toggle Music") {
                    OptionalHotkeyRecorderView(hotkey: $settings.musicHotkey)
                }

                Picker("Default View", selection: $settings.musicFilter) {
                    ForEach(MusicFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
            }
        }
    }

    private var notesPane: some View {
        commandSettingsForm(.notes) {
            Section {
                LabeledContent("Toggle Notes") {
                    OptionalHotkeyRecorderView(hotkey: $settings.notesHotkey)
                }
            }
        }
    }

    private var podcastsPane: some View {
        commandSettingsForm(.podcasts) {
            Section {
                LabeledContent("Toggle Podcasts") {
                    OptionalHotkeyRecorderView(hotkey: $settings.podcastsHotkey)
                }

                Picker("Default View", selection: $settings.podcastsFilter) {
                    ForEach(PodcastsFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }
            }
        }
    }

    private var remindersPane: some View {
        commandSettingsForm(.reminders) {
            Section {
                LabeledContent("Toggle Reminders") {
                    OptionalHotkeyRecorderView(hotkey: $settings.remindersHotkey)
                }

                Picker("Default Filter", selection: $settings.remindersFilter) {
                    ForEach(ReminderFilter.allCases) { filter in
                        Text(filter.title).tag(filter)
                    }
                }

                Toggle("Show in menu bar", isOn: $settings.showRemindersInMenuBar)
            }
        }
    }

    private var emojiPane: some View {
        commandSettingsForm(.emoji) {
            Section {
                LabeledContent("Toggle Emoji") {
                    OptionalHotkeyRecorderView(hotkey: $settings.emojiHotkey)
                }

                Picker("Skin Tone", selection: $settings.emojiSkinTone) {
                    ForEach(EmojiSkinTone.allCases) { tone in
                        Text("\(tone.preview) \(tone.title)").tag(tone)
                    }
                }

                LabeledContent("Recent Emojis") {
                    HStack(spacing: 10) {
                        Text("\(settings.emojiUsage.count) saved")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Clear") {
                            settings.clearEmojiUsage()
                        }
                        .disabled(settings.emojiUsage.isEmpty)
                    }
                }
            }
        }
    }

    private var scriptsPane: some View {
        commandSettingsForm(.scripts) {
            Section {
                LabeledContent("Toggle Scripts") {
                    OptionalHotkeyRecorderView(hotkey: $settings.scriptsHotkey)
                }

                LabeledContent("Scripts Folder") {
                    HStack(spacing: 8) {
                        Text(abbreviateHomePath(settings.scriptsDirectoryPath))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button("Choose…") {
                            chooseScriptsFolder()
                        }
                        if settings.scriptsDirectoryPath != Scripts.defaultDirectoryPath {
                            Button("Reset") {
                                settings.scriptsDirectoryPath = Scripts.defaultDirectoryPath
                            }
                        }
                    }
                }

                LabeledContent("Discovered Scripts") {
                    HStack(spacing: 10) {
                        Text("\(scripts.sources.count) found")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Refresh Scripts") {
                            scripts.refresh()
                        }
                    }
                }
            }

            if !scripts.sources.isEmpty {
                Section("Script Shortcuts") {
                    ForEach(scripts.sources) { source in
                        LabeledContent("Toggle \(source.displayTitle)") {
                            OptionalHotkeyRecorderView(hotkey: scriptHotkeyBinding(for: source))
                        }
                    }
                }
            }
        }
    }

    private var stocksPane: some View {
        commandSettingsForm(.stocks) {
            Section {
                LabeledContent("Toggle Stocks") {
                    OptionalHotkeyRecorderView(hotkey: $settings.stocksHotkey)
                }
            }

            Section("Add to Watchlist") {
                HStack(alignment: .center, spacing: 8) {
                    TextField(
                        "",
                        text: $stockSearchQuery,
                        prompt: Text("Search symbol or company…")
                    )
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: stockSearchQuery) { _, newValue in
                        scheduleSettingsStockSearch(query: newValue)
                    }

                    if isSearchingStockWatchlist {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                if let error = stockSearchError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                ForEach(stockSearchMatches) { match in
                    let alreadyAdded = settings.stockWatchlist.contains {
                        $0.symbol.caseInsensitiveCompare(match.symbol) == .orderedSame
                    }
                    HStack(spacing: 10) {
                        Text(match.symbol)
                            .font(.system(.body, design: .monospaced).weight(.medium))
                            .frame(minWidth: 72, alignment: .leading)
                        Text(match.subtitle)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer()
                        Button(alreadyAdded ? "Added" : "Add") {
                            addStockToWatchlist(match)
                        }
                        .disabled(alreadyAdded)
                    }
                }
            }

            Section("Watchlist") {
                if settings.stockWatchlist.isEmpty {
                    Text("No stocks in watchlist")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(settings.stockWatchlist.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 10) {
                            Text(item.symbol)
                                .font(.system(.body, design: .monospaced).weight(.medium))
                                .frame(minWidth: 72, alignment: .leading)
                            if let name = item.name, !name.isEmpty {
                                Text(name)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Spacer()
                            Button {
                                moveWatchlistItem(at: index, delta: -1)
                            } label: {
                                Image(systemName: "chevron.up")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == 0)
                            .help("Move up")

                            Button {
                                moveWatchlistItem(at: index, delta: 1)
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == settings.stockWatchlist.count - 1)
                            .help("Move down")

                            Button(role: .destructive) {
                                removeWatchlistItem(symbol: item.symbol)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("Remove stock")
                        }
                    }
                }

                if settings.stockWatchlist != StockWatchlistItem.defaultWatchlist {
                    HStack {
                        Spacer()
                        Button("Reset") {
                            settings.stockWatchlist = StockWatchlistItem.defaultWatchlist
                            stocksService.pruneCache(keeping: settings.stockWatchlist.map(\.symbol))
                        }
                    }
                }
            }
        }
    }

    private func scheduleSettingsStockSearch(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        stockSearchTask?.cancel()
        stockSearchError = nil

        guard !trimmed.isEmpty else {
            stockSearchMatches = []
            isSearchingStockWatchlist = false
            return
        }

        isSearchingStockWatchlist = true
        stockSearchTask = Task {
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            do {
                let matches = try await stocksService.searchSymbols(query: trimmed)
                guard !Task.isCancelled else { return }
                stockSearchMatches = matches
                isSearchingStockWatchlist = false
                stockSearchError = matches.isEmpty ? "No matching symbols found" : nil
            } catch {
                guard !Task.isCancelled else { return }
                stockSearchMatches = []
                isSearchingStockWatchlist = false
                stockSearchError = error.localizedDescription
            }
        }
    }

    private func addStockToWatchlist(_ match: StockSearchMatch) {
        let normalized = match.symbol.uppercased()
        guard !settings.stockWatchlist.contains(where: { $0.symbol.caseInsensitiveCompare(normalized) == .orderedSame }) else {
            return
        }
        settings.stockWatchlist.append(StockWatchlistItem(symbol: normalized, name: match.name))
    }

    private func removeWatchlistItem(symbol: String) {
        settings.stockWatchlist.removeAll { $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame }
        stocksService.removeCachedSymbol(symbol)
    }

    private func moveWatchlistItem(at index: Int, delta: Int) {
        let target = index + delta
        guard settings.stockWatchlist.indices.contains(index),
              settings.stockWatchlist.indices.contains(target) else { return }
        settings.stockWatchlist.swapAt(index, target)
    }

    private var weatherPane: some View {
        commandSettingsForm(.weather) {
            Section {
                LabeledContent("Toggle Weather") {
                    OptionalHotkeyRecorderView(hotkey: $settings.weatherHotkey)
                }

                Picker("Units", selection: $settings.weatherUnits) {
                    ForEach(WeatherUnits.allCases) { unit in
                        Text(unit.title).tag(unit)
                    }
                }

                Toggle("Show in menu bar", isOn: $settings.showWeatherInMenuBar)
            }

            Section("Add Location") {
                HStack(alignment: .center, spacing: 8) {
                    TextField(
                        "",
                        text: $weatherSearchQuery,
                        prompt: Text("Search city…")
                    )
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: weatherSearchQuery) { _, newValue in
                        scheduleSettingsWeatherSearch(query: newValue)
                    }

                    if isSearchingWeatherLocations {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                if let error = weatherSearchError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                ForEach(weatherSearchMatches) { match in
                    let alreadyAdded = settings.weatherLocations.contains {
                        $0.cacheKey == match.cacheKey || $0.id == match.id
                    }
                    HStack(spacing: 10) {
                        Text(match.name)
                            .font(.body.weight(.medium))
                        if !match.subtitle.isEmpty {
                            Text(match.subtitle)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        Spacer()
                        Button(alreadyAdded ? "Added" : "Add") {
                            addWeatherLocation(match)
                        }
                        .disabled(alreadyAdded)
                    }
                }
            }

            Section("Saved Locations") {
                if settings.weatherLocations.isEmpty {
                    Text("No saved locations")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(settings.weatherLocations.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 10) {
                            Text(item.name)
                                .font(.body.weight(.medium))
                            if !item.subtitle.isEmpty {
                                Text(item.subtitle)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Spacer()
                            Button {
                                moveWeatherLocation(at: index, delta: -1)
                            } label: {
                                Image(systemName: "chevron.up")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == 0)
                            .help("Move up")

                            Button {
                                moveWeatherLocation(at: index, delta: 1)
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == settings.weatherLocations.count - 1)
                            .help("Move down")

                            Button(role: .destructive) {
                                removeWeatherLocation(item)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("Remove location")
                        }
                    }

                    HStack {
                        Spacer()
                        Button("Reset") {
                            settings.weatherLocations = []
                            weatherService.pruneCache(keeping: [])
                        }
                    }
                }
            }
        }
    }

    private func scheduleSettingsWeatherSearch(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        weatherSearchTask?.cancel()
        weatherSearchError = nil

        guard !trimmed.isEmpty else {
            weatherSearchMatches = []
            isSearchingWeatherLocations = false
            return
        }

        isSearchingWeatherLocations = true
        weatherSearchTask = Task {
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            do {
                let matches = try await weatherService.searchLocations(query: trimmed)
                guard !Task.isCancelled else { return }
                weatherSearchMatches = matches
                isSearchingWeatherLocations = false
                weatherSearchError = matches.isEmpty ? "No matching cities found" : nil
            } catch {
                guard !Task.isCancelled else { return }
                weatherSearchMatches = []
                isSearchingWeatherLocations = false
                weatherSearchError = error.localizedDescription
            }
        }
    }

    private func addWeatherLocation(_ location: WeatherSavedLocation) {
        guard !settings.weatherLocations.contains(where: { $0.cacheKey == location.cacheKey || $0.id == location.id }) else {
            return
        }
        settings.weatherLocations.append(location)
    }

    private func removeWeatherLocation(_ location: WeatherSavedLocation) {
        settings.weatherLocations.removeAll { $0.cacheKey == location.cacheKey || $0.id == location.id }
        weatherService.pruneCache(keeping: Set(settings.weatherLocations.map(\.cacheKey)))
    }

    private func moveWeatherLocation(at index: Int, delta: Int) {
        let target = index + delta
        guard settings.weatherLocations.indices.contains(index),
              settings.weatherLocations.indices.contains(target) else { return }
        settings.weatherLocations.swapAt(index, target)
    }

    private func chooseScriptsFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select"
        if panel.runModal() == .OK, let url = panel.url {
            settings.scriptsDirectoryPath = url.standardizedFileURL.path
        }
    }

    private func scriptHotkeyBinding(for source: ScriptSource) -> Binding<HotkeyCombo?> {
        Binding(
            get: { settings.scriptSourceHotkeys[source.id] },
            set: { newValue in
                if let newValue {
                    settings.scriptSourceHotkeys[source.id] = newValue
                } else {
                    settings.scriptSourceHotkeys.removeValue(forKey: source.id)
                }
            }
        )
    }

    private var filesPane: some View {
        commandSettingsForm(.files) {
            Section {
                LabeledContent("Toggle Files") {
                    OptionalHotkeyRecorderView(hotkey: $settings.filesHotkey)
                }

                LabeledContent("Index") {
                    HStack(spacing: 8) {
                        if files.isScanning {
                            ProgressView()
                                .controlSize(.small)
                            Text("Scanning…")
                                .foregroundStyle(.secondary)
                        } else {
                            Text("\(files.entryCount) \(files.entryCount == 1 ? "item" : "items")")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Button("Refresh Index") {
                            files.refreshAsync()
                        }
                        .disabled(files.isScanning)
                    }
                }
            }

            Section("Search Paths") {
                ForEach(settings.fileSearchPaths, id: \.self) { path in
                    HStack {
                        Image(systemName: "folder")
                            .foregroundStyle(.secondary)
                        Text(abbreviateHomePath(path))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            settings.fileSearchPaths.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove folder")
                    }
                }

                HStack {
                    Button("Add Folder…") {
                        addFileSearchFolder()
                    }
                    Spacer()
                    if settings.fileSearchPaths != SettingsStore.defaultFileSearchPaths {
                        Button("Reset") {
                            settings.fileSearchPaths = SettingsStore.defaultFileSearchPaths
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Exclusions") {
                ForEach(settings.fileExclusions, id: \.self) { pattern in
                    HStack {
                        Image(systemName: "eye.slash")
                            .foregroundStyle(.secondary)
                        Text(pattern)
                        Spacer()
                        Button {
                            settings.fileExclusions.removeAll { $0 == pattern }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove exclusion")
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    TextField(
                        "",
                        text: $newFileExclusion,
                        prompt: Text("e.g. .git, node_modules, *.log")
                    )
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        addFileExclusion()
                    }

                    Button("Add") {
                        addFileExclusion()
                    }
                    .disabled(canAddFileExclusion == false)

                    if settings.fileExclusions != SettingsStore.defaultFileExclusions {
                        Button("Reset") {
                            settings.fileExclusions = SettingsStore.defaultFileExclusions
                        }
                    }
                }
            }
        }
    }

    private var canAddFileExclusion: Bool {
        let trimmed = newFileExclusion.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !settings.fileExclusions.contains(trimmed)
    }

    private func addFileExclusion() {
        let trimmed = newFileExclusion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !settings.fileExclusions.contains(trimmed) {
            settings.fileExclusions.append(trimmed)
        }
        newFileExclusion = ""
    }

    private func addFileSearchFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        if panel.runModal() == .OK, let url = panel.url {
            let path = url.standardizedFileURL.path
            if !settings.fileSearchPaths.contains(path) {
                settings.fileSearchPaths.append(path)
            }
        }
    }

    private func abbreviateHomePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    private var systemPane: some View {
        commandSettingsForm(.system) {
            Section {
                LabeledContent("Toggle System") {
                    OptionalHotkeyRecorderView(hotkey: $settings.systemHotkey)
                }

                LabeledContent("Toggle System: Audio Output") {
                    OptionalHotkeyRecorderView(hotkey: $settings.audioOutputHotkey)
                }

                LabeledContent("Toggle System: Audio Input") {
                    OptionalHotkeyRecorderView(hotkey: $settings.audioInputHotkey)
                }

                LabeledContent("Toggle System: Settings") {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: .settings))
                }

                LabeledContent("Toggle System: Bluetooth Devices") {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: .bluetoothDevices))
                }

                LabeledContent("Toggle System: Keep Awake") {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: .keepAwake))
                }

                LabeledContent("Toggle System: Processes") {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: .processes))
                }

                LabeledContent("Toggle System: Extract Text") {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: .extractText))
                }
            }

            Section("Keep Awake") {
                Toggle("Show in menu bar", isOn: $settings.showKeepAwakeInMenuBar)

                Toggle(
                    "Allow display to sleep while keeping Mac awake",
                    isOn: $settings.keepAwakeAllowsDisplaySleep
                )
            }

            systemActionShortcutsSection(
                title: "Session",
                actions: [.lockScreen, .sleep, .sleepDisplays, .restart, .shutDown, .logOut, .startScreenSaver]
            )

            systemActionShortcutsSection(
                title: "Media",
                actions: [.playPause, .nextTrack, .previousTrack]
            )

            systemActionShortcutsSection(
                title: "Volume",
                actions: [.toggleMute, .volumeUp, .volumeDown, .setVolume]
            )

            systemActionShortcutsSection(
                title: "Desktop",
                actions: [.showDesktop, .toggleDarkMode, .toggleStageManager, .hideOtherApps, .unhideAllApps, .quitAllApps, .dismissNotifications]
            )

            systemActionShortcutsSection(
                title: "Files",
                actions: [.openTrash, .emptyTrash, .ejectAllDisks, .toggleHiddenFiles]
            )

            systemActionShortcutsSection(
                title: "Hardware & Microphone",
                actions: [.toggleBluetooth, .toggleMicrophoneMute]
            )
        }
        .navigationTitle("System")
    }

    private func systemActionShortcutsSection(title: String, actions: [SystemSubcommand]) -> some View {
        Section(title) {
            ForEach(actions) { action in
                LabeledContent(action.shortTitle) {
                    OptionalHotkeyRecorderView(hotkey: systemActionHotkeyBinding(for: action))
                }
            }
        }
    }

    private func systemActionHotkeyBinding(for action: SystemSubcommand) -> Binding<HotkeyCombo?> {
        Binding(
            get: { settings.systemActionHotkeys[action.rawValue] },
            set: { newValue in
                if let newValue {
                    settings.systemActionHotkeys[action.rawValue] = newValue
                } else {
                    settings.systemActionHotkeys.removeValue(forKey: action.rawValue)
                }
            }
        )
    }

    private var dictationPane: some View {
        commandSettingsForm(.dictation) {
            Section {
                LabeledContent("Toggle Dictation") {
                    OptionalHotkeyRecorderView(hotkey: $settings.dictationHotkey)
                }

                Picker("Microphone", selection: $settings.dictationMicrophoneUID) {
                    Text("System Default").tag("")
                    ForEach(availableMicrophones) { device in
                        Text(device.name).tag(device.uid)
                    }
                }

                Picker("Default Language", selection: $settings.dictationDefaultLanguage) {
                    ForEach(dictationManager.supportedLanguages) { lang in
                        Text(lang.displayName).tag(lang.identifier)
                    }
                }

                Toggle("Mute output while recording", isOn: $settings.dictationMuteAudioWhileRecording)
            }

            Section("Quick Switch Languages") {
                ForEach(settings.dictationQuickSwitchLanguages, id: \.self) { langID in
                    let lang = DictationLanguage(identifier: langID)
                    let infoStatus = dictationManager.languageInfos
                        .first(where: { DictationLanguage.isSameLanguage($0.language, lang) })?.status
                    HStack {
                        Text(lang.displayName)
                        Spacer()
                        switch infoStatus {
                        case .downloading(let progress):
                            ProgressView(value: progress)
                                .frame(width: 72)
                        case .notInstalled:
                            Button("Download") {
                                startDictationModelDownload(for: lang)
                            }
                        default:
                            EmptyView()
                        }
                        Button {
                            settings.dictationQuickSwitchLanguages.removeAll { $0 == langID }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(settings.dictationQuickSwitchLanguages.count <= 1)
                        .help("Remove language")
                    }
                }

                let availableToAdd = dictationManager.supportedLanguages.filter { lang in
                    !settings.dictationQuickSwitchLanguages.contains {
                        DictationLanguage.isSameLanguage(DictationLanguage(identifier: $0), lang)
                    }
                }
                if !availableToAdd.isEmpty {
                    HStack(spacing: 8) {
                        Picker("", selection: $newDictationQuickSwitchLanguageID) {
                            Text("Select language…").tag("")
                            ForEach(availableToAdd) { lang in
                                Text(lang.displayName).tag(lang.identifier)
                            }
                        }
                        .labelsHidden()

                        Button("Add") {
                            guard !newDictationQuickSwitchLanguageID.isEmpty,
                                  !settings.dictationQuickSwitchLanguages.contains(newDictationQuickSwitchLanguageID)
                            else { return }
                            settings.dictationQuickSwitchLanguages.append(newDictationQuickSwitchLanguageID)
                            newDictationQuickSwitchLanguageID = ""
                        }
                        .disabled(newDictationQuickSwitchLanguageID.isEmpty)
                    }
                }
            }

            if let error = dictationDownloadError {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }

            let uninstalledModels = dictationManager.languageInfos.filter {
                if case .installed = $0.status { return false }
                return true
            }
            if !uninstalledModels.isEmpty {
                Section("Speech Models") {
                    ForEach(uninstalledModels) { info in
                        LabeledContent(info.language.displayName) {
                            switch info.status {
                            case .downloading(let progress):
                                HStack(spacing: 8) {
                                    ProgressView(value: progress)
                                        .frame(width: 90)
                                    Text("\(Int((progress * 100).rounded()))%")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            case .notInstalled:
                                Button("Download") {
                                    startDictationModelDownload(for: info.language)
                                }
                            case .installed, .unsupported:
                                EmptyView()
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Dictation")
        .task {
            availableMicrophones = SystemCommands.audioDevices(direction: .input)
            await dictationManager.refreshLanguages()
        }
        .onChange(of: settings.dictationDefaultLanguage) { _, newValue in
            if !newValue.isEmpty,
               !settings.dictationQuickSwitchLanguages.contains(where: {
                   DictationLanguage.isSameLanguage(
                       DictationLanguage(identifier: $0),
                       DictationLanguage(identifier: newValue)
                   )
               })
            {
                settings.dictationQuickSwitchLanguages.insert(newValue, at: 0)
            }
        }
    }

    private func startDictationModelDownload(for language: DictationLanguage) {
        dictationDownloadError = nil
        Task {
            do {
                try await dictationManager.downloadModel(for: language)
            } catch {
                dictationDownloadError = error.localizedDescription
            }
        }
    }

    private var translatorPane: some View {
        commandSettingsForm(.translator) {
            Section {
                LabeledContent("Toggle Translator") {
                    OptionalHotkeyRecorderView(hotkey: $settings.translatorHotkey)
                }

                Picker("Default Target Language", selection: $settings.translatorDefaultTargetLanguage) {
                    ForEach(translatorManager.supportedLanguages) { lang in
                        Text(lang.displayName).tag(lang.identifier)
                    }
                }

                Picker("Fallback Target Language", selection: $settings.translatorFallbackTargetLanguage) {
                    ForEach(translatorManager.supportedLanguages) { lang in
                        Text(lang.displayName).tag(lang.identifier)
                    }
                }

                Toggle("Auto-fill selected text", isOn: $settings.translatorAutoFillSelectedText)
            }

            Section("Quick Switch Languages") {
                ForEach(settings.translatorQuickSwitchLanguages, id: \.self) { langID in
                    let lang = TranslatorLanguage(identifier: langID)
                    let packStatus = translatorManager.languagePacks.first(where: { $0.id == lang.id })?.status
                    HStack {
                        Text(lang.displayName)
                        Spacer()
                        if packStatus == .notInstalled {
                            if downloadingLanguageID == lang.id {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Button("Download") {
                                    startLanguagePackDownload(for: lang)
                                }
                            }
                        }
                        Button {
                            settings.translatorQuickSwitchLanguages.removeAll { $0 == langID }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .disabled(settings.translatorQuickSwitchLanguages.count <= 1)
                        .help("Remove language")
                    }
                }

                let availableToAdd = translatorManager.supportedLanguages.filter { lang in
                    !settings.translatorQuickSwitchLanguages.contains(lang.identifier)
                }
                if !availableToAdd.isEmpty {
                    HStack(spacing: 8) {
                        Picker("", selection: $newQuickSwitchLanguageID) {
                            Text("Select language…").tag("")
                            ForEach(availableToAdd) { lang in
                                Text(lang.displayName).tag(lang.identifier)
                            }
                        }
                        .labelsHidden()

                        Button("Add") {
                            guard !newQuickSwitchLanguageID.isEmpty,
                                  !settings.translatorQuickSwitchLanguages.contains(newQuickSwitchLanguageID)
                            else { return }
                            settings.translatorQuickSwitchLanguages.append(newQuickSwitchLanguageID)
                            newQuickSwitchLanguageID = ""
                        }
                        .disabled(newQuickSwitchLanguageID.isEmpty)
                    }
                }
            }

            let uninstalledPacks = translatorManager.languagePacks.filter { $0.status == .notInstalled }
            if !uninstalledPacks.isEmpty {
                Section("Language Packs") {
                    ForEach(uninstalledPacks) { pack in
                        LabeledContent(pack.language.displayName) {
                            if downloadingLanguageID == pack.id {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Button("Download") {
                                    startLanguagePackDownload(for: pack.language)
                                }
                            }
                        }
                    }

                    LabeledContent("System Translation Languages") {
                        Button("Open Settings") {
                            TranslatorManager.openSystemTranslationSettings()
                        }
                    }
                }
            }
        }
        .navigationTitle("Translator")
        .task {
            await refreshTranslatorLanguages()
        }
        .onChange(of: settings.translatorDefaultTargetLanguage) { _, _ in
            Task { await refreshTranslatorLanguages() }
        }
        .onChange(of: settings.translatorFallbackTargetLanguage) { _, _ in
            Task { await refreshTranslatorLanguages() }
        }
        .translationTask(translationDownloadConfig) { session in
            defer {
                downloadingLanguageID = nil
                translationDownloadConfig = nil
            }
            do {
                try await session.prepareTranslation()
            } catch {
                // System sheet handles cancellation and download errors.
            }
            await refreshTranslatorLanguages()
        }
    }

    private func refreshTranslatorLanguages() async {
        let defaultTarget = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        let fallbackTarget = TranslatorLanguage(identifier: settings.translatorFallbackTargetLanguage)
        await translatorManager.refreshLanguages(
            referenceTarget: defaultTarget,
            fallbackTarget: fallbackTarget
        )
    }

    private func startLanguagePackDownload(for language: TranslatorLanguage) {
        let defaultTarget = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        let fallbackTarget = TranslatorLanguage(identifier: settings.translatorFallbackTargetLanguage)
        let target: TranslatorLanguage
        if TranslatorLanguage.isSameLanguage(language, defaultTarget) {
            target = TranslatorLanguage.isSameLanguage(language, fallbackTarget)
                ? (translatorManager.supportedLanguages.first(where: { !TranslatorLanguage.isSameLanguage($0, language) }) ?? fallbackTarget)
                : fallbackTarget
        } else {
            target = defaultTarget
        }

        downloadingLanguageID = language.id
        translationDownloadConfig = TranslationSession.Configuration(
            source: language.localeLanguage,
            target: target.localeLanguage
        )
    }

    private var quicklinksPane: some View {
        commandSettingsForm(.quicklinks) {
            Section {
                LabeledContent("Toggle Quicklinks") {
                    OptionalHotkeyRecorderView(hotkey: $settings.quicklinksHotkey)
                }
            }

            Section("Quicklinks") {
                if settings.quicklinks.isEmpty {
                    Text("No quicklinks configured")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(settings.quicklinks.enumerated()), id: \.element.id) { index, link in
                        HStack(spacing: 8) {
                            Image(systemName: link.resolvedSymbolName)
                                .foregroundStyle(.secondary)
                                .frame(width: 16)

                            Text(link.title)
                                .lineLimit(1)

                            if !link.normalizedAlias.isEmpty {
                                Text(link.normalizedAlias)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                            }

                            if link.effectiveIsFallback {
                                Text("Fallback")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                            }

                            Text(link.target)
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            Spacer(minLength: 8)

                            if settings.quicklinks.count > 1 {
                                Button {
                                    moveQuicklink(at: index, offset: -1)
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .disabled(index == 0)
                                .help("Move up")

                                Button {
                                    moveQuicklink(at: index, offset: 1)
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .disabled(index == settings.quicklinks.count - 1)
                                .help("Move down")
                            }

                            Button {
                                editingQuicklinkSheet = .edit(link)
                            } label: {
                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Edit quicklink")

                            Button {
                                settings.quicklinks.removeAll { $0.id == link.id }
                            } label: {
                                Image(systemName: "minus.circle")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Remove quicklink")
                        }
                    }
                }

                HStack(spacing: 8) {
                    Button("Add Quicklink…") {
                        editingQuicklinkSheet = .create
                    }

                    Menu("Add Preset") {
                        ForEach(Quicklinks.presets) { preset in
                            Button("\(preset.title) (\(preset.alias))") {
                                settings.quicklinks.append(preset.makeQuicklink())
                            }
                        }
                    }
                    .fixedSize()

                    Spacer()

                    if settings.quicklinks != Quicklinks.defaultQuicklinks {
                        Button("Reset") {
                            settings.quicklinks = Quicklinks.defaultQuicklinks
                        }
                    }
                }
            }
        }
        .navigationTitle("Quicklinks")
        .sheet(item: $editingQuicklinkSheet) { mode in
            QuicklinkEditorSheet(mode: mode) { saved in
                if let idx = settings.quicklinks.firstIndex(where: { $0.id == saved.id }) {
                    settings.quicklinks[idx] = saved
                } else {
                    settings.quicklinks.append(saved)
                }
            }
        }
    }

    private func moveQuicklink(at index: Int, offset: Int) {
        let target = index + offset
        guard settings.quicklinks.indices.contains(index),
              settings.quicklinks.indices.contains(target) else { return }
        settings.quicklinks.swapAt(index, target)
    }

    private var timerPane: some View {
        commandSettingsForm(.timer) {
            Section {
                LabeledContent("Toggle Timer") {
                    OptionalHotkeyRecorderView(hotkey: $settings.timerHotkey)
                }

                Toggle("Show countdown in menu bar", isOn: $settings.showTimerInMenuBar)
            }

            Section("Quick Presets") {
                ForEach(settings.timerPresets, id: \.self) { preset in
                    HStack {
                        Image(systemName: "timer")
                            .foregroundStyle(.secondary)
                        Text(preset)
                        Spacer()
                        Button {
                            settings.timerPresets.removeAll { $0 == preset }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove preset")
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    TextField(
                        "",
                        text: $newTimerPreset,
                        prompt: Text("e.g. 5m, 1h 30m, 25m Focus")
                    )
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        addTimerPreset()
                    }

                    Button("Add") {
                        addTimerPreset()
                    }
                    .disabled(canAddTimerPreset == false)

                    if settings.timerPresets != SettingsStore.defaultTimerPresets {
                        Button("Reset") {
                            settings.timerPresets = SettingsStore.defaultTimerPresets
                        }
                    }
                }
            }
        }
    }

    private var canAddTimerPreset: Bool {
        let trimmed = newTimerPreset.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, TimerDraft.parse(trimmed) != nil else { return false }
        return !settings.timerPresets.contains(trimmed)
    }

    private func addTimerPreset() {
        let trimmed = newTimerPreset.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, TimerDraft.parse(trimmed) != nil else { return }
        if !settings.timerPresets.contains(trimmed) {
            settings.timerPresets.append(trimmed)
        }
        newTimerPreset = ""
    }

    private var safariPane: some View {
        commandSettingsForm(.safari) {
            Section {
                LabeledContent("Toggle Safari: Tabs") {
                    OptionalHotkeyRecorderView(hotkey: $settings.safariTabsHotkey)
                }

                LabeledContent("Toggle Safari: Bookmarks") {
                    OptionalHotkeyRecorderView(hotkey: $settings.safariBookmarksHotkey)
                }

                LabeledContent("Toggle Safari: Reading List") {
                    OptionalHotkeyRecorderView(hotkey: $settings.safariReadingListHotkey)
                }

                LabeledContent("Toggle Safari: History") {
                    OptionalHotkeyRecorderView(hotkey: $settings.safariHistoryHotkey)
                }
            }
        }
    }

    private var windowsPane: some View {
        commandSettingsForm(.windows) {
            Section {
                LabeledContent("Toggle Window: Switch") {
                    OptionalHotkeyRecorderView(hotkey: $settings.windowSwitcherHotkey)
                }

                Toggle("Cycle halves (½ → ⅓ → ⅔)", isOn: $settings.windowCycleHalves)
            }

            Section("Layout: Maximize & Center") {
                LabeledContent("Maximize") {
                    OptionalHotkeyRecorderView(hotkey: layoutHotkeyBinding(for: .maximize))
                }

                LabeledContent("Center") {
                    OptionalHotkeyRecorderView(hotkey: layoutHotkeyBinding(for: .center))
                }

                LabeledContent("Center Width") {
                    HStack(spacing: 6) {
                        Text("\(settings.windowCenterWidthPercent)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.windowCenterWidthPercent, in: 30...95, step: 5)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }

                LabeledContent("Center Height") {
                    HStack(spacing: 6) {
                        Text("\(settings.windowCenterHeightPercent)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.windowCenterHeightPercent, in: 30...95, step: 5)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
            }

            layoutShortcutsSection(
                title: "Layout: Halves",
                actions: [.leftHalf, .rightHalf, .topHalf, .bottomHalf]
            )

            layoutShortcutsSection(
                title: "Layout: Quarters",
                actions: [.topLeftQuarter, .topRightQuarter, .bottomLeftQuarter, .bottomRightQuarter]
            )

            layoutShortcutsSection(
                title: "Layout: Thirds",
                actions: [
                    .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds,
                    .topThird, .middleThird, .bottomThird, .topTwoThirds, .bottomTwoThirds,
                ]
            )

            layoutShortcutsSection(
                title: "Displays",
                actions: [.nextDisplay, .previousDisplay]
            )
        }
    }

    private func layoutShortcutsSection(title: String, actions: [WindowLayoutAction]) -> some View {
        Section(title) {
            ForEach(actions) { action in
                LabeledContent(action.title.replacingOccurrences(of: "Window: ", with: "")) {
                    OptionalHotkeyRecorderView(hotkey: layoutHotkeyBinding(for: action))
                }
            }
        }
    }

    private func layoutHotkeyBinding(for action: WindowLayoutAction) -> Binding<HotkeyCombo?> {
        Binding(
            get: { settings.windowLayoutHotkeys[action.rawValue] },
            set: { newValue in
                if let newValue {
                    settings.windowLayoutHotkeys[action.rawValue] = newValue
                } else {
                    settings.windowLayoutHotkeys.removeValue(forKey: action.rawValue)
                }
            }
        )
    }

    private var appsPane: some View {
        commandSettingsForm(.apps) {
            Section {
                LabeledContent("Toggle Apps") {
                    OptionalHotkeyRecorderView(hotkey: $settings.appsHotkey)
                }

                LabeledContent("Application Index") {
                    HStack(spacing: 10) {
                        Text("\(apps.apps.count) indexed")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Refresh Applications") {
                            apps.refresh()
                        }
                    }
                }
            }

            Section("Search Paths") {
                ForEach(settings.appSearchPaths, id: \.self) { path in
                    HStack {
                        Image(systemName: "folder")
                            .foregroundStyle(.secondary)
                        Text(path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            settings.appSearchPaths.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove folder")
                    }
                }

                HStack {
                    Button("Add Folder…") {
                        addSearchFolder()
                    }
                    Spacer()
                    if settings.appSearchPaths != SettingsStore.defaultAppSearchPaths {
                        Button("Reset") {
                            settings.appSearchPaths = SettingsStore.defaultAppSearchPaths
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func exportSettings() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "cmdbar-settings.json"
        panel.canCreateDirectories = true
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try settings.exportSettingsData()
            try data.write(to: url, options: .atomic)
            backupStatusIsError = false
            backupStatusMessage = "Exported"
        } catch {
            backupStatusIsError = true
            backupStatusMessage = "Export failed"
        }
    }

    private func importSettings() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Import"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            try settings.importSettingsData(data)
            refreshSample()
            backupStatusIsError = false
            backupStatusMessage = "Imported"
        } catch {
            backupStatusIsError = true
            backupStatusMessage = "Invalid file"
        }
    }

    private func addSearchFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        if panel.runModal() == .OK, let url = panel.url {
            let path = url.standardizedFileURL.path
            if !settings.appSearchPaths.contains(path) {
                settings.appSearchPaths.append(path)
            }
        }
    }

    private var generalPane: some View {
        Form {
            Section {
                LabeledContent("Toggle CmdBar") {
                    HotkeyRecorderView(hotkey: $settings.hotkey)
                }

                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { setLaunchAtLogin($0) }
                ))

                Toggle("Auto-paste on Enter", isOn: $settings.autoPasteOnSelect)

                Picker("Display", selection: $settings.displayPreference) {
                    ForEach(DisplayPreference.allCases) { pref in
                        Text(pref.title).tag(pref)
                    }
                }

                LabeledContent("Top Commands") {
                    HStack(spacing: 8) {
                        Picker("Mode", selection: $settings.topCommandsMode) {
                            ForEach(TopCommandsMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()

                        Picker("Count", selection: $settings.topCommandsLimit) {
                            ForEach(TopCommandsLimit.allCases) { limit in
                                Text(limit.title).tag(limit)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .disabled(settings.topCommandsMode == .off)

                        Button("Clear") {
                            settings.clearRecentCommands()
                        }
                        .disabled(settings.recentCommandUsage.isEmpty)
                    }
                }
            }

            Section("Favorites") {
                if settings.favoriteCommandIDs.isEmpty {
                    Text("No favorite commands")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(settings.favoriteCommandIDs.enumerated()), id: \.element) { index, favID in
                        HStack(spacing: 10) {
                            Text(favoriteDisplayTitle(for: favID))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer()
                            Button {
                                settings.moveFavoriteCommand(at: index, delta: -1)
                            } label: {
                                Image(systemName: "chevron.up")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == 0)
                            .help("Move up")

                            Button {
                                settings.moveFavoriteCommand(at: index, delta: 1)
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .buttonStyle(.borderless)
                            .disabled(index == settings.favoriteCommandIDs.count - 1)
                            .help("Move down")

                            Button(role: .destructive) {
                                settings.removeFavoriteCommand(favID)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help("Remove from Favorites")
                        }
                    }
                }
            }

            Section("Backup") {
                LabeledContent("Settings") {
                    HStack(spacing: 8) {
                        if let status = backupStatusMessage {
                            Image(systemName: backupStatusIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(backupStatusIsError ? .orange : .green)
                            Text(status)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Button("Export…") {
                            exportSettings()
                        }
                        Button("Import…") {
                            importSettings()
                        }
                    }
                }
            }

            Section("Updates") {
                LabeledContent("Version \(updateCheckService.currentVersion)") {
                    HStack(spacing: 8) {
                        if let update = updateCheckService.availableUpdate {
                            Image(systemName: "arrow.down.circle.fill")
                                .foregroundStyle(.blue)
                            Text(update.latestVersion)
                                .foregroundStyle(.secondary)
                            Button("View Release") {
                                NSWorkspace.shared.open(update.releaseURL)
                            }
                        } else if updateCheckService.isChecking {
                            ProgressView()
                                .controlSize(.small)
                            Text("Checking…")
                                .foregroundStyle(.secondary)
                        } else if updateCheckService.lastCheckedUpToDate {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("Up to date")
                                .foregroundStyle(.secondary)
                        }

                        Button("Check for Updates") {
                            updateCheckService.checkForUpdate(force: true)
                        }
                        .disabled(updateCheckService.isChecking)
                    }
                }
            }

            Section("Permissions") {
                LabeledContent("Accessibility") {
                    HStack(spacing: 8) {
                        if !accessibilityGranted {
                            draggableAppIcon(help: "Drag CmdBar into System Settings → Accessibility")
                        }
                        Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(accessibilityGranted ? .green : .orange)
                        Text(accessibilityGranted ? "Granted" : "Not Granted")
                            .foregroundStyle(accessibilityGranted ? .secondary : .primary)
                        Button("Open Settings") {
                            Windows.openAccessibilitySettings()
                        }
                        Button("Recheck") {
                            accessibilityGranted = Windows.isAccessibilityTrusted()
                        }
                    }
                }

                LabeledContent("Full Disk Access") {
                    HStack(spacing: 8) {
                        if !fullDiskAccessGranted {
                            draggableAppIcon(help: "Drag CmdBar into System Settings → Full Disk Access")
                        }
                        Image(systemName: fullDiskAccessGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(fullDiskAccessGranted ? .green : .orange)
                        Text(fullDiskAccessGranted ? "Granted" : "Not Granted")
                            .foregroundStyle(fullDiskAccessGranted ? .secondary : .primary)
                        Button("Open Settings") {
                            Safari.openFullDiskAccessSettings()
                        }
                        Button("Recheck") {
                            fullDiskAccessGranted = Safari.hasFullDiskAccessForBookmarks()
                        }
                    }
                }

                LabeledContent("Calendar") {
                    HStack(spacing: 8) {
                        let granted = calendarAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if calendarAccessState == .notDetermined {
                            Button("Request Access") {
                                Task {
                                    let granted = await calendarManager.requestAccess()
                                    calendarAccessState = granted ? .authorized : CalendarManager.currentAccessState()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                CalendarManager.openCalendarPrivacySettings()
                            }
                        }
                        Button("Recheck") {
                            calendarAccessState = CalendarManager.currentAccessState()
                        }
                    }
                }

                LabeledContent("Contacts") {
                    HStack(spacing: 8) {
                        let granted = contactsAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if contactsAccessState == .notDetermined {
                            Button("Request Access") {
                                Task {
                                    let granted = await contactsManager.requestAccess()
                                    contactsAccessState = granted ? .authorized : ContactsManager.currentAccessState()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                ContactsManager.openContactsPrivacySettings()
                            }
                        }
                        Button("Recheck") {
                            contactsAccessState = ContactsManager.currentAccessState()
                        }
                    }
                }

                LabeledContent("Reminders") {
                    HStack(spacing: 8) {
                        let granted = remindersAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if remindersAccessState == .notDetermined {
                            Button("Request Access") {
                                Task {
                                    let granted = await remindersManager.requestAccess()
                                    remindersAccessState = granted ? .authorized : RemindersManager.currentAccessState()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                RemindersManager.openRemindersPrivacySettings()
                            }
                        }
                        Button("Recheck") {
                            remindersAccessState = RemindersManager.currentAccessState()
                        }
                    }
                }

                LabeledContent("Microphone") {
                    HStack(spacing: 8) {
                        let granted = microphoneAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if microphoneAccessState == .notDetermined {
                            Button("Request Access") {
                                Task {
                                    _ = await DictationManager.requestMicrophonePermission()
                                    microphoneAccessState = DictationManager.microphonePermissionStatus()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                        }
                        Button("Recheck") {
                            microphoneAccessState = DictationManager.microphonePermissionStatus()
                        }
                    }
                }

                LabeledContent("Speech Recognition") {
                    HStack(spacing: 8) {
                        let granted = speechAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if speechAccessState == .notDetermined {
                            Button("Request Access") {
                                Task {
                                    _ = await DictationManager.requestSpeechRecognitionPermission()
                                    speechAccessState = DictationManager.speechRecognitionPermissionStatus()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition") {
                                    NSWorkspace.shared.open(url)
                                }
                            }
                        }
                        Button("Recheck") {
                            speechAccessState = DictationManager.speechRecognitionPermissionStatus()
                        }
                    }
                }

                LabeledContent("Location") {
                    HStack(spacing: 8) {
                        let granted = locationAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if locationAccessState == .notDetermined {
                            Button("Request Access") {
                                mapsManager.requestLocationAccess()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    locationAccessState = MapsManager.currentLocationAccessState()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                MapsManager.openLocationPrivacySettings()
                            }
                        }
                        Button("Recheck") {
                            locationAccessState = MapsManager.currentLocationAccessState()
                        }
                    }
                }

                LabeledContent("Bluetooth") {
                    HStack(spacing: 8) {
                        let granted = bluetoothAccessState == .authorized
                        Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(granted ? .green : .orange)
                        Text(granted ? "Granted" : "Not Granted")
                            .foregroundStyle(granted ? .secondary : .primary)
                        if bluetoothAccessState == .notDetermined {
                            Button("Request Access") {
                                SystemCommands.requestBluetoothAccess()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    bluetoothAccessState = SystemCommands.currentBluetoothAccessState()
                                }
                            }
                        } else {
                            Button("Open Settings") {
                                SystemCommands.openBluetoothPrivacySettings()
                            }
                        }
                        Button("Recheck") {
                            bluetoothAccessState = SystemCommands.currentBluetoothAccessState()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Reflect actual system registration status if registration fails
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func draggableAppIcon(help: String) -> some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 22, height: 22)
            .onDrag {
                NSItemProvider(object: Bundle.main.bundleURL as NSURL)
            }
            .help(help)
    }

    private var developerToolsPane: some View {
        commandSettingsForm(.developerTools) {
            Section {
                LabeledContent("Toggle Developer Tools") {
                    OptionalHotkeyRecorderView(hotkey: $settings.developerToolsHotkey)
                }

                Toggle("Auto-fill selected text", isOn: $settings.developerToolsAutoFillSelectedText)
            }

            Section("Generators") {
                LabeledContent("PIN Length") {
                    HStack(spacing: 6) {
                        Text("\(settings.generatorOptions.pinLength)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.generatorOptions.pinLength, in: Generator.minLength...Generator.maxLength)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }

                LabeledContent("Hex Length") {
                    HStack(spacing: 6) {
                        Text("\(settings.generatorOptions.hexLength)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.generatorOptions.hexLength, in: Generator.minLength...Generator.maxLength)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }

                LabeledContent("Lorem Ipsum Words") {
                    HStack(spacing: 6) {
                        Text("\(settings.generatorOptions.loremWords)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.generatorOptions.loremWords, in: Generator.minLength...Generator.maxLoremWords, step: 5)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
            }

            Section("Generate String") {
                LabeledContent("Length") {
                    HStack(spacing: 6) {
                        Text("\(settings.generatorOptions.stringLength)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.generatorOptions.stringLength, in: Generator.minLength...Generator.maxLength)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
                .onChange(of: settings.generatorOptions) { _, _ in
                    refreshSample()
                }

                Toggle("Lowercase (a–z)", isOn: $settings.generatorOptions.includeLowercase)
                Toggle("Uppercase (A–Z)", isOn: $settings.generatorOptions.includeUppercase)
                Toggle("Digits (0–9)", isOn: $settings.generatorOptions.includeDigits)
                Toggle("Symbols (!@#$…)", isOn: $settings.generatorOptions.includeSymbols)
                Toggle("Exclude ambiguous characters", isOn: $settings.generatorOptions.excludeAmbiguous)
                Toggle("Exclude shell-unsafe symbols", isOn: $settings.generatorOptions.excludeShellUnsafeSymbols)

                HStack(spacing: 12) {
                    Text(sampleString)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Regenerate") {
                        refreshSample()
                    }
                }
            }
        }
    }

    private var clipboardPane: some View {
        commandSettingsForm(.clipboard) {
            Section {
                LabeledContent("Toggle Clipboard") {
                    OptionalHotkeyRecorderView(hotkey: $settings.clipboardHotkey)
                }

                LabeledContent("Retention") {
                    HStack(spacing: 6) {
                        Text("\(settings.clipboardRetentionDays) \(settings.clipboardRetentionDays == 1 ? "day" : "days")")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Stepper("", value: $settings.clipboardRetentionDays, in: 1...365)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }

                LabeledContent("Clipboard Database") {
                    HStack(spacing: 10) {
                        Text("\(clipboardStore.entries.count) \(clipboardStore.entries.count == 1 ? "entry" : "entries")")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("Clear", role: .destructive) {
                            clipboardStore.clearAll()
                        }
                        .disabled(clipboardStore.entries.isEmpty)
                    }
                }
            }
        }
    }

    private func favoriteDisplayTitle(for id: String) -> String {
        guard let separatorIndex = id.firstIndex(of: ":") else { return id }
        let prefix = id[..<separatorIndex]
        let value = String(id[id.index(after: separatorIndex)...])

        switch prefix {
        case "root":
            return RootCommand(rawValue: value)?.title ?? value
        case "ai":
            return AISubcommand(rawValue: value)?.rootTitle ?? value
        case "ai-action":
            if let uuid = UUID(uuidString: value),
               let action = settings.aiQuickActions.first(where: { $0.id == uuid }) {
                return "AI: \(action.name)"
            }
            return "AI Quick Action"
        case "developer-tools":
            if value.hasPrefix("generator-") {
                let raw = String(value.dropFirst("generator-".count))
                return GeneratorSubcommand(rawValue: raw)?.title ?? value
            }
            if value.hasPrefix("transform-") {
                let raw = String(value.dropFirst("transform-".count))
                return TransformSubcommand(rawValue: raw)?.title ?? value
            }
            if value == "timestamp" {
                return TimestampConverter.title
            }
            if value == "cron" {
                return CronParser.title
            }
            if value == "regex" {
                return RegexTester.title
            }
            if value == "color" {
                return ColorConverter.title
            }
            if value == "case" {
                return CaseConverter.title
            }
            return value
        case "safari":
            return SafariSubcommand(rawValue: value)?.title ?? value
        case "window":
            return value == "switch" ? "Window: Switch" : value
        case "window-layout":
            return WindowLayoutAction(rawValue: value)?.title ?? value
        case "app":
            if let app = apps.apps.first(where: { $0.id == value }) {
                return app.name
            }
            return URL(fileURLWithPath: value).deletingPathExtension().lastPathComponent
        case "script":
            return scripts.sources.first(where: { $0.id == value })?.displayTitle ?? value
        case "quicklink":
            if let uuid = UUID(uuidString: value),
               let link = settings.quicklinks.first(where: { $0.id == uuid }) {
                return link.displayTitle
            }
            return "Quicklink"
        case "system":
            return SystemSubcommand(rawValue: value)?.title ?? value
        case "system-pane":
            return SystemCommands.systemSettingsPanes().first(where: { $0.id == value })?.title ?? value
        default:
            return id
        }
    }

    private func refreshSample() {
        sampleString = Generator.generateString(options: settings.generatorOptions)
    }
}

private enum QuicklinkSheetMode: Identifiable {
    case create
    case edit(Quicklink)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let link): return link.id.uuidString
        }
    }
}

private struct QuicklinkEditorSheet: View {
    let mode: QuicklinkSheetMode
    let onSave: (Quicklink) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var target: String
    @State private var alias: String
    @State private var symbolName: String
    @State private var isFallback: Bool
    @State private var hotkey: HotkeyCombo?

    init(mode: QuicklinkSheetMode, onSave: @escaping (Quicklink) -> Void) {
        self.mode = mode
        self.onSave = onSave
        switch mode {
        case .create:
            _title = State(initialValue: "")
            _target = State(initialValue: "")
            _alias = State(initialValue: "")
            _symbolName = State(initialValue: "")
            _isFallback = State(initialValue: false)
            _hotkey = State(initialValue: nil)
        case .edit(let link):
            _title = State(initialValue: link.title)
            _target = State(initialValue: link.target)
            _alias = State(initialValue: link.alias)
            _symbolName = State(initialValue: link.symbolName ?? "")
            _isFallback = State(initialValue: link.isFallback)
            _hotkey = State(initialValue: link.hotkey)
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedTarget: String {
        target.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isTargetValid: Bool {
        Quicklinks.isValidTarget(trimmedTarget)
    }

    private var isParameterized: Bool {
        Quicklinks.placeholderName(in: trimmedTarget) != nil
    }

    private var canSave: Bool {
        !trimmedTitle.isEmpty && isTargetValid
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(mode.isEditing ? "Edit Quicklink" : "New Quicklink")
                .font(.headline)

            Form {
                TextField("Title", text: $title, prompt: Text(verbatim: "e.g. GitHub"))
                TextField(
                    "Target",
                    text: $target,
                    prompt: Text(verbatim: "https://github.com/search?q={query} or ~/Projects")
                )
                TextField("Alias", text: $alias, prompt: Text(verbatim: "Optional, e.g. gh"))
                TextField(
                    "SF Symbol",
                    text: $symbolName,
                    prompt: Text(verbatim: "Optional, auto-detected if empty")
                )

                Toggle("Use as fallback", isOn: $isFallback)
                    .disabled(!isParameterized)

                LabeledContent("Shortcut") {
                    OptionalHotkeyRecorderView(hotkey: $hotkey)
                }
            }
            .formStyle(.columns)
            .textFieldStyle(.roundedBorder)

            if !trimmedTarget.isEmpty && !isTargetValid {
                Text("Enter a valid http(s) URL, app URL scheme, or local path.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(mode.isEditing ? "Save" : "Add") {
                    let existingID: UUID = switch mode {
                    case .create: UUID()
                    case .edit(let link): link.id
                    }
                    let quicklink = Quicklink(
                        id: existingID,
                        title: trimmedTitle,
                        target: trimmedTarget,
                        alias: alias,
                        symbolName: symbolName,
                        isFallback: isParameterized ? isFallback : false,
                        hotkey: hotkey
                    )
                    onSave(quicklink)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}

private extension QuicklinkSheetMode {
    var isEditing: Bool {
        if case .edit = self { return true }
        return false
    }
}
