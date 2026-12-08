import AppKit
import Foundation

nonisolated enum SafariSubcommand: String, CaseIterable, Identifiable, Sendable {
    case tabs
    case bookmarks
    case readingList

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tabs: return "Safari: Tabs"
        case .bookmarks: return "Safari: Bookmarks"
        case .readingList: return "Safari: Reading List"
        }
    }

    var subtitle: String {
        switch self {
        case .tabs: return "Search and focus an open Safari tab"
        case .bookmarks: return "Search and open a Safari bookmark"
        case .readingList: return "Search and open a Safari Reading List item"
        }
    }

    var symbolName: String {
        switch self {
        case .tabs: return "globe"
        case .bookmarks: return "bookmark"
        case .readingList: return "eyeglasses"
        }
    }

    var searchPlaceholder: String {
        switch self {
        case .tabs: return "Search Safari tabs…"
        case .bookmarks: return "Search Safari bookmarks…"
        case .readingList: return "Search Safari Reading List…"
        }
    }

    var keywords: [String] {
        switch self {
        case .tabs: return ["safari", "tab", "tabs", "browser"]
        case .bookmarks: return ["safari", "bookmark", "bookmarks", "favorites"]
        case .readingList: return ["safari", "reading", "list", "read", "later", "articles"]
        }
    }
}

nonisolated struct SafariTab: Identifiable, Equatable, Sendable {
    let id: String
    let windowIndex: Int
    let tabIndex: Int
    let title: String
    let url: String
}

nonisolated struct SafariBookmark: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let url: String
    let folderPath: String?
}

nonisolated struct SafariReadingListItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let url: String
    let previewText: String?
    let dateAdded: Date?
}

enum SafariLoadResult<T> {
    case success([T])
    case safariNotRunning
    case permissionDenied
    case failure(String)
}

struct Safari {
    private static let safariBundleID = "com.apple.Safari"
    nonisolated private static let recordSeparator = "\u{1E}"
    nonisolated private static let fieldSeparator = "\u{1F}"

