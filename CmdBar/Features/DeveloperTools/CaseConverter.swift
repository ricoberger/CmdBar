import Foundation

nonisolated struct CaseFormatItem: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let value: String
}

nonisolated enum CaseConverter {
    static let title = "Case Converter"
    static let subtitle = "Convert text between camelCase, snake_case, kebab-case, and more"
    static let symbolName = "textformat"
    static let searchPlaceholder = "Text to convert…"
    static let maxAutoFillLength = 500
    static let keywords = [
        "case", "convert", "converter", "camel", "camelcase",
        "pascal", "pascalcase", "snake", "snakecase", "screaming",
        "constant", "kebab", "kebabcase", "train", "dot", "path",
        "title", "apa", "sentence", "upper", "uppercase", "lower",
        "lowercase", "text",
    ]

    /// Minor words (articles, short conjunctions, and short prepositions) lowercased
    /// in APA Title Case unless they appear as the first or last word.
    private static let apaMinorWords: Set<String> = [
        "a", "an", "and", "as", "at", "but", "by", "en", "for", "if",
        "in", "nor", "of", "off", "on", "or", "per", "so", "the", "to",
        "up", "v", "via", "vs", "yet",
    ]

    /// Normalizes selected text from the frontmost app for pre-filling the single-line search bar.
    /// Collapses newlines and whitespace runs to single spaces and returns `nil` if empty or too long.
    static func sanitizedAutoFill(_ raw: String) -> String? {
        let collapsed = raw
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !collapsed.isEmpty, collapsed.count <= maxAutoFillLength else {
            return nil
        }
        return collapsed
    }

    /// Splits input text into word tokens across separators, camelCase/PascalCase boundaries,
    /// acronyms (`HTTPServer` → `HTTP`, `Server`), and `digit → Uppercase` boundaries
    /// (`v2Api` → `v2`, `Api`; `base64Encode` → `base64`, `Encode`).
    static func tokenize(_ input: String) -> [String] {
        let chars = Array(input)
        var words: [String] = []
        var current: [Character] = []

        func flush() {
            if !current.isEmpty {
                words.append(String(current))
                current.removeAll(keepingCapacity: true)
            }
        }

        for i in chars.indices {
            let ch = chars[i]
            guard ch.isLetter || ch.isNumber else {
                flush()
                continue
            }

            if !current.isEmpty {
                let prev = chars[i - 1]
                if ch.isUppercase {
                    let afterLowerOrDigit = prev.isLowercase || prev.isNumber
                    let endOfAcronym = prev.isUppercase
                        && i + 1 < chars.count
                        && chars[i + 1].isLowercase
                    if afterLowerOrDigit || endOfAcronym {
                        flush()
                    }
                }
            }

            current.append(ch)
        }

        flush()
        return words
    }

    /// Converts an input string into all supported case formats.
    /// Returns an empty array when the input has no alphanumeric words.
    static func convert(_ input: String) -> [CaseFormatItem] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let words = tokenize(trimmed)
        guard !words.isEmpty else { return [] }

        let lowerWords = words.map { $0.lowercased() }
        let upperWords = words.map { $0.uppercased() }
        let capitalizedWords = words.map { capitalize($0) }

        let camelCase: String = {
            guard let first = lowerWords.first else { return "" }
            return ([first] + capitalizedWords.dropFirst()).joined()
        }()

        let pascalCase = capitalizedWords.joined()
        let snakeCase = lowerWords.joined(separator: "_")
        let screamingSnakeCase = upperWords.joined(separator: "_")
        let kebabCase = lowerWords.joined(separator: "-")
        let trainCase = capitalizedWords.joined(separator: "-")
        let dotCase = lowerWords.joined(separator: ".")
        let pathCase = lowerWords.joined(separator: "/")
        let titleCase = capitalizedWords.joined(separator: " ")
        let apaTitleCase = words.enumerated().map { index, word in
            let lower = word.lowercased()
            let isFirstOrLast = index == 0 || index == words.count - 1
            if !isFirstOrLast && apaMinorWords.contains(lower) {
                return lower
            }
            return capitalize(word)
        }.joined(separator: " ")

        let sentenceCase: String = {
            guard let first = capitalizedWords.first else { return "" }
            return ([first] + lowerWords.dropFirst()).joined(separator: " ")
        }()

        let uppercase = trimmed.uppercased()
        let lowercase = trimmed.lowercased()

        return [
            CaseFormatItem(id: "case-camel", label: "camelCase", value: camelCase),
            CaseFormatItem(id: "case-pascal", label: "PascalCase", value: pascalCase),
            CaseFormatItem(id: "case-snake", label: "snake_case", value: snakeCase),
            CaseFormatItem(id: "case-screaming-snake", label: "SCREAMING_SNAKE_CASE", value: screamingSnakeCase),
            CaseFormatItem(id: "case-kebab", label: "kebab-case", value: kebabCase),
            CaseFormatItem(id: "case-train", label: "Train-Case", value: trainCase),
            CaseFormatItem(id: "case-dot", label: "dot.case", value: dotCase),
            CaseFormatItem(id: "case-path", label: "path/case", value: pathCase),
            CaseFormatItem(id: "case-title", label: "Title Case", value: titleCase),
            CaseFormatItem(id: "case-title-apa", label: "Title Case (APA)", value: apaTitleCase),
            CaseFormatItem(id: "case-sentence", label: "Sentence case", value: sentenceCase),
            CaseFormatItem(id: "case-upper", label: "UPPERCASE", value: uppercase),
            CaseFormatItem(id: "case-lower", label: "lowercase", value: lowercase),
        ]
    }

    private static func capitalize(_ word: String) -> String {
        guard let first = word.first else { return "" }
        return first.uppercased() + word.dropFirst().lowercased()
    }
}
