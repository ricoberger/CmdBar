import AppKit
import Foundation
import Observation
import SQLite3

nonisolated enum PodcastsFilter: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case shows
    case episodes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shows: return "Shows"
        case .episodes: return "Episodes"
        }
    }
}

nonisolated struct PodcastShow: Identifiable, Hashable, Sendable {
    let id: Int64
    let uuid: String
    let title: String
    let author: String
    let storeCollectionID: Int64
    let webpageURL: String?
    let updatedDate: Date?
    let lastPlayedDate: Date?
    let episodeCount: Int

    var subtitle: String {
        var parts: [String] = []
        if !author.isEmpty { parts.append(author) }
        if episodeCount > 0 {
            parts.append(episodeCount == 1 ? "1 episode" : "\(episodeCount) episodes")
        }
        return parts.joined(separator: " · ")
    }

    var podcastsURL: URL? {
        PodcastsURLBuilder.showURL(storeCollectionID: storeCollectionID, webpageURL: webpageURL)
    }
}

nonisolated struct PodcastEpisode: Identifiable, Hashable, Sendable {
    let id: Int64
    let uuid: String
    let showID: Int64
    let showTitle: String
    let showStoreCollectionID: Int64
    let title: String
    let author: String
    let storeTrackID: Int64
    let webpageURL: String?
    let publishedDate: Date?
    let durationSeconds: Double
    let playheadSeconds: Double
    let hasBeenPlayed: Bool

    var formattedDuration: String {
        PodcastsFormatter.formatDuration(durationSeconds)
    }

    var formattedDate: String {
        guard let publishedDate else { return "" }
        return PodcastsFormatter.formatDate(publishedDate)
    }

    var subtitle: String {
        var parts: [String] = []
        if !showTitle.isEmpty { parts.append(showTitle) }
        if !formattedDate.isEmpty { parts.append(formattedDate) }
        if !formattedDuration.isEmpty { parts.append(formattedDuration) }
        return parts.joined(separator: " · ")
    }

    var showScopedSubtitle: String {
        var parts: [String] = []
        if !formattedDate.isEmpty { parts.append(formattedDate) }
        if !formattedDuration.isEmpty { parts.append(formattedDuration) }
        return parts.joined(separator: " · ")
    }

    var podcastsURL: URL? {
        PodcastsURLBuilder.episodeURL(
            showStoreCollectionID: showStoreCollectionID,
            storeTrackID: storeTrackID,
            webpageURL: webpageURL
        )
    }
}

nonisolated enum PodcastsAccessStatus: Equatable, Sendable, Error {
    case available
    case databaseNotFound
    case permissionDenied
    case error(String)
}

nonisolated enum PodcastsURLBuilder {
    static func showURL(storeCollectionID: Int64, webpageURL: String?) -> URL? {
        if storeCollectionID > 0 {
            return URL(string: "podcasts://podcasts.apple.com/podcast/id\(storeCollectionID)")
        }
        if let raw = webpageURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty,
           let url = URL(string: raw),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" || scheme == "podcasts" {
            return url
        }
        return URL(string: "podcasts://")
    }

    static func episodeURL(
        showStoreCollectionID: Int64,
        storeTrackID: Int64,
        webpageURL: String?
    ) -> URL? {
        if showStoreCollectionID > 0 && storeTrackID > 0 {
            return URL(string: "podcasts://podcasts.apple.com/podcast/id\(showStoreCollectionID)?i=\(storeTrackID)")
        }
        if showStoreCollectionID > 0 {
            return URL(string: "podcasts://podcasts.apple.com/podcast/id\(showStoreCollectionID)")
        }
        if let raw = webpageURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty,
           let url = URL(string: raw),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" || scheme == "podcasts" {
            return url
        }
        return URL(string: "podcasts://")
    }
}

