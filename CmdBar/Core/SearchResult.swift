import AppKit
import Foundation

enum RootCommand: String, CaseIterable, Identifiable {
    case appLauncher
    case randomString
    case clipboardHistory
    case windowManager
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appLauncher: return "App Launcher"
        case .randomString: return "Random String"
        case .clipboardHistory: return "Clipboard History"
        case .windowManager: return "Window Manager"
        case .settings: return "Settings"
        }
    }

    var subtitle: String {
        switch self {
        case .appLauncher: return "Browse and launch installed applications"
        case .randomString: return "Generate secure random strings, UUIDs, hex, and PINs"
        case .clipboardHistory: return "Search and paste copied text and files"
        case .windowManager: return "Switch open windows and snap window layouts"
        case .settings: return "Configure hotkeys, random strings, and clipboard"
        }
    }

    var symbolName: String {
        switch self {
        case .appLauncher: return "square.grid.2x2.fill"
        case .randomString: return "key.fill"
        case .clipboardHistory: return "clipboard.fill"
        case .windowManager: return "macwindow.on.rectangle"
        case .settings: return "gearshape.fill"
        }
    }

    var searchPlaceholder: String {
        switch self {
        case .appLauncher: return "Search applications…"
        case .randomString: return "Type `rand 32`, `uuid`, `hex 16`, or `pin 6`…"
        case .clipboardHistory: return "Search clipboard history…"
        case .windowManager: return "Search open windows or layouts…"
        case .settings: return "Search settings…"
        }
    }

    var keywords: [String] {
        switch self {
        case .appLauncher: return ["apps", "applications", "launcher", "open"]
        case .randomString: return ["random", "string", "password", "pw", "uuid", "hex", "pin", "generate"]
        case .clipboardHistory: return ["clipboard", "clip", "history", "paste", "copy"]
        case .windowManager: return ["window", "windows", "win", "switcher", "layout", "tile", "snap", "resize"]
        case .settings: return ["settings", "preferences", "config", "hotkey", "options"]
        }
    }
}

enum ResultCategory: String, CaseIterable {
    case generator = "Generator"
    case app = "App"
    case openWindow = "Window"
    case windowAction = "Layout"
    case clipboard = "Clipboard"
    case command = "Command"
}

enum BuiltInCommand: String, CaseIterable, Identifiable {
    case refreshApps
    case clearClipboardHistory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .refreshApps: return "Refresh Applications"
        case .clearClipboardHistory: return "Clear Clipboard History"
        }
    }

    var subtitle: String {
        switch self {
        case .refreshApps: return "Re-scan installed applications"
        case .clearClipboardHistory: return "Delete all saved clipboard entries"
        }
    }

    var symbolName: String {
        switch self {
        case .refreshApps: return "arrow.clockwise"
        case .clearClipboardHistory: return "trash"
        }
    }

    var keywords: [String] {
        switch self {
        case .refreshApps: return ["refresh", "rescan", "reload", "apps"]
        case .clearClipboardHistory: return ["clear", "delete", "clipboard", "history", "wipe"]
        }
    }
}

struct RandomStringPreview: Identifiable, Equatable {
    let id: String
    let value: String
    let label: String
    let subtitle: String
}

enum SearchResultKind {
    case rootCommand(RootCommand)
    case app(AppItem)
    case windowAction(WindowLayoutAction)
    case openWindow(OpenWindowItem)
    case clipboard(ClipboardEntry)
    case randomString(RandomStringPreview)
    case command(BuiltInCommand)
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
