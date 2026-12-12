import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers

nonisolated struct FileEntry: Identifiable, Hashable, Sendable {
    let displayPath: String
    let isDirectory: Bool

    var id: String { displayPath }

    var name: String {
        if let idx = displayPath.lastIndex(of: "/") {
            return String(displayPath[displayPath.index(after: idx)...])
        }
        return displayPath
    }

    var url: URL {
        let expanded = (displayPath as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded, isDirectory: isDirectory)
    }

    var pathExtension: String {
        guard !isDirectory else { return "" }
        let fileName = name
        guard let dot = fileName.lastIndex(of: "."), dot != fileName.startIndex else {
            return ""
        }
        return String(fileName[fileName.index(after: dot)...]).lowercased()
    }
}

@Observable
final class Files {
    private(set) var entries: [FileEntry] = []
    private(set) var isScanning: Bool = false
    private(set) var lastScannedAt: Date?
    private(set) var searchPaths: [String]
    private(set) var exclusions: [String]

    var onEntriesUpdated: (() -> Void)?

    private var iconCache: [String: NSImage] = [:]
    private var scanGeneration: UInt64 = 0

    init(
        searchPaths: [String] = SettingsStore.defaultFileSearchPaths,
        exclusions: [String] = SettingsStore.defaultFileExclusions,
        scanOnInit: Bool = true
    ) {
        self.searchPaths = searchPaths
        self.exclusions = exclusions
        if scanOnInit {
            refreshAsync()
        }
    }

    func updateConfiguration(searchPaths: [String], exclusions: [String]) {
        self.searchPaths = searchPaths
        self.exclusions = exclusions
        refreshAsync()
    }

    /// Triggers a background refresh only when not already scanning and the cache
    /// is older than `maxAge` seconds (default 60s), avoiding repeated disk scans
    /// during rapid back-to-back searches.
    func refreshIfStale(maxAge: TimeInterval = 60) {
        guard !isScanning else { return }
        if let lastScannedAt, Date().timeIntervalSince(lastScannedAt) < maxAge {
            return
        }
        refreshAsync()
    }

    /// Stale-while-revalidate background scan: existing cached `entries` remain
    /// immediately searchable while the fresh scan runs off the main actor.
    func refreshAsync() {
        scanGeneration &+= 1
        let generation = scanGeneration
        let paths = searchPaths
        let excluded = exclusions
        isScanning = true

        Task.detached(priority: .userInitiated) {
            let discovered = Self.scan(searchPaths: paths, exclusions: excluded)
            await MainActor.run { [weak self] in
                guard let self, self.scanGeneration == generation else { return }
                self.entries = discovered
                self.lastScannedAt = Date()
                self.isScanning = false
                self.onEntriesUpdated?()
            }
        }
    }

    func clear() {
        scanGeneration &+= 1
        entries = []
        iconCache.removeAll()
        lastScannedAt = nil
        isScanning = false
        onEntriesUpdated?()
    }

    func refreshSync() {
        scanGeneration &+= 1
        entries = Self.scan(searchPaths: searchPaths, exclusions: exclusions)
        lastScannedAt = Date()
        isScanning = false
        onEntriesUpdated?()
    }

    func icon(for entry: FileEntry) -> NSImage {
        let cacheKey = entry.isDirectory ? "__dir__" : (entry.pathExtension.isEmpty ? "__file__" : entry.pathExtension)
        if let cached = iconCache[cacheKey] {
            return cached
        }
        let image: NSImage
        if entry.isDirectory {
            image = NSWorkspace.shared.icon(for: .folder)
        } else if !entry.pathExtension.isEmpty, let type = UTType(filenameExtension: entry.pathExtension) {
            image = NSWorkspace.shared.icon(for: type)
        } else {
            image = NSWorkspace.shared.icon(for: .data)
        }
        image.size = NSSize(width: 24, height: 24)
        iconCache[cacheKey] = image
        return image
    }

    func open(_ entry: FileEntry) {
        NSWorkspace.shared.open(entry.url)
    }

    func revealInFinder(_ entry: FileEntry) {
        NSWorkspace.shared.activateFileViewerSelecting([entry.url])
    }

    // MARK: - Fast UTF-8 Multi-Token Fuzzy Search

