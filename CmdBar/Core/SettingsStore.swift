import Carbon.HIToolbox
import Foundation
import Observation

nonisolated struct HotkeyCombo: Equatable, Hashable, Codable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32 // Carbon modifier flags (cmdKey, optionKey, controlKey, shiftKey)

    /// Default: Command + Space (replaces Spotlight once Spotlight's shortcut is disabled)
    static let defaultHotkey = HotkeyCombo(
        keyCode: UInt32(kVK_Space),
        modifiers: UInt32(cmdKey)
    )

    var displayString: String {
        var parts: [String] = []
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        parts.append(Self.keyCodeName(keyCode))
        return parts.joined()
    }

    nonisolated static func keyCodeName(_ keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        default: return "Key(\(keyCode))"
        }
    }
}

nonisolated struct GeneratorOptions: Equatable, Codable, Sendable {
    static let allSymbols = "!@#$%^&*()-_=+[]{}|;:,.<>?"
    static let shellSafeSymbols = "@-_=+:,."
    static let ambiguousCharacters: Set<Character> = ["0", "O", "o", "1", "l", "I", "|"]

    var stringLength: Int = 32
    var pinLength: Int = 6
    var hexLength: Int = 32
    var loremWords: Int = 50
    var includeLowercase: Bool = true
    var includeUppercase: Bool = true
    var includeDigits: Bool = true
    var includeSymbols: Bool = false
    var excludeAmbiguous: Bool = false
    var excludeShellUnsafeSymbols: Bool = false

    init(
        stringLength: Int = 32,
        pinLength: Int = 6,
        hexLength: Int = 32,
        loremWords: Int = 50,
        includeLowercase: Bool = true,
        includeUppercase: Bool = true,
        includeDigits: Bool = true,
        includeSymbols: Bool = false,
        excludeAmbiguous: Bool = false,
        excludeShellUnsafeSymbols: Bool = false
    ) {
        self.stringLength = stringLength
        self.pinLength = pinLength
        self.hexLength = hexLength
        self.loremWords = loremWords
        self.includeLowercase = includeLowercase
        self.includeUppercase = includeUppercase
        self.includeDigits = includeDigits
        self.includeSymbols = includeSymbols
        self.excludeAmbiguous = excludeAmbiguous
        self.excludeShellUnsafeSymbols = excludeShellUnsafeSymbols
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.stringLength = try container.decodeIfPresent(Int.self, forKey: .stringLength) ?? 32
        self.pinLength = try container.decodeIfPresent(Int.self, forKey: .pinLength) ?? 6
        self.hexLength = try container.decodeIfPresent(Int.self, forKey: .hexLength) ?? 32
        self.loremWords = try container.decodeIfPresent(Int.self, forKey: .loremWords) ?? 50
        self.includeLowercase = try container.decodeIfPresent(Bool.self, forKey: .includeLowercase) ?? true
        self.includeUppercase = try container.decodeIfPresent(Bool.self, forKey: .includeUppercase) ?? true
        self.includeDigits = try container.decodeIfPresent(Bool.self, forKey: .includeDigits) ?? true
        self.includeSymbols = try container.decodeIfPresent(Bool.self, forKey: .includeSymbols) ?? false
        self.excludeAmbiguous = try container.decodeIfPresent(Bool.self, forKey: .excludeAmbiguous) ?? false
        self.excludeShellUnsafeSymbols = try container.decodeIfPresent(Bool.self, forKey: .excludeShellUnsafeSymbols) ?? false
    }

    var effectiveSymbols: String {
        excludeShellUnsafeSymbols ? Self.shellSafeSymbols : Self.allSymbols
    }

    var effectiveCharacterSet: String {
        var chars = ""
        if includeLowercase { chars += "abcdefghijklmnopqrstuvwxyz" }
        if includeUppercase { chars += "ABCDEFGHIJKLMNOPQRSTUVWXYZ" }
        if includeDigits { chars += "0123456789" }
        if includeSymbols { chars += effectiveSymbols }

        if chars.isEmpty {
            chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        }

        if excludeAmbiguous {
            let filtered = String(chars.filter { !Self.ambiguousCharacters.contains($0) })
            if !filtered.isEmpty {
                chars = filtered
            }
        }
        return chars
    }
}

nonisolated enum DisplayPreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case primary
    case mouse
    case activeWindow

    var id: String { rawValue }

    var title: String {
        switch self {
        case .primary: return "Primary Display"
        case .mouse: return "Mouse Display"
        case .activeWindow: return "Active Window Display"
        }
    }
}

nonisolated enum TopCommandsMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case off
    case recent
    case mostUsed
    case suggested

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .recent: return "Recent"
        case .mostUsed: return "Most Used"
        case .suggested: return "Suggested"
        }
    }

    var sectionHeader: String? {
        switch self {
        case .off: return nil
        case .recent: return "Recent"
        case .mostUsed: return "Most Used"
        case .suggested: return "Suggested"
        }
    }
}

nonisolated enum TopCommandsLimit: Int, CaseIterable, Identifiable, Codable, Sendable {
    case three = 3
    case five = 5
    case eight = 8
    case ten = 10

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .three: return "3"
        case .five: return "5"
        case .eight: return "8"
        case .ten: return "10"
        }
    }
}

nonisolated struct RecentCommandUsage: Codable, Equatable, Sendable {
    var count: Int
    var lastUsed: TimeInterval

    func frecencyScore(now: TimeInterval = Date().timeIntervalSince1970) -> Double {
        let ageDays = max(0, (now - lastUsed) / 86_400)
        return Double(count) / (1.0 + ageDays / 14.0)
    }
}

nonisolated struct SettingsSnapshot: Codable, Equatable, Sendable {
    var hotkey: HotkeyCombo?
    var aiNewChatHotkey: HotkeyCombo?
    var aiHistoryHotkey: HotkeyCombo?
    var appsHotkey: HotkeyCombo?
    var calendarHotkey: HotkeyCombo?
    var contactsHotkey: HotkeyCombo?
    var mailHotkey: HotkeyCombo?
    var mapsHotkey: HotkeyCombo?
    var menuBarHotkey: HotkeyCombo?
    var musicHotkey: HotkeyCombo?
    var notesHotkey: HotkeyCombo?
    var podcastsHotkey: HotkeyCombo?
    var remindersHotkey: HotkeyCombo?
    var clipboardHotkey: HotkeyCombo?
    var developerToolsHotkey: HotkeyCombo?
    var windowSwitcherHotkey: HotkeyCombo?
    var safariTabsHotkey: HotkeyCombo?
    var safariBookmarksHotkey: HotkeyCombo?
    var safariReadingListHotkey: HotkeyCombo?
    var safariHistoryHotkey: HotkeyCombo?
    var systemHotkey: HotkeyCombo?
    var audioOutputHotkey: HotkeyCombo?
    var audioInputHotkey: HotkeyCombo?
    var timerHotkey: HotkeyCombo?
    var translatorHotkey: HotkeyCombo?
    var dictationHotkey: HotkeyCombo?
    var quicklinksHotkey: HotkeyCombo?
    var emojiHotkey: HotkeyCombo?
    var filesHotkey: HotkeyCombo?
    var scriptsHotkey: HotkeyCombo?
    var stocksHotkey: HotkeyCombo?

    var windowLayoutHotkeys: [String: HotkeyCombo]?
    var scriptSourceHotkeys: [String: HotkeyCombo]?
    var systemActionHotkeys: [String: HotkeyCombo]?
    var keepAwakeAllowsDisplaySleep: Bool?
    var showKeepAwakeInMenuBar: Bool?

    var windowCenterWidthPercent: Int?
    var windowCenterHeightPercent: Int?
    var windowCycleHalves: Bool?

    var appSearchPaths: [String]?
    var fileSearchPaths: [String]?
    var fileExclusions: [String]?
    var scriptsDirectoryPath: String?

    var generatorOptions: GeneratorOptions?
    var clipboardRetentionDays: Int?
    var showTimerInMenuBar: Bool?
    var showCalendarInMenuBar: Bool?
    var showMailInMenuBar: Bool?
    var showRemindersInMenuBar: Bool?
    var timerPresets: [String]?
    var emojiSkinTone: EmojiSkinTone?
    var autoPasteOnSelect: Bool?
    var displayPreference: DisplayPreference?
    var topCommandsMode: TopCommandsMode?
    var topCommandsLimit: TopCommandsLimit?
    var favoriteCommandIDs: [String]?
    var quicklinks: [Quicklink]?
    var calendarRange: CalendarRange?
    var mailFilter: MailFilter?
    var mapsDefaultView: MapsViewMode?
    var mapsDefaultTransport: MapsTransportMode?
    var musicFilter: MusicFilter?
    var podcastsFilter: PodcastsFilter?
    var remindersFilter: ReminderFilter?
    var translatorDefaultTargetLanguage: String?
    var translatorFallbackTargetLanguage: String?
    var translatorQuickSwitchLanguages: [String]?
    var translatorAutoFillSelectedText: Bool?
    var developerToolsAutoFillSelectedText: Bool?
    var dictationMicrophoneUID: String?
    var dictationDefaultLanguage: String?
    var dictationQuickSwitchLanguages: [String]?
    var dictationMuteAudioWhileRecording: Bool?
    var stockWatchlist: [StockWatchlistItem]?
    var weatherHotkey: HotkeyCombo?
    var weatherUnits: WeatherUnits?
    var weatherLocations: [WeatherSavedLocation]?
    var showWeatherInMenuBar: Bool?
    var aiSearchFallback: Bool?
    var aiHistoryRetention: AIHistoryRetention?
    var aiAutoSpeak: AIAutoSpeakMode?
    var aiSpeechVoiceIdentifier: String?
    var aiSpeechRate: AISpeechRate?
    var aiEnabledBuiltInTools: [String]?
    var aiAllowBuiltInToolWrites: Bool?
    var disabledRootCommands: [String]?
}

