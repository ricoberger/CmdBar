import AppKit
import Foundation
import Observation
import SQLite3

nonisolated enum MailFilter: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case inbox
    case unread
    case flagged
    case sent
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbox: return "Inbox"
        case .unread: return "Unread"
        case .flagged: return "Flagged"
        case .sent: return "Sent"
        case .all: return "All Mail"
        }
    }
}

nonisolated struct MailAccountInfo: Hashable, Sendable {
    let identifier: String
    let description: String?
    let username: String?
    let emailAddresses: [String]

    init(
        identifier: String,
        description: String?,
        username: String?,
        emailAddresses: [String] = []
    ) {
        self.identifier = identifier
        self.description = description
        self.username = username
        self.emailAddresses = emailAddresses
    }

    var primaryEmail: String? {
        if let user = username?.trimmingCharacters(in: .whitespacesAndNewlines), user.contains("@") {
            return user
        }
        return emailAddresses.first
    }

    var displayName: String? {
        if let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines), !desc.isEmpty {
            return desc
        }
        if let email = primaryEmail {
            return email
        }
        return nil
    }

    var displayLabel: String {
        let user = primaryEmail ?? username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let desc = description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !desc.isEmpty && !user.isEmpty && desc.lowercased() != user.lowercased() {
            return "\(desc) (\(user))"
        }
        return !user.isEmpty ? user : (desc.isEmpty ? identifier : desc)
    }

    func matches(_ queryLower: String) -> Bool {
        if let user = username?.lowercased(), user.contains(queryLower) { return true }
        if let desc = description?.lowercased(), desc.contains(queryLower) { return true }
        if emailAddresses.contains(where: { $0.lowercased().contains(queryLower) }) { return true }
        return identifier.lowercased().contains(queryLower)
    }
}

nonisolated struct MailSenderOption: Identifiable, Hashable, Sendable {
    let email: String
    let accountDescription: String?

    var id: String { email.lowercased() }

    var displayLabel: String {
        let desc = accountDescription?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !desc.isEmpty && desc.lowercased() != email.lowercased() {
            return "\(desc) (\(email))"
        }
        return email
    }
}

