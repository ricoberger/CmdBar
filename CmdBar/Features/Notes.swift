import AppKit
import Foundation
import Observation
import SQLite3

nonisolated struct NoteItem: Identifiable, Hashable, Sendable {
    let id: String
    let identifier: String
    let title: String
    let snippet: String?
    let folderName: String
    let modificationDate: Date
    let isPinned: Bool
    let isLocked: Bool

    func formattedSubtitle(relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        let dateLabel: String
        if calendar.isDate(modificationDate, inSameDayAs: now) {
            let tf = DateFormatter()
            tf.calendar = calendar
            tf.timeStyle = .short
            tf.dateStyle = .none
            dateLabel = "Today · \(tf.string(from: modificationDate))"
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                  calendar.isDate(modificationDate, inSameDayAs: yesterday) {
            dateLabel = "Yesterday"
        } else {
            let df = DateFormatter()
            df.calendar = calendar
            df.dateStyle = .medium
            df.timeStyle = .none
            dateLabel = df.string(from: modificationDate)
        }

        if isLocked {
            return "\(dateLabel) · Locked"
        }
        if let snippet = snippet?.trimmingCharacters(in: .whitespacesAndNewlines), !snippet.isEmpty {
            let singleLine = snippet.replacingOccurrences(of: "\n", with: " ")
            return "\(dateLabel) · \(singleLine)"
        }
        return dateLabel
    }

    var searchKeywords: [String] {
        var terms: [String] = [folderName]
        if let snippet, !snippet.isEmpty, !isLocked {
            terms.append(snippet)
        }
        if isPinned {
            terms.append("pinned")
        }
        return terms
    }
}

nonisolated struct NoteFolderOption: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

nonisolated enum NotesLoadResult: Sendable {
    case success(notes: [NoteItem], folders: [NoteFolderOption])
    case permissionDenied
    case failure(String)
}

enum NotesError: LocalizedError {
    case emptyTitle
    case noteNotFound
    case noteLocked
    case scriptFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            return "Please enter a note title."
        case .noteNotFound:
            return "No matching note was found in Apple Notes."
        case .noteLocked:
            return "Locked notes cannot be read."
        case .scriptFailed(let message):
            return message
        }
    }
}