    static var defaultBookmarksPath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Safari/Bookmarks.plist")
            .path
    }

    static func hasFullDiskAccessForBookmarks() -> Bool {
        FileManager.default.isReadableFile(atPath: defaultBookmarksPath)
            && (try? Data(contentsOf: URL(fileURLWithPath: defaultBookmarksPath), options: .mappedIfSafe)) != nil
    }

    static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    static func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Open Tabs

    static func listOpenTabs() -> SafariLoadResult<SafariTab> {
        let isRunning = NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == safariBundleID && !$0.isTerminated
        }
        guard isRunning else {
            return .safariNotRunning
        }

        let scriptSource = """
        set output to ""
        set recSep to character id 30
        set fldSep to character id 31
        tell application "Safari"
            set winCount to count of windows
            repeat with w from 1 to winCount
                try
                    set tabCount to count of tabs of window w
                    repeat with t from 1 to tabCount
                        try
                            set tabTitle to name of tab t of window w
                            set tabURL to URL of tab t of window w
                            if tabTitle is missing value then set tabTitle to ""
                            if tabURL is missing value then set tabURL to ""
                            set output to output & (w as string) & fldSep & (t as string) & fldSep & tabTitle & fldSep & tabURL & recSep
                        end try
                    end repeat
                end try
            end repeat
        end tell
        return output
        """

        guard let script = NSAppleScript(source: scriptSource) else {
            return .failure("Failed to compile Safari AppleScript.")
        }

        var errorInfo: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorInfo)

        if let errorInfo {
            let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
            if errorNumber == -1743 {
                return .permissionDenied
            }
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Could not read Safari tabs."
            return .failure(message)
        }

        let raw = descriptor.stringValue ?? ""
        return .success(parseTabsOutput(raw))
    }

    static func focusTab(_ tab: SafariTab) {
        let scriptSource = """
        tell application "Safari"
            activate
            if (count of windows) >= \(tab.windowIndex) then
                set targetWindow to window \(tab.windowIndex)
                if (count of tabs of targetWindow) >= \(tab.tabIndex) then
                    set current tab of targetWindow to tab \(tab.tabIndex) of targetWindow
                end if
                set index of targetWindow to 1
            end if
        end tell
        """
        if let script = NSAppleScript(source: scriptSource) {
            var errorInfo: NSDictionary?
            script.executeAndReturnError(&errorInfo)
        }
    }

    nonisolated static func parseTabsOutput(_ raw: String) -> [SafariTab] {
        guard !raw.isEmpty else { return [] }

        var tabs: [SafariTab] = []
        for record in raw.split(separator: Character(recordSeparator), omittingEmptySubsequences: true) {
            let parts = record.split(separator: Character(fieldSeparator), omittingEmptySubsequences: false)
            guard parts.count >= 4,
                  let windowIndex = Int(parts[0]),
                  let tabIndex = Int(parts[1])
            else { continue }

            let title = String(parts[2]).trimmingCharacters(in: .whitespacesAndNewlines)
            let url = String(parts[3]).trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = title.isEmpty ? (url.isEmpty ? "Untitled Tab" : url) : title

            tabs.append(
                SafariTab(
                    id: "safari-tab-\(windowIndex)-\(tabIndex)-\(url)",
                    windowIndex: windowIndex,
                    tabIndex: tabIndex,
                    title: displayTitle,
                    url: url
                )
            )
        }
        return tabs
    }

    // MARK: - Bookmarks

    static func listBookmarks(plistPath: String? = nil) -> SafariLoadResult<SafariBookmark> {
        let path = plistPath ?? defaultBookmarksPath
        let url = URL(fileURLWithPath: path)

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as NSError {
            if error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError {
                return .permissionDenied
            }
            if error.domain == NSPOSIXErrorDomain && error.code == Int(EPERM) {
                return .permissionDenied
            }
            return .failure(error.localizedDescription)
        }

        return .success(parseBookmarksPlist(data: data))
    }

    static func openBookmark(_ bookmark: SafariBookmark) {
        openInSafari(urlString: bookmark.url)
    }

    static func openReadingListItem(_ item: SafariReadingListItem) {
        openInSafari(urlString: item.url)
    }

    private static func openInSafari(urlString: String) {
        guard let targetURL = URL(string: urlString) else { return }
        if let safariURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: safariBundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open([targetURL], withApplicationAt: safariURL, configuration: config)
        } else {
            NSWorkspace.shared.open(targetURL)
        }
    }

    // MARK: - Reading List

    static func listReadingList(plistPath: String? = nil) -> SafariLoadResult<SafariReadingListItem> {
        let path = plistPath ?? defaultBookmarksPath
        let url = URL(fileURLWithPath: path)

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as NSError {
            if error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError {
                return .permissionDenied
            }
            if error.domain == NSPOSIXErrorDomain && error.code == Int(EPERM) {
                return .permissionDenied
            }
            return .failure(error.localizedDescription)
        }

        return .success(parseReadingListPlist(data: data))
    }

    nonisolated static func parseReadingListPlist(data: Data) -> [SafariReadingListItem] {
        guard let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let topChildren = root["Children"] as? [[String: Any]]
        else {
            return []
        }

        guard let readingListNode = topChildren.first(where: {
            ($0["Title"] as? String) == "com.apple.ReadingList"
        }),
              let children = readingListNode["Children"] as? [[String: Any]]
        else {
            return []
        }

        var items: [(index: Int, item: SafariReadingListItem)] = []
        var seenURLs = Set<String>()

        for (index, node) in children.enumerated() {
            guard (node["WebBookmarkType"] as? String) == "WebBookmarkTypeLeaf",
                  let urlString = node["URLString"] as? String,
                  !urlString.isEmpty,
                  !seenURLs.contains(urlString)
            else { continue }

            seenURLs.insert(urlString)

            let uriDict = node["URIDictionary"] as? [String: Any]
            let rawTitle = (uriDict?["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let title = rawTitle.isEmpty ? urlString : rawTitle

            let readingListMeta = node["ReadingList"] as? [String: Any]
            let rawPreview = (readingListMeta?["PreviewText"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let previewText = (rawPreview?.isEmpty == false) ? rawPreview : nil
            let dateAdded = readingListMeta?["DateAdded"] as? Date

            items.append(
                (
                    index: index,
                    item: SafariReadingListItem(
                        id: "safari-rl-\(index)-\(urlString)",
                        title: title,
                        url: urlString,
                        previewText: previewText,
                        dateAdded: dateAdded
                    )
                )
            )
        }

        items.sort { lhs, rhs in
            switch (lhs.item.dateAdded, rhs.item.dateAdded) {
            case let (lDate?, rDate?) where lDate != rDate:
                return lDate > rDate
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                return lhs.index < rhs.index
            }
        }

        return items.map(\.item)
    }

    nonisolated static func parseBookmarksPlist(data: Data) -> [SafariBookmark] {
        guard let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return []
        }

        var bookmarks: [SafariBookmark] = []
        var seenURLs = Set<String>()

        func walk(node: [String: Any], folderTrail: [String]) {
            let type = node["WebBookmarkType"] as? String

            if type == "WebBookmarkTypeLeaf" {
                guard let urlString = node["URLString"] as? String, !urlString.isEmpty else { return }
                let uriDict = node["URIDictionary"] as? [String: Any]
                let rawTitle = (uriDict?["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let title = rawTitle.isEmpty ? urlString : rawTitle
                let dedupKey = "\(title)|\(urlString)"
                guard !seenURLs.contains(dedupKey) else { return }
                seenURLs.insert(dedupKey)

                let folderPath = folderTrail.isEmpty ? nil : folderTrail.joined(separator: " › ")
                bookmarks.append(
                    SafariBookmark(
                        id: "safari-bm-\(bookmarks.count)-\(urlString)",
                        title: title,
                        url: urlString,
                        folderPath: folderPath
                    )
                )
                return
            }

            if let children = node["Children"] as? [[String: Any]] {
                let rawTitle = (node["Title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                // Skip internal History and Reading List containers
                if rawTitle == "History" || rawTitle == "com.apple.ReadingList" {
                    return
                }

                var nextTrail = folderTrail
                if !rawTitle.isEmpty && rawTitle != "BookmarksBar" && rawTitle != "BookmarksMenu" {
                    nextTrail.append(rawTitle)
                } else if rawTitle == "BookmarksBar" {
                    nextTrail.append("Favorites")
                }

                for child in children {
                    walk(node: child, folderTrail: nextTrail)
                }
            }
        }

        walk(node: root, folderTrail: [])
        return bookmarks
    }
}
