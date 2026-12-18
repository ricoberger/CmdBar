import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import Observation
import SQLite3

enum ClipboardEntryKind: String, Codable, Sendable {
    case text
    case files
}

struct ClipboardEntry: Identifiable, Equatable, Sendable {
    let id: String
    let kind: ClipboardEntryKind
    let content: String
    let filePaths: [String]
    let sourceApp: String?
    let createdAt: Date
    let updatedAt: Date

    var displayTitle: String {
        switch kind {
        case .text:
            let singleLine = content
                .replacingOccurrences(of: "\r\n", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\t", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if singleLine.count > 90 {
                return String(singleLine.prefix(90)) + "…"
            }
            return singleLine
        case .files:
            if filePaths.count == 1, let first = filePaths.first {
                return URL(fileURLWithPath: first).lastPathComponent
            }
            let firstName = filePaths.first.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "Files"
            return "\(firstName) (+\(max(filePaths.count - 1, 0)) more)"
        }
    }

    var displaySubtitle: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        let relative = formatter.localizedString(for: updatedAt, relativeTo: Date())
        let kindTag = kind == .files ? "\(filePaths.count) file\(filePaths.count == 1 ? "" : "s")" : "\(content.count) chars"
        if let sourceApp, !sourceApp.isEmpty {
            return "\(sourceApp) · \(kindTag) · \(relative)"
        }
        return "\(kindTag) · \(relative)"
    }
}

/// SQLite-backed clipboard history store with retention pruning and manual deletion.
@Observable
final class ClipboardStore {
    private(set) var entries: [ClipboardEntry] = []

    private var db: OpaquePointer?
    private let databasePath: String
    private static let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(databasePath: String? = nil, retentionDays: Int = 30) {
        self.databasePath = databasePath ?? Self.defaultDatabasePath()
        openDatabase()
        createSchemaIfNeeded()
        pruneExpired(retentionDays: retentionDays)
        reloadEntries()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    static func defaultDatabasePath() -> String {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        let dir = appSupport.appendingPathComponent("CmdBar", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("clipboard.sqlite").path
    }

    func addText(_ text: String, sourceApp: String?, timestamp: Date = Date(), retentionDays: Int = 30) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        upsertEntry(kind: .text, content: text, filePaths: [], sourceApp: sourceApp, timestamp: timestamp)
        pruneExpired(retentionDays: retentionDays, referenceDate: timestamp)
        reloadEntries()
    }

    func addFiles(_ paths: [String], sourceApp: String?, timestamp: Date = Date(), retentionDays: Int = 30) {
        let cleaned = paths.filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return }
        let contentSummary = cleaned.joined(separator: "\n")
        upsertEntry(kind: .files, content: contentSummary, filePaths: cleaned, sourceApp: sourceApp, timestamp: timestamp)
        pruneExpired(retentionDays: retentionDays, referenceDate: timestamp)
        reloadEntries()
    }

