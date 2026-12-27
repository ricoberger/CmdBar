import AVFoundation
import Foundation
import NaturalLanguage
import Observation

nonisolated enum AIAutoSpeakMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case off
    case afterDictation
    case always

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .afterDictation: return "After Dictation"
        case .always: return "Always"
        }
    }
}

nonisolated enum AISpeechRate: String, Codable, CaseIterable, Identifiable, Sendable {
    case slow
    case normal
    case fast
    case faster

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slow: return "0.75×"
        case .normal: return "1.0× (Default)"
        case .fast: return "1.25×"
        case .faster: return "1.5×"
        }
    }

    var utteranceRate: Float {
        switch self {
        case .slow: return 0.42
        case .normal: return AVSpeechUtteranceDefaultSpeechRate
        case .fast: return 0.56
        case .faster: return 0.62
        }
    }
}

nonisolated struct AISpeechVoiceOption: Identifiable, Hashable, Sendable {
    let identifier: String
    let name: String
    let language: String
    let qualityRank: Int

    var id: String { identifier }

    var displayName: String {
        let langLabel = Locale.current.localizedString(forIdentifier: language) ?? language
        let qualitySuffix: String
        switch qualityRank {
        case 3: qualitySuffix = " · Premium"
        case 2: qualitySuffix = " · Enhanced"
        default: qualitySuffix = ""
        }
        return "\(name) (\(langLabel)\(qualitySuffix))"
    }
}

