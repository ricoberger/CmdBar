import Foundation

nonisolated struct StringInspectionMetric: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let value: String
    let detail: String?

    init(id: String, label: String, value: String, detail: String? = nil) {
        self.id = id
        self.label = label
        self.value = value
        self.detail = detail
    }
}

nonisolated struct StringInspectionResult: Equatable, Sendable {
    let characters: Int
    let unicodeScalars: Int
    let words: Int
    let lines: Int
    let nonEmptyLines: Int
    let utf8Bytes: Int
    let utf16Bytes: Int
    let uniqueCharacters: Int
    let isASCII: Bool
    let lineEndings: String
    let entropyBitsPerChar: Double
    let totalEntropyBits: Double

    var metrics: [StringInspectionMetric] {
        [
            StringInspectionMetric(
                id: "characters",
                label: "Characters",
                value: "\(characters)",
                detail: characters == unicodeScalars ? nil : "\(unicodeScalars) Unicode scalars"
            ),
            StringInspectionMetric(
                id: "words",
                label: "Words",
                value: "\(words)"
            ),
            StringInspectionMetric(
                id: "lines",
                label: "Lines",
                value: "\(lines)",
                detail: nonEmptyLines == lines ? nil : "\(nonEmptyLines) non-empty"
            ),
            StringInspectionMetric(
                id: "utf8-bytes",
                label: "UTF-8 Bytes",
                value: "\(utf8Bytes)",
                detail: "\(utf16Bytes) UTF-16 bytes"
            ),
            StringInspectionMetric(
                id: "line-endings",
                label: "Line Endings",
                value: lineEndings
            ),
            StringInspectionMetric(
                id: "encoding",
                label: "Character Set",
                value: isASCII ? "ASCII" : "Unicode",
                detail: "\(uniqueCharacters) unique"
            ),
            StringInspectionMetric(
                id: "entropy",
                label: "Shannon Entropy",
                value: String(format: "%.2f bits/char", entropyBitsPerChar),
                detail: String(format: "%.1f bits total", totalEntropyBits)
            ),
        ]
    }

    var formattedSummary: String {
        metrics.map { metric in
            if let detail = metric.detail {
                return "\(metric.label): \(metric.value) (\(detail))"
            }
            return "\(metric.label): \(metric.value)"
        }.joined(separator: "\n")
    }
}

nonisolated enum StringInspector {
    static let title = "String Inspector"
    static let subtitle = "Count characters, words, lines, bytes, line endings, and entropy"
    static let symbolName = "text.magnifyingglass"
    static let searchPlaceholder = "String Inspector"
    static let keywords = [
        "string", "inspector", "inspect", "count", "counter",
        "characters", "chars", "words", "lines", "bytes", "utf8",
        "length", "size", "entropy", "text", "stats", "statistics",
    ]

    static func inspect(_ input: String) -> StringInspectionResult? {
        guard !input.isEmpty else { return nil }

        let characters = input.count
        let unicodeScalars = input.unicodeScalars.count
        let utf8Bytes = input.utf8.count
        let utf16Bytes = input.utf16.count * 2
        let isASCII = input.unicodeScalars.allSatisfy { $0.isASCII }

        // Word count via Linguistic/Unicode word boundary enumeration.
        var words = 0
        input.enumerateSubstrings(in: input.startIndex..<input.endIndex, options: [.byWords, .substringNotRequired]) { _, _, _, _ in
            words += 1
        }

        // Line counting & line ending detection (LF, CRLF, CR).
        let (lines, nonEmptyLines, lineEndings) = analyzeLines(input)

        // Character frequency & Shannon entropy.
        var frequencies: [Character: Int] = [:]
        frequencies.reserveCapacity(min(characters, 256))
        for ch in input {
            frequencies[ch, default: 0] += 1
        }

        let total = Double(characters)
        var entropy = 0.0
        if total > 0 {
            for count in frequencies.values {
                let p = Double(count) / total
                entropy -= p * log2(p)
            }
        }
        // Normalize -0.0 to 0.0
        if abs(entropy) < 1e-12 {
            entropy = 0.0
        }

        return StringInspectionResult(
            characters: characters,
            unicodeScalars: unicodeScalars,
            words: words,
            lines: lines,
            nonEmptyLines: nonEmptyLines,
            utf8Bytes: utf8Bytes,
            utf16Bytes: utf16Bytes,
            uniqueCharacters: frequencies.count,
            isASCII: isASCII,
            lineEndings: lineEndings,
            entropyBitsPerChar: entropy,
            totalEntropyBits: entropy * total
        )
    }

    private static func analyzeLines(_ input: String) -> (lines: Int, nonEmptyLines: Int, lineEndings: String) {
        let scalars = Array(input.unicodeScalars)
        var lfCount = 0
        var crlfCount = 0
        var crCount = 0

        var lineStrings: [String] = []
        var currentScalars: [UnicodeScalar] = []
        var i = 0
        while i < scalars.count {
            let s = scalars[i]
            if s == "\r" {
                if i + 1 < scalars.count && scalars[i + 1] == "\n" {
                    crlfCount += 1
                    i += 2
                } else {
                    crCount += 1
                    i += 1
                }
                lineStrings.append(String(String.UnicodeScalarView(currentScalars)))
                currentScalars.removeAll(keepingCapacity: true)
            } else if s == "\n" {
                lfCount += 1
                i += 1
                lineStrings.append(String(String.UnicodeScalarView(currentScalars)))
                currentScalars.removeAll(keepingCapacity: true)
            } else {
                currentScalars.append(s)
                i += 1
            }
        }

        // Only append the trailing segment if it is non-empty (a single trailing newline
        // does not create an extra phantom line, while a string of only newlines has count == newlines).
        if !currentScalars.isEmpty || lineStrings.isEmpty {
            lineStrings.append(String(String.UnicodeScalarView(currentScalars)))
        }

        let nonEmpty = lineStrings.filter { line in
            !line.trimmingCharacters(in: .whitespaces).isEmpty
        }.count

        let kindCount = (lfCount > 0 ? 1 : 0) + (crlfCount > 0 ? 1 : 0) + (crCount > 0 ? 1 : 0)
        let lineEndings: String
        if kindCount == 0 {
            lineEndings = "None"
        } else if kindCount > 1 {
            lineEndings = "Mixed"
        } else if crlfCount > 0 {
            lineEndings = "CRLF"
        } else if lfCount > 0 {
            lineEndings = "LF"
        } else {
            lineEndings = "CR"
        }

        return (lineStrings.count, nonEmpty, lineEndings)
    }
}
