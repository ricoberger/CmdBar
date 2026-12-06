import AppKit
import Foundation

enum ResultCategory: String, CaseIterable {
    case generator = "Generator"
    case app = "App"
    case openWindow = "Window"
    case windowAction = "Layout"
    case clipboard = "Clipboard"
    case command = "Command"
}

enum BuiltInCommand: String, CaseIterable, Identifiable {
    case openSettings
    case refreshApps
    case clearClipboardHistory
    case quitApp

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openSettings: return "CmdBar Settings"
        case .refreshApps: return "Refresh Applications"
        case .clearClipboardHistory: return "Clear Clipboard History"
        case .quitApp: return "Quit CmdBar"
        }
    }

    var subtitle: String {
        switch self {
        case .openSettings: return "Configure hotkey, random strings, and clipboard retention"
        case .refreshApps: return "Re-scan installed applications"
        case .clearClipboardHistory: return "Delete all saved clipboard entries"
        case .quitApp: return "Exit CmdBar"
        }
    }

    var symbolName: String {
        switch self {
        case .openSettings: return "gearshape"
        case .refreshApps: return "arrow.clockwise"
        case .clearClipboardHistory: return "trash"
        case .quitApp: return "power"
        }
    }

    var keywords: [String] {
        switch self {
        case .openSettings: return ["settings", "preferences", "config", "hotkey", "options"]
        case .refreshApps: return ["refresh", "rescan", "reload", "apps"]
        case .clearClipboardHistory: return ["clear", "delete", "clipboard", "history", "wipe"]
        case .quitApp: return ["quit", "exit", "close", "stop"]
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
