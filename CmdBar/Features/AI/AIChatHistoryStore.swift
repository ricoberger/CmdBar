import Foundation
import SQLite3

private let SQLITE_TRANSIENT_AI = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AIChatHistoryStore {
    private var db: OpaquePointer?
    private let databasePath: String

    init(databasePath: String? = nil, retentionDays: Int? = 30) {
        if let databasePath {
            self.databasePath = databasePath
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = appSupport.appendingPathComponent("CmdBar", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.databasePath = dir.appendingPathComponent("ai-chats.sqlite").path
        }

        openDatabase()
        createTablesIfNeeded()
        if let retentionDays {
            prune(retentionDays: retentionDays)
        }
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    private func openDatabase() {
        if sqlite3_open(databasePath, &db) != SQLITE_OK {
            db = nil
            return
        }
        sqlite3_exec(db, "PRAGMA foreign_keys = ON;", nil, nil, nil)
    }

    private func createTablesIfNeeded() {
        guard let db else { return }
        let sql = """
        CREATE TABLE IF NOT EXISTS conversations (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            model_selection_json TEXT NOT NULL,
            model_label TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS messages (
            id TEXT PRIMARY KEY,
            conversation_id TEXT NOT NULL,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            is_error INTEGER NOT NULL DEFAULT 0,
            created_at REAL NOT NULL,
            seq INTEGER NOT NULL,
            FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
        );
        CREATE INDEX IF NOT EXISTS idx_conversations_updated_at ON conversations(updated_at DESC);
        CREATE INDEX IF NOT EXISTS idx_messages_conversation_seq ON messages(conversation_id, seq ASC);
        """
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    func saveConversation(
        id: UUID,
        title: String,
        modelSelection: AIModelSelection,
        modelLabel: String,
        messages: [AIChatMessage],
        retentionDays: Int?
    ) {
        guard let db, !messages.isEmpty else { return }
        let now = Date().timeIntervalSince1970
        let createdAt = messages.first?.createdAt.timeIntervalSince1970 ?? now
        let selectionJSON = (try? String(data: JSONEncoder().encode(modelSelection), encoding: .utf8)) ?? "\"apple-intelligence\""

        sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil)

        let upsertConvSQL = """
        INSERT INTO conversations (id, title, model_selection_json, model_label, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            model_selection_json = excluded.model_selection_json,
            model_label = excluded.model_label,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, upsertConvSQL, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id.uuidString, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_text(stmt, 2, title, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_text(stmt, 3, selectionJSON, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_text(stmt, 4, modelLabel, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_double(stmt, 5, createdAt)
            sqlite3_bind_double(stmt, 6, now)
            sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        let deleteMsgsSQL = "DELETE FROM messages WHERE conversation_id = ?;"
        var delStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, deleteMsgsSQL, -1, &delStmt, nil) == SQLITE_OK {
            sqlite3_bind_text(delStmt, 1, id.uuidString, -1, SQLITE_TRANSIENT_AI)
            sqlite3_step(delStmt)
            sqlite3_finalize(delStmt)
        }

        let insertMsgSQL = """
        INSERT INTO messages (id, conversation_id, role, content, is_error, created_at, seq)
        VALUES (?, ?, ?, ?, ?, ?, ?);
        """
        var msgStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, insertMsgSQL, -1, &msgStmt, nil) == SQLITE_OK {
            for (index, msg) in messages.enumerated() {
                sqlite3_reset(msgStmt)
                sqlite3_clear_bindings(msgStmt)
                sqlite3_bind_text(msgStmt, 1, msg.id.uuidString, -1, SQLITE_TRANSIENT_AI)
                sqlite3_bind_text(msgStmt, 2, id.uuidString, -1, SQLITE_TRANSIENT_AI)
                sqlite3_bind_text(msgStmt, 3, msg.role.rawValue, -1, SQLITE_TRANSIENT_AI)
                sqlite3_bind_text(msgStmt, 4, msg.content, -1, SQLITE_TRANSIENT_AI)
                sqlite3_bind_int(msgStmt, 5, msg.isError ? 1 : 0)
                sqlite3_bind_double(msgStmt, 6, msg.createdAt.timeIntervalSince1970)
                sqlite3_bind_int(msgStmt, 7, Int32(index))
                sqlite3_step(msgStmt)
            }
            sqlite3_finalize(msgStmt)
        }

        sqlite3_exec(db, "COMMIT;", nil, nil, nil)

        if let retentionDays {
            prune(retentionDays: retentionDays)
        }
    }

    func listConversations(query: String = "", limit: Int = 100) -> [AIConversationSummary] {
        guard let db else { return [] }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        let sql: String
        if trimmed.isEmpty {
            sql = """
            SELECT c.id, c.title, c.model_selection_json, c.model_label, c.created_at, c.updated_at,
                   COUNT(m.id) AS msg_count,
                   COALESCE((SELECT content FROM messages WHERE conversation_id = c.id ORDER BY seq DESC LIMIT 1), '') AS preview
            FROM conversations c
            LEFT JOIN messages m ON m.conversation_id = c.id
            GROUP BY c.id
            ORDER BY c.updated_at DESC
            LIMIT ?;
            """
        } else {
            sql = """
            SELECT c.id, c.title, c.model_selection_json, c.model_label, c.created_at, c.updated_at,
                   COUNT(m.id) AS msg_count,
                   COALESCE((SELECT content FROM messages WHERE conversation_id = c.id ORDER BY seq DESC LIMIT 1), '') AS preview
            FROM conversations c
            LEFT JOIN messages m ON m.conversation_id = c.id
            WHERE c.title LIKE ? COLLATE NOCASE
               OR EXISTS (
                   SELECT 1 FROM messages ms
                   WHERE ms.conversation_id = c.id AND ms.content LIKE ? COLLATE NOCASE
               )
            GROUP BY c.id
            ORDER BY c.updated_at DESC
            LIMIT ?;
            """
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }

        if trimmed.isEmpty {
            sqlite3_bind_int(stmt, 1, Int32(limit))
        } else {
            let pattern = "%\(trimmed)%"
            sqlite3_bind_text(stmt, 1, pattern, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_text(stmt, 2, pattern, -1, SQLITE_TRANSIENT_AI)
            sqlite3_bind_int(stmt, 3, Int32(limit))
        }

        var results: [AIConversationSummary] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idCStr = sqlite3_column_text(stmt, 0),
                  let id = UUID(uuidString: String(cString: idCStr)),
                  let titleCStr = sqlite3_column_text(stmt, 1),
                  let selCStr = sqlite3_column_text(stmt, 2),
                  let labelCStr = sqlite3_column_text(stmt, 3)
            else { continue }

            let title = String(cString: titleCStr)
            let selJSON = String(cString: selCStr)
            let modelLabel = String(cString: labelCStr)
            let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 4))
            let updatedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 5))
            let count = Int(sqlite3_column_int(stmt, 6))
            let preview = sqlite3_column_text(stmt, 7).map { String(cString: $0) } ?? ""

            let selection: AIModelSelection = {
                if let data = selJSON.data(using: .utf8),
                   let decoded = try? JSONDecoder().decode(AIModelSelection.self, from: data) {
                    return decoded
                }
                return .appleIntelligence
            }()

            results.append(AIConversationSummary(
                id: id,
                title: title,
                modelSelection: selection,
                modelLabel: modelLabel,
                createdAt: createdAt,
                updatedAt: updatedAt,
                messageCount: count,
                previewText: preview
            ))
        }
        return results
    }

    func loadMessages(conversationID: UUID) -> [AIChatMessage] {
        guard let db else { return [] }
        let sql = """
        SELECT id, role, content, is_error, created_at
        FROM messages
        WHERE conversation_id = ?
        ORDER BY seq ASC;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, conversationID.uuidString, -1, SQLITE_TRANSIENT_AI)

        var messages: [AIChatMessage] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idCStr = sqlite3_column_text(stmt, 0),
                  let id = UUID(uuidString: String(cString: idCStr)),
                  let roleCStr = sqlite3_column_text(stmt, 1),
                  let role = AIChatRole(rawValue: String(cString: roleCStr)),
                  let contentCStr = sqlite3_column_text(stmt, 2)
            else { continue }

            let content = String(cString: contentCStr)
            let isError = sqlite3_column_int(stmt, 3) != 0
            let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 4))

            messages.append(AIChatMessage(
                id: id,
                role: role,
                content: content,
                createdAt: createdAt,
                isError: isError
            ))
        }
        return messages
    }

    func deleteConversation(id: UUID) {
        guard let db else { return }
        let sql = "DELETE FROM conversations WHERE id = ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id.uuidString, -1, SQLITE_TRANSIENT_AI)
            sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    func prune(retentionDays: Int) {
        guard let db, retentionDays > 0 else { return }
        let cutoff = Date().timeIntervalSince1970 - Double(retentionDays) * 86_400
        let sql = "DELETE FROM conversations WHERE updated_at < ?;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_double(stmt, 1, cutoff)
            sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
    }

    func clearAll() {
        guard let db else { return }
        sqlite3_exec(db, "DELETE FROM conversations;", nil, nil, nil)
    }

    func conversationCount() -> Int {
        guard let db else { return 0 }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM conversations;", -1, &stmt, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int(stmt, 0)) : 0
    }
}
