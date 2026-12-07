import AppKit
import Foundation

enum RootCommand: String, CaseIterable, Identifiable {
    case appLauncher
    case randomString
    case clipboardHistory
    case windowManager
    case safari
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appLauncher: return "Apps"
        case .randomString: return "Generator"
        case .clipboardHistory: return "Clipboard History"
        case .windowManager: return "Window Manager"
        case .safari: return "Safari"
        case .settings: return "Settings"
        }
    }

    var subtitle: String {
        switch self {
        case .appLauncher: return "Browse and launch installed applications"
        case .randomString: return "Generate secure random strings, UUIDs, hex, and PINs"
        case .clipboardHistory: return "Search and paste copied text and files"
        case .windowManager: return "Switch open windows and snap window layouts"
        case .safari: return "Search open Safari tabs and bookmarks"
        case .settings: return "Configure hotkeys, random strings, and clipboard"
        }
    }

    var symbolName: String {
        switch self {
        case .appLauncher: return "square.grid.2x2.fill"
        case .randomString: return "key.fill"
        case .clipboardHistory: return "clipboard.fill"
        case .windowManager: return "macwindow.on.rectangle"
        case .safari: return "safari.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var searchPlaceholder: String {
        switch self {
        case .appLauncher: return "Search apps…"
        case .randomString: return "Filter generators (String, PIN, UUID, Hex)…"
        case .clipboardHistory: return "Search clipboard history…"
        case .windowManager: return "Search open windows or layouts…"
        case .safari: return "Filter Safari commands (Tabs, Bookmarks)…"
        case .settings: return "Search settings…"
        }
    }

    var keywords: [String] {
        switch self {
        case .appLauncher: return ["apps", "applications", "launcher", "open"]
        case .randomString: return ["random", "string", "password", "pw", "uuid", "hex", "pin", "generate"]
        case .clipboardHistory: return ["clipboard", "clip", "history", "paste", "copy"]
        case .windowManager: return ["window", "windows", "win", "switcher", "layout", "tile", "snap", "resize"]
        case .safari: return ["safari", "browser", "tabs", "bookmarks", "web"]
        case .settings: return ["settings", "preferences", "config", "hotkey", "options"]
        }
    }
}

enum ResultCategory: String, CaseIterable {
    case calculator = "Calculator"
    case generator = "Generator"
    case app = "App"
    case openWindow = "Window"
    case windowAction = "Layout"
    case clipboard = "Clipboard"
    case safari = "Safari"
    case command = "Command"
}

struct RandomStringPreview: Identifiable, Equatable {
    let id: String
    let value: String
    let label: String
    let subtitle: String
}

enum SearchResultKind {
    case rootCommand(RootCommand)
    case randomStringSubcommand(RandomStringSubcommand)
    case windowSwitcher
    case safariSubcommand(SafariSubcommand)
    case safariTab(SafariTab)
    case safariBookmark(SafariBookmark)
    case calculator(CalculatorResult)
    case app(AppItem)
    case windowAction(WindowLayoutAction)
    case openWindow(OpenWindowItem)
    case clipboard(ClipboardEntry)
    case randomString(RandomStringPreview)
}

struct SearchResult: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let category: ResultCategory
    let symbolName: String?
    let appIcon: NSImage?
    let kind: SearchResultKind
    let score: Int

    var isDeletableClipboardEntry: Bool {
        if case .clipboard = kind { return true }
        return false
    }
}
