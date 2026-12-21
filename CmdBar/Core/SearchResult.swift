import AppKit
import Foundation

enum RootCommand: String, CaseIterable, Identifiable {
    case ai
    case apps
    case calendar
    case clipboard
    case dictation
    case emoji
    case files
    case generator
    case menuBar
    case notes
    case quicklinks
    case reminders
    case safari
    case scripts
    case stocks
    case system
    case timer
    case transform
    case translator
    case windows
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ai: return "AI"
        case .apps: return "Apps"
        case .calendar: return "Calendar"
        case .files: return "Files"
        case .generator: return "Generator"
        case .menuBar: return "Menu Bar"
        case .notes: return "Notes"
        case .reminders: return "Reminders"
        case .clipboard: return "Clipboard"
        case .dictation: return "Dictation"
        case .windows: return "Windows"
        case .safari: return "Safari"
        case .timer: return "Timer"
        case .transform: return "Transform"
        case .translator: return "Translator"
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
        case .files: return "Fuzzy search files and folders"
        case .generator: return "Generate random strings, PINs, UUIDs, hex, and Lorem Ipsum"
        case .menuBar: return "Search and trigger menu bar items of the active app"
        case .notes: return "Search Apple Notes and create new notes"
        case .reminders: return "View, complete, and create reminders"
        case .clipboard: return "Search copied text and files"
        case .dictation: return "Transcribe speech on-device into text"
        case .windows: return "Switch open windows and snap window layouts"
        case .safari: return "Search open Safari tabs, bookmarks, and Reading List"
        case .timer: return "Start and manage countdown timers"
        case .transform: return "Encode, decode, and hash text (Base64, URL, MD5, SHA-256, JWT)"
        case .translator: return "Translate text on-device between languages"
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
        case .files: return "folder"
        case .generator: return "key"
        case .menuBar: return "menubar.rectangle"
        case .notes: return "note.text"
        case .reminders: return "checklist"
        case .clipboard: return "clipboard"
        case .dictation: return "microphone"
        case .windows: return "macwindow.on.rectangle"
        case .safari: return "safari"
        case .timer: return "timer"
        case .transform: return "arrow.left.arrow.right"
        case .translator: return "translate"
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
        case .files: return "Search files and folders…"
        case .generator: return "Search generators…"
        case .menuBar: return "Search menu bar items…"
        case .notes: return "Search notes…"
        case .reminders: return "Search reminders…"
        case .clipboard: return "Search clipboard…"
        case .dictation: return "Listening…"
        case .windows: return "Search window layouts…"
        case .safari: return "Search Safari…"
        case .timer: return "Duration (e.g. 5m, 1h 30m, 5m Tea)…"
        case .transform: return "Search transforms…"
        case .translator: return "Type or paste text to translate…"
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
        case .files: return ["files", "file", "folder", "folders", "find", "fzf", "fd", "finder", "documents", "downloads"]
        case .generator: return ["generator", "generate", "random", "string", "password", "pw", "uuid", "hex", "pin", "lorem", "ipsum"]
        case .menuBar: return ["menu", "menubar", "actions", "commands", "app"]
        case .notes: return ["notes", "note", "memo", "memos", "writing"]
        case .reminders: return ["reminders", "reminder", "tasks", "todo", "todos", "checklist"]
        case .clipboard: return ["clipboard", "clip", "history", "paste", "copy"]
        case .dictation: return ["dictation", "dictate", "speech", "voice", "transcribe", "microphone", "mic", "speak"]
        case .windows: return ["window", "windows", "win", "switcher", "layout", "tile", "snap", "resize"]
        case .safari: return ["safari", "browser", "tabs", "bookmarks", "reading", "web"]
        case .timer: return ["timer", "countdown", "alarm", "clock"]
        case .transform: return ["transform", "encode", "decode", "base64", "b64", "url", "hash", "md5", "sha256", "jwt"]
        case .translator: return ["translate", "translator", "translation", "language", "languages"]
        case .quicklinks: return ["quicklinks", "quicklink", "links", "link", "shortcuts", "web", "search", "url", "folder"]
        case .emoji: return ["emoji", "emojis", "smiley", "emoticon", "reaction"]
        case .scripts: return ["scripts", "script", "commands", "custom", "extensions"]
        case .stocks: return ["stocks", "stock", "shares", "share", "ticker", "quote", "quotes", "market", "etf", "crypto", "finance"]
        case .system: return ["system", "mac", "power", "audio", "volume", "media", "bluetooth", "dark", "lock", "sleep", "trash", "eject"]
        case .settings: return ["settings", "preferences", "config", "hotkey", "options"]
        }
    }
}

enum ResultCategory: String, CaseIterable {
    case update = "Update"
    case ai = "AI"
    case timer = "Timer"
    case calculator = "Calculator"
    case converter = "Converter"
    case generator = "Generator"
    case transform = "Transform"
    case app = "App"
    case calendar = "Calendar"
    case menuBar = "Menu Bar"
    case notes = "Notes"
    case reminders = "Reminders"
    case file = "File"
    case openWindow = "Window"
    case windowAction = "Layout"
    case clipboard = "Clipboard"
    case safari = "Safari"
    case emoji = "Emoji"
    case script = "Script"
    case stock = "Stocks"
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
    case windowSwitcher
    case safariSubcommand(SafariSubcommand)
    case safariTab(SafariTab)
    case safariBookmark(SafariBookmark)
    case safariReadingListItem(SafariReadingListItem)
    case calculator(CalculatorResult)
    case unitConversion(UnitConversionResult)
    case app(AppItem)
    case calendarEvent(CalendarEventItem)
    case menuBarItem(MenuBarItem)
    case note(NoteItem)
    case reminder(ReminderItem)
    case file(FileEntry)
    case windowAction(WindowLayoutAction)
    case openWindow(OpenWindowItem)
    case clipboard(ClipboardEntry)
    case generatorValue(GeneratorPreview)
    case startTimer(TimerDraft)
    case activeTimer(TimerItem)
    case emoji(EmojiItem, String)
    case scriptSource(ScriptSource)
    case scriptItem(ScriptItem)
    case stockWatchlist(symbol: String, name: String?, quote: StockQuote?)
    case stockSearchMatch(StockSearchMatch)
    case systemSubcommand(SystemSubcommand)
    case systemSettingsPane(SystemSettingsPane)
    case audioDevice(AudioDevice, AudioDirection)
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
        score: Int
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
    }

    var isDeletable: Bool {
        switch kind {
        case .clipboard, .activeTimer, .reminder, .aiHistoryItem:
            return true
        case .app(let app):
            return app.isUninstallable
        default:
            return false
        }
    }

    var supportsPreview: Bool {
        switch kind {
        case .clipboard, .file, .calendarEvent, .reminder:
            return true
        case .scriptItem(let item):
            return item.preview != nil
        default:
            return false
        }
    }
}