    /// Runs fzf-style multi-token fuzzy matching over precomputed lowercase UTF-8 byte arrays.
    /// Designed to run off the main actor with zero per-entry String/Character allocations.
    nonisolated static func search(
        entries: [FileEntry],
        query: String,
        limit: Int = 50
    ) -> [(entry: FileEntry, score: Int)] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return entries.prefix(limit).enumerated().map { idx, entry in
                (entry: entry, score: 10_000 - idx)
            }
        }

        let tokenBytes: [[UInt8]] = trimmed
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .map { Array($0.utf8) }
        guard !tokenBytes.isEmpty else { return [] }

        var scored: [(entry: FileEntry, score: Int)] = []
        scored.reserveCapacity(min(entries.count, 512))

        for entry in entries {
            if Task.isCancelled { return [] }
            if let totalScore = scoreEntry(entry, tokens: tokenBytes) {
                scored.append((entry: entry, score: totalScore))
            }
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.entry.displayPath.localizedCaseInsensitiveCompare(rhs.entry.displayPath) == .orderedAscending
        }

        return Array(scored.prefix(limit))
    }

    nonisolated private static func scoreEntry(_ entry: FileEntry, tokens: [[UInt8]]) -> Int? {
        var path = entry.displayPath
        if let score = path.withUTF8({ buffer -> Int? in
            scoreBuffer(buffer, tokens: tokens)
        }) {
            return score
        }
        return nil
    }

    nonisolated private static func scoreBuffer(_ buffer: UnsafeBufferPointer<UInt8>, tokens: [[UInt8]]) -> Int? {
        let count = buffer.count
        var nameStart = 0
        for i in stride(from: count - 1, through: 0, by: -1) {
            if buffer[i] == 47 { // '/'
                nameStart = i + 1
                break
            }
        }

        var totalScore = 0
        for token in tokens {
            guard let pathScore = fuzzyScoreUTF8(query: token, buffer: buffer, start: 0, end: count) else {
                return nil
            }
            let nameBonus = fuzzyScoreUTF8(query: token, buffer: buffer, start: nameStart, end: count).map { $0 / 2 + 40 } ?? 0
            totalScore += pathScore + nameBonus
        }
        return totalScore
    }

    nonisolated private static func fuzzyScoreUTF8(
        query: [UInt8],
        buffer: UnsafeBufferPointer<UInt8>,
        start: Int,
        end: Int
    ) -> Int? {
        let qCount = query.count
        let cCount = end - start
        guard qCount > 0, qCount <= cCount else { return nil }

        var qIdx = 0
        var score = 0
        var consecutive = 0
        var lastMatchIndex = -2
        var firstMatchIndex = -1

        for offset in 0..<cCount {
            let raw = buffer[start + offset]
            let lower = (raw >= 65 && raw <= 90) ? (raw | 0x20) : raw
            if lower == query[qIdx] {
                if firstMatchIndex == -1 { firstMatchIndex = offset }
                score += 10

                if offset == lastMatchIndex + 1 {
                    consecutive += 1
                    score += 8 * consecutive
                } else {
                    consecutive = 0
                }

                if offset == 0 {
                    score += 20
                } else {
                    let prev = buffer[start + offset - 1]
                    // '/', ' ', '-', '_', '.'
                    if prev == 47 || prev == 32 || prev == 45 || prev == 95 || prev == 46 {
                        score += 15
                    }
                }

                lastMatchIndex = offset
                qIdx += 1
                if qIdx == qCount {
                    break
                }
            }
        }

        guard qIdx == qCount else { return nil }
        score -= firstMatchIndex
        score -= (cCount - qCount) / 4
        return score
    }

    // MARK: - Scanning

    nonisolated static func scan(searchPaths: [String], exclusions: [String]) -> [FileEntry] {
        let fm = FileManager.default
        let homePath = fm.homeDirectoryForCurrentUser.path
        let normalizedExclusions = exclusions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var results: [FileEntry] = []
        var seenPaths = Set<String>()

        for rawPath in searchPaths {
            let expandedPath = (rawPath as NSString).expandingTildeInPath
            let rootURL = URL(fileURLWithPath: expandedPath, isDirectory: true).standardizedFileURL
            var isRootDir: ObjCBool = false
            guard fm.fileExists(atPath: rootURL.path, isDirectory: &isRootDir), isRootDir.boolValue else {
                continue
            }

            guard let enumerator = fm.enumerator(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                options: [.skipsPackageDescendants]
            ) else {
                continue
            }

            while true {
                let hasMore: Bool = autoreleasepool {
                    guard let fileURL = enumerator.nextObject() as? URL else {
                        return false
                    }
                    let name = fileURL.lastPathComponent
                    let resourceValues = try? fileURL.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                    let isDir = resourceValues?.isDirectory == true
                    let isPackage = resourceValues?.isPackage == true

                    if matchesExclusion(name: name, exclusions: normalizedExclusions) {
                        if isDir {
                            enumerator.skipDescendants()
                        }
                        return true
                    }

                    let standardizedPath = fileURL.standardizedFileURL.path
                    let displayPath: String
                    if standardizedPath.hasPrefix(homePath) {
                        displayPath = "~" + standardizedPath.dropFirst(homePath.count)
                    } else {
                        displayPath = standardizedPath
                    }

                    if !seenPaths.contains(displayPath) {
                        seenPaths.insert(displayPath)
                        results.append(
                            FileEntry(
                                displayPath: displayPath,
                                isDirectory: isDir && !isPackage
                            )
                        )
                    }
                    return true
                }
                if !hasMore { break }
            }
        }

        results.sort { lhs, rhs in
            lhs.displayPath.localizedCaseInsensitiveCompare(rhs.displayPath) == .orderedAscending
        }
        return results
    }

    nonisolated static func matchesExclusion(name: String, exclusions: [String]) -> Bool {
        for pattern in exclusions {
            if pattern == name {
                return true
            }
            if pattern.hasPrefix("*"), pattern.count > 1 {
                let suffix = pattern.dropFirst()
                if name.hasSuffix(suffix) {
                    return true
                }
            } else if pattern.hasSuffix("*"), pattern.count > 1 {
                let prefix = pattern.dropLast()
                if name.hasPrefix(prefix) {
                    return true
                }
            }
        }
        return false
    }
}
