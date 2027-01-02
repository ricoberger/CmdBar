import AppKit
import Foundation
import SQLite3

nonisolated enum SafariSubcommand: String, CaseIterable, Identifiable, Sendable {
    case tabs
    case bookmarks
    case readingList
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tabs: return "Safari: Tabs"
        case .bookmarks: return "Safari: Bookmarks"
        case .readingList: return "Safari: Reading List"
        case .history: return "Safari: History"
        }
    }

    var subtitle: String {
        switch self {
        case .tabs: return "Search and focus an open Safari tab"
        case .bookmarks: return "Search and open a Safari bookmark"
        case .readingList: return "Search and open a Safari Reading List item"
        case .history: return "Search and open a Safari history item"
        }
    }

    var symbolName: String {
        switch self {
        case .tabs: return "globe"
        case .bookmarks: return "bookmark"
        case .readingList: return "eyeglasses"
        case .history: return "clock"
        }
    }

    var searchPlaceholder: String {
        switch self {
        case .tabs: return "Search Safari tabs…"
        case .bookmarks: return "Search Safari bookmarks…"
        case .readingList: return "Search Safari Reading List…"
        case .history: return "Search Safari history…"
        }
    }

    var keywords: [String] {
        switch self {
        case .tabs: return ["safari", "tab", "tabs", "browser"]
        case .bookmarks: return ["safari", "bookmark", "bookmarks", "favorites"]
        case .readingList: return ["safari", "reading", "list", "read", "later", "articles"]
        case .history: return ["safari", "history", "visited", "recent", "browser"]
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

nonisolated enum SafariHistoryRange: String, CaseIterable, Identifiable, Sendable {
    case allTime
    case today
    case yesterday
    case last7Days
    case last30Days

    var id: String { rawValue }

    var title: String {
        switch self {
        case .allTime: return "All Time"
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .last7Days: return "Last 7 Days"
        case .last30Days: return "Last 30 Days"
        }
    }

    /// Half-open `[start, end)` bounds in the given calendar, or `nil` for `.allTime`.
    func dateBounds(relativeTo now: Date = Date(), calendar: Calendar = .current) -> (start: Date, end: Date?)? {
        let startOfToday = calendar.startOfDay(for: now)
        switch self {
        case .allTime:
            return nil
        case .today:
            return (start: startOfToday, end: nil)
        case .yesterday:
            let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) ?? startOfToday
            return (start: startOfYesterday, end: startOfToday)
        case .last7Days:
            let start = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
            return (start: start, end: nil)
        case .last30Days:
            let start = calendar.date(byAdding: .day, value: -29, to: startOfToday) ?? startOfToday
            return (start: start, end: nil)
        }
    }
}

nonisolated struct SafariHistoryItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let url: String
    let lastVisitedAt: Date
    let visitCount: Int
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

    nonisolated static var defaultBookmarksPath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Safari/Bookmarks.plist")
            .path
    }

    nonisolated static var defaultHistoryPath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Safari/History.db")
            .path
    }

    nonisolated static func defaultHistoryPaths(
        safariDirectory: URL? = nil,
        containerSafariDirectory: URL? = nil
    ) -> [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let baseDir = safariDirectory
            ?? home.appendingPathComponent("Library/Safari")
        let containerDir = containerSafariDirectory
            ?? home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Safari")
        let defaultDB = baseDir.appendingPathComponent("History.db").path
        var paths: [String] = []
        var seen = Set<String>()
        let fm = FileManager.default

        func appendIfExists(_ path: String) {
            guard fm.fileExists(atPath: path), seen.insert(path).inserted else { return }
            paths.append(path)
        }

        appendIfExists(defaultDB)

        let profileRoots = [
            containerDir.appendingPathComponent("Profiles"),
            baseDir.appendingPathComponent("Profiles"),
        ]
        for profilesDir in profileRoots {
            guard let profileEntries = try? fm.contentsOfDirectory(
                at: profilesDir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            let sortedProfiles = profileEntries.sorted { $0.lastPathComponent < $1.lastPathComponent }
            for profileDir in sortedProfiles {
                appendIfExists(profileDir.appendingPathComponent("History.db").path)
            }
        }

        return paths.isEmpty ? [defaultDB] : paths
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

    static func openHistoryItem(_ item: SafariHistoryItem) {
        openInSafari(urlString: item.url)
    }

    nonisolated static func relativeTimestamp(for date: Date, relativeTo now: Date = Date()) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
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

    // MARK: - History

    nonisolated static func searchHistory(
        query: String = "",
        range: SafariHistoryRange = .allTime,
        limit: Int = 200,
        databasePaths: [String]? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> SafariLoadResult<SafariHistoryItem> {
        let paths = databasePaths ?? defaultHistoryPaths()
        guard !paths.isEmpty else { return .success([]) }

        let clampedLimit = max(1, min(limit, 500))
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let perDBLimit = trimmedQuery.isEmpty ? clampedLimit : max(clampedLimit, 300)
        let dateBounds = range.dateBounds(relativeTo: now, calendar: calendar)

        var mergedByURL: [String: SafariHistoryItem] = [:]
        var succeededCount = 0
        var sawPermissionDenied = false
        var lastFailure: String?

        for path in paths {
            switch queryHistoryDatabase(at: path, query: trimmedQuery, dateBounds: dateBounds, limit: perDBLimit) {
            case .success(let items):
                succeededCount += 1
                for item in items {
                    if let existing = mergedByURL[item.url] {
                        let useIncoming = item.lastVisitedAt > existing.lastVisitedAt
                        let newer = useIncoming ? item : existing
                        let older = useIncoming ? existing : item
                        let title: String
                        if newer.title != newer.url {
                            title = newer.title
                        } else if older.title != older.url {
                            title = older.title
                        } else {
                            title = newer.title
                        }
                        mergedByURL[item.url] = SafariHistoryItem(
                            id: newer.id,
                            title: title,
                            url: item.url,
                            lastVisitedAt: max(existing.lastVisitedAt, item.lastVisitedAt),
                            visitCount: existing.visitCount + item.visitCount
                        )
                    } else {
                        mergedByURL[item.url] = item
                    }
                }
            case .permissionDenied:
                sawPermissionDenied = true
            case .failure(let message):
                lastFailure = message
            case .safariNotRunning:
                break
            }
        }

        if succeededCount > 0 {
            let sorted = mergedByURL.values.sorted { lhs, rhs in
                if lhs.lastVisitedAt != rhs.lastVisitedAt {
                    return lhs.lastVisitedAt > rhs.lastVisitedAt
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return .success(Array(sorted.prefix(clampedLimit)))
        }

        if sawPermissionDenied {
            return .permissionDenied
        }
        if let lastFailure {
            return .failure(lastFailure)
        }
        return .success([])
    }

    nonisolated private static func queryHistoryDatabase(
        at databasePath: String,
        query: String,
        dateBounds: (start: Date, end: Date?)?,
        limit: Int
    ) -> SafariLoadResult<SafariHistoryItem> {
        let fm = FileManager.default
        let parentDir = (databasePath as NSString).deletingLastPathComponent

        if fm.fileExists(atPath: databasePath) && !fm.isReadableFile(atPath: databasePath) {
            return .permissionDenied
        }
        if !fm.fileExists(atPath: databasePath) {
            if !fm.isReadableFile(atPath: parentDir) {
                return .permissionDenied
            }
            return .success([])
        }

        var db: OpaquePointer?
        let openFlags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let openStatus = sqlite3_open_v2(databasePath, &db, openFlags, nil)
        guard openStatus == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            if openStatus == SQLITE_CANTOPEN || openStatus == SQLITE_PERM {
                return .permissionDenied
            }
            return .failure("Could not open Safari history database.")
        }
        defer { sqlite3_close(db) }

        sqlite3_busy_timeout(db, 1_000)

        let tokens = query
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        var whereClauses = ["hi.url IS NOT NULL", "TRIM(hi.url) != ''"]
        var bindDoubles: [Double] = []
        var bindPatterns: [String] = []

        if let dateBounds {
            whereClauses.append("hv.visit_time >= ?")
            bindDoubles.append(dateBounds.start.timeIntervalSinceReferenceDate)
            if let end = dateBounds.end {
                whereClauses.append("hv.visit_time < ?")
                bindDoubles.append(end.timeIntervalSinceReferenceDate)
            }
        }

        for token in tokens {
            let escaped = escapeSQLLike(token.lowercased())
            let pattern = "%\(escaped)%"
            whereClauses.append(
                """
                (LOWER(hi.url) LIKE ? ESCAPE '\\' OR EXISTS (
                    SELECT 1 FROM history_visits hv_s
                    WHERE hv_s.history_item = hi.id
                      AND LOWER(COALESCE(hv_s.title, '')) LIKE ? ESCAPE '\\'
                ))
                """
            )
            bindPatterns.append(pattern)
            bindPatterns.append(pattern)
        }

        let sql = """
            SELECT
                hi.url,
                COALESCE(
                    (
                        SELECT hv_t.title
                        FROM history_visits hv_t
                        WHERE hv_t.history_item = hi.id
                          AND hv_t.title IS NOT NULL
                          AND TRIM(hv_t.title) != ''
                        ORDER BY hv_t.visit_time DESC
                        LIMIT 1
                    ),
                    ''
                ) AS latest_title,
                MAX(hv.visit_time) AS last_visit_time,
                COALESCE(hi.visit_count, COUNT(hv.id)) AS visit_count
            FROM history_items hi
            INNER JOIN history_visits hv ON hv.history_item = hi.id
            WHERE \(whereClauses.joined(separator: " AND "))
            GROUP BY hi.id
            ORDER BY last_visit_time DESC
            LIMIT ?;
            """

        var stmt: OpaquePointer?
        let prepareStatus = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard prepareStatus == SQLITE_OK, let stmt else {
            let message = sqlite3_errmsg(db).map { String(cString: $0) } ?? "Could not query Safari history."
            if prepareStatus == SQLITE_PERM || prepareStatus == SQLITE_AUTH {
                return .permissionDenied
            }
            return .failure(message)
        }
        defer { sqlite3_finalize(stmt) }

        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        var bindIndex: Int32 = 1
        for timestamp in bindDoubles {
            sqlite3_bind_double(stmt, bindIndex, timestamp)
            bindIndex += 1
        }
        for pattern in bindPatterns {
            sqlite3_bind_text(stmt, bindIndex, pattern, -1, transient)
            bindIndex += 1
        }
        sqlite3_bind_int64(stmt, bindIndex, Int64(limit))

        var items: [SafariHistoryItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let urlCString = sqlite3_column_text(stmt, 0) else { continue }
            let url = String(cString: urlCString).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !url.isEmpty else { continue }

            let rawTitle = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            let trimmedTitle = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let displayTitle = trimmedTitle.isEmpty ? url : trimmedTitle

            let visitTime = sqlite3_column_double(stmt, 2)
            let lastVisitedAt = Date(timeIntervalSinceReferenceDate: visitTime)
            let visitCount = max(1, Int(sqlite3_column_int64(stmt, 3)))

            items.append(
                SafariHistoryItem(
                    id: "safari-history-\(url)",
                    title: displayTitle,
                    url: url,
                    lastVisitedAt: lastVisitedAt,
                    visitCount: visitCount
                )
            )
        }

        return .success(items)
    }

    nonisolated private static func escapeSQLLike(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
