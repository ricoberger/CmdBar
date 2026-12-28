import Foundation

nonisolated struct RegexFlags: Equatable, Sendable {
    var caseInsensitive: Bool = false
    var multiline: Bool = true
    var dotMatchesNewline: Bool = false
    var ignoreWhitespace: Bool = false

    var nsOptions: NSRegularExpression.Options {
        var options: NSRegularExpression.Options = []
        if caseInsensitive { options.insert(.caseInsensitive) }
        if multiline { options.insert(.anchorsMatchLines) }
        if dotMatchesNewline { options.insert(.dotMatchesLineSeparators) }
        if ignoreWhitespace { options.insert(.allowCommentsAndWhitespace) }
        return options
    }

    var shortCode: String {
        var code = ""
        if caseInsensitive { code.append("i") }
        if multiline { code.append("m") }
        if dotMatchesNewline { code.append("s") }
        if ignoreWhitespace { code.append("x") }
        return code
    }

    var badgeTitle: String {
        let code = shortCode
        return code.isEmpty ? "Flags" : "/\(code)"
    }
}

nonisolated struct RegexCaptureGroup: Identifiable, Equatable, Sendable {
    let id: Int
    let index: Int
    let name: String?
    let value: String?

    var displayLabel: String {
        if let name, !name.isEmpty {
            return "\(index): \(name)"
        }
        return "\(index)"
    }
}

nonisolated struct RegexMatchItem: Identifiable, Equatable, Sendable {
    let id: Int
    let range: NSRange
    let value: String
    let groups: [RegexCaptureGroup]
}

nonisolated struct RegexTestResult: Equatable, Sendable {
    let matches: [RegexMatchItem]
    let errorMessage: String?
    let truncated: Bool

    var hasCaptureGroups: Bool {
        matches.contains { !$0.groups.isEmpty }
    }

    static let empty = RegexTestResult(matches: [], errorMessage: nil, truncated: false)
}

nonisolated struct RegexReferenceItem: Identifiable, Equatable, Sendable {
    var id: String { token }
    let token: String
    let description: String
}

nonisolated struct RegexReferenceSection: Identifiable, Equatable, Sendable {
    var id: String { title }
    let title: String
    let items: [RegexReferenceItem]
}