    func touch(id: String, timestamp: Date = Date()) {
        guard let db else { return }
        let sql = "UPDATE clipboard_entries SET updated_at = ? WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_double(stmt, 1, timestamp.timeIntervalSince1970)
            sqlite3_bind_text(stmt, 2, (id as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        reloadEntries()
    }

    func delete(id: String) {
        guard let db else { return }
        let sql = "DELETE FROM clipboard_entries WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, (id as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        entries.removeAll { $0.id == id }
    }

    func clearAll() {
        guard let db else { return }
        sqlite3_exec(db, "DELETE FROM clipboard_entries;", nil, nil, nil)
        entries.removeAll()
    }

    func pruneExpired(retentionDays: Int, referenceDate: Date = Date()) {
        guard let db else { return }
        let days = max(retentionDays, 1)
        let cutoff = referenceDate.addingTimeInterval(-Double(days) * 86_400).timeIntervalSince1970
        let sql = "DELETE FROM clipboard_entries WHERE updated_at < ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_double(stmt, 1, cutoff)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func reloadEntries(limit: Int = 500) {
        guard let db else { return }
        let sql = """
            SELECT id, kind, content, file_paths, source_app, created_at, updated_at
            FROM clipboard_entries
            ORDER BY updated_at DESC
            LIMIT ?;
            """
        var stmt: OpaquePointer?
        var loaded: [ClipboardEntry] = []

        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let idPtr = sqlite3_column_text(stmt, 0),
                      let kindPtr = sqlite3_column_text(stmt, 1),
                      let contentPtr = sqlite3_column_text(stmt, 2)
                else { continue }

                let id = String(cString: idPtr)
                let kind = ClipboardEntryKind(rawValue: String(cString: kindPtr)) ?? .text
                let content = String(cString: contentPtr)

                var filePaths: [String] = []
                if let pathsPtr = sqlite3_column_text(stmt, 3) {
                    let jsonString = String(cString: pathsPtr)
                    if let data = jsonString.data(using: .utf8),
                       let decoded = try? JSONDecoder().decode([String].self, from: data) {
                        filePaths = decoded
                    }
                }

                let sourceApp: String? = sqlite3_column_text(stmt, 4).map { String(cString: $0) }
                let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 5))
                let updatedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 6))

                loaded.append(
                    ClipboardEntry(
                        id: id,
                        kind: kind,
                        content: content,
                        filePaths: filePaths,
                        sourceApp: sourceApp,
                        createdAt: createdAt,
                        updatedAt: updatedAt
                    )
                )
            }
        }
        sqlite3_finalize(stmt)
        self.entries = loaded
    }

    private func openDatabase() {
        if databasePath != ":memory:" {
            let parentDir = URL(fileURLWithPath: databasePath).deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
        }
        sqlite3_open(databasePath, &db)
    }

    private func createSchemaIfNeeded() {
        guard let db else { return }
        let sql = """
            CREATE TABLE IF NOT EXISTS clipboard_entries (
                id TEXT PRIMARY KEY,
                kind TEXT NOT NULL,
                content TEXT NOT NULL,
                file_paths TEXT NOT NULL DEFAULT '[]',
                source_app TEXT,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_clipboard_updated_at ON clipboard_entries(updated_at DESC);
            CREATE INDEX IF NOT EXISTS idx_clipboard_kind_content ON clipboard_entries(kind, content);
            """
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    private func upsertEntry(
        kind: ClipboardEntryKind,
        content: String,
        filePaths: [String],
        sourceApp: String?,
        timestamp: Date
    ) {
        guard let db else { return }
        let now = timestamp.timeIntervalSince1970

        // Deduplicate: if exact same kind + content exists, bump updated_at instead of inserting a duplicate
        let findSQL = "SELECT id FROM clipboard_entries WHERE kind = ? AND content = ? LIMIT 1;"
        var findStmt: OpaquePointer?
        var existingID: String?

        if sqlite3_prepare_v2(db, findSQL, -1, &findStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(findStmt, 1, (kind.rawValue as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_bind_text(findStmt, 2, (content as NSString).utf8String, -1, Self.sqliteTransient)
            if sqlite3_step(findStmt) == SQLITE_ROW, let idPtr = sqlite3_column_text(findStmt, 0) {
                existingID = String(cString: idPtr)
            }
        }
        sqlite3_finalize(findStmt)

        if let existingID {
            let updateSQL = "UPDATE clipboard_entries SET updated_at = ?, source_app = COALESCE(?, source_app) WHERE id = ?;"
            var updateStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, updateSQL, -1, &updateStmt, nil) == SQLITE_OK {
                sqlite3_bind_double(updateStmt, 1, now)
                if let sourceApp {
                    sqlite3_bind_text(updateStmt, 2, (sourceApp as NSString).utf8String, -1, Self.sqliteTransient)
                } else {
                    sqlite3_bind_null(updateStmt, 2)
                }
                sqlite3_bind_text(updateStmt, 3, (existingID as NSString).utf8String, -1, Self.sqliteTransient)
                sqlite3_step(updateStmt)
            }
            sqlite3_finalize(updateStmt)
            return
        }

        let pathsJSON: String
        if let data = try? JSONEncoder().encode(filePaths), let str = String(data: data, encoding: .utf8) {
            pathsJSON = str
        } else {
            pathsJSON = "[]"
        }

        let insertSQL = """
            INSERT INTO clipboard_entries (id, kind, content, file_paths, source_app, created_at, updated_at)
            VALUES (?, ?, ?, ?, ?, ?, ?);
            """
        var insertStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertSQL, -1, &insertStmt, nil) == SQLITE_OK {
            let id = UUID().uuidString
            sqlite3_bind_text(insertStmt, 1, (id as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_bind_text(insertStmt, 2, (kind.rawValue as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_bind_text(insertStmt, 3, (content as NSString).utf8String, -1, Self.sqliteTransient)
            sqlite3_bind_text(insertStmt, 4, (pathsJSON as NSString).utf8String, -1, Self.sqliteTransient)
            if let sourceApp {
                sqlite3_bind_text(insertStmt, 5, (sourceApp as NSString).utf8String, -1, Self.sqliteTransient)
            } else {
                sqlite3_bind_null(insertStmt, 5)
            }
            sqlite3_bind_double(insertStmt, 6, now)
            sqlite3_bind_double(insertStmt, 7, now)
            sqlite3_step(insertStmt)
        }
        sqlite3_finalize(insertStmt)
    }
}

/// Polls NSPasteboard.general for new text and file copies, skipping concealed/transient entries.
final class ClipboardMonitor {
    private let store: ClipboardStore
    private let settings: SettingsStore
    private var timer: Timer?
    private var lastChangeCount: Int
    private var ignoredChangeCount: Int?

    private static let ignoredTypes: Set<NSPasteboard.PasteboardType> = [
        NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
        NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
        NSPasteboard.PasteboardType("org.nspasteboard.AutoGeneratedType"),
        NSPasteboard.PasteboardType("com.agilebits.onepassword"),
    ]

    init(store: ClipboardStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    func start() {
        stop()
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.pollPasteboard()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func copyToPasteboard(_ text: String, trackInHistory: Bool = false) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        if !trackInHistory {
            ignoredChangeCount = pb.changeCount
            lastChangeCount = pb.changeCount
        }
    }

    func copyToPasteboard(entry: ClipboardEntry) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch entry.kind {
        case .text:
            pb.setString(entry.content, forType: .string)
        case .files:
            let urls = entry.filePaths.map { NSURL(fileURLWithPath: $0) }
            pb.writeObjects(urls)
        }
        ignoredChangeCount = pb.changeCount
        lastChangeCount = pb.changeCount
    }

    func pasteIntoPreviousApp(previousApp: NSRunningApplication?, autoPaste: Bool) {
        previousApp?.activate(options: [])

        guard autoPaste, AXIsProcessTrusted() else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            Self.synthesizeCommandV()
        }
    }

    /// Pastes text into `previousApp` while saving and restoring the user's previous pasteboard contents.
    /// If auto-paste is disabled or Accessibility is not granted, leaves `text` on the clipboard instead.
    func pasteTextRestoringClipboard(
        _ text: String,
        previousApp: NSRunningApplication?,
        autoPaste: Bool
    ) {
        let shouldAutoPaste = autoPaste && AXIsProcessTrusted()
        guard shouldAutoPaste else {
            copyToPasteboard(text, trackInHistory: false)
            previousApp?.activate(options: [])
            return
        }

        let pb = NSPasteboard.general
        let savedItems: [[(NSPasteboard.PasteboardType, Data)]] = (pb.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in
                guard let data = item.data(forType: type) else { return nil }
                return (type, data)
            }
        }.filter { !$0.isEmpty }

        copyToPasteboard(text, trackInHistory: false)
        let injectedChangeCount = pb.changeCount
        previousApp?.activate(options: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            Self.synthesizeCommandV()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
                guard let self else { return }
                let pb = NSPasteboard.general
                // Only restore if nothing else wrote to the pasteboard in the meantime
                guard pb.changeCount == injectedChangeCount else { return }
                pb.clearContents()
                if !savedItems.isEmpty {
                    let restored: [NSPasteboardItem] = savedItems.map { entries in
                        let item = NSPasteboardItem()
                        for (type, data) in entries {
                            item.setData(data, forType: type)
                        }
                        return item
                    }
                    pb.writeObjects(restored)
                }
                self.ignoredChangeCount = pb.changeCount
                self.lastChangeCount = pb.changeCount
            }
        }
    }

    private func pollPasteboard() {
        let pb = NSPasteboard.general
        let currentCount = pb.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if ignoredChangeCount == currentCount {
            ignoredChangeCount = nil
            return
        }

        if let types = pb.types, !Self.ignoredTypes.isDisjoint(with: Set(types)) {
            return
        }

        let sourceApp = NSWorkspace.shared.frontmostApplication?.localizedName

        // Prefer file URLs when files were copied in Finder
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            let paths = urls.map(\.path)
            store.addFiles(paths, sourceApp: sourceApp, retentionDays: settings.clipboardRetentionDays)
            return
        }

        if let text = pb.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            store.addText(text, sourceApp: sourceApp, retentionDays: settings.clipboardRetentionDays)
        }
    }

    /// Captures selected text from `app`: tries Accessibility (`AXSelectedText`) first, then falls back
    /// to a clipboard-preserving synthetic `⌘C` guarded by `NSPasteboard.changeCount`.
    func captureSelectedText(from app: NSRunningApplication?) async -> String? {
        if let axText = TranslatorManager.readSelectedText(from: app) {
            return axText
        }

        guard AXIsProcessTrusted(), let app, app.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return nil
        }

        let pb = NSPasteboard.general
        let savedItems: [[(NSPasteboard.PasteboardType, Data)]] = (pb.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in
                guard let data = item.data(forType: type) else { return nil }
                return (type, data)
            }
        }.filter { !$0.isEmpty }

        let beforeCount = pb.changeCount
        Self.synthesizeCommandC()

        var copied: String?
        for _ in 0..<12 {
            try? await Task.sleep(for: .milliseconds(25))
            if pb.changeCount != beforeCount {
                let raw = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines)
                if let raw, !raw.isEmpty {
                    copied = String(raw.prefix(20_000))
                }
                break
            }
        }

        if pb.changeCount != beforeCount {
            pb.clearContents()
            if !savedItems.isEmpty {
                let restored: [NSPasteboardItem] = savedItems.map { entries in
                    let item = NSPasteboardItem()
                    for (type, data) in entries {
                        item.setData(data, forType: type)
                    }
                    return item
                }
                pb.writeObjects(restored)
            }
            self.ignoredChangeCount = pb.changeCount
            self.lastChangeCount = pb.changeCount
        }

        return copied
    }

    private static func synthesizeCommandC() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private static func synthesizeCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
