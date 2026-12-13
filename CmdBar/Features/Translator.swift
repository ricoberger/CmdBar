import AppKit
import ApplicationServices
import Foundation
import NaturalLanguage
import Observation
import Translation

nonisolated struct TranslatorLanguage: Identifiable, Hashable, Codable, Sendable {
    let identifier: String

    var id: String { identifier }

    var localeLanguage: Locale.Language {
        Locale.Language(identifier: identifier)
    }

    var displayName: String {
        let current = Locale.current
        if let localized = current.localizedString(forIdentifier: identifier), !localized.isEmpty {
            return localized.prefix(1).uppercased() + localized.dropFirst()
        }
        return identifier
    }

    var shortCode: String {
        let lang = localeLanguage
        if lang.languageCode?.identifier == "zh", let script = lang.script?.identifier {
            return "zh-\(script)"
        }
        return lang.languageCode?.identifier ?? identifier
    }

    init(identifier: String) {
        let normalized = Locale.Language(identifier: identifier).minimalIdentifier
        self.identifier = normalized.isEmpty ? identifier : normalized
    }

    init(language: Locale.Language) {
        let normalized = language.minimalIdentifier
        self.identifier = normalized.isEmpty ? language.maximalIdentifier : normalized
    }

    static func isSameLanguage(_ lhs: TranslatorLanguage, _ rhs: TranslatorLanguage) -> Bool {
        isSameLanguage(lhs.localeLanguage, rhs.localeLanguage)
    }

    static func isSameLanguage(_ lhs: Locale.Language, _ rhs: Locale.Language) -> Bool {
        guard let lhsCode = lhs.languageCode?.identifier,
              let rhsCode = rhs.languageCode?.identifier
        else {
            return lhs.minimalIdentifier == rhs.minimalIdentifier
        }
        guard lhsCode == rhsCode else { return false }
        if lhsCode == "zh", let lhsScript = lhs.script, let rhsScript = rhs.script {
            return lhsScript == rhsScript
        }
        return true
    }

    static let english = TranslatorLanguage(identifier: "en")
    static let german = TranslatorLanguage(identifier: "de")

    /// Common Apple Translation languages used as a default list before async availability loads.
    static let fallbackList: [TranslatorLanguage] = [
        "ar", "zh-Hans", "zh-Hant", "nl", "en", "fr", "de", "hi",
        "id", "it", "ja", "ko", "pl", "pt-BR", "ru", "es", "th",
        "tr", "uk", "vi"
    ].map { TranslatorLanguage(identifier: $0) }
        .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
}

nonisolated enum LanguagePackStatus: Equatable, Sendable {
    case installed
    case notInstalled
    case unsupported
}

nonisolated struct LanguagePackInfo: Identifiable, Equatable, Sendable {
    let language: TranslatorLanguage
    let status: LanguagePackStatus

    var id: String { language.id }
}

nonisolated enum ResolvedLanguagePair: Equatable, Sendable {
    case ready(source: TranslatorLanguage, target: TranslatorLanguage, didFlipToFallback: Bool)
    case sameLanguage(TranslatorLanguage)
    case undetected
}

nonisolated enum TranslatorError: LocalizedError, Equatable, Sendable {
    case notInstalled(source: TranslatorLanguage, target: TranslatorLanguage)
    case unsupportedPair(source: TranslatorLanguage, target: TranslatorLanguage)
    case sameLanguage
    case unableToDetect

    var errorDescription: String? {
        switch self {
        case .notInstalled(let source, let target):
            return "Language pack for \(source.displayName) → \(target.displayName) is not installed."
        case .unsupportedPair(let source, let target):
            return "\(source.displayName) → \(target.displayName) is not supported."
        case .sameLanguage:
            return "Source and target languages are the same."
        case .unableToDetect:
            return "Unable to detect source language."
        }
    }
}

@Observable
final class TranslatorManager {
    private(set) var supportedLanguages: [TranslatorLanguage] = TranslatorLanguage.fallbackList
    private(set) var installedLanguages: [TranslatorLanguage] = []
    private(set) var languagePacks: [LanguagePackInfo] = []
    private(set) var isRefreshingLanguages: Bool = false

    private let availability = LanguageAvailability()

    /// Resolves the effective (source, target) pair given user selections, auto-detection,
    /// and bilingual fallback preferences.
    nonisolated static func resolveLanguagePair(
        selectedSource: TranslatorLanguage?,
        selectedTarget: TranslatorLanguage,
        detectedSource: TranslatorLanguage?,
        defaultTarget: TranslatorLanguage,
        fallbackTarget: TranslatorLanguage
    ) -> ResolvedLanguagePair {
        if let explicitSource = selectedSource {
            if TranslatorLanguage.isSameLanguage(explicitSource, selectedTarget) {
                return .sameLanguage(explicitSource)
            }
            return .ready(source: explicitSource, target: selectedTarget, didFlipToFallback: false)
        }

        guard let detected = detectedSource else {
            return .undetected
        }

        if TranslatorLanguage.isSameLanguage(detected, selectedTarget) {
            if !TranslatorLanguage.isSameLanguage(detected, defaultTarget) {
                return .ready(source: detected, target: defaultTarget, didFlipToFallback: true)
            }
            if !TranslatorLanguage.isSameLanguage(detected, fallbackTarget) {
                return .ready(source: detected, target: fallbackTarget, didFlipToFallback: true)
            }
            return .sameLanguage(detected)
        }

        return .ready(source: detected, target: selectedTarget, didFlipToFallback: false)
    }

    /// Detects the dominant language of `text` using NaturalLanguage and maps it to a supported language.
    nonisolated static func detectLanguage(
        for text: String,
        among supported: [TranslatorLanguage]
    ) -> TranslatorLanguage? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(trimmed)