nonisolated enum RegexTester {
    static let title = "Regex Tester"
    static let subtitle = "Test regular expressions with live highlights and capture groups"
    static let symbolName = "text.magnifyingglass"
    static let searchPlaceholder = "Regular expression…"
    static let keywords = [
        "regex", "regexp", "regular", "expression", "pattern", "match", "rubular", "test", "tester",
    ]
    static let maxMatches = 500

    static let quickReferenceSections: [RegexReferenceSection] = [
        RegexReferenceSection(
            title: "Characters",
            items: [
                RegexReferenceItem(token: ".", description: "Any character except newline"),
                RegexReferenceItem(token: "[abc]", description: "Single character: a, b, or c"),
                RegexReferenceItem(token: "[^abc]", description: "Any character except a, b, or c"),
                RegexReferenceItem(token: "[a-z]", description: "Character in range a–z"),
                RegexReferenceItem(token: "\\d  \\D", description: "Digit (0–9) / non-digit"),
                RegexReferenceItem(token: "\\w  \\W", description: "Word char / non-word char"),
                RegexReferenceItem(token: "\\s  \\S", description: "Whitespace / non-whitespace"),
            ]
        ),
        RegexReferenceSection(
            title: "Anchors",
            items: [
                RegexReferenceItem(token: "^  $", description: "Start / end of line"),
                RegexReferenceItem(token: "\\A  \\z", description: "Start / end of string"),
                RegexReferenceItem(token: "\\b  \\B", description: "Word / non-word boundary"),
            ]
        ),
        RegexReferenceSection(
            title: "Quantifiers",
            items: [
                RegexReferenceItem(token: "*", description: "Zero or more"),
                RegexReferenceItem(token: "+", description: "One or more"),
                RegexReferenceItem(token: "?", description: "Zero or one (optional)"),
                RegexReferenceItem(token: "{n}", description: "Exactly n times"),
                RegexReferenceItem(token: "{n,}", description: "n or more times"),
                RegexReferenceItem(token: "{n,m}", description: "Between n and m times"),
                RegexReferenceItem(token: "*?  +?", description: "Lazy (non-greedy) match"),
            ]
        ),
        RegexReferenceSection(
            title: "Groups & Lookarounds",
            items: [
                RegexReferenceItem(token: "(...)", description: "Capture group"),
                RegexReferenceItem(token: "(?<name>...)", description: "Named capture group"),
                RegexReferenceItem(token: "(?:...)", description: "Non-capturing group"),
                RegexReferenceItem(token: "a|b", description: "Alternation (a or b)"),
                RegexReferenceItem(token: "(?=...)", description: "Positive lookahead"),
                RegexReferenceItem(token: "(?!...)", description: "Negative lookahead"),
                RegexReferenceItem(token: "(?<=...)", description: "Positive lookbehind"),
                RegexReferenceItem(token: "(?<!...)", description: "Negative lookbehind"),
            ]
        ),
    ]

    static func evaluate(
        pattern: String,
        text: String,
        flags: RegexFlags = RegexFlags()
    ) -> RegexTestResult {
        guard !pattern.isEmpty else {
            return .empty
        }

        let regex: NSRegularExpression
        do {
            regex = try NSRegularExpression(pattern: pattern, options: flags.nsOptions)
        } catch {
            return RegexTestResult(
                matches: [],
                errorMessage: error.localizedDescription,
                truncated: false
            )
        }

        guard !text.isEmpty else {
            return .empty
        }

        let nsText = text as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let groupNamesByIndex = extractCaptureGroupNames(from: pattern)

        var items: [RegexMatchItem] = []
        var truncated = false

        regex.enumerateMatches(in: text, options: [], range: fullRange) { match, _, stop in
            guard let match else { return }
            if items.count >= maxMatches {
                truncated = true
                stop.pointee = true
                return
            }

            let matchValue = nsText.substring(with: match.range)
            var groups: [RegexCaptureGroup] = []
            if match.numberOfRanges > 1 {
                groups.reserveCapacity(match.numberOfRanges - 1)
                for groupIndex in 1..<match.numberOfRanges {
                    let groupRange = match.range(at: groupIndex)
                    let groupValue = groupRange.location != NSNotFound
                        ? nsText.substring(with: groupRange)
                        : nil
                    groups.append(
                        RegexCaptureGroup(
                            id: groupIndex,
                            index: groupIndex,
                            name: groupNamesByIndex[groupIndex],
                            value: groupValue
                        )
                    )
                }
            }

            items.append(
                RegexMatchItem(
                    id: items.count,
                    range: match.range,
                    value: matchValue,
                    groups: groups
                )
            )
        }

        return RegexTestResult(matches: items, errorMessage: nil, truncated: truncated)
    }

    /// Extracts 1-based capture group names for `(?<name>...)` groups in `pattern`,
    /// skipping escaped parentheses, character classes `[...]`, and non-capturing groups.
    static func extractCaptureGroupNames(from pattern: String) -> [Int: String] {
        let chars = Array(pattern)
        var names: [Int: String] = [:]
        var groupIndex = 0
        var inCharClass = false
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch == "\\" {
                i += 2
                continue
            }
            if inCharClass {
                if ch == "]" {
                    inCharClass = false
                }
                i += 1
                continue
            }
            if ch == "[" {
                inCharClass = true
                i += 1
                continue
            }
            if ch == "(" {
                if i + 1 < chars.count && chars[i + 1] == "?" {
                    // Check for named capture group `(?<name>...)` (not lookbehind `(?<=` or `(?<!`)
                    if i + 2 < chars.count && chars[i + 2] == "<",
                       i + 3 < chars.count && chars[i + 3] != "=" && chars[i + 3] != "!"
                    {
                        var j = i + 3
                        while j < chars.count && chars[j] != ">" {
                            j += 1
                        }
                        if j < chars.count && j > i + 3 {
                            groupIndex += 1
                            names[groupIndex] = String(chars[(i + 3)..<j])
                            i = j + 1
                            continue
                        }
                    }
                    // Other `(?...)` forms are non-capturing
                    i += 2
                    continue
                } else {
                    groupIndex += 1
                }
            }
            i += 1
        }

        return names
    }
}