nonisolated enum PodcastsFormatter {
    static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 1 else { return "" }
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        if minutes > 0 {
            return "\(minutes)m"
        }
        return "\(secs)s"
    }

    static func formatDate(_ date: Date, relativeTo now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.dateFormat = sameYear ? "MMM d" : "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

nonisolated struct PodcastsDatabaseReader: Sendable {
    static let defaultDatabasePath: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Group Containers/243LU875E5.groups.com.apple.podcasts/Documents/MTLibrary.sqlite"
    }()

    let databasePath: String

    init(databasePath: String = PodcastsDatabaseReader.defaultDatabasePath) {
        self.databasePath = databasePath
    }

    func fetchShows() -> (shows: [PodcastShow], status: PodcastsAccessStatus) {
        switch openReadOnly() {
        case .failure(let status):
            return ([], status)
        case .success(let db):
            defer { sqlite3_close(db) }
            let episodeColumns = tableColumns(db: db, table: "ZMTEPISODE")
            let podcastColumns = tableColumns(db: db, table: "ZMTPODCAST")
            let hiddenPodcastClause = podcastColumns.contains("ZHIDDEN") ? "AND COALESCE(p.ZHIDDEN, 0) = 0" : ""
            let hiddenEpisodeClause = episodeColumns.contains("ZISHIDDEN") ? "AND COALESCE(e.ZISHIDDEN, 0) = 0" : ""
            let deletedEpisodeClause = episodeColumns.contains("ZUSERDELETED") ? "AND COALESCE(e.ZUSERDELETED, 0) = 0" : ""

            let sql = """
            SELECT
                p.Z_PK,
                COALESCE(p.ZUUID, ''),
                COALESCE(p.ZTITLE, ''),
                COALESCE(p.ZAUTHOR, ''),
                COALESCE(p.ZSTORECOLLECTIONID, 0),
                COALESCE(p.ZWEBPAGEURL, ''),
                p.ZUPDATEDDATE,
                p.ZLASTDATEPLAYED,
                (SELECT COUNT(*) FROM ZMTEPISODE e
                 WHERE e.ZPODCAST = p.Z_PK
                   \(deletedEpisodeClause)
                   \(hiddenEpisodeClause)) AS episode_count
            FROM ZMTPODCAST p
            WHERE COALESCE(p.ZSUBSCRIBED, 0) = 1
              \(hiddenPodcastClause)
              AND COALESCE(p.ZTITLE, '') != ''
            ORDER BY COALESCE(p.ZLASTDATEPLAYED, p.ZUPDATEDDATE, 0) DESC, p.ZTITLE COLLATE NOCASE ASC
            """

            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                let msg = String(cString: sqlite3_errmsg(db))
                return ([], .error(msg))
            }
            defer { sqlite3_finalize(stmt) }

            var shows: [PodcastShow] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                let pk = sqlite3_column_int64(stmt, 0)
                let uuid = Self.columnText(stmt, 1)
                let title = Self.columnText(stmt, 2).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty else { continue }
                let author = Self.columnText(stmt, 3).trimmingCharacters(in: .whitespacesAndNewlines)
                let storeCollectionID = sqlite3_column_int64(stmt, 4)
                let webpage = Self.columnText(stmt, 5).trimmingCharacters(in: .whitespacesAndNewlines)
                let updatedDate = Self.columnCoreDataDate(stmt, 6)
                let lastPlayedDate = Self.columnCoreDataDate(stmt, 7)
                let episodeCount = Int(sqlite3_column_int64(stmt, 8))

                shows.append(
                    PodcastShow(
                        id: pk,
                        uuid: uuid,
                        title: title,
                        author: author,
                        storeCollectionID: storeCollectionID,
                        webpageURL: webpage.isEmpty ? nil : webpage,
                        updatedDate: updatedDate,
                        lastPlayedDate: lastPlayedDate,
                        episodeCount: episodeCount
                    )
                )
            }
            return (shows, .available)
        }
    }

    func fetchEpisodes(
        showID: Int64? = nil,
        query: String = "",
        limit: Int = 200
    ) -> (episodes: [PodcastEpisode], status: PodcastsAccessStatus) {
        switch openReadOnly() {
        case .failure(let status):
            return ([], status)
        case .success(let db):
            defer { sqlite3_close(db) }
            let episodeColumns = tableColumns(db: db, table: "ZMTEPISODE")
            let podcastColumns = tableColumns(db: db, table: "ZMTPODCAST")
            let hasEnclosureTable = tableExists(db: db, table: "ZMTMEDIAENCLOSURE")
                && episodeColumns.contains("ZCURRENTMEDIAENCLOSURE")

            let durationExpr: String
            let enclosureJoin: String
            if hasEnclosureTable {
                durationExpr = "COALESCE(m.ZDURATION, 0)"
                enclosureJoin = "LEFT JOIN ZMTMEDIAENCLOSURE m ON m.Z_PK = e.ZCURRENTMEDIAENCLOSURE"
            } else if episodeColumns.contains("ZDURATION") {
                durationExpr = "COALESCE(e.ZDURATION, 0)"
                enclosureJoin = ""
            } else {
                durationExpr = "0"
                enclosureJoin = ""
            }

            var whereClauses: [String] = [
                "COALESCE(p.ZSUBSCRIBED, 0) = 1",
                "COALESCE(NULLIF(e.ZTITLE, ''), e.ZITUNESTITLE, '') != ''"
            ]
            if podcastColumns.contains("ZHIDDEN") {
                whereClauses.append("COALESCE(p.ZHIDDEN, 0) = 0")
            }
            if episodeColumns.contains("ZUSERDELETED") {
                whereClauses.append("COALESCE(e.ZUSERDELETED, 0) = 0")
            }
            if episodeColumns.contains("ZISHIDDEN") {
                whereClauses.append("COALESCE(e.ZISHIDDEN, 0) = 0")
            }
            if showID != nil {
                whereClauses.append("e.ZPODCAST = ?")
            }

            let tokens = query
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .split(whereSeparator: \.isWhitespace)
                .map { String($0) }
                .filter { !$0.isEmpty }

            for _ in tokens {
                whereClauses.append("(e.ZTITLE LIKE ? ESCAPE '\\' OR p.ZTITLE LIKE ? ESCAPE '\\' OR e.ZAUTHOR LIKE ? ESCAPE '\\')")
            }

            let hasBeenPlayedExpr = episodeColumns.contains("ZHASBEENPLAYED")
                ? "COALESCE(e.ZHASBEENPLAYED, 0)"
                : "0"
            let playheadExpr = episodeColumns.contains("ZPLAYHEAD")
                ? "COALESCE(e.ZPLAYHEAD, 0)"
                : "0"

            let sql = """
            SELECT
                e.Z_PK,
                COALESCE(e.ZUUID, ''),
                e.ZPODCAST,
                COALESCE(p.ZTITLE, ''),
                COALESCE(p.ZSTORECOLLECTIONID, 0),
                COALESCE(NULLIF(e.ZTITLE, ''), e.ZITUNESTITLE, ''),
                COALESCE(e.ZAUTHOR, ''),
                COALESCE(e.ZSTORETRACKID, 0),
                COALESCE(e.ZWEBPAGEURL, ''),
                e.ZPUBDATE,
                \(durationExpr),
                \(playheadExpr),
                \(hasBeenPlayedExpr)
            FROM ZMTEPISODE e
            JOIN ZMTPODCAST p ON p.Z_PK = e.ZPODCAST
            \(enclosureJoin)
            WHERE \(whereClauses.joined(separator: " AND "))
            ORDER BY COALESCE(e.ZPUBDATE, 0) DESC, e.Z_PK DESC
            LIMIT ?
            """

            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
                let msg = String(cString: sqlite3_errmsg(db))
                return ([], .error(msg))
            }
            defer { sqlite3_finalize(stmt) }

            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            var bindIndex: Int32 = 1
            if let showID {
                sqlite3_bind_int64(stmt, bindIndex, showID)
                bindIndex += 1
            }
            for token in tokens {
                let escaped = Self.escapeLikePattern(token)
                let pattern = "%\(escaped)%"
                sqlite3_bind_text(stmt, bindIndex, pattern, -1, transient)
                sqlite3_bind_text(stmt, bindIndex + 1, pattern, -1, transient)
                sqlite3_bind_text(stmt, bindIndex + 2, pattern, -1, transient)
                bindIndex += 3
            }
            sqlite3_bind_int(stmt, bindIndex, Int32(max(1, limit)))

            var episodes: [PodcastEpisode] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                let pk = sqlite3_column_int64(stmt, 0)
                let uuid = Self.columnText(stmt, 1)
                let podcastPK = sqlite3_column_int64(stmt, 2)
                let showTitle = Self.columnText(stmt, 3).trimmingCharacters(in: .whitespacesAndNewlines)
                let showStoreID = sqlite3_column_int64(stmt, 4)
                let title = Self.columnText(stmt, 5).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty else { continue }
                let author = Self.columnText(stmt, 6).trimmingCharacters(in: .whitespacesAndNewlines)
                let storeTrackID = sqlite3_column_int64(stmt, 7)
                let webpage = Self.columnText(stmt, 8).trimmingCharacters(in: .whitespacesAndNewlines)
                let pubDate = Self.columnCoreDataDate(stmt, 9)
                let duration = sqlite3_column_double(stmt, 10)
                let playhead = sqlite3_column_double(stmt, 11)
                let hasBeenPlayed = sqlite3_column_int64(stmt, 12) != 0

                episodes.append(
                    PodcastEpisode(
                        id: pk,
                        uuid: uuid,
                        showID: podcastPK,
                        showTitle: showTitle,
                        showStoreCollectionID: showStoreID,
                        title: title,
                        author: author,
                        storeTrackID: storeTrackID,
                        webpageURL: webpage.isEmpty ? nil : webpage,
                        publishedDate: pubDate,
                        durationSeconds: duration,
                        playheadSeconds: playhead,
                        hasBeenPlayed: hasBeenPlayed
                    )
                )
            }
            return (episodes, .available)
        }
    }

    private func openReadOnly() -> Result<OpaquePointer, PodcastsAccessStatus> {
        let fm = FileManager.default
        if !fm.fileExists(atPath: databasePath) {
            return .failure(.databaseNotFound)
        }
        if !fm.isReadableFile(atPath: databasePath) {
            return .failure(.permissionDenied)
        }

        var db: OpaquePointer?
        let rc = sqlite3_open_v2(databasePath, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil)
        guard rc == SQLITE_OK, let db else {
            let errCode = db.map { sqlite3_errcode($0) } ?? rc
            let errMsg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Unable to open Podcasts database"
            if let db { sqlite3_close(db) }
            if errCode == SQLITE_PERM || errCode == SQLITE_CANTOPEN {
                return .failure(.permissionDenied)
            }
            return .failure(.error(errMsg))
        }

        sqlite3_busy_timeout(db, 1000)
        sqlite3_exec(db, "PRAGMA query_only = ON;", nil, nil, nil)
        return .success(db)
    }

    private func tableExists(db: OpaquePointer, table: String) -> Bool {
        let sql = "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ? LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return false }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(stmt, 1, table, -1, transient)
        return sqlite3_step(stmt) == SQLITE_ROW
    }

    private func tableColumns(db: OpaquePointer, table: String) -> Set<String> {
        var columns = Set<String>()
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table));", -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return columns
        }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW {
            let name = Self.columnText(stmt, 1).uppercased()
            if !name.isEmpty { columns.insert(name) }
        }
        return columns
    }

    private static func escapeLikePattern(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    private static func columnText(_ stmt: OpaquePointer, _ index: Int32) -> String {
        guard let cString = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: cString)
    }

    private static func columnCoreDataDate(_ stmt: OpaquePointer, _ index: Int32) -> Date? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        let seconds = sqlite3_column_double(stmt, index)
        guard seconds.isFinite, seconds != 0 else { return nil }
        return Date(timeIntervalSinceReferenceDate: seconds)
    }
}

