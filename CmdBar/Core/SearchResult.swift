import AppKit
import Foundation

enum RootCommand: String, CaseIterable, Identifiable {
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
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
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
        case .settings: return "Settings"
        }
    }

    var subtitle: String {
        switch self {
        case .ai: return "Chat with AI, run quick actions on text, and browse history"
        case .apps: return "Browse and launch installed applications"
        case .calendar: return "View upcoming events and create new events"
        case .contacts: return "Search contacts and copy or open their details"
        case .developerTools: return "Generate random values, encode/decode text, and compute hashes"
        case .files: return "Fuzzy search files and folders"
        case .mail: return "Search Apple Mail, triage messages, and compose drafts"
        case .maps: return "Search places and calculate directions and travel times"
        case .menuBar: return "Search and trigger menu bar items of the active app"
        case .music: return "Browse Apple Music library and playlists and play tracks"
        case .notes: return "Search Apple Notes and create new notes"
        case .podcasts: return "Browse Apple Podcasts shows and episodes"
        case .reminders: return "View, complete, and create reminders"
        case .clipboard: return "Search copied text and files"
        case .dictation: return "Transcribe speech on-device into text"
        case .windows: return "Switch open windows and snap window layouts"
        case .safari: return "Search open Safari tabs, bookmarks, and Reading List"
        case .timer: return "Start and manage countdown timers"
        case .translator: return "Translate text on-device between languages"
        case .weather: return "View current weather, hourly, and 7-day forecasts"
        case .quicklinks: return "Open URLs, folders, and parameterized search shortcuts"
        case .emoji: return "Search and copy emojis"
        case .scripts: return "Run custom scripts and browse their output"
        case .stocks: return "View watchlist quotes and search stock prices"
        case .system: return "Lock, sleep, audio devices, and macOS actions"
        case .settings: return "Configure shortcuts, permissions, and preferences"
        }
    }

    var symbolName: String {
        switch self {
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
        case .settings: return "gearshape"
        }
    }

    var searchPlaceholder: String {
        switch self {
        case .ai: return "Search AI…"
        case .apps: return "Search apps…"
        case .calendar: return "Search events…"
        case .contacts: return "Search contacts…"
        case .developerTools: return "Search developer tools…"
        case .files: return "Search files and folders…"
        case .mail: return "Search mail…"
        case .maps: return "Search places…"
        case .menuBar: return "Search menu bar items…"
        case .music: return "Search music…"
        case .notes: return "Search notes…"
        case .podcasts: return "Search podcasts…"
        case .reminders: return "Search reminders…"
        case .clipboard: return "Search clipboard…"
        case .dictation: return "Listening…"
        case .windows: return "Search window layouts…"
        case .safari: return "Search Safari…"
        case .timer: return "Duration (e.g. 5m, 1h 30m, 5m Tea)…"
        case .translator: return "Type or paste text to translate…"
        case .weather: return "Search cities…"
        case .quicklinks: return "Search quicklinks…"
        case .emoji: return "Search emojis…"
        case .scripts: return "Search scripts…"
        case .stocks: return "Search stocks…"
        case .system: return "Search system commands…"
        case .settings: return "Search settings…"
        }
    }

    var keywords: [String] {
        switch self {
        case .ai: return ["ai", "chat", "ask", "llm", "gpt", "claude", "gemini", "assistant", "rewrite", "grammar", "summarize"]
        case .apps: return ["apps", "applications", "launcher"]
        case .calendar: return ["calendar", "events", "schedule", "meetings", "agenda", "today", "tomorrow"]
        case .contacts: return ["contacts", "contact", "people", "person", "address", "addressbook", "phone", "email", "birthday"]
        case .developerTools: return [
            "developer", "dev", "dev tools", "tools",
            "generator", "generate", "random", "string", "password", "pw", "uuid", "hex", "pin", "lorem", "ipsum",
            "transform", "encode", "decode", "base64", "b64", "url", "html", "hash", "hmac", "md5", "sha1", "sha256", "sha512", "jwt",
            "qr", "qrcode", "inspector", "entropy"
        ]
        case .files: return ["files", "file", "folder", "folders", "find", "fzf", "fd", "finder", "documents", "downloads"]
        case .mail: return ["mail", "email", "emails", "inbox", "messages", "unread", "compose"]
        case .maps: return ["maps", "map", "places", "place", "directions", "route", "distance", "eta", "location", "address", "navigate"]
        case .menuBar: return ["menu", "menubar", "actions", "commands", "app"]
        case .music: return ["music", "songs", "tracks", "playlists", "albums", "artists", "itunes", "mediathek", "audio", "play"]
        case .notes: return ["notes", "note", "memo", "memos", "writing"]
        case .podcasts: return ["podcasts", "podcast", "shows", "episodes", "audio", "listen"]
        case .reminders: return ["reminders", "reminder", "tasks", "todo", "todos", "checklist"]
        case .clipboard: return ["clipboard", "clip", "history", "paste", "copy"]
        case .dictation: return ["dictation", "dictate", "speech", "voice", "transcribe", "microphone", "mic", "speak"]
        case .windows: return ["window", "windows", "win", "switcher", "layout", "tile", "snap", "resize"]
        case .safari: return ["safari", "browser", "tabs", "bookmarks", "reading", "web"]
        case .timer: return ["timer", "countdown", "alarm", "clock"]
        case .translator: return ["translate", "translator", "translation", "language", "languages"]
        case .weather: return ["weather", "forecast", "temperature", "temp", "rain", "sun", "snow", "wind", "climate", "meteo"]
        case .quicklinks: return ["quicklinks", "quicklink", "links", "link", "shortcuts", "web", "search", "url", "folder"]
        case .emoji: return ["emoji", "emojis", "smiley", "emoticon", "reaction"]
        case .scripts: return ["scripts", "script", "commands", "custom", "extensions"]
        case .stocks: return ["stocks", "stock", "shares", "share", "ticker", "quote", "quotes", "market", "etf", "crypto", "finance"]
        case .system: return ["system", "mac", "power", "audio", "volume", "media", "bluetooth", "dark", "lock", "sleep", "trash", "eject"]
        case .settings: return ["settings", "preferences", "config", "hotkey", "options"]
        }
    }

    /// Direct workspace commands that act as leaf commands themselves (rather than
    /// containers of individually recordable subcommands/launchables).
    var isLeafCommand: Bool {
        switch self {
        case .calendar, .clipboard, .contacts, .dictation, .emoji, .files, .mail, .maps, .menuBar, .music,
             .notes, .podcasts, .reminders, .stocks, .timer, .translator, .weather:
            return true
        case .ai, .apps, .developerTools, .quicklinks, .safari, .scripts, .settings,
             .system, .windows:
            return false
        }
    }
}

