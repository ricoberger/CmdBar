import Foundation
import Observation

nonisolated enum EmojiSkinTone: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case light
    case mediumLight
    case medium
    case mediumDark
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "Default"
        case .light: return "Light"
        case .mediumLight: return "Medium-Light"
        case .medium: return "Medium"
        case .mediumDark: return "Medium-Dark"
        case .dark: return "Dark"
        }
    }

    var preview: String {
        switch self {
        case .none: return "👍"
        case .light: return "👍🏻"
        case .mediumLight: return "👍🏼"
        case .medium: return "👍🏽"
        case .mediumDark: return "👍🏾"
        case .dark: return "👍🏿"
        }
    }

    var modifierScalar: Unicode.Scalar? {
        switch self {
        case .none: return nil
        case .light: return Unicode.Scalar(0x1F3FB)
        case .mediumLight: return Unicode.Scalar(0x1F3FC)
        case .medium: return Unicode.Scalar(0x1F3FD)
        case .mediumDark: return Unicode.Scalar(0x1F3FE)
        case .dark: return Unicode.Scalar(0x1F3FF)
        }
    }
}

nonisolated struct EmojiItem: Identifiable, Equatable, Sendable {
    let emoji: String
    let name: String
    let category: String
    let keywords: [String]
    let supportsSkinTone: Bool

    var id: String { emoji }

    var subtitle: String {
        keywords.isEmpty ? category : keywords.joined(separator: ", ")
    }

    /// Applies the requested Fitzpatrick skin-tone modifier after the first base scalar,
    /// dropping any immediate VS16 (U+FE0F) and preserving trailing ZWJ sequences.
    func rendered(skinTone: EmojiSkinTone) -> String {
        guard supportsSkinTone, let modifier = skinTone.modifierScalar else {
            return emoji
        }

        var scalars = Array(emoji.unicodeScalars)
        guard !scalars.isEmpty else { return emoji }

        var result: [Unicode.Scalar] = [scalars[0]]
        var nextIndex = 1
        if nextIndex < scalars.count && scalars[nextIndex].value == 0xFE0F {
            nextIndex += 1
        }
        result.append(modifier)
        if nextIndex < scalars.count {
            result.append(contentsOf: scalars[nextIndex...])
        }

        return String(String.UnicodeScalarView(result))
    }
}

nonisolated struct EmojiUsage: Codable, Equatable, Sendable {
    var count: Int
    var lastUsed: TimeInterval

    func frecencyScore(now: TimeInterval = Date().timeIntervalSince1970) -> Double {
        let ageDays = max(0, (now - lastUsed) / 86_400)
        return Double(count) / (1.0 + ageDays / 14.0)
    }
}

nonisolated struct EmojiMatch: Equatable, Sendable {
    let item: EmojiItem
    let isRecent: Bool
    let score: Int
}

private nonisolated struct RawEmojiEntry: Decodable {
    let e: String
    let n: String
    let c: String
    let k: [String]
    let s: Bool?
}

@Observable
final class EmojiCatalog {
    static let maxRecentCount = 24

    private var loadedItems: [EmojiItem]?
    private let bundle: Bundle

    init(bundle: Bundle = .main, items: [EmojiItem]? = nil) {
        self.bundle = bundle
        self.loadedItems = items
    }

    var items: [EmojiItem] {
        if let loadedItems {
            return loadedItems
        }
        let loaded = Self.load(from: bundle)
        loadedItems = loaded
        return loaded
    }

    func search(
        query: String,
        usage: [String: EmojiUsage],
        now: TimeInterval = Date().timeIntervalSince1970
    ) -> [EmojiMatch] {
        let all = items
        guard !all.isEmpty else { return [] }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = Self.normalizeQuery(trimmed)

        let rankedUsage = usage
            .map { (id: $0.key, usage: $0.value, frecency: $0.value.frecencyScore(now: now)) }
            .sorted { lhs, rhs in
                if lhs.frecency != rhs.frecency { return lhs.frecency > rhs.frecency }
                return lhs.usage.lastUsed > rhs.usage.lastUsed
            }
        let topRecentIDs = Array(rankedUsage.prefix(Self.maxRecentCount).map(\.id))
        let topRecentSet = Set(topRecentIDs)

        if normalized.isEmpty {
            var ordered: [EmojiMatch] = []
            let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

            for (idx, recentID) in topRecentIDs.enumerated() {
                if let item = byID[recentID] {
                    ordered.append(EmojiMatch(item: item, isRecent: true, score: 20_000 - idx))
                }
            }

            var added = 0
            for item in all where !topRecentSet.contains(item.id) {
                ordered.append(EmojiMatch(item: item, isRecent: false, score: 10_000 - added))
                added += 1
            }
            return ordered
        }

        var matches: [EmojiMatch] = []
        for item in all {
            guard let baseScore = FuzzyMatcher.bestScore(
                query: normalized,
                primary: item.name,
                keywords: item.keywords + [item.category]
            ) else {
                continue
            }
            let itemUsage = usage[item.id]
            let frecencyBoost: Int
            if let itemUsage {
                frecencyBoost = min(300, 100 + Int(itemUsage.frecencyScore(now: now) * 40))
            } else {
                frecencyBoost = 0
            }
            matches.append(
                EmojiMatch(
                    item: item,
                    isRecent: itemUsage != nil,
                    score: baseScore + frecencyBoost
                )
            )
        }

        matches.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.item.name.localizedCaseInsensitiveCompare(rhs.item.name) == .orderedAscending
        }

        return Array(matches.prefix(80))
    }

    nonisolated static func normalizeQuery(_ query: String) -> String {
        var result = query.trimmingCharacters(in: .whitespacesAndNewlines)
        while result.hasPrefix(":") {
            result.removeFirst()
        }
        while result.hasSuffix(":") {
            result.removeLast()
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated static func load(from bundle: Bundle) -> [EmojiItem] {
        let candidateBundles = [bundle, Bundle(for: EmojiCatalog.self), .main]
        for b in candidateBundles {
            if let url = b.url(forResource: "emojis", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let raw = try? JSONDecoder().decode([RawEmojiEntry].self, from: data) {
                return raw.map {
                    EmojiItem(
                        emoji: $0.e,
                        name: $0.n,
                        category: $0.c,
                        keywords: $0.k,
                        supportsSkinTone: $0.s ?? false
                    )
                }
            }
        }
        return []
    }
}