nonisolated struct MailMessageItem: Identifiable, Hashable, Sendable {
    let id: String
    let rowID: Int64
    let messageIDHeader: String?
    let subject: String
    let senderName: String
    let senderAddress: String
    let snippet: String?
    let mailboxURL: String
    let folderName: String
    let accountName: String?
    let accountAddress: String?
    let dateReceived: Date
    let isRead: Bool
    let isFlagged: Bool

    init(
        id: String,
        rowID: Int64,
        messageIDHeader: String?,
        subject: String,
        senderName: String,
        senderAddress: String,
        snippet: String?,
        mailboxURL: String,
        folderName: String,
        accountName: String? = nil,
        accountAddress: String? = nil,
        dateReceived: Date,
        isRead: Bool,
        isFlagged: Bool
    ) {
        self.id = id
        self.rowID = rowID
        self.messageIDHeader = messageIDHeader
        self.subject = subject
        self.senderName = senderName
        self.senderAddress = senderAddress
        self.snippet = snippet
        self.mailboxURL = mailboxURL
        self.folderName = folderName
        self.accountName = accountName
        self.accountAddress = accountAddress
        self.dateReceived = dateReceived
        self.isRead = isRead
        self.isFlagged = isFlagged
    }

    var normalizedMessageID: String? {
        guard let raw = messageIDHeader?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty
        else { return nil }
        var trimmed = raw
        if trimmed.hasPrefix("<") { trimmed.removeFirst() }
        if trimmed.hasSuffix(">") { trimmed.removeLast() }
        return trimmed.isEmpty ? nil : trimmed
    }

    var displaySender: String {
        let name = senderName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return name }
        let address = senderAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if !address.isEmpty { return address }
        return "Unknown Sender"
    }

    func formattedDate(relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(dateReceived, inSameDayAs: now) {
            let tf = DateFormatter()
            tf.calendar = calendar
            tf.timeStyle = .short
            tf.dateStyle = .none
            return "Today · \(tf.string(from: dateReceived))"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(dateReceived, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        let df = DateFormatter()
        df.calendar = calendar
        df.dateStyle = .medium
        df.timeStyle = .none
        return df.string(from: dateReceived)
    }

    func formattedSubtitle(relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        var parts: [String] = [displaySender, formattedDate(relativeTo: now, calendar: calendar)]
        if let snippet = snippet?.trimmingCharacters(in: .whitespacesAndNewlines), !snippet.isEmpty {
            let singleLine = snippet
                .replacingOccurrences(of: "\r\n", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\t", with: " ")
            parts.append(singleLine)
        }
        return parts.joined(separator: " · ")
    }

    var searchKeywords: [String] {
        var terms: [String] = [displaySender, folderName]
        if !senderAddress.isEmpty && senderAddress.lowercased() != displaySender.lowercased() {
            terms.append(senderAddress)
        }
        if let snippet, !snippet.isEmpty {
            terms.append(snippet)
        }
        if !isRead {
            terms.append("unread")
        }
        if isFlagged {
            terms.append("flagged")
        }
        return terms
    }
}

nonisolated enum MailLoadResult: Sendable {
    case success([MailMessageItem])
    case permissionDenied
    case failure(String)
}

nonisolated struct MailUnreadInboxSnapshot: Sendable {
    let unreadCount: Int
    let messages: [MailMessageItem]
    let permissionDenied: Bool
}

enum MailError: LocalizedError {
    case missingRecipient
    case missingMessageID
    case messageNotFound
    case scriptFailed(String)

    var errorDescription: String? {
        switch self {
        case .missingRecipient:
            return "Please enter at least one recipient."
        case .missingMessageID:
            return "This message does not have a Mail Message-ID."
        case .messageNotFound:
            return "No matching message was found in Apple Mail."
        case .scriptFailed(let message):
            return message
        }
    }
}

@Observable
final class MailManager {
    nonisolated static func discoverMailDirectory() -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let mailBase = home.appendingPathComponent("Library/Mail", isDirectory: true)
        if let entries = try? FileManager.default.contentsOfDirectory(
            at: mailBase,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            let versioned = entries.compactMap { url -> (Int, URL)? in
                let name = url.lastPathComponent
                guard name.hasPrefix("V"), let version = Int(name.dropFirst()) else { return nil }
                let dbPath = url.appendingPathComponent("MailData/Envelope Index").path
                guard FileManager.default.fileExists(atPath: dbPath) else { return nil }
                return (version, url)
            }
            if let latest = versioned.max(by: { $0.0 < $1.0 }) {
                return latest.1
            }
        }
        return mailBase.appendingPathComponent("V10", isDirectory: true)
    }

    nonisolated static var defaultDatabasePath: String {
        discoverMailDirectory().appendingPathComponent("MailData/Envelope Index").path
    }

    nonisolated static var defaultMailRootPath: String {
        discoverMailDirectory().path
    }

    nonisolated static var defaultAccountsDatabasePath: String {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Accounts/Accounts4.sqlite")
            .path
    }

    let databasePath: String
    let mailRootPath: String
    let accountsDatabasePath: String

    init(
        databasePath: String = MailManager.defaultDatabasePath,
        mailRootPath: String = MailManager.defaultMailRootPath,
        accountsDatabasePath: String = MailManager.defaultAccountsDatabasePath
    ) {
        self.databasePath = databasePath
        self.mailRootPath = mailRootPath
        self.accountsDatabasePath = accountsDatabasePath
    }

    nonisolated static func mailboxAccountIdentifier(from urlString: String) -> String? {
        guard !urlString.isEmpty else { return nil }
        if let url = URL(string: urlString), let host = url.host, !host.isEmpty {
            return host.uppercased()
        }
        if let schemeRange = urlString.range(of: "://") {
            let afterScheme = urlString[schemeRange.upperBound...]
            let host = afterScheme.prefix(while: { $0 != "/" })
            if !host.isEmpty {
                return String(host).uppercased()
            }
        }
        return nil
    }

    nonisolated func loadAccountMap() -> [String: MailAccountInfo] {
        guard FileManager.default.fileExists(atPath: accountsDatabasePath),
              FileManager.default.isReadableFile(atPath: accountsDatabasePath) else {
            return [:]
        }

        var db: OpaquePointer?
        let openFlags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(accountsDatabasePath, &db, openFlags, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return [:]
        }
        defer { sqlite3_close(db) }

        let hasParentColumn = Self.columnExists("ZPARENTACCOUNT", inTable: "ZACCOUNT", db: db)
        let hasPKColumn = Self.columnExists("Z_PK", inTable: "ZACCOUNT", db: db)
        let hasPropertyTable = Self.tableExists("ZACCOUNTPROPERTY", in: db)

        var propertiesByOwnerPK: [Int64: [String]] = [:]
        if hasPKColumn && hasPropertyTable {
            let propSQL = """
                SELECT ZOWNER, ZVALUE
                FROM ZACCOUNTPROPERTY
                WHERE ZOWNER IS NOT NULL
                  AND ZKEY IN ('EmailAliases', 'IdentityEmailAddress', 'primaryEmail', 'email-address')
                """
            var propStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, propSQL, -1, &propStmt, nil) == SQLITE_OK, let propStmt {
                defer { sqlite3_finalize(propStmt) }
                while sqlite3_step(propStmt) == SQLITE_ROW {
                    let ownerPK = sqlite3_column_int64(propStmt, 0)
                    let colType = sqlite3_column_type(propStmt, 1)
                    var extracted: [String] = []
                    if colType == SQLITE_BLOB,
                       let bytes = sqlite3_column_blob(propStmt, 1) {
                        let byteCount = Int(sqlite3_column_bytes(propStmt, 1))
                        if byteCount > 0 {
                            let data = Data(bytes: bytes, count: byteCount)
                            extracted = Self.extractEmailsFromPropertyListBlob(data)
                        }
                    } else if let textC = sqlite3_column_text(propStmt, 1) {
                        let str = String(cString: textC).trimmingCharacters(in: .whitespacesAndNewlines)
                        if Self.isPlausibleEmail(str) {
                            extracted = [str]
                        }
                    }
                    if !extracted.isEmpty {
                        propertiesByOwnerPK[ownerPK, default: []].append(contentsOf: extracted)
                    }
                }
            }
        }

        let sql: String
        if hasParentColumn && hasPKColumn {
            sql = """
                SELECT
                    a.Z_PK,
                    a.ZPARENTACCOUNT,
                    a.ZIDENTIFIER,
                    COALESCE(NULLIF(a.ZACCOUNTDESCRIPTION, ''), p.ZACCOUNTDESCRIPTION),
                    COALESCE(NULLIF(a.ZUSERNAME, ''), p.ZUSERNAME)
                FROM ZACCOUNT a
                LEFT JOIN ZACCOUNT p ON a.ZPARENTACCOUNT = p.Z_PK
                WHERE a.ZIDENTIFIER IS NOT NULL
                """
        } else {
            sql = """
                SELECT
                    0,
                    NULL,
                    ZIDENTIFIER,
                    ZACCOUNTDESCRIPTION,
                    ZUSERNAME
                FROM ZACCOUNT
                WHERE ZIDENTIFIER IS NOT NULL
                """
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return [:]
        }
        defer { sqlite3_finalize(stmt) }

        var map: [String: MailAccountInfo] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idC = sqlite3_column_text(stmt, 2) else { continue }
            let pk = sqlite3_column_int64(stmt, 0)
            let parentPK: Int64? = sqlite3_column_type(stmt, 1) == SQLITE_NULL ? nil : sqlite3_column_int64(stmt, 1)
            let identifier = String(cString: idC).uppercased()
            let desc = sqlite3_column_text(stmt, 3).map { String(cString: $0) }
            let username = sqlite3_column_text(stmt, 4).map { String(cString: $0) }

            var seenEmails: Set<String> = []
            var emails: [String] = []
            func addEmail(_ candidate: String?) {
                guard let raw = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
                      Self.isPlausibleEmail(raw),
                      seenEmails.insert(raw.lowercased()).inserted else {
                    return
                }
                emails.append(raw)
            }

            if let ownProps = propertiesByOwnerPK[pk] {
                for email in ownProps { addEmail(email) }
            }
            if let parentPK, let parentProps = propertiesByOwnerPK[parentPK] {
                for email in parentProps { addEmail(email) }
            }
            addEmail(username)

            map[identifier] = MailAccountInfo(
                identifier: identifier,
                description: desc,
                username: username,
                emailAddresses: emails
            )
        }
        return map
    }

    nonisolated static func isPlausibleEmail(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains(where: { $0.isWhitespace }),
              let atIndex = trimmed.firstIndex(of: "@"),
              atIndex > trimmed.startIndex else {
            return false
        }
        let domain = trimmed[trimmed.index(after: atIndex)...]
        guard !domain.isEmpty,
              !domain.contains("@"),
              domain.contains("."),
              !domain.hasPrefix("."),
              !domain.hasSuffix(".") else {
            return false
        }
        return true
    }

    nonisolated static func extractEmailsFromPropertyListBlob(_ data: Data) -> [String] {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) else {
            return []
        }
        var seen: Set<String> = []
        var found: [String] = []

        func walk(_ node: Any) {
            if let str = node as? String {
                if isPlausibleEmail(str) && seen.insert(str.lowercased()).inserted {
                    found.append(str)
                }
            } else if let array = node as? [Any] {
                for item in array { walk(item) }
            } else if let dict = node as? [String: Any] {
                for value in dict.values { walk(value) }
            }
        }

        walk(plist)
        return found
    }

    nonisolated static func hasFullDiskAccess(databasePath: String = MailManager.defaultDatabasePath) -> Bool {
        FileManager.default.isReadableFile(atPath: databasePath)
    }

    // MARK: - Mailbox URL Classification

    nonisolated static func decodedMailboxPath(from urlString: String) -> String {
        guard !urlString.isEmpty else { return "" }
        if let url = URL(string: urlString) {
            let path = url.path.removingPercentEncoding ?? url.path
            return path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        if let schemeRange = urlString.range(of: "://") {
            let afterScheme = urlString[schemeRange.upperBound...]
            if let slashIdx = afterScheme.firstIndex(of: "/") {
                let rawPath = String(afterScheme[afterScheme.index(after: slashIdx)...])
                let decoded = rawPath.removingPercentEncoding ?? rawPath
                return decoded.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            }
        }
        return urlString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    nonisolated static func parseFolderName(from urlString: String) -> String {
        var path = decodedMailboxPath(from: urlString)
        if path.isEmpty { return "Mailbox" }

        let lower = path.lowercased()
        if lower == "inbox" { return "Inbox" }
        if lower == "sent" || lower == "sent messages" || lower == "sent items"
            || lower == "sent mail" || lower == "[gmail]/sent mail" {
            return "Sent"
        }
        if lower == "drafts" || lower == "[gmail]/drafts" { return "Drafts" }
        if lower == "trash" || lower == "deleted messages" || lower == "deleted items"
            || lower == "bin" || lower == "[gmail]/trash" || lower == "[gmail]/bin" {
            return "Trash"
        }
        if lower == "junk" || lower == "junk e-mail" || lower == "spam" || lower == "[gmail]/spam" {
            return "Junk"
        }
        if lower == "[gmail]/all mail" || lower == "all mail" { return "All Mail" }
        if lower == "archive" || lower == "archives" { return "Archive" }

        if path.hasPrefix("[Gmail]/") {
            path = String(path.dropFirst("[Gmail]/".count))
        } else if path.hasPrefix("[Google Mail]/") {
            path = String(path.dropFirst("[Google Mail]/".count))
        }
        return path.isEmpty ? "Mailbox" : path
    }

    nonisolated static func isInboxMailbox(_ urlString: String) -> Bool {
        let lower = decodedMailboxPath(from: urlString).lowercased()
        return lower == "inbox"
    }

    nonisolated static func isSentMailbox(_ urlString: String) -> Bool {
        let lower = decodedMailboxPath(from: urlString).lowercased()
        return lower == "sent"
            || lower == "sent messages"
            || lower == "sent items"
            || lower == "sent mail"
            || lower == "[gmail]/sent mail"
            || lower == "[google mail]/sent mail"
    }

    nonisolated static func isExcludedMailbox(_ urlString: String) -> Bool {
        let lower = decodedMailboxPath(from: urlString).lowercased()
        if lower.isEmpty { return false }
        let excludedExact: Set<String> = [
            "trash",
            "deleted messages",
            "deleted items",
            "bin",
            "[gmail]/trash",
            "[gmail]/bin",
            "[google mail]/trash",
            "[google mail]/bin",
            "junk",
            "junk e-mail",
            "junk email",
            "spam",
            "[gmail]/spam",
            "[google mail]/spam",
            "drafts",
            "[gmail]/drafts",
            "[google mail]/drafts",
            "outbox",
        ]
        if excludedExact.contains(lower) { return true }
        let parts = lower.split(separator: "/").map(String.init)
        if let first = parts.first,
           first == "trash" || first == "junk" || first == "spam" || first == "deleted messages" || first == "deleted items" {
            return true
        }
        return false
    }

    nonisolated func loadSendableAccounts() -> [MailSenderOption] {
        guard FileManager.default.fileExists(atPath: databasePath),
              FileManager.default.isReadableFile(atPath: databasePath) else {
            return []
        }

        let accountMap = loadAccountMap()
        guard !accountMap.isEmpty else { return [] }

        var db: OpaquePointer?
        let openFlags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(databasePath, &db, openFlags, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return []
        }
        defer { sqlite3_close(db) }

        let sql = "SELECT url FROM mailboxes"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return []
        }
        defer { sqlite3_finalize(stmt) }

        var mailboxAccountIDs: Set<String> = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let urlC = sqlite3_column_text(stmt, 0) else { continue }
            if let id = Self.mailboxAccountIdentifier(from: String(cString: urlC)) {
                mailboxAccountIDs.insert(id)
            }
        }

        var seenAddresses: Set<String> = []
        var options: [MailSenderOption] = []
        for id in mailboxAccountIDs {
            guard let info = accountMap[id] else { continue }
            let candidates = info.emailAddresses.isEmpty
                ? (info.primaryEmail.map { [$0] } ?? [])
                : info.emailAddresses
            for email in candidates {
                if seenAddresses.insert(email.lowercased()).inserted {
                    options.append(MailSenderOption(email: email, accountDescription: info.description))
                }
            }
        }

        return options.sorted {
            $0.displayLabel.localizedCaseInsensitiveCompare($1.displayLabel) == .orderedAscending
        }
    }

    // MARK: - SQLite Queries

    nonisolated func loadMessages(
        filter: MailFilter = .inbox,
        query: String = "",
        folderFilter: String? = nil,
        accountFilter: String? = nil,
        limit: Int = 200
    ) -> MailLoadResult {
        guard FileManager.default.fileExists(atPath: databasePath) else {
            return .failure("Apple Mail database was not found.")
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
            return .failure("Could not open Apple Mail database.")
        }
        defer { sqlite3_close(db) }

        let accountMap = loadAccountMap()
        let hasGlobalData = Self.tableExists("message_global_data", in: db)
        let hasSummaries = Self.tableExists("summaries", in: db)
        let hasRecipients = Self.tableExists("recipients", in: db)

        let messageIDSelect = hasGlobalData ? "g.message_id_header" : "NULL"
        let globalDataJoin = hasGlobalData
            ? "LEFT JOIN message_global_data g ON m.global_message_id = g.ROWID"
            : ""
        let summarySelect = hasSummaries ? "sum.summary" : "NULL"
        let summaryJoin = hasSummaries
            ? "LEFT JOIN summaries sum ON m.summary = sum.ROWID"
            : ""

        var whereClauses: [String] = ["COALESCE(m.deleted, 0) = 0"]
        switch filter {
        case .unread:
            whereClauses.append("COALESCE(m.read, 0) = 0")
        case .flagged:
            whereClauses.append("COALESCE(m.flagged, 0) = 1")
        case .inbox, .sent, .all:
            break
        }

        let tokens = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        var bindPatterns: [String] = []
        for token in tokens {
            let lowerToken = token.lowercased()
            let escaped = Self.escapeSQLLike(lowerToken)
            let pattern = "%\(escaped)%"

            var orParts: [String] = [
                "LOWER(COALESCE(m.subject_prefix, '') || COALESCE(s.subject, '')) LIKE ? ESCAPE '\\'",
                "LOWER(COALESCE(a.comment, '')) LIKE ? ESCAPE '\\'",
                "LOWER(COALESCE(a.address, '')) LIKE ? ESCAPE '\\'",
                "LOWER(COALESCE(mb.url, '')) LIKE ? ESCAPE '\\'",
            ]
            bindPatterns.append(contentsOf: [pattern, pattern, pattern, pattern])

            if hasSummaries {
                orParts.append("LOWER(COALESCE(sum.summary, '')) LIKE ? ESCAPE '\\'")
                bindPatterns.append(pattern)
            }
            if hasRecipients {
                orParts.append("""
                    EXISTS (
                        SELECT 1 FROM recipients r
                        JOIN addresses ra ON r.address = ra.ROWID
                        WHERE r.message = m.ROWID
                          AND (
                              LOWER(COALESCE(ra.address, '')) LIKE ? ESCAPE '\\'
                              OR LOWER(COALESCE(ra.comment, '')) LIKE ? ESCAPE '\\'
                          )
                    )
                """)
                bindPatterns.append(contentsOf: [pattern, pattern])
            }

            // Also match accounts whose email address or description contains the token
            let matchingAccountIDs = accountMap.values
                .filter { $0.matches(lowerToken) }
                .map(\.identifier)
            for accountID in matchingAccountIDs {
                orParts.append("UPPER(COALESCE(mb.url, '')) LIKE ? ESCAPE '\\'")
                bindPatterns.append("%\(Self.escapeSQLLike(accountID))%")
            }

            whereClauses.append("(\(orParts.joined(separator: " OR ")))")
        }

        let sql = """
            SELECT
                m.ROWID,
                \(messageIDSelect),
                COALESCE(m.subject_prefix, ''),
                COALESCE(s.subject, ''),
                COALESCE(a.comment, ''),
                COALESCE(a.address, ''),
                \(summarySelect),
                COALESCE(mb.url, ''),
                COALESCE(m.date_received, m.date_sent, 0),
                COALESCE(m.read, 0),
                COALESCE(m.flagged, 0)
            FROM messages m
            LEFT JOIN subjects s ON m.subject = s.ROWID
            LEFT JOIN addresses a ON m.sender = a.ROWID
            \(summaryJoin)
            LEFT JOIN mailboxes mb ON m.mailbox = mb.ROWID
            \(globalDataJoin)
            WHERE \(whereClauses.joined(separator: " AND "))
            ORDER BY COALESCE(m.date_received, m.date_sent, 0) DESC
            """

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            let err = sqlite3_errmsg(db).map { String(cString: $0) } ?? "SQLite query failed."
            return .failure(err)
        }
        defer { sqlite3_finalize(stmt) }

        var bindIndex: Int32 = 1
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for pattern in bindPatterns {
            sqlite3_bind_text(stmt, bindIndex, pattern, -1, transient)
            bindIndex += 1
        }

        let normalizedFolderFilter = folderFilter?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let normalizedAccountFilter = accountFilter?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let clampedLimit = max(1, min(limit, 500))

        var messages: [MailMessageItem] = []
        messages.reserveCapacity(min(clampedLimit, 200))
        var seenMessageIDs: Set<String> = []

        while sqlite3_step(stmt) == SQLITE_ROW {
            let mailboxURL = sqlite3_column_text(stmt, 7).map { String(cString: $0) } ?? ""

            switch filter {
            case .inbox:
                guard Self.isInboxMailbox(mailboxURL) else { continue }
            case .sent:
                guard Self.isSentMailbox(mailboxURL) else { continue }
            case .unread, .flagged, .all:
                guard !Self.isExcludedMailbox(mailboxURL) else { continue }
            }

            let accountInfo = Self.mailboxAccountIdentifier(from: mailboxURL).flatMap { accountMap[$0] }
            if let normalizedAccountFilter, !normalizedAccountFilter.isEmpty {
                guard let info = accountInfo, info.matches(normalizedAccountFilter) else { continue }
            }

            let folderName = Self.parseFolderName(from: mailboxURL)
            if let normalizedFolderFilter, !normalizedFolderFilter.isEmpty {
                let matchesFolder = folderName.lowercased().contains(normalizedFolderFilter)
                    || Self.decodedMailboxPath(from: mailboxURL).lowercased().contains(normalizedFolderFilter)
                guard matchesFolder else { continue }
            }

            let rowID = sqlite3_column_int64(stmt, 0)
            let messageIDHeader = sqlite3_column_text(stmt, 1).map { String(cString: $0) }

            // Deduplicate identical messages across IMAP "All Mail" / label copies when present
            if let header = messageIDHeader, !header.isEmpty {
                let dedupeKey = "\(header.lowercased())|\(folderName.lowercased())|\(accountInfo?.identifier ?? "")"
                guard seenMessageIDs.insert(dedupeKey).inserted else { continue }
            }

            let subjectPrefix = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
            let subjectBody = sqlite3_column_text(stmt, 3).map { String(cString: $0) } ?? ""
            let combinedSubject = (subjectPrefix + subjectBody).trimmingCharacters(in: .whitespacesAndNewlines)
            let subject = combinedSubject.isEmpty ? "(No Subject)" : combinedSubject

            let senderName = sqlite3_column_text(stmt, 4).map { String(cString: $0) } ?? ""
            let senderAddress = sqlite3_column_text(stmt, 5).map { String(cString: $0) } ?? ""
            let snippet = sqlite3_column_text(stmt, 6).map { String(cString: $0) }
            let timestamp = sqlite3_column_double(stmt, 8)
            let isRead = sqlite3_column_int(stmt, 9) != 0
            let isFlagged = sqlite3_column_int(stmt, 10) != 0

            messages.append(
                MailMessageItem(
                    id: String(rowID),
                    rowID: rowID,
                    messageIDHeader: messageIDHeader,
                    subject: subject,
                    senderName: senderName,
                    senderAddress: senderAddress,
                    snippet: snippet,
                    mailboxURL: mailboxURL,
                    folderName: folderName,
                    accountName: accountInfo?.displayName,
                    accountAddress: accountInfo?.username,
                    dateReceived: Date(timeIntervalSince1970: timestamp),
                    isRead: isRead,
                    isFlagged: isFlagged
                )
            )

            if messages.count >= clampedLimit {
                break
            }
        }

        return .success(messages)
    }

    nonisolated func loadUnreadInboxSnapshot(limit: Int = 25) -> MailUnreadInboxSnapshot {
        guard FileManager.default.fileExists(atPath: databasePath),
              FileManager.default.isReadableFile(atPath: databasePath) else {
            return MailUnreadInboxSnapshot(unreadCount: 0, messages: [], permissionDenied: true)
        }

        var db: OpaquePointer?
        let openFlags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let openStatus = sqlite3_open_v2(databasePath, &db, openFlags, nil)
        guard openStatus == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return MailUnreadInboxSnapshot(
                unreadCount: 0,
                messages: [],
                permissionDenied: openStatus == SQLITE_CANTOPEN || openStatus == SQLITE_PERM
            )
        }
        defer { sqlite3_close(db) }

        let hasGlobalData = Self.tableExists("message_global_data", in: db)
        let hasSummaries = Self.tableExists("summaries", in: db)
        let messageIDSelect = hasGlobalData ? "g.message_id_header" : "NULL"
        let globalDataJoin = hasGlobalData
            ? "LEFT JOIN message_global_data g ON m.global_message_id = g.ROWID"
            : ""
        let summarySelect = hasSummaries ? "sum.summary" : "NULL"
        let summaryJoin = hasSummaries
            ? "LEFT JOIN summaries sum ON m.summary = sum.ROWID"
            : ""

        let sql = """
            SELECT
                m.ROWID,
                \(messageIDSelect),
                COALESCE(m.subject_prefix, ''),
                COALESCE(s.subject, ''),
                COALESCE(a.comment, ''),
                COALESCE(a.address, ''),
                \(summarySelect),
                COALESCE(mb.url, ''),
                COALESCE(m.date_received, m.date_sent, 0),
                COALESCE(m.flagged, 0)
            FROM messages m
            LEFT JOIN subjects s ON m.subject = s.ROWID
            LEFT JOIN addresses a ON m.sender = a.ROWID
            \(summaryJoin)
            LEFT JOIN mailboxes mb ON m.mailbox = mb.ROWID
            \(globalDataJoin)
            WHERE COALESCE(m.deleted, 0) = 0
              AND COALESCE(m.read, 0) = 0
            ORDER BY COALESCE(m.date_received, m.date_sent, 0) DESC
            """

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return MailUnreadInboxSnapshot(unreadCount: 0, messages: [], permissionDenied: false)
        }
        defer { sqlite3_finalize(stmt) }

        var totalUnread = 0
        var messages: [MailMessageItem] = []
        let clampedLimit = max(1, min(limit, 50))

        while sqlite3_step(stmt) == SQLITE_ROW {
            let mailboxURL = sqlite3_column_text(stmt, 7).map { String(cString: $0) } ?? ""
            guard Self.isInboxMailbox(mailboxURL) else { continue }
            totalUnread += 1

            if messages.count < clampedLimit {
                let rowID = sqlite3_column_int64(stmt, 0)
                let messageIDHeader = sqlite3_column_text(stmt, 1).map { String(cString: $0) }
                let subjectPrefix = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
                let subjectBody = sqlite3_column_text(stmt, 3).map { String(cString: $0) } ?? ""
                let combinedSubject = (subjectPrefix + subjectBody).trimmingCharacters(in: .whitespacesAndNewlines)
                let subject = combinedSubject.isEmpty ? "(No Subject)" : combinedSubject
                let senderName = sqlite3_column_text(stmt, 4).map { String(cString: $0) } ?? ""
                let senderAddress = sqlite3_column_text(stmt, 5).map { String(cString: $0) } ?? ""
                let snippet = sqlite3_column_text(stmt, 6).map { String(cString: $0) }
                let timestamp = sqlite3_column_double(stmt, 8)
                let isFlagged = sqlite3_column_int(stmt, 9) != 0

                messages.append(
                    MailMessageItem(
                        id: String(rowID),
                        rowID: rowID,
                        messageIDHeader: messageIDHeader,
                        subject: subject,
                        senderName: senderName,
                        senderAddress: senderAddress,
                        snippet: snippet,
                        mailboxURL: mailboxURL,
                        folderName: "Inbox",
                        dateReceived: Date(timeIntervalSince1970: timestamp),
                        isRead: false,
                        isFlagged: isFlagged
                    )
                )
            }
        }

        return MailUnreadInboxSnapshot(unreadCount: totalUnread, messages: messages, permissionDenied: false)
    }

    // MARK: - Open in Apple Mail

    nonisolated static func messageURL(messageIDHeader: String?) -> URL? {
        guard let raw = messageIDHeader?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty
        else { return nil }
        let wrapped = (raw.hasPrefix("<") && raw.hasSuffix(">")) ? raw : "<\(raw)>"
        var allowed = CharacterSet.urlHostAllowed
        allowed.remove(charactersIn: "<>")
        guard let encoded = wrapped.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }
        return URL(string: "message://\(encoded)")
    }

    static func openInMail(message: MailMessageItem) {
        if let url = messageURL(messageIDHeader: message.messageIDHeader),
           NSWorkspace.shared.open(url) {
            return
        }
        openMailApp()
    }

    static func openMailApp() {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.mail") {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        }
    }

    // MARK: - Full Message Body Extraction (.emlx + AppleScript fallback)

    nonisolated func readMessageBody(rowID: Int64, messageIDHeader: String? = nil) throws -> String {
        if let emlxURL = findEMLXFile(forRowID: rowID),
           let data = try? Data(contentsOf: emlxURL),
           let extracted = Self.parseEMLXPlainText(from: data),
           !extracted.isEmpty {
            return extracted
        }

        if let header = messageIDHeader, !header.isEmpty {
            return try fetchBodyViaAppleScript(messageIDHeader: header)
        }

        throw MailError.messageNotFound
    }

    nonisolated func findEMLXFile(forRowID rowID: Int64) -> URL? {
        let rootURL = URL(fileURLWithPath: mailRootPath, isDirectory: true)
        guard FileManager.default.fileExists(atPath: rootURL.path) else { return nil }
        let exactName = "\(rowID).emlx"
        let partialName = "\(rowID).partial.emlx"

        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        var partialMatch: URL?
        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            if name == "MailData" || name == "Attachments" {
                enumerator.skipDescendants()
                continue
            }
            if name == exactName {
                return fileURL
            }
            if name == partialName {
                partialMatch = fileURL
            }
        }
        return partialMatch
    }

    nonisolated static func parseEMLXPlainText(from data: Data) -> String? {
        guard let rawString = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .isoLatin1) else {
            return nil
        }

        // Apple .emlx starts with a line containing the byte count of the RFC 2822 message
        var messageText = rawString
        if let firstNewline = rawString.firstIndex(of: "\n") {
            let firstLine = rawString[..<firstNewline].trimmingCharacters(in: .whitespacesAndNewlines)
            if let byteLength = Int(firstLine), byteLength > 0 {
                let bodyStartOffset = rawString.distance(from: rawString.startIndex, to: rawString.index(after: firstNewline))
                let prefixBytes = rawString.prefix(bodyStartOffset).utf8.count
                if prefixBytes + byteLength <= data.count {
                    let messageSlice = data.subdata(in: prefixBytes..<(prefixBytes + byteLength))
                    messageText = String(data: messageSlice, encoding: .utf8)
                        ?? String(data: messageSlice, encoding: .isoLatin1)
                        ?? String(rawString[rawString.index(after: firstNewline)...])
                } else {
                    messageText = String(rawString[rawString.index(after: firstNewline)...])
                }
            }
        }

        return extractPlainTextFromRFC2822(messageText)
    }

    nonisolated static func extractPlainTextFromRFC2822(_ raw: String) -> String? {
        let normalized = raw
            .replacingOccurrences(of: "\0", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
        guard let separatorRange = normalized.range(of: "\n\n") else {
            let trimmed = normalized.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        let headerBlock = String(normalized[..<separatorRange.lowerBound])
        let bodyBlock = String(normalized[separatorRange.upperBound...])
        let headers = parseHeaders(headerBlock)

        let contentType = headers["content-type"] ?? "text/plain"
        let transferEncoding = (headers["content-transfer-encoding"] ?? "").lowercased()

        if let boundary = extractBoundary(from: contentType) {
            let delimiter = "--\(boundary)"
            let rawParts = bodyBlock.components(separatedBy: delimiter)
            var plainCandidate: String?
            var htmlCandidate: String?

            for part in rawParts.dropFirst() {
                if part.hasPrefix("--") { break }
                let trimmedPart = part.hasPrefix("\n") ? String(part.dropFirst()) : part
                if let subPlain = extractPlainTextFromRFC2822(trimmedPart) {
                    let partLower = trimmedPart.prefix(400).lowercased()
                    if partLower.contains("text/plain") {
                        plainCandidate = plainCandidate ?? subPlain
                    } else if partLower.contains("text/html") {
                        htmlCandidate = htmlCandidate ?? subPlain
                    } else if plainCandidate == nil {
                        plainCandidate = subPlain
                    }
                }
            }
            return plainCandidate ?? htmlCandidate
        }

        let decodedBody = decodeTransferEncoding(bodyBlock, encoding: transferEncoding)
        let lowerCT = contentType.lowercased()
        if lowerCT.contains("text/html") {
            let stripped = stripHTML(decodedBody)
            return stripped.isEmpty ? nil : stripped
        }
        if lowerCT.contains("text/") || lowerCT.isEmpty {
            let trimmed = decodedBody.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    private nonisolated static func parseHeaders(_ block: String) -> [String: String] {
        var headers: [String: String] = [:]
        var currentKey: String?
        for line in block.components(separatedBy: "\n") {
            if (line.hasPrefix(" ") || line.hasPrefix("\t")), let key = currentKey {
                headers[key] = (headers[key] ?? "") + " " + line.trimmingCharacters(in: .whitespaces)
            } else if let colon = line.firstIndex(of: ":") {
                let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[key] = value
                currentKey = key
            }
        }
        return headers
    }

    private nonisolated static func extractBoundary(from contentType: String) -> String? {
        guard let range = contentType.range(of: #"boundary\s*=\s*"?([^";\s]+)"?"#, options: [.regularExpression, .caseInsensitive]) else {
            return nil
        }
        let match = String(contentType[range])
        guard let eq = match.firstIndex(of: "=") else { return nil }
        return match[match.index(after: eq)...]
            .trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
    }

    private nonisolated static func decodeTransferEncoding(_ text: String, encoding: String) -> String {
        if encoding.contains("base64") {
            let cleaned = text.components(separatedBy: .whitespacesAndNewlines).joined()
            if let data = Data(base64Encoded: cleaned),
               let decoded = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                return decoded
            }
        }
        if encoding.contains("quoted-printable") {
            return decodeQuotedPrintable(text)
        }
        return text
    }

    nonisolated static func decodeQuotedPrintable(_ input: String) -> String {
        let unfolded = input.replacingOccurrences(of: "=\n", with: "")
        var bytes: [UInt8] = []
        bytes.reserveCapacity(unfolded.utf8.count)
        let utf8 = Array(unfolded.utf8)
        var i = 0
        while i < utf8.count {
            if utf8[i] == UInt8(ascii: "="), i + 2 < utf8.count,
               let hi = hexVal(utf8[i + 1]), let lo = hexVal(utf8[i + 2]) {
                bytes.append((hi << 4) | lo)
                i += 3
            } else {
                bytes.append(utf8[i])
                i += 1
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    private nonisolated static func hexVal(_ byte: UInt8) -> UInt8? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): return byte - UInt8(ascii: "0")
        case UInt8(ascii: "A")...UInt8(ascii: "F"): return byte - UInt8(ascii: "A") + 10
        case UInt8(ascii: "a")...UInt8(ascii: "f"): return byte - UInt8(ascii: "a") + 10
        default: return nil
        }
    }

    nonisolated static func stripHTML(_ html: String) -> String {
        var text = html
        // Remove <style> and <script> blocks
        text = text.replacingOccurrences(
            of: #"(?is)<(style|script)\b[^>]*>.*?</\1>"#,
            with: "",
            options: .regularExpression
        )
        // Convert block breaks to newlines
        text = text.replacingOccurrences(
            of: #"(?i)<\s*(br|p|div|li|tr|h[1-6])\b[^>]*>"#,
            with: "\n",
            options: .regularExpression
        )
        // Strip remaining tags
        text = text.replacingOccurrences(
            of: #"<[^>]+>"#,
            with: "",
            options: .regularExpression
        )
        // Decode common HTML entities
        let entities: [(String, String)] = [
            ("&nbsp;", " "),
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'"),
        ]
        for (entity, replacement) in entities {
            text = text.replacingOccurrences(of: entity, with: replacement)
        }
        // Collapse excessive blank lines
        text = text.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - AppleScript Actions

    private nonisolated func findMessageAppleScriptSnippet(escapedID: String) -> String {
        """
        set targetMsg to missing value
        try
            set inboxMatches to (messages of inbox whose message id is "\(escapedID)")
            if (count of inboxMatches) > 0 then
                set targetMsg to item 1 of inboxMatches
            end if
        end try
        if targetMsg is missing value then
            repeat with acct in accounts
                repeat with mb in mailboxes of acct
                    try
                        set matches to (messages of mb whose message id is "\(escapedID)")
                        if (count of matches) > 0 then
                            set targetMsg to item 1 of matches
                            exit repeat
                        end if
                    end try
                end repeat
                if targetMsg is not missing value then exit repeat
            end repeat
        end if
        """
    }

    nonisolated func setReadStatus(messageIDHeader: String?, isRead: Bool) throws {
        guard let normalized = normalizeMessageID(messageIDHeader) else {
            throw MailError.missingMessageID
        }
        let escapedID = Self.escapeForAppleScript(normalized)
        let readFlag = isRead ? "true" : "false"
        let source = """
        tell application "Mail"
            \(findMessageAppleScriptSnippet(escapedID: escapedID))
            if targetMsg is missing value then
                return "__CMDBAR_NOT_FOUND__"
            end if
            set read status of targetMsg to \(readFlag)
            return "__CMDBAR_OK__"
        end tell
        """
        let result = try runAppleScript(source)
        if result == "__CMDBAR_NOT_FOUND__" {
            throw MailError.messageNotFound
        }
    }

    nonisolated func trashMessage(messageIDHeader: String?) throws {
        guard let normalized = normalizeMessageID(messageIDHeader) else {
            throw MailError.missingMessageID
        }
        let escapedID = Self.escapeForAppleScript(normalized)
        let source = """
        tell application "Mail"
            \(findMessageAppleScriptSnippet(escapedID: escapedID))
            if targetMsg is missing value then
                return "__CMDBAR_NOT_FOUND__"
            end if
            delete targetMsg
            return "__CMDBAR_OK__"
        end tell
        """
        let result = try runAppleScript(source)
        if result == "__CMDBAR_NOT_FOUND__" {
            throw MailError.messageNotFound
        }
    }

    nonisolated func createDraft(from: String? = nil, to: String, cc: String = "", subject: String, body: String) throws {
        let toRecipients = Self.parseRecipients(to)
        guard !toRecipients.isEmpty else {
            throw MailError.missingRecipient
        }
        let ccRecipients = Self.parseRecipients(cc)

        let escapedSubject = Self.escapeForAppleScript(subject.trimmingCharacters(in: .whitespacesAndNewlines))
        let escapedBody = Self.escapeForAppleScript(body)

        var props: [String] = [
            "subject:\"\(escapedSubject)\"",
            "content:\"\(escapedBody)\"",
            "visible:true",
        ]
        if let from = from?.trimmingCharacters(in: .whitespacesAndNewlines), !from.isEmpty {
            let escapedFrom = Self.escapeForAppleScript(from)
            props.insert("sender:\"\(escapedFrom)\"", at: 0)
        }

        var recipientLines: [String] = []
        for address in toRecipients {
            let escaped = Self.escapeForAppleScript(address)
            recipientLines.append("make new to recipient at end of to recipients with properties {address:\"\(escaped)\"}")
        }
        for address in ccRecipients {
            let escaped = Self.escapeForAppleScript(address)
            recipientLines.append("make new cc recipient at end of cc recipients with properties {address:\"\(escaped)\"}")
        }

        let source = """
        tell application "Mail"
            set newMessage to make new outgoing message with properties {\(props.joined(separator: ", "))}
            tell newMessage
                \(recipientLines.joined(separator: "\n                "))
            end tell
            activate
        end tell
        """
        _ = try runAppleScript(source)
    }

    private nonisolated func fetchBodyViaAppleScript(messageIDHeader: String) throws -> String {
        guard let normalized = normalizeMessageID(messageIDHeader) else {
            throw MailError.missingMessageID
        }
        let escapedID = Self.escapeForAppleScript(normalized)
        let source = """
        tell application "Mail"
            \(findMessageAppleScriptSnippet(escapedID: escapedID))
            if targetMsg is missing value then
                return "__CMDBAR_NOT_FOUND__"
            end if
            return content of targetMsg as text
        end tell
        """
        let result = try runAppleScript(source)
        if result == "__CMDBAR_NOT_FOUND__" {
            throw MailError.messageNotFound
        }
        return result
    }

    private nonisolated func runAppleScript(_ source: String) throws -> String {
        guard let script = NSAppleScript(source: source) else {
            throw MailError.scriptFailed("Could not compile AppleScript for Mail.")
        }
        var errorDict: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorDict)
        if let errorDict {
            let message = (errorDict[NSAppleScript.errorMessage] as? String)
                ?? "Could not communicate with Apple Mail. Check Automation permissions in System Settings."
            throw MailError.scriptFailed(message)
        }
        return descriptor.stringValue ?? ""
    }

    // MARK: - Helpers

    nonisolated static func parseRecipients(_ raw: String) -> [String] {
        raw.split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private nonisolated func normalizeMessageID(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty
        else { return nil }
        var result = trimmed
        if result.hasPrefix("<") { result.removeFirst() }
        if result.hasSuffix(">") { result.removeLast() }
        return result.isEmpty ? nil : result
    }

    private nonisolated static func tableExists(_ name: String, in db: OpaquePointer) -> Bool {
        let sql = "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ? LIMIT 1"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return false
        }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(stmt, 1, name, -1, transient)
        return sqlite3_step(stmt) == SQLITE_ROW
    }

    private nonisolated static func columnExists(_ column: String, inTable table: String, db: OpaquePointer) -> Bool {
        let sql = "PRAGMA table_info(\(table))"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return false
        }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let nameC = sqlite3_column_text(stmt, 1),
               String(cString: nameC).caseInsensitiveCompare(column) == .orderedSame {
                return true
            }
        }
        return false
    }

    private nonisolated static func escapeSQLLike(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    private nonisolated static func escapeForAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}
