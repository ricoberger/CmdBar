import Foundation

/// Deterministic fuzzy matcher scoring exact, prefix, word-boundary, and subsequence matches.
nonisolated struct FuzzyMatcher {
    /// Returns a positive score if `query` matches `candidate`, or `nil` if it does not match.
    /// Higher scores indicate better matches.
    static func score(query: String, candidate: String) -> Int? {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return 0 }

        let qChars = Array(trimmedQuery.lowercased())
        let cChars = Array(candidate.lowercased())
        guard qChars.count <= cChars.count else { return nil }

        // Exact match
        if qChars == cChars {
            return 10_000 - cChars.count
        }

        // Prefix match
        if cChars.starts(with: qChars) {
            return 8_000 - (cChars.count - qChars.count)
        }

        // Contiguous substring match
        if let range = candidate.lowercased().range(of: trimmedQuery.lowercased()) {
            let startOffset = candidate.distance(from: candidate.startIndex, to: range.lowerBound)
            let boundaryBonus = isWordBoundary(in: cChars, at: startOffset) ? 1_000 : 0
            return 5_000 + boundaryBonus - startOffset * 10 - (cChars.count - qChars.count)
        }

        // Subsequence fuzzy match
        var score = 1_000
        var qIndex = 0
        var lastMatchIndex = -2
        var consecutiveCount = 0

        for cIndex in 0..<cChars.count {
            if qIndex < qChars.count && cChars[cIndex] == qChars[qIndex] {
                if cIndex == lastMatchIndex + 1 {
                    consecutiveCount += 1
                    score += 120 * consecutiveCount
                } else {
                    consecutiveCount = 0
                    if lastMatchIndex >= 0 {
                        score -= min((cIndex - lastMatchIndex) * 8, 80)
                    }
                }

                if cIndex == 0 || isWordBoundary(in: cChars, at: cIndex) {
                    score += 180
                }

                lastMatchIndex = cIndex
                qIndex += 1
            }
        }

        guard qIndex == qChars.count else { return nil }

        // Slight preference for shorter candidates
        score -= (cChars.count - qChars.count) * 2
        return max(score, 1)
    }

    /// Scores a query against a primary string and optional secondary keywords, returning the best match.
    static func bestScore(query: String, primary: String, keywords: [String] = []) -> Int? {
        var best = score(query: query, candidate: primary)
        for keyword in keywords {
            if let kwScore = score(query: query, candidate: keyword) {
                // Slightly discount secondary keyword matches relative to primary title matches
                let adjusted = max(kwScore - 400, 1)
                if let current = best {
                    best = max(current, adjusted)
                } else {
                    best = adjusted
                }
            }
        }
        return best
    }

    private static func isWordBoundary(in chars: [Character], at index: Int) -> Bool {
        guard index > 0 else { return true }
        let prev = chars[index - 1]
        return prev == " " || prev == "-" || prev == "_" || prev == "." || prev == "/"
    }
}
