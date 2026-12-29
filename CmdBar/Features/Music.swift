import AppKit
import ApplicationServices
import Foundation
import iTunesLibrary
import Observation

nonisolated enum MusicFilter: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case playlists
    case songs
    case albums
    case artists

    var id: String { rawValue }

    var title: String {
        switch self {
        case .playlists: return "Playlists"
        case .songs: return "Songs"
        case .albums: return "Albums"
        case .artists: return "Artists"
        }
    }
}

nonisolated struct MusicTrack: Identifiable, Hashable, Sendable {
    let id: String
    let persistentID: String
    let title: String
    let artist: String
    let album: String
    let albumArtist: String
    let durationSeconds: Double
    let trackNumber: Int
    let discNumber: Int

    var formattedDuration: String {
        MusicLibraryBuilder.formatDuration(durationSeconds)
    }

    var subtitle: String {
        var parts: [String] = []
        if !artist.isEmpty { parts.append(artist) }
        if !album.isEmpty { parts.append(album) }
        if !formattedDuration.isEmpty { parts.append(formattedDuration) }
        return parts.joined(separator: " · ")
    }

    var compactSubtitle: String {
        var parts: [String] = []
        if !artist.isEmpty { parts.append(artist) }
        if !formattedDuration.isEmpty { parts.append(formattedDuration) }
        return parts.joined(separator: " · ")
    }
}

nonisolated struct MusicPlaylist: Identifiable, Hashable, Sendable {
    let id: String
    let persistentID: String
    let name: String
    let isSmart: Bool
    let tracks: [MusicTrack]

    var trackCount: Int { tracks.count }

    var subtitle: String {
        let countText = trackCount == 1 ? "1 song" : "\(trackCount) songs"
        return isSmart ? "Smart Playlist · \(countText)" : countText
    }
}

nonisolated struct MusicAlbum: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let artist: String
    let tracks: [MusicTrack]

    var trackCount: Int { tracks.count }

    var subtitle: String {
        let countText = trackCount == 1 ? "1 song" : "\(trackCount) songs"
        return artist.isEmpty ? countText : "\(artist) · \(countText)"
    }
}

nonisolated struct MusicArtist: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let albumCount: Int
    let tracks: [MusicTrack]

    var trackCount: Int { tracks.count }

    var subtitle: String {
        let albumText = albumCount == 1 ? "1 album" : "\(albumCount) albums"
        let songText = trackCount == 1 ? "1 song" : "\(trackCount) songs"
        return albumCount > 0 ? "\(albumText) · \(songText)" : songText
    }
}

nonisolated struct MusicLibrarySnapshot: Sendable {
    let tracks: [MusicTrack]
    let playlists: [MusicPlaylist]
    let albums: [MusicAlbum]
    let artists: [MusicArtist]
}

nonisolated enum MusicAccessStatus: Equatable, Sendable {
    case available
    case empty
    case permissionDenied
    case error(String)
}