enum RecentCommandID {
    /// Returns a canonical, stable identifier if `kind` is an eligible leaf command
    /// for the Recent section, or `nil` if it should not be recorded.
    static func identifier(for kind: SearchResultKind) -> String? {
        switch kind {
        case .rootCommand(let command):
            return command.isLeafCommand ? "root:\(command.rawValue)" : nil
        case .aiSubcommand(let sub):
            return "ai:\(sub.rawValue)"
        case .aiQuickAction(let action):
            return "ai-action:\(action.id.uuidString)"
        case .generatorSubcommand(let sub):
            return "developer-tools:generator-\(sub.rawValue)"
        case .transformSubcommand(let sub):
            return "developer-tools:transform-\(sub.rawValue)"
        case .timestampConverterSubcommand:
            return "developer-tools:timestamp"
        case .cronParserSubcommand:
            return "developer-tools:cron"
        case .regexTesterSubcommand:
            return "developer-tools:regex"
        case .colorConverterSubcommand:
            return "developer-tools:color"
        case .caseConverterSubcommand:
            return "developer-tools:case"
        case .hashGeneratorSubcommand:
            return "developer-tools:hash"
        case .qrCodeGeneratorSubcommand:
            return "developer-tools:qrcode"
        case .stringInspectorSubcommand:
            return "developer-tools:string-inspector"
        case .safariSubcommand(let sub):
            return "safari:\(sub.rawValue)"
        case .windowSwitcher:
            return "window:switch"
        case .windowAction(let action):
            return "window-layout:\(action.rawValue)"
        case .app(let app):
            return "app:\(app.id)"
        case .scriptSource(let source):
            return "script:\(source.id)"
        case .quicklink(let link):
            return "quicklink:\(link.id.uuidString)"
        case .quicklinkResolution(let resolution):
            return "quicklink:\(resolution.quicklink.id.uuidString)"
        case .systemSubcommand(let sub):
            guard sub.confirmationPrompt == nil else { return nil }
            return "system:\(sub.rawValue)"
        case .systemSettingsPane(let pane):
            return "system-pane:\(pane.id)"
        case .updateAvailable, .aiAskFallback, .aiHistoryItem, .safariTab,
             .safariBookmark, .safariReadingListItem, .safariHistoryItem, .calculator,
             .unitConversion, .calendarEvent, .contact, .contactField, .mailMessage, .mapPlace, .menuBarItem, .musicPlaylist,
             .musicTrack, .musicAlbum, .musicArtist, .note, .podcastShow, .podcastEpisode,
             .reminder, .file, .openWindow, .clipboard, .generatorValue, .timestampValue,
             .colorValue, .caseValue, .hashValue, .startTimer, .activeTimer, .emoji, .scriptItem,
             .stockWatchlist, .stockSearchMatch, .weatherLocation, .weatherSearchMatch,
             .audioDevice, .bluetoothDevice, .bluetoothTurnOn, .startKeepAwake, .activeKeepAwake, .systemProcess, .setVolume:
            return nil
        }
    }