@Observable
final class SettingsStore {
    private let defaults: UserDefaults

    var hotkey: HotkeyCombo {
        didSet { saveCodable(hotkey, forKey: Keys.hotkey); onHotkeysChanged?() }
    }

    var aiNewChatHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(aiNewChatHotkey, forKey: Keys.aiNewChatHotkey); onHotkeysChanged?() }
    }

    var aiHistoryHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(aiHistoryHotkey, forKey: Keys.aiHistoryHotkey); onHotkeysChanged?() }
    }

    var aiConnections: [AIConnection] {
        didSet { saveCodable(aiConnections, forKey: Keys.aiConnections) }
    }

    var mcpServers: [MCPServerConfig] {
        didSet { saveCodable(mcpServers, forKey: Keys.mcpServers) }
    }

    var aiEnabledBuiltInTools: Set<String> {
        didSet { defaults.set(aiEnabledBuiltInTools.sorted(), forKey: Keys.aiEnabledBuiltInTools) }
    }

    var aiAllowBuiltInToolWrites: Bool {
        didSet { defaults.set(aiAllowBuiltInToolWrites, forKey: Keys.aiAllowBuiltInToolWrites) }
    }

    var aiDefaultModel: AIModelSelection {
        didSet { saveCodable(aiDefaultModel, forKey: Keys.aiDefaultModel) }
    }

    var aiQuickActionsModel: AIModelSelection {
        didSet { saveCodable(aiQuickActionsModel, forKey: Keys.aiQuickActionsModel) }
    }

    var aiQuickActions: [AIQuickAction] {
        didSet { saveCodable(aiQuickActions, forKey: Keys.aiQuickActions); onHotkeysChanged?() }
    }

    var aiSystemPrompt: String {
        didSet { defaults.set(aiSystemPrompt, forKey: Keys.aiSystemPrompt) }
    }

    var aiSearchFallback: Bool {
        didSet { defaults.set(aiSearchFallback, forKey: Keys.aiSearchFallback) }
    }

    var aiHistoryRetention: AIHistoryRetention {
        didSet {
            defaults.set(aiHistoryRetention.rawValue, forKey: Keys.aiHistoryRetention)
            onAIHistoryRetentionChanged?()
        }
    }

    var aiAutoSpeak: AIAutoSpeakMode {
        didSet { defaults.set(aiAutoSpeak.rawValue, forKey: Keys.aiAutoSpeak) }
    }

    var aiSpeechVoiceIdentifier: String {
        didSet { defaults.set(aiSpeechVoiceIdentifier, forKey: Keys.aiSpeechVoiceIdentifier) }
    }

    var aiSpeechRate: AISpeechRate {
        didSet { defaults.set(aiSpeechRate.rawValue, forKey: Keys.aiSpeechRate) }
    }

    var onAIHistoryRetentionChanged: (() -> Void)?

    var appsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(appsHotkey, forKey: Keys.appsHotkey); onHotkeysChanged?() }
    }

    var calendarHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(calendarHotkey, forKey: Keys.calendarHotkey); onHotkeysChanged?() }
    }

    var contactsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(contactsHotkey, forKey: Keys.contactsHotkey); onHotkeysChanged?() }
    }

    var calendarRange: CalendarRange {
        didSet { defaults.set(calendarRange.rawValue, forKey: Keys.calendarRange) }
    }

    var showCalendarInMenuBar: Bool {
        didSet {
            defaults.set(showCalendarInMenuBar, forKey: Keys.showCalendarInMenuBar)
            onCalendarDisplayChanged?()
        }
    }

    var remindersHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(remindersHotkey, forKey: Keys.remindersHotkey); onHotkeysChanged?() }
    }

    var menuBarHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(menuBarHotkey, forKey: Keys.menuBarHotkey); onHotkeysChanged?() }
    }

    var musicHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(musicHotkey, forKey: Keys.musicHotkey); onHotkeysChanged?() }
    }

    var musicFilter: MusicFilter {
        didSet { defaults.set(musicFilter.rawValue, forKey: Keys.musicFilter) }
    }

    var podcastsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(podcastsHotkey, forKey: Keys.podcastsHotkey); onHotkeysChanged?() }
    }

    var podcastsFilter: PodcastsFilter {
        didSet { defaults.set(podcastsFilter.rawValue, forKey: Keys.podcastsFilter) }
    }

    var mailHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(mailHotkey, forKey: Keys.mailHotkey); onHotkeysChanged?() }
    }

    var mailFilter: MailFilter {
        didSet { defaults.set(mailFilter.rawValue, forKey: Keys.mailFilter) }
    }

    var showMailInMenuBar: Bool {
        didSet {
            defaults.set(showMailInMenuBar, forKey: Keys.showMailInMenuBar)
            onMailDisplayChanged?()
        }
    }

    var mapsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(mapsHotkey, forKey: Keys.mapsHotkey); onHotkeysChanged?() }
    }

    var mapsDefaultView: MapsViewMode {
        didSet { defaults.set(mapsDefaultView.rawValue, forKey: Keys.mapsDefaultView) }
    }

    var mapsDefaultTransport: MapsTransportMode {
        didSet { defaults.set(mapsDefaultTransport.rawValue, forKey: Keys.mapsDefaultTransport) }
    }

    var notesHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(notesHotkey, forKey: Keys.notesHotkey); onHotkeysChanged?() }
    }

    var remindersFilter: ReminderFilter {
        didSet { defaults.set(remindersFilter.rawValue, forKey: Keys.remindersFilter) }
    }

    var showRemindersInMenuBar: Bool {
        didSet {
            defaults.set(showRemindersInMenuBar, forKey: Keys.showRemindersInMenuBar)
            onRemindersDisplayChanged?()
        }
    }

    var clipboardHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(clipboardHotkey, forKey: Keys.clipboardHotkey); onHotkeysChanged?() }
    }

    var developerToolsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(developerToolsHotkey, forKey: Keys.developerToolsHotkey); onHotkeysChanged?() }
    }

    var windowSwitcherHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(windowSwitcherHotkey, forKey: Keys.windowSwitcherHotkey); onHotkeysChanged?() }
    }

    var safariTabsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(safariTabsHotkey, forKey: Keys.safariTabsHotkey); onHotkeysChanged?() }
    }

    var safariBookmarksHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(safariBookmarksHotkey, forKey: Keys.safariBookmarksHotkey); onHotkeysChanged?() }
    }

    var safariReadingListHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(safariReadingListHotkey, forKey: Keys.safariReadingListHotkey); onHotkeysChanged?() }
    }

    var safariHistoryHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(safariHistoryHotkey, forKey: Keys.safariHistoryHotkey); onHotkeysChanged?() }
    }

    var systemHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(systemHotkey, forKey: Keys.systemHotkey); onHotkeysChanged?() }
    }

    var audioOutputHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(audioOutputHotkey, forKey: Keys.audioOutputHotkey); onHotkeysChanged?() }
    }

    var audioInputHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(audioInputHotkey, forKey: Keys.audioInputHotkey); onHotkeysChanged?() }
    }

    var timerHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(timerHotkey, forKey: Keys.timerHotkey); onHotkeysChanged?() }
    }

    var translatorHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(translatorHotkey, forKey: Keys.translatorHotkey); onHotkeysChanged?() }
    }

    var translatorDefaultTargetLanguage: String {
        didSet { defaults.set(translatorDefaultTargetLanguage, forKey: Keys.translatorDefaultTargetLanguage) }
    }

    var translatorFallbackTargetLanguage: String {
        didSet { defaults.set(translatorFallbackTargetLanguage, forKey: Keys.translatorFallbackTargetLanguage) }
    }

    var translatorQuickSwitchLanguages: [String] {
        didSet { defaults.set(translatorQuickSwitchLanguages, forKey: Keys.translatorQuickSwitchLanguages) }
    }

    var translatorAutoFillSelectedText: Bool {
        didSet { defaults.set(translatorAutoFillSelectedText, forKey: Keys.translatorAutoFillSelectedText) }
    }

    var developerToolsAutoFillSelectedText: Bool {
        didSet { defaults.set(developerToolsAutoFillSelectedText, forKey: Keys.developerToolsAutoFillSelectedText) }
    }

    var dictationHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(dictationHotkey, forKey: Keys.dictationHotkey); onHotkeysChanged?() }
    }

    var dictationMicrophoneUID: String {
        didSet { defaults.set(dictationMicrophoneUID, forKey: Keys.dictationMicrophoneUID) }
    }

    var dictationDefaultLanguage: String {
        didSet { defaults.set(dictationDefaultLanguage, forKey: Keys.dictationDefaultLanguage) }
    }

    var dictationQuickSwitchLanguages: [String] {
        didSet { defaults.set(dictationQuickSwitchLanguages, forKey: Keys.dictationQuickSwitchLanguages) }
    }

    var dictationMuteAudioWhileRecording: Bool {
        didSet { defaults.set(dictationMuteAudioWhileRecording, forKey: Keys.dictationMuteAudioWhileRecording) }
    }

    var quicklinksHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(quicklinksHotkey, forKey: Keys.quicklinksHotkey); onHotkeysChanged?() }
    }

    var quicklinks: [Quicklink] {
        didSet {
            saveCodable(quicklinks, forKey: Keys.quicklinks)
            onHotkeysChanged?()
        }
    }

    var disabledRootCommands: Set<String> {
        didSet {
            defaults.set(disabledRootCommands.sorted(), forKey: Keys.disabledRootCommands)
            onHotkeysChanged?()
            onDisabledCommandsChanged?()
        }
    }

    func isCommandEnabled(_ command: RootCommand) -> Bool {
        command == .settings || !disabledRootCommands.contains(command.rawValue)
    }

    func setCommandEnabled(_ command: RootCommand, _ enabled: Bool) {
        guard command != .settings else { return }
        if enabled {
            disabledRootCommands.remove(command.rawValue)
        } else {
            disabledRootCommands.insert(command.rawValue)
        }
    }

    var emojiHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(emojiHotkey, forKey: Keys.emojiHotkey); onHotkeysChanged?() }
    }

    var emojiSkinTone: EmojiSkinTone {
        didSet { defaults.set(emojiSkinTone.rawValue, forKey: Keys.emojiSkinTone) }
    }

    var emojiUsage: [String: EmojiUsage] {
        didSet { saveCodable(emojiUsage, forKey: Keys.emojiUsage) }
    }

    var filesHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(filesHotkey, forKey: Keys.filesHotkey); onHotkeysChanged?() }
    }

    var scriptsHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(scriptsHotkey, forKey: Keys.scriptsHotkey); onHotkeysChanged?() }
    }

    var stocksHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(stocksHotkey, forKey: Keys.stocksHotkey); onHotkeysChanged?() }
    }

    var stockWatchlist: [StockWatchlistItem] {
        didSet { saveCodable(stockWatchlist, forKey: Keys.stockWatchlist) }
    }

    var weatherHotkey: HotkeyCombo? {
        didSet { saveOptionalCodable(weatherHotkey, forKey: Keys.weatherHotkey); onHotkeysChanged?() }
    }

    var weatherUnits: WeatherUnits {
        didSet {
            defaults.set(weatherUnits.rawValue, forKey: Keys.weatherUnits)
            onWeatherDisplayChanged?()
        }
    }

    var weatherLocations: [WeatherSavedLocation] {
        didSet {
            saveCodable(weatherLocations, forKey: Keys.weatherLocations)
            onWeatherDisplayChanged?()
        }
    }

    var showWeatherInMenuBar: Bool {
        didSet {
            defaults.set(showWeatherInMenuBar, forKey: Keys.showWeatherInMenuBar)
            onWeatherDisplayChanged?()
        }
    }

    var scriptsDirectoryPath: String {
        didSet {
            defaults.set(scriptsDirectoryPath, forKey: Keys.scriptsDirectoryPath)
            onScriptsDirectoryChanged?(scriptsDirectoryPath)
        }
    }

    var scriptSourceHotkeys: [String: HotkeyCombo] {
        didSet { saveCodable(scriptSourceHotkeys, forKey: Keys.scriptSourceHotkeys); onHotkeysChanged?() }
    }

    var fileSearchPaths: [String] {
        didSet {
            defaults.set(fileSearchPaths, forKey: Keys.fileSearchPaths)
            onFileConfigChanged?(fileSearchPaths, fileExclusions)
        }
    }

    var fileExclusions: [String] {
        didSet {
            defaults.set(fileExclusions, forKey: Keys.fileExclusions)
            onFileConfigChanged?(fileSearchPaths, fileExclusions)
        }
    }

    var showTimerInMenuBar: Bool {
        didSet {
            defaults.set(showTimerInMenuBar, forKey: Keys.showTimerInMenuBar)
            onTimerDisplayChanged?()
        }
    }

    var timerPresets: [String] {
        didSet { defaults.set(timerPresets, forKey: Keys.timerPresets) }
    }

    var windowLayoutHotkeys: [String: HotkeyCombo] {
        didSet { saveCodable(windowLayoutHotkeys, forKey: Keys.windowLayoutHotkeys); onHotkeysChanged?() }
    }

    var systemActionHotkeys: [String: HotkeyCombo] {
        didSet { saveCodable(systemActionHotkeys, forKey: Keys.systemActionHotkeys); onHotkeysChanged?() }
    }

    var keepAwakeAllowsDisplaySleep: Bool {
        didSet {
            defaults.set(keepAwakeAllowsDisplaySleep, forKey: Keys.keepAwakeAllowsDisplaySleep)
            onKeepAwakeSettingChanged?()
        }
    }

    var showKeepAwakeInMenuBar: Bool {
        didSet {
            defaults.set(showKeepAwakeInMenuBar, forKey: Keys.showKeepAwakeInMenuBar)
            onKeepAwakeSettingChanged?()
        }
    }

    var windowCenterWidthPercent: Int {
        didSet { defaults.set(windowCenterWidthPercent, forKey: Keys.windowCenterWidthPercent) }
    }

    var windowCenterHeightPercent: Int {
        didSet { defaults.set(windowCenterHeightPercent, forKey: Keys.windowCenterHeightPercent) }
    }

    var windowCycleHalves: Bool {
        didSet { defaults.set(windowCycleHalves, forKey: Keys.windowCycleHalves) }
    }

    var appSearchPaths: [String] {
        didSet {
            defaults.set(appSearchPaths, forKey: Keys.appSearchPaths)
            onAppSearchPathsChanged?(appSearchPaths)
        }
    }

    var generatorOptions: GeneratorOptions {
        didSet { saveCodable(generatorOptions, forKey: Keys.generatorOptions) }
    }

    var clipboardRetentionDays: Int {
        didSet { defaults.set(clipboardRetentionDays, forKey: Keys.clipboardRetentionDays) }
    }

    var autoPasteOnSelect: Bool {
        didSet { defaults.set(autoPasteOnSelect, forKey: Keys.autoPasteOnSelect) }
    }

    var displayPreference: DisplayPreference {
        didSet { defaults.set(displayPreference.rawValue, forKey: Keys.displayPreference) }
    }

    var topCommandsMode: TopCommandsMode {
        didSet { defaults.set(topCommandsMode.rawValue, forKey: Keys.topCommandsMode) }
    }

    var topCommandsLimit: TopCommandsLimit {
        didSet { defaults.set(topCommandsLimit.rawValue, forKey: Keys.topCommandsLimit) }
    }

    var favoriteCommandIDs: [String] {
        didSet { defaults.set(favoriteCommandIDs, forKey: Keys.favoriteCommandIDs) }
    }

    /// Per-command usage statistics (`count` + `lastUsed`) used to populate the Recent section.
    /// Excluded from `SettingsSnapshot` so exported configs stay machine-independent.
    var recentCommandUsage: [String: RecentCommandUsage] {
        didSet { saveCodable(recentCommandUsage, forKey: Keys.recentCommandUsage) }
    }

    var onHotkeysChanged: (() -> Void)?
    var onDisabledCommandsChanged: (() -> Void)?
    var onAppSearchPathsChanged: (([String]) -> Void)?
    var onFileConfigChanged: (([String], [String]) -> Void)?
    var onScriptsDirectoryChanged: ((String) -> Void)?
    var onTimerDisplayChanged: (() -> Void)?
    var onCalendarDisplayChanged: (() -> Void)?
    var onMailDisplayChanged: (() -> Void)?
    var onWeatherDisplayChanged: (() -> Void)?
    var onRemindersDisplayChanged: (() -> Void)?
    var onKeepAwakeSettingChanged: (() -> Void)?

    static let defaultTimerPresets: [String] = ["30m", "1h", "1h 30m"]
    static let defaultFileExclusions: [String] = [
        // VCS & macOS
        ".git",
        ".DS_Store",
        ".Spotlight-V100",
        ".Trashes",
        "._*",
        // IDEs & Editors
        ".idea",
        ".vscode",
        "*.swp",
        "*.swo",
        // Build, Cache & Logs
        "build",
        "dist",
        "bin",
        "target",
        "coverage",
        "tmp",
        ".cache",
        "*.log",
        // JS / TS / Testing
        "node_modules",
        ".next",
        ".nuxt",
        ".eslintcache",
        "playwright-report",
        "test-results",
        // Swift / Apple / Flutter / Dart
        ".build",
        "DerivedData",
        "Pods",
        ".dart_tool",
        // Python / Go / Terraform
        ".venv",
        "venv",
        "__pycache__",
        ".pytest_cache",
        "vendor",
        ".terraform",
    ]

    static var defaultFileSearchPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            home.appendingPathComponent("Documents").path,
            home.appendingPathComponent("Downloads").path,
            home.appendingPathComponent("Desktop").path,
            home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs").path,
        ]
    }

    static var defaultAppSearchPaths: [String] {
        [
            "/Applications",
            "/System/Applications",
            "/System/Applications/Utilities",
            "/System/Library/CoreServices/Applications",
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path,
        ]
    }

    private enum Keys {
        static let hotkey = "cmdbar.hotkey"
        static let appsHotkey = "cmdbar.appsHotkey"
        static let calendarHotkey = "cmdbar.calendarHotkey"
        static let contactsHotkey = "cmdbar.contactsHotkey"
        static let calendarRange = "cmdbar.calendarRange"
        static let showCalendarInMenuBar = "cmdbar.showCalendarInMenuBar"
        static let remindersHotkey = "cmdbar.remindersHotkey"
        static let mailHotkey = "cmdbar.mailHotkey"
        static let mailFilter = "cmdbar.mailFilter"
        static let showMailInMenuBar = "cmdbar.showMailInMenuBar"
        static let mapsHotkey = "cmdbar.mapsHotkey"
        static let mapsDefaultView = "cmdbar.mapsDefaultView"
        static let mapsDefaultTransport = "cmdbar.mapsDefaultTransport"
        static let menuBarHotkey = "cmdbar.menuBarHotkey"
        static let musicHotkey = "cmdbar.musicHotkey"
        static let musicFilter = "cmdbar.musicFilter"
        static let notesHotkey = "cmdbar.notesHotkey"
        static let podcastsHotkey = "cmdbar.podcastsHotkey"
        static let podcastsFilter = "cmdbar.podcastsFilter"
        static let remindersFilter = "cmdbar.remindersFilter"
        static let showRemindersInMenuBar = "cmdbar.showRemindersInMenuBar"
        static let clipboardHotkey = "cmdbar.clipboardHotkey"
        static let developerToolsHotkey = "cmdbar.developerToolsHotkey"
        static let windowSwitcherHotkey = "cmdbar.windowSwitcherHotkey"
        static let safariTabsHotkey = "cmdbar.safariTabsHotkey"
        static let safariBookmarksHotkey = "cmdbar.safariBookmarksHotkey"
        static let safariReadingListHotkey = "cmdbar.safariReadingListHotkey"
        static let safariHistoryHotkey = "cmdbar.safariHistoryHotkey"
        static let systemHotkey = "cmdbar.systemHotkey"
        static let audioOutputHotkey = "cmdbar.audioOutputHotkey"
        static let audioInputHotkey = "cmdbar.audioInputHotkey"
        static let timerHotkey = "cmdbar.timerHotkey"
        static let translatorHotkey = "cmdbar.translatorHotkey"
        static let translatorDefaultTargetLanguage = "cmdbar.translatorDefaultTargetLanguage"
        static let translatorFallbackTargetLanguage = "cmdbar.translatorFallbackTargetLanguage"
        static let translatorQuickSwitchLanguages = "cmdbar.translatorQuickSwitchLanguages"
        static let translatorAutoFillSelectedText = "cmdbar.translatorAutoFillSelectedText"
        static let developerToolsAutoFillSelectedText = "cmdbar.developerToolsAutoFillSelectedText"
        static let dictationHotkey = "cmdbar.dictationHotkey"
        static let dictationMicrophoneUID = "cmdbar.dictationMicrophoneUID"
        static let dictationDefaultLanguage = "cmdbar.dictationDefaultLanguage"
        static let dictationQuickSwitchLanguages = "cmdbar.dictationQuickSwitchLanguages"
        static let dictationMuteAudioWhileRecording = "cmdbar.dictationMuteAudioWhileRecording"
        static let quicklinksHotkey = "cmdbar.quicklinksHotkey"
        static let quicklinks = "cmdbar.quicklinks"
        static let disabledRootCommands = "cmdbar.disabledRootCommands"
        static let emojiHotkey = "cmdbar.emojiHotkey"
        static let emojiSkinTone = "cmdbar.emojiSkinTone"
        static let emojiUsage = "cmdbar.emojiUsage"
        static let legacyRecentEmojis = "cmdbar.recentEmojis"
        static let filesHotkey = "cmdbar.filesHotkey"
        static let scriptsHotkey = "cmdbar.scriptsHotkey"
        static let stocksHotkey = "cmdbar.stocksHotkey"
        static let stockWatchlist = "cmdbar.stockWatchlist"
        static let weatherHotkey = "cmdbar.weatherHotkey"
        static let weatherUnits = "cmdbar.weatherUnits"
        static let weatherLocations = "cmdbar.weatherLocations"
        static let showWeatherInMenuBar = "cmdbar.showWeatherInMenuBar"
        static let scriptsDirectoryPath = "cmdbar.scriptsDirectoryPath"
        static let scriptSourceHotkeys = "cmdbar.scriptSourceHotkeys"
        static let fileSearchPaths = "cmdbar.fileSearchPaths"
        static let fileExclusions = "cmdbar.fileExclusions"
        static let showTimerInMenuBar = "cmdbar.showTimerInMenuBar"
        static let timerPresets = "cmdbar.timerPresets"
        static let windowLayoutHotkeys = "cmdbar.windowLayoutHotkeys"
        static let systemActionHotkeys = "cmdbar.systemActionHotkeys"
        static let keepAwakeAllowsDisplaySleep = "cmdbar.keepAwakeAllowsDisplaySleep"
        static let showKeepAwakeInMenuBar = "cmdbar.showKeepAwakeInMenuBar"
        static let windowCenterWidthPercent = "cmdbar.windowCenterWidthPercent"
        static let windowCenterHeightPercent = "cmdbar.windowCenterHeightPercent"
        static let windowCycleHalves = "cmdbar.windowCycleHalves"
        static let appSearchPaths = "cmdbar.appSearchPaths"
        static let generatorOptions = "cmdbar.generatorOptions"
        static let clipboardRetentionDays = "cmdbar.clipboardRetentionDays"
        static let autoPasteOnSelect = "cmdbar.autoPasteOnSelect"
        static let displayPreference = "cmdbar.displayPreference"
        static let topCommandsMode = "cmdbar.topCommandsMode"
        static let topCommandsLimit = "cmdbar.topCommandsLimit"
        static let favoriteCommandIDs = "cmdbar.favoriteCommandIDs"
        static let recentCommandUsage = "cmdbar.recentCommandUsage"
        static let aiNewChatHotkey = "cmdbar.aiNewChatHotkey"
        static let aiHistoryHotkey = "cmdbar.aiHistoryHotkey"
        static let aiConnections = "cmdbar.aiConnections"
        static let mcpServers = "cmdbar.mcpServers"
        static let aiEnabledBuiltInTools = "cmdbar.aiEnabledBuiltInTools"
        static let aiAllowBuiltInToolWrites = "cmdbar.aiAllowBuiltInToolWrites"
        static let aiDefaultModel = "cmdbar.aiDefaultModel"
        static let aiQuickActionsModel = "cmdbar.aiQuickActionsModel"
        static let aiQuickActions = "cmdbar.aiQuickActions"
        static let aiSystemPrompt = "cmdbar.aiSystemPrompt"
        static let aiSearchFallback = "cmdbar.aiSearchFallback"
        static let aiHistoryRetention = "cmdbar.aiHistoryRetention"
        static let aiAutoSpeak = "cmdbar.aiAutoSpeak"
        static let aiSpeechVoiceIdentifier = "cmdbar.aiSpeechVoiceIdentifier"
        static let aiSpeechRate = "cmdbar.aiSpeechRate"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.hotkey) ?? .defaultHotkey
        self.aiNewChatHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.aiNewChatHotkey)
        self.aiHistoryHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.aiHistoryHotkey)
        self.aiConnections = Self.loadCodable([AIConnection].self, from: defaults, forKey: Keys.aiConnections) ?? []
        self.mcpServers = Self.loadCodable([MCPServerConfig].self, from: defaults, forKey: Keys.mcpServers) ?? []
        let savedBuiltInTools = defaults.stringArray(forKey: Keys.aiEnabledBuiltInTools) ?? []
        self.aiEnabledBuiltInTools = Set(savedBuiltInTools)
        self.aiAllowBuiltInToolWrites = defaults.bool(forKey: Keys.aiAllowBuiltInToolWrites)
        self.aiDefaultModel = Self.loadCodable(AIModelSelection.self, from: defaults, forKey: Keys.aiDefaultModel) ?? .appleIntelligence
        self.aiQuickActionsModel = Self.loadCodable(AIModelSelection.self, from: defaults, forKey: Keys.aiQuickActionsModel) ?? .appleIntelligence
        self.aiQuickActions = Self.loadCodable([AIQuickAction].self, from: defaults, forKey: Keys.aiQuickActions) ?? AIQuickAction.defaultActions
        self.aiSystemPrompt = defaults.string(forKey: Keys.aiSystemPrompt) ?? ""
        if defaults.object(forKey: Keys.aiSearchFallback) != nil {
            self.aiSearchFallback = defaults.bool(forKey: Keys.aiSearchFallback)
        } else {
            self.aiSearchFallback = true
        }
        if defaults.object(forKey: Keys.aiHistoryRetention) != nil,
           let retention = AIHistoryRetention(rawValue: defaults.integer(forKey: Keys.aiHistoryRetention)) {
            self.aiHistoryRetention = retention
        } else {
            self.aiHistoryRetention = .thirtyDays
        }
        self.aiAutoSpeak = defaults.string(forKey: Keys.aiAutoSpeak).flatMap(AIAutoSpeakMode.init(rawValue:)) ?? .off
        self.aiSpeechVoiceIdentifier = defaults.string(forKey: Keys.aiSpeechVoiceIdentifier) ?? ""
        self.aiSpeechRate = defaults.string(forKey: Keys.aiSpeechRate).flatMap(AISpeechRate.init(rawValue:)) ?? .normal
        self.appsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.appsHotkey)
        self.calendarHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.calendarHotkey)
        self.contactsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.contactsHotkey)
        self.calendarRange = defaults.string(forKey: Keys.calendarRange).flatMap(CalendarRange.init(rawValue:)) ?? .next7Days
        self.showCalendarInMenuBar = defaults.object(forKey: Keys.showCalendarInMenuBar) as? Bool ?? false
        self.remindersHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.remindersHotkey)
        self.mailHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.mailHotkey)
        self.mailFilter = defaults.string(forKey: Keys.mailFilter).flatMap(MailFilter.init(rawValue:)) ?? .inbox
        self.showMailInMenuBar = defaults.object(forKey: Keys.showMailInMenuBar) as? Bool ?? false
        self.mapsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.mapsHotkey)
        self.mapsDefaultView = defaults.string(forKey: Keys.mapsDefaultView).flatMap(MapsViewMode.init(rawValue:)) ?? .places
        self.mapsDefaultTransport = defaults.string(forKey: Keys.mapsDefaultTransport).flatMap(MapsTransportMode.init(rawValue:)) ?? .driving
        self.menuBarHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.menuBarHotkey)
        self.musicHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.musicHotkey)
        self.musicFilter = defaults.string(forKey: Keys.musicFilter).flatMap(MusicFilter.init(rawValue:)) ?? .playlists
        self.notesHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.notesHotkey)
        self.podcastsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.podcastsHotkey)
        self.podcastsFilter = defaults.string(forKey: Keys.podcastsFilter).flatMap(PodcastsFilter.init(rawValue:)) ?? .shows
        self.remindersFilter = defaults.string(forKey: Keys.remindersFilter).flatMap(ReminderFilter.init(rawValue:)) ?? .all
        self.showRemindersInMenuBar = defaults.object(forKey: Keys.showRemindersInMenuBar) as? Bool ?? false
        self.clipboardHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.clipboardHotkey)
        self.developerToolsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.developerToolsHotkey)
        self.windowSwitcherHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.windowSwitcherHotkey)
        self.safariTabsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.safariTabsHotkey)
        self.safariBookmarksHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.safariBookmarksHotkey)
        self.safariReadingListHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.safariReadingListHotkey)
        self.safariHistoryHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.safariHistoryHotkey)
        self.systemHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.systemHotkey)
        self.audioOutputHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.audioOutputHotkey)
        self.audioInputHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.audioInputHotkey)
        self.timerHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.timerHotkey)
        self.translatorHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.translatorHotkey)
        let defaultTarget = defaults.string(forKey: Keys.translatorDefaultTargetLanguage) ?? "en"
        self.translatorDefaultTargetLanguage = defaultTarget
        let fallbackTarget: String
        if let storedFallback = defaults.string(forKey: Keys.translatorFallbackTargetLanguage), !storedFallback.isEmpty {
            fallbackTarget = storedFallback
        } else {
            let preferredNonEnglish = Locale.preferredLanguages
                .map { TranslatorLanguage(identifier: $0) }
                .first { !TranslatorLanguage.isSameLanguage($0, .english) }
            fallbackTarget = preferredNonEnglish?.identifier ?? "de"
        }
        self.translatorFallbackTargetLanguage = fallbackTarget
        if let storedQuickSwitch = defaults.stringArray(forKey: Keys.translatorQuickSwitchLanguages), !storedQuickSwitch.isEmpty {
            self.translatorQuickSwitchLanguages = storedQuickSwitch
        } else {
            var initial = [defaultTarget]
            if fallbackTarget != defaultTarget {
                initial.append(fallbackTarget)
            }
            self.translatorQuickSwitchLanguages = initial
        }
        if defaults.object(forKey: Keys.translatorAutoFillSelectedText) != nil {
            self.translatorAutoFillSelectedText = defaults.bool(forKey: Keys.translatorAutoFillSelectedText)
        } else {
            self.translatorAutoFillSelectedText = true
        }
        if defaults.object(forKey: Keys.developerToolsAutoFillSelectedText) != nil {
            self.developerToolsAutoFillSelectedText = defaults.bool(forKey: Keys.developerToolsAutoFillSelectedText)
        } else {
            self.developerToolsAutoFillSelectedText = true
        }
        self.dictationHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.dictationHotkey)
        self.dictationMicrophoneUID = defaults.string(forKey: Keys.dictationMicrophoneUID) ?? ""
        let defaultDictationLang: String
        if let storedDictationLang = defaults.string(forKey: Keys.dictationDefaultLanguage), !storedDictationLang.isEmpty {
            defaultDictationLang = storedDictationLang
        } else {
            defaultDictationLang = DictationLanguage.defaultLocaleIdentifier(from: DictationLanguage.fallbackList)
        }
        self.dictationDefaultLanguage = defaultDictationLang
        if let storedDictationQuickSwitch = defaults.stringArray(forKey: Keys.dictationQuickSwitchLanguages),
           !storedDictationQuickSwitch.isEmpty
        {
            self.dictationQuickSwitchLanguages = storedDictationQuickSwitch
        } else {
            self.dictationQuickSwitchLanguages = [defaultDictationLang]
        }
        if defaults.object(forKey: Keys.dictationMuteAudioWhileRecording) != nil {
            self.dictationMuteAudioWhileRecording = defaults.bool(forKey: Keys.dictationMuteAudioWhileRecording)
        } else {
            self.dictationMuteAudioWhileRecording = true
        }
        self.quicklinksHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.quicklinksHotkey)
        self.quicklinks = Self.loadCodable([Quicklink].self, from: defaults, forKey: Keys.quicklinks) ?? Quicklinks.defaultQuicklinks
        self.disabledRootCommands = Set(defaults.stringArray(forKey: Keys.disabledRootCommands) ?? [])
        self.emojiHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.emojiHotkey)
        self.emojiSkinTone = defaults.string(forKey: Keys.emojiSkinTone).flatMap(EmojiSkinTone.init(rawValue:)) ?? .none
        if let storedUsage = Self.loadCodable([String: EmojiUsage].self, from: defaults, forKey: Keys.emojiUsage) {
            self.emojiUsage = storedUsage
        } else if let legacy = defaults.stringArray(forKey: Keys.legacyRecentEmojis), !legacy.isEmpty {
            let now = Date().timeIntervalSince1970
            var migrated: [String: EmojiUsage] = [:]
            for (idx, id) in legacy.enumerated() {
                migrated[id] = EmojiUsage(count: 1, lastUsed: now - Double(idx))
            }
            self.emojiUsage = migrated
        } else {
            self.emojiUsage = [:]
        }
        self.filesHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.filesHotkey)
        self.scriptsHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.scriptsHotkey)
        self.stocksHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.stocksHotkey)
        self.stockWatchlist = Self.loadCodable([StockWatchlistItem].self, from: defaults, forKey: Keys.stockWatchlist) ?? StockWatchlistItem.defaultWatchlist
        self.weatherHotkey = Self.loadCodable(HotkeyCombo.self, from: defaults, forKey: Keys.weatherHotkey)
        self.weatherUnits = defaults.string(forKey: Keys.weatherUnits).flatMap(WeatherUnits.init(rawValue:)) ?? .system
        self.weatherLocations = Self.loadCodable([WeatherSavedLocation].self, from: defaults, forKey: Keys.weatherLocations) ?? []
        self.showWeatherInMenuBar = defaults.object(forKey: Keys.showWeatherInMenuBar) as? Bool ?? false
        self.scriptsDirectoryPath = defaults.string(forKey: Keys.scriptsDirectoryPath) ?? Scripts.defaultDirectoryPath
        self.scriptSourceHotkeys = Self.loadCodable([String: HotkeyCombo].self, from: defaults, forKey: Keys.scriptSourceHotkeys) ?? [:]
        self.fileSearchPaths = defaults.stringArray(forKey: Keys.fileSearchPaths) ?? Self.defaultFileSearchPaths
        self.fileExclusions = defaults.stringArray(forKey: Keys.fileExclusions) ?? Self.defaultFileExclusions
        if defaults.object(forKey: Keys.showTimerInMenuBar) != nil {
            self.showTimerInMenuBar = defaults.bool(forKey: Keys.showTimerInMenuBar)
        } else {
            self.showTimerInMenuBar = true
        }
        self.timerPresets = defaults.stringArray(forKey: Keys.timerPresets) ?? Self.defaultTimerPresets
        self.windowLayoutHotkeys = Self.loadCodable([String: HotkeyCombo].self, from: defaults, forKey: Keys.windowLayoutHotkeys) ?? [:]
        self.systemActionHotkeys = Self.loadCodable([String: HotkeyCombo].self, from: defaults, forKey: Keys.systemActionHotkeys) ?? [:]
        self.keepAwakeAllowsDisplaySleep = defaults.bool(forKey: Keys.keepAwakeAllowsDisplaySleep)
        if defaults.object(forKey: Keys.showKeepAwakeInMenuBar) != nil {
            self.showKeepAwakeInMenuBar = defaults.bool(forKey: Keys.showKeepAwakeInMenuBar)
        } else {
            self.showKeepAwakeInMenuBar = true
        }

        let storedCenterW = defaults.integer(forKey: Keys.windowCenterWidthPercent)
        self.windowCenterWidthPercent = (30...95).contains(storedCenterW) ? storedCenterW : 75

        let storedCenterH = defaults.integer(forKey: Keys.windowCenterHeightPercent)
        self.windowCenterHeightPercent = (30...95).contains(storedCenterH) ? storedCenterH : 75

        if defaults.object(forKey: Keys.windowCycleHalves) != nil {
            self.windowCycleHalves = defaults.bool(forKey: Keys.windowCycleHalves)
        } else {
            self.windowCycleHalves = true
        }

        self.appSearchPaths = defaults.stringArray(forKey: Keys.appSearchPaths) ?? Self.defaultAppSearchPaths
        self.generatorOptions = Self.loadCodable(GeneratorOptions.self, from: defaults, forKey: Keys.generatorOptions) ?? GeneratorOptions()

        let storedRetention = defaults.integer(forKey: Keys.clipboardRetentionDays)
        self.clipboardRetentionDays = storedRetention > 0 ? storedRetention : 30

        if defaults.object(forKey: Keys.autoPasteOnSelect) != nil {
            self.autoPasteOnSelect = defaults.bool(forKey: Keys.autoPasteOnSelect)
        } else {
            self.autoPasteOnSelect = true
        }

        self.displayPreference = defaults.string(forKey: Keys.displayPreference)
            .flatMap(DisplayPreference.init(rawValue:)) ?? .primary

        self.topCommandsMode = defaults.string(forKey: Keys.topCommandsMode)
            .flatMap(TopCommandsMode.init(rawValue:)) ?? .recent

        if defaults.object(forKey: Keys.topCommandsLimit) != nil {
            self.topCommandsLimit = TopCommandsLimit(
                rawValue: defaults.integer(forKey: Keys.topCommandsLimit)
            ) ?? .five
        } else {
            self.topCommandsLimit = .five
        }

        self.favoriteCommandIDs = defaults.stringArray(forKey: Keys.favoriteCommandIDs) ?? []

        self.recentCommandUsage = Self.loadCodable(
            [String: RecentCommandUsage].self,
            from: defaults,
            forKey: Keys.recentCommandUsage
        ) ?? [:]
    }

    func isFavoriteCommand(_ id: String) -> Bool {
        favoriteCommandIDs.contains(id)
    }

    @discardableResult
    func toggleFavoriteCommand(_ id: String) -> Bool {
        if let idx = favoriteCommandIDs.firstIndex(of: id) {
            favoriteCommandIDs.remove(at: idx)
            return false
        }
        favoriteCommandIDs.append(id)
        return true
    }

    func removeFavoriteCommand(_ id: String) {
        favoriteCommandIDs.removeAll { $0 == id }
    }

    func moveFavoriteCommand(at index: Int, delta: Int) {
        let target = index + delta
        guard favoriteCommandIDs.indices.contains(index),
              favoriteCommandIDs.indices.contains(target)
        else { return }
        favoriteCommandIDs.swapAt(index, target)
    }

    func recordRecentCommand(_ id: String, now: TimeInterval = Date().timeIntervalSince1970) {
        guard topCommandsMode != .off else { return }
        var updated = recentCommandUsage
        if var existing = updated[id] {
            existing.count += 1
            existing.lastUsed = now
            updated[id] = existing
        } else {
            updated[id] = RecentCommandUsage(count: 1, lastUsed: now)
        }
        if updated.count > 128 {
            let keep = updated
                .sorted { lhs, rhs in
                    let lScore = lhs.value.frecencyScore(now: now)
                    let rScore = rhs.value.frecencyScore(now: now)
                    if lScore != rScore { return lScore > rScore }
                    if lhs.value.lastUsed != rhs.value.lastUsed {
                        return lhs.value.lastUsed > rhs.value.lastUsed
                    }
                    if lhs.value.count != rhs.value.count {
                        return lhs.value.count > rhs.value.count
                    }
                    return lhs.key < rhs.key
                }
                .prefix(128)
            updated = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
        recentCommandUsage = updated
    }

    func removeRecentCommand(_ id: String) {
        guard recentCommandUsage[id] != nil else { return }
        var updated = recentCommandUsage
        updated.removeValue(forKey: id)
        recentCommandUsage = updated
    }

    func clearRecentCommands() {
        recentCommandUsage = [:]
    }

    func rankedRecentCommandIDs(
        mode: TopCommandsMode? = nil,
        now: TimeInterval = Date().timeIntervalSince1970
    ) -> [String] {
        let effectiveMode = mode ?? topCommandsMode
        switch effectiveMode {
        case .off:
            return []
        case .recent:
            return recentCommandUsage
                .sorted { lhs, rhs in
                    if lhs.value.lastUsed != rhs.value.lastUsed {
                        return lhs.value.lastUsed > rhs.value.lastUsed
                    }
                    if lhs.value.count != rhs.value.count {
                        return lhs.value.count > rhs.value.count
                    }
                    return lhs.key < rhs.key
                }
                .map(\.key)
        case .mostUsed:
            return recentCommandUsage
                .sorted { lhs, rhs in
                    if lhs.value.count != rhs.value.count {
                        return lhs.value.count > rhs.value.count
                    }
                    if lhs.value.lastUsed != rhs.value.lastUsed {
                        return lhs.value.lastUsed > rhs.value.lastUsed
                    }
                    return lhs.key < rhs.key
                }
                .map(\.key)
        case .suggested:
            return recentCommandUsage
                .sorted { lhs, rhs in
                    let lScore = lhs.value.frecencyScore(now: now)
                    let rScore = rhs.value.frecencyScore(now: now)
                    if lScore != rScore { return lScore > rScore }
                    if lhs.value.lastUsed != rhs.value.lastUsed {
                        return lhs.value.lastUsed > rhs.value.lastUsed
                    }
                    if lhs.value.count != rhs.value.count {
                        return lhs.value.count > rhs.value.count
                    }
                    return lhs.key < rhs.key
                }
                .map(\.key)
        }
    }

    func recordEmojiUsage(_ id: String, now: TimeInterval = Date().timeIntervalSince1970) {
        var updated = emojiUsage
        if var existing = updated[id] {
            existing.count += 1
            existing.lastUsed = now
            updated[id] = existing
        } else {
            updated[id] = EmojiUsage(count: 1, lastUsed: now)
        }
        if updated.count > 64 {
            let keep = updated
                .sorted { $0.value.frecencyScore(now: now) > $1.value.frecencyScore(now: now) }
                .prefix(64)
            updated = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
        emojiUsage = updated
    }

    func isBuiltInAIToolEnabled(_ feature: AIBuiltInToolFeature) -> Bool {
        aiEnabledBuiltInTools.contains(feature.rawValue)
    }

    func setBuiltInAITool(_ feature: AIBuiltInToolFeature, enabled: Bool) {
        if enabled {
            aiEnabledBuiltInTools.insert(feature.rawValue)
        } else {
            aiEnabledBuiltInTools.remove(feature.rawValue)
        }
    }

    func clearEmojiUsage() {
        emojiUsage = [:]
        defaults.removeObject(forKey: Keys.legacyRecentEmojis)
    }

    // MARK: - Export & Import

    func makeSnapshot() -> SettingsSnapshot {
        SettingsSnapshot(
            hotkey: hotkey,
            aiNewChatHotkey: aiNewChatHotkey,
            aiHistoryHotkey: aiHistoryHotkey,
            appsHotkey: appsHotkey,
            calendarHotkey: calendarHotkey,
            contactsHotkey: contactsHotkey,
            mailHotkey: mailHotkey,
            mapsHotkey: mapsHotkey,
            menuBarHotkey: menuBarHotkey,
            musicHotkey: musicHotkey,
            notesHotkey: notesHotkey,
            podcastsHotkey: podcastsHotkey,
            remindersHotkey: remindersHotkey,
            clipboardHotkey: clipboardHotkey,
            developerToolsHotkey: developerToolsHotkey,
            windowSwitcherHotkey: windowSwitcherHotkey,
            safariTabsHotkey: safariTabsHotkey,
            safariBookmarksHotkey: safariBookmarksHotkey,
            safariReadingListHotkey: safariReadingListHotkey,
            safariHistoryHotkey: safariHistoryHotkey,
            systemHotkey: systemHotkey,
            audioOutputHotkey: audioOutputHotkey,
            audioInputHotkey: audioInputHotkey,
            timerHotkey: timerHotkey,
            translatorHotkey: translatorHotkey,
            dictationHotkey: dictationHotkey,
            quicklinksHotkey: quicklinksHotkey,
            emojiHotkey: emojiHotkey,
            filesHotkey: filesHotkey,
            scriptsHotkey: scriptsHotkey,
            stocksHotkey: stocksHotkey,
            windowLayoutHotkeys: windowLayoutHotkeys,
            scriptSourceHotkeys: scriptSourceHotkeys,
            systemActionHotkeys: systemActionHotkeys,
            keepAwakeAllowsDisplaySleep: keepAwakeAllowsDisplaySleep,
            showKeepAwakeInMenuBar: showKeepAwakeInMenuBar,
            windowCenterWidthPercent: windowCenterWidthPercent,
            windowCenterHeightPercent: windowCenterHeightPercent,
            windowCycleHalves: windowCycleHalves,
            appSearchPaths: appSearchPaths.map(Self.abbreviateHomePath),
            fileSearchPaths: fileSearchPaths.map(Self.abbreviateHomePath),
            fileExclusions: fileExclusions,
            scriptsDirectoryPath: Self.abbreviateHomePath(scriptsDirectoryPath),
            generatorOptions: generatorOptions,
            clipboardRetentionDays: clipboardRetentionDays,
            showTimerInMenuBar: showTimerInMenuBar,
            showCalendarInMenuBar: showCalendarInMenuBar,
            showMailInMenuBar: showMailInMenuBar,
            showRemindersInMenuBar: showRemindersInMenuBar,
            timerPresets: timerPresets,
            emojiSkinTone: emojiSkinTone,
            autoPasteOnSelect: autoPasteOnSelect,
            displayPreference: displayPreference,
            topCommandsMode: topCommandsMode,
            topCommandsLimit: topCommandsLimit,
            favoriteCommandIDs: favoriteCommandIDs,
            quicklinks: quicklinks,
            calendarRange: calendarRange,
            mailFilter: mailFilter,
            mapsDefaultView: mapsDefaultView,
            mapsDefaultTransport: mapsDefaultTransport,
            musicFilter: musicFilter,
            podcastsFilter: podcastsFilter,
            remindersFilter: remindersFilter,
            translatorDefaultTargetLanguage: translatorDefaultTargetLanguage,
            translatorFallbackTargetLanguage: translatorFallbackTargetLanguage,
            translatorQuickSwitchLanguages: translatorQuickSwitchLanguages,
            translatorAutoFillSelectedText: translatorAutoFillSelectedText,
            developerToolsAutoFillSelectedText: developerToolsAutoFillSelectedText,
            dictationMicrophoneUID: dictationMicrophoneUID,
            dictationDefaultLanguage: dictationDefaultLanguage,
            dictationQuickSwitchLanguages: dictationQuickSwitchLanguages,
            dictationMuteAudioWhileRecording: dictationMuteAudioWhileRecording,
            stockWatchlist: stockWatchlist,
            weatherHotkey: weatherHotkey,
            weatherUnits: weatherUnits,
            weatherLocations: weatherLocations,
            showWeatherInMenuBar: showWeatherInMenuBar,
            aiSearchFallback: aiSearchFallback,
            aiHistoryRetention: aiHistoryRetention,
            aiAutoSpeak: aiAutoSpeak,
            aiSpeechVoiceIdentifier: aiSpeechVoiceIdentifier,
            aiSpeechRate: aiSpeechRate,
            aiEnabledBuiltInTools: aiEnabledBuiltInTools.sorted(),
            aiAllowBuiltInToolWrites: aiAllowBuiltInToolWrites,
            disabledRootCommands: disabledRootCommands.sorted()
        )
    }

    func exportSettingsData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(makeSnapshot())
    }

    func importSettingsData(_ data: Data) throws {
        let snapshot = try JSONDecoder().decode(SettingsSnapshot.self, from: data)
        applySnapshot(snapshot)
    }

    func applySnapshot(_ snapshot: SettingsSnapshot) {
        if let v = snapshot.hotkey { hotkey = v }
        aiNewChatHotkey = snapshot.aiNewChatHotkey
        aiHistoryHotkey = snapshot.aiHistoryHotkey
        appsHotkey = snapshot.appsHotkey
        calendarHotkey = snapshot.calendarHotkey
        contactsHotkey = snapshot.contactsHotkey
        mailHotkey = snapshot.mailHotkey
        mapsHotkey = snapshot.mapsHotkey
        menuBarHotkey = snapshot.menuBarHotkey
        musicHotkey = snapshot.musicHotkey
        notesHotkey = snapshot.notesHotkey
        podcastsHotkey = snapshot.podcastsHotkey
        remindersHotkey = snapshot.remindersHotkey
        clipboardHotkey = snapshot.clipboardHotkey
        developerToolsHotkey = snapshot.developerToolsHotkey
        windowSwitcherHotkey = snapshot.windowSwitcherHotkey
        safariTabsHotkey = snapshot.safariTabsHotkey
        safariBookmarksHotkey = snapshot.safariBookmarksHotkey
        safariReadingListHotkey = snapshot.safariReadingListHotkey
        safariHistoryHotkey = snapshot.safariHistoryHotkey
        systemHotkey = snapshot.systemHotkey
        audioOutputHotkey = snapshot.audioOutputHotkey
        audioInputHotkey = snapshot.audioInputHotkey
        timerHotkey = snapshot.timerHotkey
        translatorHotkey = snapshot.translatorHotkey
        dictationHotkey = snapshot.dictationHotkey
        quicklinksHotkey = snapshot.quicklinksHotkey
        emojiHotkey = snapshot.emojiHotkey
        filesHotkey = snapshot.filesHotkey
        scriptsHotkey = snapshot.scriptsHotkey
        stocksHotkey = snapshot.stocksHotkey

        if let v = snapshot.windowLayoutHotkeys { windowLayoutHotkeys = v }
        if let v = snapshot.scriptSourceHotkeys { scriptSourceHotkeys = v }
        if let v = snapshot.systemActionHotkeys { systemActionHotkeys = v }
        if let v = snapshot.keepAwakeAllowsDisplaySleep { keepAwakeAllowsDisplaySleep = v }
        if let v = snapshot.showKeepAwakeInMenuBar { showKeepAwakeInMenuBar = v }

        if let v = snapshot.windowCenterWidthPercent, (30...95).contains(v) {
            windowCenterWidthPercent = v
        }
        if let v = snapshot.windowCenterHeightPercent, (30...95).contains(v) {
            windowCenterHeightPercent = v
        }
        if let v = snapshot.windowCycleHalves {
            windowCycleHalves = v
        }

        if let v = snapshot.appSearchPaths {
            appSearchPaths = v.map(Self.expandHomePath)
        }
        if let v = snapshot.fileSearchPaths {
            fileSearchPaths = v.map(Self.expandHomePath)
        }
        if let v = snapshot.fileExclusions {
            fileExclusions = v
        }
        if let v = snapshot.scriptsDirectoryPath, !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            scriptsDirectoryPath = Self.expandHomePath(v)
        }

        if let v = snapshot.generatorOptions { generatorOptions = v }
        if let v = snapshot.clipboardRetentionDays, v > 0 { clipboardRetentionDays = v }
        if let v = snapshot.showTimerInMenuBar { showTimerInMenuBar = v }
        if let v = snapshot.showCalendarInMenuBar { showCalendarInMenuBar = v }
        if let v = snapshot.showMailInMenuBar { showMailInMenuBar = v }
        if let v = snapshot.showRemindersInMenuBar { showRemindersInMenuBar = v }
        if let v = snapshot.timerPresets { timerPresets = v }
        if let v = snapshot.emojiSkinTone { emojiSkinTone = v }
        if let v = snapshot.autoPasteOnSelect { autoPasteOnSelect = v }
        if let v = snapshot.displayPreference { displayPreference = v }
        if let v = snapshot.topCommandsMode { topCommandsMode = v }
        if let v = snapshot.topCommandsLimit { topCommandsLimit = v }
        if let v = snapshot.favoriteCommandIDs { favoriteCommandIDs = v }
        if let v = snapshot.quicklinks { quicklinks = v }
        if let v = snapshot.calendarRange { calendarRange = v }
        if let v = snapshot.mailFilter { mailFilter = v }
        if let v = snapshot.mapsDefaultView { mapsDefaultView = v }
        if let v = snapshot.mapsDefaultTransport { mapsDefaultTransport = v }
        if let v = snapshot.musicFilter { musicFilter = v }
        if let v = snapshot.podcastsFilter { podcastsFilter = v }
        if let v = snapshot.remindersFilter { remindersFilter = v }
        if let v = snapshot.translatorDefaultTargetLanguage, !v.isEmpty {
            translatorDefaultTargetLanguage = v
        }
        if let v = snapshot.translatorFallbackTargetLanguage, !v.isEmpty {
            translatorFallbackTargetLanguage = v
        }
        if let v = snapshot.translatorQuickSwitchLanguages, !v.isEmpty {
            translatorQuickSwitchLanguages = v
        }
        if let v = snapshot.translatorAutoFillSelectedText {
            translatorAutoFillSelectedText = v
        }
        if let v = snapshot.developerToolsAutoFillSelectedText {
            developerToolsAutoFillSelectedText = v
        }
        if let v = snapshot.dictationMicrophoneUID {
            dictationMicrophoneUID = v
        }
        if let v = snapshot.dictationDefaultLanguage, !v.isEmpty {
            dictationDefaultLanguage = v
        }
        if let v = snapshot.dictationQuickSwitchLanguages, !v.isEmpty {
            dictationQuickSwitchLanguages = v
        }
        if let v = snapshot.dictationMuteAudioWhileRecording {
            dictationMuteAudioWhileRecording = v
        }
        if let v = snapshot.disabledRootCommands {
            disabledRootCommands = Set(v.filter { $0 != RootCommand.settings.rawValue })
        }
        if let v = snapshot.stockWatchlist {
            stockWatchlist = v
        }
        weatherHotkey = snapshot.weatherHotkey
        if let v = snapshot.weatherUnits {
            weatherUnits = v
        }
        if let v = snapshot.weatherLocations {
            weatherLocations = v
        }
        if let v = snapshot.showWeatherInMenuBar {
            showWeatherInMenuBar = v
        }
        if let v = snapshot.aiSearchFallback {
            aiSearchFallback = v
        }
        if let v = snapshot.aiHistoryRetention {
            aiHistoryRetention = v
        }
        if let v = snapshot.aiAutoSpeak {
            aiAutoSpeak = v
        }
        if let v = snapshot.aiSpeechVoiceIdentifier {
            aiSpeechVoiceIdentifier = v
        }
        if let v = snapshot.aiSpeechRate {
            aiSpeechRate = v
        }
        if let v = snapshot.aiEnabledBuiltInTools {
            let validIDs = Set(AIBuiltInToolFeature.allCases.map(\.rawValue))
            aiEnabledBuiltInTools = Set(v.filter { validIDs.contains($0) })
        }
        if let v = snapshot.aiAllowBuiltInToolWrites {
            aiAllowBuiltInToolWrites = v
        }
    }

    nonisolated static func abbreviateHomePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home {
            return "~"
        }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    nonisolated static func expandHomePath(_ path: String) -> String {
        (path as NSString).expandingTildeInPath
    }

    private func saveCodable<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func saveOptionalCodable<T: Encodable>(_ value: T?, forKey key: String) {
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    private static func loadCodable<T: Decodable>(_ type: T.Type, from defaults: UserDefaults, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
