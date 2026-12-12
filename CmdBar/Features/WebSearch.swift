import AppKit
import Foundation

nonisolated enum WebSearchEngine: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case google
    case duckDuckGo
    case bing
    case yahoo
    case ecosia
    case kagi
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .google: return "Google"
        case .duckDuckGo: return "DuckDuckGo"
        case .bing: return "Bing"
        case .yahoo: return "Yahoo"
        case .ecosia: return "Ecosia"
        case .kagi: return "Kagi"
        case .custom: return "Custom"
        }
    }

    var defaultURLTemplate: String {
        switch self {
        case .google: return "https://www.google.com/search?q={query}"
        case .duckDuckGo: return "https://duckduckgo.com/?q={query}"
        case .bing: return "https://www.bing.com/search?q={query}"
        case .yahoo: return "https://search.yahoo.com/search?p={query}"
        case .ecosia: return "https://www.ecosia.org/search?q={query}"
        case .kagi: return "https://kagi.com/search?q={query}"
        case .custom: return "https://www.google.com/search?q={query}"
        }
    }
}

nonisolated struct WebSearchDraft: Identifiable, Hashable, Sendable {
    let query: String
    let engineName: String
    let url: URL

    var id: String { url.absoluteString }
}

enum WebSearch {
    private nonisolated static let queryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&+=#?")
        return set
    }()

    nonisolated static func searchURL(
        for query: String,
        engine: WebSearchEngine,
        customTemplate: String = ""
    ) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: queryValueAllowed)
        else {
            return nil
        }

        let template: String
        if engine == .custom {
            let trimmedCustom = customTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
            template = trimmedCustom.isEmpty ? WebSearchEngine.google.defaultURLTemplate : trimmedCustom
        } else {
            template = engine.defaultURLTemplate
        }

        let urlString: String
        if template.contains("{query}") {
            urlString = template.replacingOccurrences(of: "{query}", with: encoded)
        } else {
            urlString = template + encoded
        }

        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https"
        else {
            return nil
        }
        return url
    }

    nonisolated static func makeDraft(
        for query: String,
        engine: WebSearchEngine,
        customTemplate: String = ""
    ) -> WebSearchDraft? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = searchURL(for: trimmed, engine: engine, customTemplate: customTemplate) else {
            return nil
        }
        let engineName: String
        if engine == .custom {
            engineName = url.host ?? "Web"
        } else {
            engineName = engine.title
        }
        return WebSearchDraft(query: trimmed, engineName: engineName, url: url)
    }

    static func open(_ draft: WebSearchDraft) {
        NSWorkspace.shared.open(draft.url)
    }
}