    /// Returns a canonical, stable identifier if `kind` can be starred as a Favorite,
    /// or `nil` if it is not eligible. Unlike Top Commands, Favorites also allow
    /// container root commands (every `RootCommand` except `.settings`).
    static func favoriteIdentifier(for kind: SearchResultKind) -> String? {
        if case .rootCommand(let command) = kind {
            return command == .settings ? nil : "root:\(command.rawValue)"
        }
        return identifier(for: kind)
    }
}

enum ResultCategory: String, CaseIterable {
    case update = "Update"
    case ai = "AI"
    case timer = "Timer"
    case calculator = "Calculator"
    case converter = "Converter"
    case developerTools = "Developer Tools"
    case app = "App"
    case calendar = "Calendar"
    case contacts = "Contacts"
    case mail = "Mail"
    case maps = "Maps"
    case menuBar = "Menu Bar"
    case music = "Music"
    case notes = "Notes"
    case podcasts = "Podcasts"
    case reminders = "Reminders"
    case file = "File"
    case openWindow = "Window"
    case windowAction = "Layout"
    case clipboard = "Clipboard"
    case safari = "Safari"
    case emoji = "Emoji"
    case script = "Script"
    case stock = "Stocks"
    case weather = "Weather"
    case system = "System"
    case quicklink = "Quicklink"
    case command = "Command"
}

struct GeneratorPreview: Identifiable, Equatable {
    let id: String
    let value: String
    let label: String
}