@Observable
final class PodcastsManager {
    private(set) var shows: [PodcastShow] = []
    private(set) var episodes: [PodcastEpisode] = []
    private(set) var showEpisodes: [PodcastEpisode] = []
    private(set) var accessStatus: PodcastsAccessStatus = .available
    private(set) var isLoading = false
    private(set) var hasLoadedShows = false
    private(set) var hasLoadedEpisodes = false

    @ObservationIgnored
    var onUpdate: (() -> Void)?

    @ObservationIgnored
    private let reader: PodcastsDatabaseReader
    @ObservationIgnored
    private var showsTask: Task<Void, Never>?
    @ObservationIgnored
    private var episodesTask: Task<Void, Never>?
    @ObservationIgnored
    private var showEpisodesTask: Task<Void, Never>?
    @ObservationIgnored
    private var activeEpisodeQuery = ""
    @ObservationIgnored
    private var activeShowID: Int64?

    init(databasePath: String = PodcastsDatabaseReader.defaultDatabasePath) {
        self.reader = PodcastsDatabaseReader(databasePath: databasePath)
    }

    func refreshShows(force: Bool = false) {
        if hasLoadedShows && !force && !isLoading { return }
        showsTask?.cancel()
        isLoading = true
        onUpdate?()

        let reader = self.reader
        showsTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                reader.fetchShows()
            }.value
            guard !Task.isCancelled else { return }
            self.shows = result.shows
            self.accessStatus = result.status
            self.isLoading = false
            self.hasLoadedShows = true
            self.onUpdate?()
        }
    }

    func refreshEpisodes(query: String = "", force: Bool = false) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if hasLoadedEpisodes && !force && trimmed == activeEpisodeQuery && !isLoading { return }
        activeEpisodeQuery = trimmed
        episodesTask?.cancel()
        isLoading = true
        onUpdate?()

        let reader = self.reader
        episodesTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                reader.fetchEpisodes(showID: nil, query: trimmed, limit: 200)
            }.value
            guard !Task.isCancelled else { return }
            self.episodes = result.episodes
            self.accessStatus = result.status
            self.isLoading = false
            self.hasLoadedEpisodes = true
            self.onUpdate?()
        }
    }

    func loadEpisodes(forShowID showID: Int64, query: String = "", force: Bool = false) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if activeShowID == showID && !force && trimmed == activeEpisodeQuery && !showEpisodes.isEmpty { return }
        activeShowID = showID
        activeEpisodeQuery = trimmed
        showEpisodesTask?.cancel()
        isLoading = true
        onUpdate?()

        let reader = self.reader
        showEpisodesTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                reader.fetchEpisodes(showID: showID, query: trimmed, limit: 300)
            }.value
            guard !Task.isCancelled else { return }
            self.showEpisodes = result.episodes
            self.accessStatus = result.status
            self.isLoading = false
            self.onUpdate?()
        }
    }

    func clearShowEpisodes() {
        showEpisodesTask?.cancel()
        activeShowID = nil
        activeEpisodeQuery = ""
        showEpisodes = []
    }

    static func openShow(_ show: PodcastShow) {
        guard let url = show.podcastsURL else { return }
        NSWorkspace.shared.open(url)
    }

    static func openEpisode(_ episode: PodcastEpisode) {
        guard let url = episode.podcastsURL else { return }
        NSWorkspace.shared.open(url)
    }
}
