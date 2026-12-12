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
    private(set) var entryCount: Int = 0
    private(set) var indexData: Data = Data()
    private(set) var isScanning: Bool = false
    private(set) var lastScannedAt: Date?
    private(set) var searchPaths: [String]
    private(set) var exclusions: [String]

    var onEntriesUpdated: (() -> Void)?

    private let indexURL: URL
    private var iconCache: [String: NSImage] = [:]
    private var scanGeneration: UInt64 = 0

    static var defaultIndexURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport
            .appendingPathComponent("CmdBar", isDirectory: true)
            .appendingPathComponent("files.index")
    }

    init(
        searchPaths: [String] = SettingsStore.defaultFileSearchPaths,
        exclusions: [String] = SettingsStore.defaultFileExclusions,
        scanOnInit: Bool = true,
        indexURL: URL? = nil
    ) {
        self.searchPaths = searchPaths
        self.exclusions = exclusions
        self.indexURL = indexURL ?? Self.defaultIndexURL
        loadMappedIndexFromDisk()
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

    /// Stale-while-revalidate background scan: existing cached `indexData` remains
    /// immediately searchable while the fresh scan runs off the main actor and
    /// atomically replaces the mmap-backed index file on disk.
    func refreshAsync() {
        scanGeneration &+= 1
        let generation = scanGeneration
        let paths = searchPaths
        let excluded = exclusions
        let destinationURL = indexURL
        isScanning = true

        Task.detached(priority: .userInitiated) {
            let result = Self.scanAndWriteIndex(
                searchPaths: paths,
                exclusions: excluded,
                to: destinationURL
            )
            await MainActor.run { [weak self] in
                guard let self, self.scanGeneration == generation else { return }
                self.indexData = result.mappedData
                self.entryCount = result.count
                self.lastScannedAt = Date()
                self.isScanning = false
                self.onEntriesUpdated?()
            }
        }
    }

    func clear() {
        scanGeneration &+= 1
        indexData = Data()
        entryCount = 0
        iconCache.removeAll()
        lastScannedAt = nil
        isScanning = false
        try? FileManager.default.removeItem(at: indexURL)
        onEntriesUpdated?()
    }

    func refreshSync() {
        scanGeneration &+= 1
        let result = Self.scanAndWriteIndex(
            searchPaths: searchPaths,
            exclusions: exclusions,
            to: indexURL
        )
        indexData = result.mappedData
        entryCount = result.count
        lastScannedAt = Date()
        isScanning = false
        onEntriesUpdated?()
    }

    private func loadMappedIndexFromDisk() {
        guard let mapped = try? Data(contentsOf: indexURL, options: .mappedIfSafe),
              !mapped.isEmpty
        else {
            indexData = Data()
            entryCount = 0
            return
        }
        indexData = mapped
        entryCount = Self.countLines(in: mapped)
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

    // MARK: - Fast UTF-8 Multi-Token Fuzzy Search (mmap-backed)

    /// Runs fzf-style multi-token fuzzy matching directly over a memory-mapped
    /// UTF-8 index buffer (`D\t<path>\n` / `F\t<path>\n`). Zero `String`
    /// allocations occur while scanning; only the top `limit` matches materialize
    /// `FileEntry` values.
    nonisolated static func search(
        indexData: Data,
        query: String,
        limit: Int = 50
    ) -> [(entry: FileEntry, score: Int)] {
        guard !indexData.isEmpty, limit > 0 else { return [] }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        return indexData.withUnsafeBytes { rawBuffer -> [(entry: FileEntry, score: Int)] in
            let bytes = rawBuffer.bindMemory(to: UInt8.self)
            guard let baseAddress = bytes.baseAddress, bytes.count > 0 else { return [] }
            let total = bytes.count

            if trimmed.isEmpty {
                var results: [(entry: FileEntry, score: Int)] = []
                results.reserveCapacity(limit)
                var pos = 0
                var idx = 0
                while pos < total, idx < limit {
                    var lineEnd = pos
                    while lineEnd < total && bytes[lineEnd] != 10 { // '\n'
                        lineEnd += 1
                    }
                    if lineEnd - pos > 2, bytes[pos + 1] == 9 { // '\t'
                        let isDir = bytes[pos] == 68 // 'D'
                        let pathStart = pos + 2
                        let slice = UnsafeBufferPointer(start: baseAddress + pathStart, count: lineEnd - pathStart)
                        let path = String(decoding: slice, as: UTF8.self)
                        results.append((entry: FileEntry(displayPath: path, isDirectory: isDir), score: 10_000 - idx))
                        idx += 1
                    }
                    pos = lineEnd + 1
                }
                return results
            }

            let tokenBytes: [[UInt8]] = trimmed
                .lowercased()
                .split(whereSeparator: \.isWhitespace)
                .map { Array($0.utf8) }
            guard !tokenBytes.isEmpty else { return [] }

            struct RawMatch {
                let pathStart: Int
                let pathLen: Int
                let isDir: Bool
                let score: Int
            }

            var scored: [RawMatch] = []
            scored.reserveCapacity(512)

            var pos = 0
            while pos < total {
                if Task.isCancelled { return [] }
                var lineEnd = pos
                while lineEnd < total && bytes[lineEnd] != 10 { // '\n'
                    lineEnd += 1
                }
                if lineEnd - pos > 2, bytes[pos + 1] == 9 { // '\t'
                    let pathStart = pos + 2
                    let pathLen = lineEnd - pathStart
                    let slice = UnsafeBufferPointer(start: baseAddress + pathStart, count: pathLen)
                    if let score = scoreBuffer(slice, tokens: tokenBytes) {
                        scored.append(
                            RawMatch(
                                pathStart: pathStart,
                                pathLen: pathLen,
                                isDir: bytes[pos] == 68, // 'D'
                                score: score
                            )
                        )
                    }
                }
                pos = lineEnd + 1
            }

            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.pathStart < rhs.pathStart
            }

            return scored.prefix(limit).map { match in
                let slice = UnsafeBufferPointer(start: baseAddress + match.pathStart, count: match.pathLen)
                let path = String(decoding: slice, as: UTF8.self)
                return (entry: FileEntry(displayPath: path, isDirectory: match.isDir), score: match.score)
            }
        }
    }

    /// Runs fzf-style multi-token fuzzy matching over an in-memory `[FileEntry]` array.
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

    // MARK: - Scanning & Index Persistence

    private nonisolated static func scanAndWriteIndex(
        searchPaths: [String],
        exclusions: [String],
        to destinationURL: URL
    ) -> (mappedData: Data, count: Int) {
        let entries = scan(searchPaths: searchPaths, exclusions: exclusions)
        let data = encodeIndex(entries)
        let count = entries.count

        do {
            let parent = destinationURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            try data.write(to: destinationURL, options: .atomic)
            if let mapped = try? Data(contentsOf: destinationURL, options: .mappedIfSafe) {
                return (mapped, count)
            }
        } catch {
            // Fall back to in-memory buffer if disk write fails
        }
        return (data, count)
    }

    nonisolated static func encodeIndex(_ entries: [FileEntry]) -> Data {
        var data = Data()
        data.reserveCapacity(entries.count * 64)
        for entry in entries {
            data.append(entry.isDirectory ? 68 : 70) // 'D' or 'F'
            data.append(9) // '\t'
            data.append(contentsOf: entry.displayPath.utf8)
            data.append(10) // '\n'
        }
        return data
    }

    private nonisolated static func countLines(in data: Data) -> Int {
        data.withUnsafeBytes { rawBuffer in
            let bytes = rawBuffer.bindMemory(to: UInt8.self)
            var count = 0
            for byte in bytes where byte == 10 {
                count += 1
            }
            return count
        }
    }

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