        let candidateCode: String?
        if let dominant = recognizer.dominantLanguage, dominant != .undetermined {
            candidateCode = dominant.rawValue
        } else {
            let best = recognizer.languageHypotheses(withMaximum: 1).first
            candidateCode = (best?.key != .undetermined) ? best?.key.rawValue : nil
        }

        guard let rawCode = candidateCode else { return nil }
        let detected = TranslatorLanguage(identifier: rawCode)

        if let exact = supported.first(where: { $0.identifier == detected.identifier }) {
            return exact
        }
        if let sameBase = supported.first(where: { TranslatorLanguage.isSameLanguage($0, detected) }) {
            return sameBase
        }
        return detected
    }

    /// Computes the ordered target languages to cycle through with Tab / Shift+Tab.
    nonisolated static func cycleTargets(
        quickSwitch: [TranslatorLanguage],
        defaultTarget: TranslatorLanguage,
        fallbackTarget: TranslatorLanguage
    ) -> [TranslatorLanguage] {
        var result: [TranslatorLanguage] = []
        for lang in quickSwitch {
            if !result.contains(where: { $0.identifier == lang.identifier }) {
                result.append(lang)
            }
        }
        if result.count >= 2 {
            return result
        }
        if !result.contains(where: { TranslatorLanguage.isSameLanguage($0, defaultTarget) }) {
            result.append(defaultTarget)
        }
        if !result.contains(where: { TranslatorLanguage.isSameLanguage($0, fallbackTarget) }) {
            result.append(fallbackTarget)
        }
        return result
    }

    /// Refreshes supported and installed language packs from Apple's Translation framework.
    func refreshLanguages(
        referenceTarget: TranslatorLanguage,
        fallbackTarget: TranslatorLanguage
    ) async {
        isRefreshingLanguages = true
        defer { isRefreshingLanguages = false }

        let rawSupported = await availability.supportedLanguages
        var seen = Set<String>()
        var deduplicated: [TranslatorLanguage] = []
        for lang in rawSupported {
            let item = TranslatorLanguage(language: lang)
            if seen.insert(item.identifier).inserted {
                deduplicated.append(item)
            }
        }
        deduplicated.sort {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }

        if !deduplicated.isEmpty {
            supportedLanguages = deduplicated
        }

        var packs: [LanguagePackInfo] = []
        var installed: [TranslatorLanguage] = []

        for lang in supportedLanguages {
            let peer: TranslatorLanguage
            if TranslatorLanguage.isSameLanguage(lang, referenceTarget) {
                peer = TranslatorLanguage.isSameLanguage(lang, fallbackTarget)
                    ? (supportedLanguages.first(where: { !TranslatorLanguage.isSameLanguage($0, lang) }) ?? fallbackTarget)
                    : fallbackTarget
            } else {
                peer = referenceTarget
            }

            let status = await availability.status(from: lang.localeLanguage, to: peer.localeLanguage)
            let packStatus: LanguagePackStatus
            switch status {
            case .installed:
                packStatus = .installed
                installed.append(lang)
            case .supported:
                // Also check against system default target in case `peer` itself isn't installed yet.
                let fallbackCheck = await availability.status(from: lang.localeLanguage, to: nil)
                if fallbackCheck == .installed {
                    packStatus = .installed
                    installed.append(lang)
                } else {
                    packStatus = .notInstalled
                }
            case .unsupported:
                packStatus = .unsupported
            @unknown default:
                packStatus = .unsupported
            }

            if packStatus != .unsupported {
                packs.append(LanguagePackInfo(language: lang, status: packStatus))
            }
        }

        languagePacks = packs
        installedLanguages = installed
    }

    /// Translates `text` on-device using an already-installed Apple Translation language pair.
    func translate(
        text: String,
        from source: TranslatorLanguage,
        to target: TranslatorLanguage
    ) async throws -> String {
        if TranslatorLanguage.isSameLanguage(source, target) {
            throw TranslatorError.sameLanguage
        }

        let status = await availability.status(from: source.localeLanguage, to: target.localeLanguage)
        switch status {
        case .installed:
            break
        case .supported:
            throw TranslatorError.notInstalled(source: source, target: target)
        case .unsupported:
            throw TranslatorError.unsupportedPair(source: source, target: target)
        @unknown default:
            throw TranslatorError.unsupportedPair(source: source, target: target)
        }

        let session = TranslationSession(
            installedSource: source.localeLanguage,
            target: target.localeLanguage
        )
        do {
            let response = try await session.translate(text)
            return response.targetText
        } catch TranslationError.notInstalled {
            throw TranslatorError.notInstalled(source: source, target: target)
        }
    }

    /// Non-destructively reads the currently selected text from `app` (or the focused UI element)
    /// using Accessibility (`AXSelectedText`). Returns nil if Accessibility is not granted or nothing is selected.
    static func readSelectedText(from app: NSRunningApplication?) -> String? {
        guard AXIsProcessTrusted() else { return nil }

        let focusedElement: AXUIElement? = {
            if let pid = app?.processIdentifier {
                let appElement = AXUIElementCreateApplication(pid)
                var focused: CFTypeRef?
                if AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
                   let element = focused
                {
                    return (element as! AXUIElement)
                }
            }
            let systemWide = AXUIElementCreateSystemWide()
            var focused: CFTypeRef?
            if AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
               let element = focused
            {
                return (element as! AXUIElement)
            }
            return nil
        }()

        guard let element = focusedElement else { return nil }

        var selectedTextRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selectedTextRef)
        guard result == .success, let text = selectedTextRef as? String else {
            return nil
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(10_000))
    }

    static func openSystemTranslationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