@Observable
final class NotesManager {
    nonisolated static var defaultDatabasePath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Group Containers/group.com.apple.notes/NoteStore.sqlite"
    }

    let databasePath: String

    init(databasePath: String = NotesManager.defaultDatabasePath) {
        self.databasePath = databasePath
    }

    nonisolated static func hasFullDiskAccess(databasePath: String = NotesManager.defaultDatabasePath) -> Bool {
        FileManager.default.isReadableFile(atPath: databasePath)
    }

    nonisolated func loadNotesAndFolders() -> NotesLoadResult {
        guard FileManager.default.fileExists(atPath: databasePath) else {
            return .failure("Apple Notes database was not found.")
        }
        guard FileManager.default.isReadableFile(atPath: databasePath) else {
            return .permissionDenied
        }

        var db: OpaquePointer?
        let openFlags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let openStatus = sqlite3_open_v2(databasePath, &db, openFlags, nil)
        guard openStatus == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            if openStatus == SQLITE_CANTOPEN || openStatus == SQLITE_PERM {
                return .permissionDenied
            }
            return .failure("Could not open Apple Notes database.")
        }
        defer { sqlite3_close(db) }

        // Query active, non-trash, non-smart folders (excluding iCloud tombstone stubs)
        let foldersSQL = """
            SELECT
                COALESCE(f.ZIDENTIFIER, CAST(f.Z_PK AS TEXT)),
                f.ZTITLE2
            FROM ZICCLOUDSYNCINGOBJECT f
            WHERE f.Z_ENT = (SELECT Z_ENT FROM Z_PRIMARYKEY WHERE Z_NAME = 'ICFolder')
              AND COALESCE(f.ZMARKEDFORDELETION, 0) = 0
              AND COALESCE(f.ZNEEDSINITIALFETCHFROMCLOUD, 0) = 0
              AND COALESCE(f.ZFOLDERTYPE, 0) = 0
              AND f.ZTITLE2 IS NOT NULL
              AND TRIM(f.ZTITLE2) != ''
            ORDER BY CASE WHEN f.ZTITLE2 = 'Notes' THEN 0 ELSE 1 END, f.ZTITLE2 COLLATE NOCASE ASC
            """

        var folders: [NoteFolderOption] = []
        var seenFolderNames: Set<String> = []
        var folderStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, foldersSQL, -1, &folderStmt, nil) == SQLITE_OK, let folderStmt {
            defer { sqlite3_finalize(folderStmt) }
            while sqlite3_step(folderStmt) == SQLITE_ROW {
                guard let idC = sqlite3_column_text(folderStmt, 0),
                      let nameC = sqlite3_column_text(folderStmt, 1)
                else { continue }
                let id = String(cString: idC)
                let name = String(cString: nameC)
                if seenFolderNames.insert(name.lowercased()).inserted {
                    folders.append(NoteFolderOption(id: id, name: name))
                }
            }
        }

        // Query non-deleted notes excluding "Recently Deleted" (ZFOLDERTYPE = 1)
        let notesSQL = """
            SELECT
                n.ZIDENTIFIER,
                COALESCE(n.ZTITLE1, ''),
                n.ZSNIPPET,
                COALESCE(f.ZTITLE2, 'Notes'),
                COALESCE(n.ZMODIFICATIONDATE1, 0),
                COALESCE(n.ZISPINNED, 0),
                COALESCE(n.ZISPASSWORDPROTECTED, 0)
            FROM ZICCLOUDSYNCINGOBJECT n
            LEFT JOIN ZICCLOUDSYNCINGOBJECT f ON n.ZFOLDER = f.Z_PK
            WHERE n.Z_ENT = (SELECT Z_ENT FROM Z_PRIMARYKEY WHERE Z_NAME = 'ICNote')
              AND COALESCE(n.ZMARKEDFORDELETION, 0) = 0
              AND COALESCE(n.ZNEEDSINITIALFETCHFROMCLOUD, 0) = 0
              AND COALESCE(f.ZFOLDERTYPE, 0) != 1
              AND n.ZIDENTIFIER IS NOT NULL
              AND (
                  (n.ZTITLE1 IS NOT NULL AND TRIM(n.ZTITLE1) != '')
                  OR (n.ZSNIPPET IS NOT NULL AND TRIM(n.ZSNIPPET) != '')
              )
            ORDER BY COALESCE(n.ZISPINNED, 0) DESC, COALESCE(n.ZMODIFICATIONDATE1, 0) DESC
            """

        var notes: [NoteItem] = []
        var seenNoteIDs: Set<String> = []
        var noteStmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, notesSQL, -1, &noteStmt, nil) == SQLITE_OK, let noteStmt else {
            let err = sqlite3_errmsg(db).map { String(cString: $0) } ?? "SQLite query failed."
            return .failure(err)
        }
        defer { sqlite3_finalize(noteStmt) }

        while sqlite3_step(noteStmt) == SQLITE_ROW {
            guard let idC = sqlite3_column_text(noteStmt, 0) else { continue }
            let identifier = String(cString: idC)
            guard seenNoteIDs.insert(identifier).inserted else { continue }

            let rawTitle = sqlite3_column_text(noteStmt, 1).map { String(cString: $0) } ?? ""
            let snippet = sqlite3_column_text(noteStmt, 2).map { String(cString: $0) }
            let folderName = sqlite3_column_text(noteStmt, 3).map { String(cString: $0) } ?? "Notes"
            let modTimestamp = sqlite3_column_double(noteStmt, 4)
            let isPinned = sqlite3_column_int(noteStmt, 5) != 0
            let isLocked = sqlite3_column_int(noteStmt, 6) != 0

            let trimmedTitle = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = trimmedTitle.isEmpty ? "Untitled Note" : trimmedTitle

            notes.append(
                NoteItem(
                    id: identifier,
                    identifier: identifier,
                    title: title,
                    snippet: snippet,
                    folderName: folderName,
                    modificationDate: Date(timeIntervalSinceReferenceDate: modTimestamp),
                    isPinned: isPinned,
                    isLocked: isLocked
                )
            )
        }

        return .success(notes: notes, folders: folders)
    }

    nonisolated static func noteURL(identifier: String) -> URL? {
        guard let encoded = identifier.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        return URL(string: "applenotes://showNote?identifier=\(encoded)")
    }

    static func openInNotes(note: NoteItem) {
        if let url = noteURL(identifier: note.identifier),
           NSWorkspace.shared.open(url) {
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Notes") {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        }
    }

    nonisolated static func buildHTMLBody(title: String, body: String) -> String {
        let escapedTitle = escapeHTML(title.trimmingCharacters(in: .whitespacesAndNewlines))
        let titleHTML = "<div><h1>\(escapedTitle)</h1></div>"
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBody.isEmpty else {
            return titleHTML
        }

        let lines = trimmedBody.components(separatedBy: .newlines)
        var blocks: [String] = []
        var openListTag: String?

        func closeListIfNeeded() {
            if let tag = openListTag {
                blocks.append("</\(tag)>")
                openListTag = nil
            }
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                closeListIfNeeded()
                blocks.append("<div><br></div>")
            } else if trimmed.hasPrefix("### ") {
                closeListIfNeeded()
                let content = formatInlineMarkdown(String(trimmed.dropFirst(4)))
                blocks.append("<div><h3>\(content)</h3></div>")
            } else if trimmed.hasPrefix("## ") {
                closeListIfNeeded()
                let content = formatInlineMarkdown(String(trimmed.dropFirst(3)))
                blocks.append("<div><h2>\(content)</h2></div>")
            } else if trimmed.hasPrefix("# ") {
                closeListIfNeeded()
                let content = formatInlineMarkdown(String(trimmed.dropFirst(2)))
                blocks.append("<div><h1>\(content)</h1></div>")
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                if openListTag != "ul" {
                    closeListIfNeeded()
                    blocks.append("<ul>")
                    openListTag = "ul"
                }
                let content = formatInlineMarkdown(String(trimmed.dropFirst(2)))
                blocks.append("<li>\(content)</li>")
            } else if let dotRange = trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) {
                if openListTag != "ol" {
                    closeListIfNeeded()
                    blocks.append("<ol>")
                    openListTag = "ol"
                }
                let content = formatInlineMarkdown(String(trimmed[dotRange.upperBound...]))
                blocks.append("<li>\(content)</li>")
            } else {
                closeListIfNeeded()
                blocks.append("<div>\(formatInlineMarkdown(line))</div>")
            }
        }
        closeListIfNeeded()

        return "\(titleHTML)<div><br></div>\(blocks.joined())"
    }

    private nonisolated static func formatInlineMarkdown(_ text: String) -> String {
        var result = escapeHTML(text)
        result = result.replacingOccurrences(
            of: #"`([^`]+)`"#,
            with: "<tt>$1</tt>",
            options: .regularExpression
        )
        result = result.replacingOccurrences(
            of: #"\*\*([^*]+)\*\*"#,
            with: "<b>$1</b>",
            options: .regularExpression
        )
        result = result.replacingOccurrences(
            of: #"(?<!\*)\*([^*]+)\*(?!\*)"#,
            with: "<i>$1</i>",
            options: .regularExpression
        )
        return result
    }

    func fetchPlainTextBody(title: String, folderName: String? = nil) throws -> String {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw NotesError.emptyTitle
        }

        let escapedTitle = Self.escapeForAppleScript(trimmedTitle)
        let lookupBlock: String
        if let folder = folderName?.trimmingCharacters(in: .whitespacesAndNewlines), !folder.isEmpty {
            let escapedFolder = Self.escapeForAppleScript(folder)
            lookupBlock = """
                set matchingNotes to {}
                if exists folder "\(escapedFolder)" then
                    set matchingNotes to (notes of folder "\(escapedFolder)" whose name is "\(escapedTitle)")
                end if
                if (count of matchingNotes) is 0 then
                    set matchingNotes to (notes whose name is "\(escapedTitle)")
                end if
            """
        } else {
            lookupBlock = """
                set matchingNotes to (notes whose name is "\(escapedTitle)")
            """
        }

        let source = """
        tell application "Notes"
            \(lookupBlock)
            if (count of matchingNotes) is 0 then
                return "__CMDBAR_NOT_FOUND__"
            end if
            set targetNote to item 1 of matchingNotes
            if password protected of targetNote is true then
                return "__CMDBAR_LOCKED__"
            end if
            return plaintext of targetNote as text
        end tell
        """

        guard let script = NSAppleScript(source: source) else {
            throw NotesError.scriptFailed("Could not compile AppleScript for Notes.")
        }
        var errorDict: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorDict)
        if let errorDict {
            let message = (errorDict[NSAppleScript.errorMessage] as? String)
                ?? "Could not read note from Apple Notes. Check Automation permissions in System Settings."
            throw NotesError.scriptFailed(message)
        }

        let value = descriptor.stringValue ?? ""
        if value == "__CMDBAR_NOT_FOUND__" {
            throw NotesError.noteNotFound
        }
        if value == "__CMDBAR_LOCKED__" {
            throw NotesError.noteLocked
        }
        return value
    }

    func createNote(title: String, body: String, folderName: String?) throws {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw NotesError.emptyTitle
        }

        let htmlBody = Self.buildHTMLBody(title: trimmedTitle, body: body)
        let escapedBody = Self.escapeForAppleScript(htmlBody)

        let source: String
        if let folder = folderName?.trimmingCharacters(in: .whitespacesAndNewlines), !folder.isEmpty {
            let escapedFolder = Self.escapeForAppleScript(folder)
            source = """
            tell application "Notes"
                if exists folder "\(escapedFolder)" then
                    make new note at folder "\(escapedFolder)" with properties {body:"\(escapedBody)"}
                else
                    make new note with properties {body:"\(escapedBody)"}
                end if
            end tell
            """
        } else {
            source = """
            tell application "Notes"
                make new note with properties {body:"\(escapedBody)"}
            end tell
            """
        }

        guard let script = NSAppleScript(source: source) else {
            throw NotesError.scriptFailed("Could not compile AppleScript for Notes.")
        }
        var errorDict: NSDictionary?
        script.executeAndReturnError(&errorDict)
        if let errorDict {
            let message = (errorDict[NSAppleScript.errorMessage] as? String)
                ?? "Could not create note in Apple Notes. Check Automation permissions in System Settings."
            throw NotesError.scriptFailed(message)
        }
    }

    private nonisolated static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private nonisolated static func escapeForAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}