nonisolated enum AISpeechTextCleaner {
    /// Converts Markdown assistant replies into clean plain text suitable for speech synthesis.
    /// Strips Markdown syntax, removes URLs while keeping link labels, keeps inline code text
    /// without backticks, and omits fenced code blocks.
    static func cleanForSpeech(_ markdown: String) -> String {
        let normalized = markdown
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        // 1. Strip HTML comments
        let withoutComments = replacingRegex(
            in: normalized,
            pattern: #"<!--[\s\S]*?-->"#,
            with: ""
        )

        // 2. Process line by line to omit fenced code blocks, horizontal rules, table dividers,
        //    and strip block-level Markdown prefixes.
        let lines = withoutComments.split(separator: "\n", omittingEmptySubsequences: false)
        var cleanedLines: [String] = []
        var activeFenceChar: Character?
        var activeFenceCount: Int = 0

        for rawLine in lines {
            let line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if let fenceChar = activeFenceChar {
                if isClosingFence(trimmed, char: fenceChar, minCount: activeFenceCount) {
                    activeFenceChar = nil
                    activeFenceCount = 0
                }
                continue
            }

            if let (fenceChar, count) = openingFence(trimmed) {
                activeFenceChar = fenceChar
                activeFenceCount = count
                continue
            }

            // Skip horizontal rules and Markdown table alignment rows
            if isHorizontalRule(trimmed) || isTableSeparatorRow(trimmed) {
                continue
            }

            var processed = line

            // Strip ATX headings (# Heading)
            processed = replacingRegex(in: processed, pattern: #"^\s{0,3}#{1,6}\s+"#, with: "")
            processed = replacingRegex(in: processed, pattern: #"\s+#+\s*$"#, with: "")

            // Strip blockquote markers (> )
            processed = replacingRegex(in: processed, pattern: #"^\s*(?:>\s?)+"#, with: "")

            // Strip task list checkboxes and unordered list bullets
            processed = replacingRegex(in: processed, pattern: #"^\s*[-*+]\s+\[[ xX]\]\s+"#, with: "")
            processed = replacingRegex(in: processed, pattern: #"^\s*[-*+]\s+"#, with: "")

            // Convert Markdown table rows (| a | b |) into comma-separated cells
            if trimmed.hasPrefix("|") || trimmed.hasSuffix("|") {
                let cells = trimmed
                    .split(separator: "|", omittingEmptySubsequences: true)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                processed = cells.joined(separator: ", ")
            }

            // Images ![alt](url) -> alt
            processed = replacingRegex(in: processed, pattern: #"!\[([^\]]*)\]\([^)]*\)"#, with: "$1")

            // Links [label](url) -> label
            processed = replacingRegex(in: processed, pattern: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1")

            // Bare URLs
            processed = replacingRegex(in: processed, pattern: #"https?://\S+"#, with: "")

            // Inline code `text` -> text
            processed = replacingRegex(in: processed, pattern: #"`+([^`]+)`+"#, with: "$1")

            // Bold / italic / strikethrough markers (preserving snake_case underscores)
            processed = replacingRegex(in: processed, pattern: #"\*\*\*([^\*]+)\*\*\*"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"\*\*([^\*]+)\*\*"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"(?<!\*)\*([^\*\n]+)\*(?!\*)"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"~~([^~]+)~~"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"(?<!\w)___([^_]+)___(?!\w)"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"(?<!\w)__([^_]+)__(?!\w)"#, with: "$1")
            processed = replacingRegex(in: processed, pattern: #"(?<!\w)_([^_\n]+)_(?!\w)"#, with: "$1")

            // Collapse internal runs of spaces/tabs
            processed = replacingRegex(in: processed, pattern: #"[ \t]{2,}"#, with: " ")
                .trimmingCharacters(in: .whitespaces)

            cleanedLines.append(processed)
        }

        // Collapse multiple blank lines into single newlines and trim ends
        let joined = cleanedLines.joined(separator: "\n")
        let collapsed = replacingRegex(in: joined, pattern: #"\n{2,}"#, with: "\n")
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func openingFence(_ trimmed: String) -> (Character, Int)? {
        guard let first = trimmed.first, first == "`" || first == "~" else { return nil }
        let count = trimmed.prefix(while: { $0 == first }).count
        guard count >= 3 else { return nil }
        return (first, count)
    }

    private static func isClosingFence(_ trimmed: String, char: Character, minCount: Int) -> Bool {
        guard !trimmed.isEmpty else { return false }
        let count = trimmed.prefix(while: { $0 == char }).count
        guard count >= minCount else { return false }
        return trimmed.dropFirst(count).trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func isHorizontalRule(_ trimmed: String) -> Bool {
        guard trimmed.count >= 3 else { return false }
        let stripped = trimmed.replacingOccurrences(of: " ", with: "")
        guard stripped.count >= 3, let first = stripped.first, first == "-" || first == "*" || first == "_" else {
            return false
        }
        return stripped.allSatisfy { $0 == first }
    }

    private static func isTableSeparatorRow(_ trimmed: String) -> Bool {
        guard trimmed.contains("|"), trimmed.contains("-") else { return false }
        return trimmed.allSatisfy { $0 == "|" || $0 == "-" || $0 == ":" || $0 == " " || $0 == "\t" }
    }

    private static func replacingRegex(in text: String, pattern: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return text
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }
}

@Observable
final class AISpeechService: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking: Bool = false
    private(set) var speakingMessageID: UUID?

    private let synthesizer = AVSpeechSynthesizer()
    private var activeToken: UUID?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(
        _ markdown: String,
        messageID: UUID?,
        voiceIdentifier: String,
        rate: AISpeechRate
    ) {
        stop()

        let cleaned = AISpeechTextCleaner.cleanForSpeech(markdown)
        guard !cleaned.isEmpty else { return }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = Self.selectVoice(for: cleaned, preferredVoiceIdentifier: voiceIdentifier)
        utterance.rate = rate.utteranceRate

        let token = UUID()
        activeToken = token
        isSpeaking = true
        speakingMessageID = messageID
        synthesizer.speak(utterance)
    }

    func stop() {
        activeToken = nil
        isSpeaking = false
        speakingMessageID = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if !self.synthesizer.isSpeaking {
                self.activeToken = nil
                self.isSpeaking = false
                self.speakingMessageID = nil
            }
        }
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if !self.synthesizer.isSpeaking {
                self.activeToken = nil
                self.isSpeaking = false
                self.speakingMessageID = nil
            }
        }
    }

    // MARK: - Voice Discovery & Resolution

    nonisolated struct VoiceCandidate: Sendable, Equatable {
        let identifier: String
        let name: String
        let language: String
        let qualityRank: Int
        let isNovelty: Bool
    }

    nonisolated static func qualityRank(for quality: AVSpeechSynthesisVoiceQuality) -> Int {
        switch quality {
        case .premium: return 3
        case .enhanced: return 2
        default: return 1
        }
    }

    nonisolated static func isLegacyVoiceIdentifier(_ identifier: String) -> Bool {
        let lowered = identifier.lowercased()
        return lowered.hasPrefix("com.apple.eloquence.")
            || lowered.hasPrefix("com.apple.speech.synthesis.voice.")
    }

    nonisolated static func isSuperCompactVoiceIdentifier(_ identifier: String) -> Bool {
        identifier.lowercased().hasPrefix("com.apple.voice.super-compact.")
    }

    nonisolated static func availableVoices() -> [AISpeechVoiceOption] {
        var deduplicated: [String: AVSpeechSynthesisVoice] = [:]
        for voice in AVSpeechSynthesisVoice.speechVoices() {
            guard !voice.name.isEmpty,
                  !voice.voiceTraits.contains(.isNoveltyVoice),
                  !isLegacyVoiceIdentifier(voice.identifier)
            else {
                continue
            }

            let rank = qualityRank(for: voice.quality)
            let dedupKey = "\(voice.name.lowercased())|\(voice.language.lowercased())|\(rank)"
            if let existing = deduplicated[dedupKey] {
                if isSuperCompactVoiceIdentifier(existing.identifier)
                    && !isSuperCompactVoiceIdentifier(voice.identifier) {
                    deduplicated[dedupKey] = voice
                }
            } else {
                deduplicated[dedupKey] = voice
            }
        }

        return deduplicated.values
            .map { voice in
                AISpeechVoiceOption(
                    identifier: voice.identifier,
                    name: voice.name,
                    language: voice.language,
                    qualityRank: qualityRank(for: voice.quality)
                )
            }
            .sorted { lhs, rhs in
                if lhs.name.localizedCaseInsensitiveCompare(rhs.name) != .orderedSame {
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
                if lhs.qualityRank != rhs.qualityRank {
                    return lhs.qualityRank > rhs.qualityRank
                }
                return lhs.language.localizedCaseInsensitiveCompare(rhs.language) == .orderedAscending
            }
    }

    nonisolated static func detectedLanguageCode(for text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let dominant = recognizer.dominantLanguage, dominant != .undetermined else {
            return nil
        }
        return dominant.rawValue
    }

    nonisolated static func bestVoiceCandidate(
        from candidates: [VoiceCandidate],
        targetLangCode: String,
        currentRegion: String?,
        systemDefaultIdentifier: String?
    ) -> VoiceCandidate? {
        let normalizedTarget = targetLangCode.replacingOccurrences(of: "_", with: "-").lowercased()
        let baseLang = String(normalizedTarget.split(separator: "-").first ?? Substring(normalizedTarget))
        let normalizedRegion = currentRegion?.lowercased()

        let languageMatching = candidates.filter { candidate in
            let voiceLang = candidate.language.replacingOccurrences(of: "_", with: "-").lowercased()
            let voiceBase = String(voiceLang.split(separator: "-").first ?? Substring(voiceLang))
            return voiceLang == normalizedTarget || voiceBase == baseLang
        }

        let nonNovelty = languageMatching.filter { !$0.isNovelty }
        let pool = nonNovelty.isEmpty ? languageMatching : nonNovelty

        return pool.max { lhs, rhs in
            if lhs.qualityRank != rhs.qualityRank {
                return lhs.qualityRank < rhs.qualityRank
            }

            let lhsModern = !isLegacyVoiceIdentifier(lhs.identifier)
            let rhsModern = !isLegacyVoiceIdentifier(rhs.identifier)
            if lhsModern != rhsModern {
                return !lhsModern && rhsModern
            }

            let lhsMatchesRegion = normalizedRegion != nil
                && lhs.language.lowercased().hasSuffix("-\(normalizedRegion!)")
            let rhsMatchesRegion = normalizedRegion != nil
                && rhs.language.lowercased().hasSuffix("-\(normalizedRegion!)")
            if lhsMatchesRegion != rhsMatchesRegion {
                return !lhsMatchesRegion && rhsMatchesRegion
            }

            if let systemDefaultIdentifier {
                let lhsIsDefault = lhs.identifier == systemDefaultIdentifier
                let rhsIsDefault = rhs.identifier == systemDefaultIdentifier
                if lhsIsDefault != rhsIsDefault {
                    return !lhsIsDefault && rhsIsDefault
                }
            }

            // Prefer en-US over other regions when no system region match applies
            let lhsIsUS = lhs.language.lowercased() == "en-us"
            let rhsIsUS = rhs.language.lowercased() == "en-us"
            if lhsIsUS != rhsIsUS {
                return !lhsIsUS && rhsIsUS
            }

            let lhsNonSuperCompact = !isSuperCompactVoiceIdentifier(lhs.identifier)
            let rhsNonSuperCompact = !isSuperCompactVoiceIdentifier(rhs.identifier)
            if lhsNonSuperCompact != rhsNonSuperCompact {
                return !lhsNonSuperCompact && rhsNonSuperCompact
            }

            return lhs.name > rhs.name
        }
    }

    nonisolated static func selectVoice(
        for text: String,
        preferredVoiceIdentifier: String
    ) -> AVSpeechSynthesisVoice? {
        if !preferredVoiceIdentifier.isEmpty,
           let explicit = AVSpeechSynthesisVoice(identifier: preferredVoiceIdentifier) {
            return explicit
        }

        let targetLangCode = detectedLanguageCode(for: text)
            ?? Locale.current.language.languageCode?.identifier
            ?? "en"

        let voices = AVSpeechSynthesisVoice.speechVoices()
        let candidates = voices.map { voice in
            VoiceCandidate(
                identifier: voice.identifier,
                name: voice.name,
                language: voice.language,
                qualityRank: qualityRank(for: voice.quality),
                isNovelty: voice.voiceTraits.contains(.isNoveltyVoice)
            )
        }
        let systemDefaultIdentifier = AVSpeechSynthesisVoice(language: targetLangCode)?.identifier

        if let best = bestVoiceCandidate(
            from: candidates,
            targetLangCode: targetLangCode,
            currentRegion: Locale.current.region?.identifier,
            systemDefaultIdentifier: systemDefaultIdentifier
        ), let resolved = voices.first(where: { $0.identifier == best.identifier }) {
            return resolved
        }

        return AVSpeechSynthesisVoice(language: targetLangCode)
            ?? AVSpeechSynthesisVoice(language: Locale.current.identifier)
    }
}