nonisolated enum MusicLibraryBuilder {
    static func formatPersistentID(_ value: UInt64) -> String {
        String(format: "%016llX", value)
    }

    static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 1 else { return "" }
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func shouldIncludePlaylist(
        isMaster: Bool,
        isVisible: Bool,
        kind: ITLibPlaylistKind,
        distinguishedKind: ITLibDistinguishedPlaylistKind
    ) -> Bool {
        guard !isMaster, isVisible else { return false }
        guard kind == .regular || kind == .smart else { return false }
        return distinguishedKind == .kindNone || distinguishedKind == .kindLovedSongs
    }

    static func reorderTracks(_ tracks: [MusicTrack], byPersistentIDs orderedIDs: [String]) -> [MusicTrack] {
        guard !tracks.isEmpty, !orderedIDs.isEmpty else { return tracks }
        var buckets: [String: [MusicTrack]] = [:]
        for track in tracks {
            buckets[track.persistentID.uppercased(), default: []].append(track)
        }
        var result: [MusicTrack] = []
        result.reserveCapacity(tracks.count)
        for rawID in orderedIDs {
            let key = rawID.uppercased()
            if var list = buckets[key], !list.isEmpty {
                result.append(list.removeFirst())
                buckets[key] = list
            }
        }
        for track in tracks {
            let key = track.persistentID.uppercased()
            if var list = buckets[key], !list.isEmpty {
                result.append(list.removeFirst())
                buckets[key] = list
            }
        }
        return result
    }

    static func buildAlbums(from tracks: [MusicTrack]) -> [MusicAlbum] {
        var grouped: [String: (title: String, artist: String, tracks: [MusicTrack])] = [:]
        for track in tracks {
            let albumTitle = track.album.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !albumTitle.isEmpty else { continue }
            let artistName = (!track.albumArtist.isEmpty ? track.albumArtist : track.artist)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let key = "\(albumTitle.lowercased())|\(artistName.lowercased())"
            if var existing = grouped[key] {
                existing.tracks.append(track)
                grouped[key] = existing
            } else {
                grouped[key] = (title: albumTitle, artist: artistName, tracks: [track])
            }
        }

        return grouped.map { key, group in
            let sortedTracks = group.tracks.sorted { lhs, rhs in
                if lhs.discNumber != rhs.discNumber { return lhs.discNumber < rhs.discNumber }
                if lhs.trackNumber != rhs.trackNumber { return lhs.trackNumber < rhs.trackNumber }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return MusicAlbum(id: key, title: group.title, artist: group.artist, tracks: sortedTracks)
        }
        .sorted { lhs, rhs in
            let titleCmp = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleCmp != .orderedSame { return titleCmp == .orderedAscending }
            return lhs.artist.localizedCaseInsensitiveCompare(rhs.artist) == .orderedAscending
        }
    }

    static func buildArtists(from tracks: [MusicTrack]) -> [MusicArtist] {
        var grouped: [String: (name: String, tracks: [MusicTrack], albums: Set<String>)] = [:]
        for track in tracks {
            let artistName = (!track.albumArtist.isEmpty ? track.albumArtist : track.artist)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !artistName.isEmpty else { continue }
            let key = artistName.lowercased()
            let albumKey = track.album.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if var existing = grouped[key] {
                existing.tracks.append(track)
                if !albumKey.isEmpty { existing.albums.insert(albumKey) }
                grouped[key] = existing
            } else {
                var albums = Set<String>()
                if !albumKey.isEmpty { albums.insert(albumKey) }
                grouped[key] = (name: artistName, tracks: [track], albums: albums)
            }
        }

        return grouped.map { key, group in
            let sortedTracks = group.tracks.sorted { lhs, rhs in
                let albumCmp = lhs.album.localizedCaseInsensitiveCompare(rhs.album)
                if albumCmp != .orderedSame { return albumCmp == .orderedAscending }
                if lhs.discNumber != rhs.discNumber { return lhs.discNumber < rhs.discNumber }
                if lhs.trackNumber != rhs.trackNumber { return lhs.trackNumber < rhs.trackNumber }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return MusicArtist(
                id: key,
                name: group.name,
                albumCount: group.albums.count,
                tracks: sortedTracks
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func loadLibrary() throws -> MusicLibrarySnapshot {
        let library = try ITLibrary(apiVersion: "1.1")
        let libraryItems: [ITLibMediaItem]
        if let musicPlaylist = library.allPlaylists.first(where: { $0.distinguishedKind == .kindMusic }) {
            libraryItems = musicPlaylist.items
        } else if let masterPlaylist = library.allPlaylists.first(where: { $0.isPrimary || $0.isMaster }) {
            libraryItems = masterPlaylist.items
        } else {
            libraryItems = library.allMediaItems
        }

        var trackByID: [String: MusicTrack] = [:]
        var tracks: [MusicTrack] = []
        tracks.reserveCapacity(libraryItems.count)

        for item in libraryItems {
            guard item.mediaKind == .kindSong else { continue }
            let pid = formatPersistentID(item.persistentID.uint64Value)
            let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let artist = (item.artist?.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let album = (item.album.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let albumArtist = (item.album.albumArtist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let track = MusicTrack(
                id: pid,
                persistentID: pid,
                title: title,
                artist: artist,
                album: album,
                albumArtist: albumArtist,
                durationSeconds: Double(item.totalTime) / 1000.0,
                trackNumber: item.trackNumber,
                discNumber: item.album.discNumber
            )
            trackByID[pid] = track
            tracks.append(track)
        }

        tracks.sort { lhs, rhs in
            let titleCmp = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleCmp != .orderedSame { return titleCmp == .orderedAscending }
            return lhs.artist.localizedCaseInsensitiveCompare(rhs.artist) == .orderedAscending
        }

        var playlists: [MusicPlaylist] = []
        for playlist in library.allPlaylists {
            guard shouldIncludePlaylist(
                isMaster: playlist.isMaster,
                isVisible: playlist.isVisible,
                kind: playlist.kind,
                distinguishedKind: playlist.distinguishedKind
            ) else {
                continue
            }
            let name = playlist.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let pid = formatPersistentID(playlist.persistentID.uint64Value)
            var playlistTracks: [MusicTrack] = []
            playlistTracks.reserveCapacity(playlist.items.count)
            for item in playlist.items {
                guard item.mediaKind == .kindSong else { continue }
                let itemPID = formatPersistentID(item.persistentID.uint64Value)
                if let cached = trackByID[itemPID] {
                    playlistTracks.append(cached)
                } else {
                    let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !title.isEmpty else { continue }
                    playlistTracks.append(
                        MusicTrack(
                            id: itemPID,
                            persistentID: itemPID,
                            title: title,
                            artist: (item.artist?.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            album: (item.album.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            albumArtist: (item.album.albumArtist ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            durationSeconds: Double(item.totalTime) / 1000.0,
                            trackNumber: item.trackNumber,
                            discNumber: item.album.discNumber
                        )
                    )
                }
            }
            playlists.append(
                MusicPlaylist(
                    id: pid,
                    persistentID: pid,
                    name: name,
                    isSmart: playlist.kind == .smart,
                    tracks: playlistTracks
                )
            )
        }

        playlists.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        let albums = buildAlbums(from: tracks)
        let artists = buildArtists(from: tracks)

        return MusicLibrarySnapshot(
            tracks: tracks,
            playlists: playlists,
            albums: albums,
            artists: artists
        )
    }
}

nonisolated enum MusicAppleScript {
    private static func sanitizeHexID(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.unicodeScalars.allSatisfy({
                  ($0 >= "0" && $0 <= "9") || ($0 >= "A" && $0 <= "F") || ($0 >= "a" && $0 <= "f")
              })
        else { return nil }
        return trimmed.uppercased()
    }

    static func playTrackScript(
        persistentID: String,
        playlistPersistentID: String? = nil
    ) -> String? {
        guard let trackHex = sanitizeHexID(persistentID) else { return nil }
        if let playlistRaw = playlistPersistentID, let playlistHex = sanitizeHexID(playlistRaw) {
            return """
            tell application "Music"
                set targetPlaylist to first playlist whose persistent ID is "\(playlistHex)"
                set targetTrack to first track of targetPlaylist whose persistent ID is "\(trackHex)"
                play targetTrack
            end tell
            """
        }
        return """
        tell application "Music"
            set targetTrack to first track of library playlist 1 whose persistent ID is "\(trackHex)"
            play targetTrack
        end tell
        """
    }

    static func playPlaylistScript(persistentID: String) -> String? {
        guard let playlistHex = sanitizeHexID(persistentID) else { return nil }
        return """
        tell application "Music"
            set targetPlaylist to first playlist whose persistent ID is "\(playlistHex)"
            play targetPlaylist
        end tell
        """
    }

    static func playlistTrackOrderScript(persistentID: String) -> String? {
        guard let playlistHex = sanitizeHexID(persistentID) else { return nil }
        return """
        tell application "Music"
            set targetPlaylist to first playlist whose persistent ID is "\(playlistHex)"
            return persistent ID of tracks of targetPlaylist
        end tell
        """
    }
}

@Observable
final class MusicManager {
    private(set) var tracks: [MusicTrack] = []
    private(set) var playlists: [MusicPlaylist] = []
    private(set) var albums: [MusicAlbum] = []
    private(set) var artists: [MusicArtist] = []
    private(set) var accessStatus: MusicAccessStatus = .available
    private(set) var isLoading = false
    private(set) var hasLoaded = false

    @ObservationIgnored
    var onUpdate: (() -> Void)?

    @ObservationIgnored
    private var loadTask: Task<Void, Never>?
    @ObservationIgnored
    private var syncedPlaylistIDs: Set<String> = []
    @ObservationIgnored
    private var playlistOrderTask: Task<Void, Never>?

    func refresh(force: Bool = false) {
        if hasLoaded && !force && !isLoading { return }
        loadTask?.cancel()
        playlistOrderTask?.cancel()
        syncedPlaylistIDs.removeAll()
        isLoading = true
        onUpdate?()

        loadTask = Task {
            let result: Result<MusicLibrarySnapshot, Error> = await Task.detached(priority: .userInitiated) {
                Result { try MusicLibraryBuilder.loadLibrary() }
            }.value

            guard !Task.isCancelled else { return }

            switch result {
            case .success(let snapshot):
                self.tracks = snapshot.tracks
                self.playlists = snapshot.playlists
                self.albums = snapshot.albums
                self.artists = snapshot.artists
                self.accessStatus = (snapshot.tracks.isEmpty && snapshot.playlists.isEmpty) ? .empty : .available
            case .failure(let error):
                self.tracks = []
                self.playlists = []
                self.albums = []
                self.artists = []
                let nsError = error as NSError
                if nsError.domain == NSCocoaErrorDomain && (nsError.code == 4097 || nsError.code == 4099) {
                    self.accessStatus = .permissionDenied
                } else {
                    self.accessStatus = .error(error.localizedDescription)
                }
            }
            self.isLoading = false
            self.hasLoaded = true
            self.onUpdate?()
        }
    }

    func playTrack(
        _ track: MusicTrack,
        inPlaylist playlist: MusicPlaylist? = nil
    ) {
        guard let script = MusicAppleScript.playTrackScript(
            persistentID: track.persistentID,
            playlistPersistentID: playlist?.persistentID
        ) else { return }
        Self.runAppleScript(script)
    }

    func playPlaylist(_ playlist: MusicPlaylist) {
        guard let script = MusicAppleScript.playPlaylistScript(
            persistentID: playlist.persistentID
        ) else { return }
        Self.runAppleScript(script)
    }

    func playAlbum(_ album: MusicAlbum) {
        guard let first = album.tracks.first else { return }
        playTrack(first)
    }

    func playArtist(_ artist: MusicArtist) {
        guard let first = artist.tracks.first else { return }
        playTrack(first)
    }

    func syncPlaylistOrderIfRunning(for playlist: MusicPlaylist) {
        guard !syncedPlaylistIDs.contains(playlist.id),
              !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty,
              let script = MusicAppleScript.playlistTrackOrderScript(persistentID: playlist.persistentID)
        else { return }

        playlistOrderTask?.cancel()
        let playlistID = playlist.id
        playlistOrderTask = Task {
            let orderedIDs: [String] = await Task.detached(priority: .userInitiated) {
                var errorDict: NSDictionary?
                guard let appleScript = NSAppleScript(source: script) else { return [] }
                let descriptor = appleScript.executeAndReturnError(&errorDict)
                guard errorDict == nil else { return [] }
                let count = descriptor.numberOfItems
                if count > 0 {
                    var ids: [String] = []
                    ids.reserveCapacity(count)
                    for idx in 1...count {
                        if let value = descriptor.atIndex(idx)?.stringValue, !value.isEmpty {
                            ids.append(value)
                        }
                    }
                    return ids
                }
                if let single = descriptor.stringValue, !single.isEmpty {
                    return [single]
                }
                return []
            }.value

            guard !Task.isCancelled, !orderedIDs.isEmpty else { return }
            self.syncedPlaylistIDs.insert(playlistID)
            if let idx = self.playlists.firstIndex(where: { $0.id == playlistID }) {
                let current = self.playlists[idx]
                let reordered = MusicLibraryBuilder.reorderTracks(current.tracks, byPersistentIDs: orderedIDs)
                if reordered.map(\.id) != current.tracks.map(\.id) {
                    self.playlists[idx] = MusicPlaylist(
                        id: current.id,
                        persistentID: current.persistentID,
                        name: current.name,
                        isSmart: current.isSmart,
                        tracks: reordered
                    )
                    self.onUpdate?()
                }
            }
        }
    }

    static func openMediaPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Media") {
            NSWorkspace.shared.open(url)
        }
    }

    static func automationPermissionStatus(prompt: Bool = false) -> OSStatus {
        let bundleID = "com.apple.Music"
        var addressDesc = AEDesc()
        guard let data = bundleID.data(using: .utf8) else { return OSStatus(procNotFound) }
        let createErr = data.withUnsafeBytes { bytes in
            AECreateDesc(DescType(typeApplicationBundleID), bytes.baseAddress, bytes.count, &addressDesc)
        }
        guard createErr == noErr else { return OSStatus(createErr) }
        defer { AEDisposeDesc(&addressDesc) }
        return AEDeterminePermissionToAutomateTarget(&addressDesc, typeWildCard, typeWildCard, prompt)
    }

    private static func runAppleScript(_ source: String) {
        Task.detached(priority: .userInitiated) {
            var errorDict: NSDictionary?
            if let appleScript = NSAppleScript(source: source) {
                appleScript.executeAndReturnError(&errorDict)
            }
        }
    }
}