enum SearchResultKind {
    case updateAvailable(UpdateCheckService.AvailableUpdate)
    case rootCommand(RootCommand)
    case aiSubcommand(AISubcommand)
    case aiAskFallback(String)
    case aiQuickAction(AIQuickAction)
    case aiHistoryItem(AIConversationSummary)
    case generatorSubcommand(GeneratorSubcommand)
    case transformSubcommand(TransformSubcommand)
    case timestampConverterSubcommand
    case cronParserSubcommand
    case regexTesterSubcommand
    case colorConverterSubcommand
    case caseConverterSubcommand
    case hashGeneratorSubcommand
    case qrCodeGeneratorSubcommand
    case stringInspectorSubcommand
    case windowSwitcher
    case safariSubcommand(SafariSubcommand)
    case safariTab(SafariTab)
    case safariBookmark(SafariBookmark)
    case safariReadingListItem(SafariReadingListItem)
    case safariHistoryItem(SafariHistoryItem)
    case calculator(CalculatorResult)
    case unitConversion(UnitConversionResult)
    case app(AppItem)
    case calendarEvent(CalendarEventItem)
    case contact(ContactItem)
    case contactField(ContactFieldItem)
    case mailMessage(MailMessageItem)
    case mapPlace(MapPlace)
    case menuBarItem(MenuBarItem)
    case musicPlaylist(MusicPlaylist)
    case musicTrack(MusicTrack)
    case musicAlbum(MusicAlbum)
    case musicArtist(MusicArtist)
    case note(NoteItem)
    case podcastShow(PodcastShow)
    case podcastEpisode(PodcastEpisode)
    case reminder(ReminderItem)
    case file(FileEntry)
    case windowAction(WindowLayoutAction)
    case openWindow(OpenWindowItem)
    case clipboard(ClipboardEntry)
    case generatorValue(GeneratorPreview)
    case timestampValue(TimestampFormatItem)
    case colorValue(ColorFormatItem)
    case caseValue(CaseFormatItem)
    case hashValue(HashDigestItem)
    case startTimer(TimerDraft)
    case activeTimer(TimerItem)
    case emoji(EmojiItem, String)
    case scriptSource(ScriptSource)
    case scriptItem(ScriptItem)
    case stockWatchlist(symbol: String, name: String?, quote: StockQuote?)
    case stockSearchMatch(StockSearchMatch)
    case weatherLocation(location: WeatherSavedLocation, isCurrentLocation: Bool, forecast: WeatherForecast?)
    case weatherSearchMatch(WeatherSavedLocation)
    case systemSubcommand(SystemSubcommand)
    case systemSettingsPane(SystemSettingsPane)
    case audioDevice(AudioDevice, AudioDirection)
    case bluetoothDevice(BluetoothDeviceInfo)
    case bluetoothTurnOn
    case startKeepAwake(TimeInterval?)
    case activeKeepAwake
    case systemProcess(SystemProcessItem)
    case setVolume(Int)
    case quicklink(Quicklink)
    case quicklinkResolution(QuicklinkResolution)
}

struct SearchResult: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let category: ResultCategory
    let symbolName: String?
    let symbolColor: ScriptIconColor?
    let emojiGlyph: String?
    let badge: String?
    let appIcon: NSImage?
    let kind: SearchResultKind
    let score: Int
    let recentCommandID: String?
    let favoriteCommandID: String?

    init(
        id: String,
        title: String,
        subtitle: String,
        category: ResultCategory,
        symbolName: String?,
        symbolColor: ScriptIconColor? = nil,
        emojiGlyph: String? = nil,
        badge: String? = nil,
        appIcon: NSImage?,
        kind: SearchResultKind,
        score: Int,
        recentCommandID: String? = nil,
        favoriteCommandID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.symbolName = symbolName
        self.symbolColor = symbolColor
        self.emojiGlyph = emojiGlyph
        self.badge = badge
        self.appIcon = appIcon
        self.kind = kind
        self.score = score
        self.recentCommandID = recentCommandID
        self.favoriteCommandID = favoriteCommandID
    }

    var isDeletable: Bool {
        if recentCommandID != nil {
            return true
        }
        switch kind {
        case .clipboard, .activeTimer, .activeKeepAwake, .systemProcess, .mailMessage, .reminder, .aiHistoryItem:
            return true
        case .app(let app):
            return app.isUninstallable
        default:
            return false
        }
    }

    var supportsPreview: Bool {
        switch kind {
        case .clipboard, .file, .calendarEvent, .contact, .reminder:
            return true
        case .scriptItem(let item):
            return item.preview != nil
        default:
            return false
        }
    }
}
