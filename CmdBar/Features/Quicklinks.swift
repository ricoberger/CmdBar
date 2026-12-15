import AppKit
import Foundation

nonisolated struct Quicklink: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var title: String
    var target: String
    var alias: String
    var symbolName: String?
    var isFallback: Bool
    var hotkey: HotkeyCombo?

    init(
        id: UUID = UUID(),
        title: String,
        target: String,
        alias: String = "",
        symbolName: String? = nil,
        isFallback: Bool = false,
        hotkey: HotkeyCombo? = nil
    ) {
        self.id = id
        self.title = title
        self.target = target
        self.alias = Quicklinks.normalizeAlias(alias)
        let trimmedSymbol = symbolName?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.symbolName = (trimmedSymbol?.isEmpty == false) ? trimmedSymbol : nil
        self.isFallback = isFallback
        self.hotkey = hotkey
    }

    var normalizedAlias: String {
        Quicklinks.normalizeAlias(alias)
    }

    var placeholderName: String? {
        Quicklinks.placeholderName(in: target)
    }

    var isParameterized: Bool {
        placeholderName != nil
    }

    var effectiveIsFallback: Bool {
        isParameterized && isFallback
    }

    var isLocalPath: Bool {
        Quicklinks.isLocalPathTarget(target)
    }

    var resolvedSymbolName: String {
        if let custom = symbolName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        if isLocalPath {
            if !isParameterized {
                let path = Quicklinks.expandedLocalPath(from: target)
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: path, isDirectory: &isDir) {
                    return isDir.boolValue ? "folder" : "doc"
                }
            }
            return "folder"
        }
        let lower = target.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return "globe"
        }
        return "link"
    }

    var displayTitle: String {
        "Quicklink: \(title)"
    }

    var displaySubtitle: String {
        let trimmedTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
        if !normalizedAlias.isEmpty {
            return "\(normalizedAlias) · \(trimmedTarget)"
        }
        return trimmedTarget
    }
}

nonisolated struct QuicklinkPreset: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let target: String
    let alias: String
    let isFallback: Bool

    func makeQuicklink() -> Quicklink {
        Quicklink(
            title: title,
            target: target,
            alias: alias,
            symbolName: nil,
            isFallback: isFallback,
            hotkey: nil
        )
    }
}

nonisolated struct QuicklinkResolution: Identifiable, Hashable, Sendable {
    let quicklink: Quicklink
    let argument: String?
    let url: URL
    let isLocalFile: Bool

    var id: String { "\(quicklink.id.uuidString)-\(url.absoluteString)" }

    var displayTarget: String {
        if isLocalFile {
            return (url.path as NSString).abbreviatingWithTildeInPath
        }
        return url.absoluteString
    }

    var copyValue: String {
        if isLocalFile {
            return url.path
        }
        return url.absoluteString
    }
}

enum Quicklinks {
    private nonisolated static let blockedSchemes: Set<String> = [
        "javascript",
        "data",
        "vbscript",
    ]

    private nonisolated static let queryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&+=#?/")
        return set
    }()

    private nonisolated static let pathSegmentAllowed: CharacterSet = {
        var set = CharacterSet.urlPathAllowed
        set.remove(charactersIn: "#?")
        return set
    }()

    nonisolated static let defaultGoogleID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    nonisolated static let defaultGitHubID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    nonisolated static let defaultQuicklinks: [Quicklink] = [
        Quicklink(
            id: defaultGoogleID,
            title: "Google",
            target: "https://www.google.com/search?q={query}",
            alias: "g",
            symbolName: nil,
            isFallback: true,
            hotkey: nil
        ),
        Quicklink(
            id: defaultGitHubID,
            title: "GitHub",
            target: "https://github.com/search?q={query}",
            alias: "gh",
            symbolName: nil,
            isFallback: true,
            hotkey: nil
        ),
    ]

    nonisolated static let presets: [QuicklinkPreset] = [
        QuicklinkPreset(id: "google", title: "Google", target: "https://www.google.com/search?q={query}", alias: "g", isFallback: true),
        QuicklinkPreset(id: "duckduckgo", title: "DuckDuckGo", target: "https://duckduckgo.com/?q={query}", alias: "ddg", isFallback: true),
        QuicklinkPreset(id: "kagi", title: "Kagi", target: "https://kagi.com/search?q={query}", alias: "kagi", isFallback: true),
        QuicklinkPreset(id: "bing", title: "Bing", target: "https://www.bing.com/search?q={query}", alias: "bing", isFallback: true),
        QuicklinkPreset(id: "ecosia", title: "Ecosia", target: "https://www.ecosia.org/search?q={query}", alias: "eco", isFallback: true),
        QuicklinkPreset(id: "github", title: "GitHub", target: "https://github.com/search?q={query}", alias: "gh", isFallback: true),
        QuicklinkPreset(id: "youtube", title: "YouTube", target: "https://www.youtube.com/results?search_query={query}", alias: "yt", isFallback: false),
        QuicklinkPreset(id: "wikipedia", title: "Wikipedia", target: "https://en.wikipedia.org/wiki/Special:Search?search={query}", alias: "wiki", isFallback: false),
        QuicklinkPreset(id: "mdn", title: "MDN Web Docs", target: "https://developer.mozilla.org/en-US/search?q={query}", alias: "mdn", isFallback: false),
        QuicklinkPreset(id: "npm", title: "npm", target: "https://www.npmjs.com/search?q={query}", alias: "npm", isFallback: false),
    ]

    nonisolated static func normalizeAlias(_ raw: String) -> String {
        raw.components(separatedBy: .whitespacesAndNewlines).joined()
    }

    nonisolated static func placeholderName(in target: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"\{([A-Za-z0-9_-]+)\}"#) else {
            return nil
        }
        let range = NSRange(target.startIndex..<target.endIndex, in: target)
        guard let match = regex.firstMatch(in: target, range: range),
              match.numberOfRanges >= 2,
              let nameRange = Range(match.range(at: 1), in: target)
        else {
            return nil
        }
        return String(target[nameRange])
    }

    nonisolated static func isLocalPathTarget(_ target: String) -> Bool {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("/")
            || trimmed.hasPrefix("~")
            || trimmed.lowercased().hasPrefix("file://")
    }

    nonisolated static func expandedLocalPath(from target: String) -> String {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("file://") {
            if let url = URL(string: trimmed), url.isFileURL {
                return url.path
            }
            let stripped = String(trimmed.dropFirst("file://".count))
            return (stripped as NSString).expandingTildeInPath
        }
        return (trimmed as NSString).expandingTildeInPath
    }

    nonisolated static func isValidTarget(_ target: String) -> Bool {
        let probe = Quicklink(title: "Validation", target: target)
        let arg = probe.isParameterized ? "test" : nil
        return resolve(probe, argument: arg) != nil
    }

    nonisolated static func resolve(_ quicklink: Quicklink, argument: String? = nil) -> QuicklinkResolution? {
        let trimmedTarget = quicklink.target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTarget.isEmpty else { return nil }

        let placeholder = placeholderName(in: trimmedTarget)
        let trimmedArg = argument?.trimmingCharacters(in: .whitespacesAndNewlines)

        if placeholder != nil {
            guard let trimmedArg, !trimmedArg.isEmpty else { return nil }
        }

        if isLocalPathTarget(trimmedTarget) {
            let substituted: String
            if let placeholder, let trimmedArg {
                substituted = trimmedTarget.replacingOccurrences(of: "{\(placeholder)}", with: trimmedArg)
            } else {
                substituted = trimmedTarget
            }
            let expanded = expandedLocalPath(from: substituted)
            guard !expanded.isEmpty else { return nil }
            let fileURL = URL(fileURLWithPath: expanded)
            return QuicklinkResolution(
                quicklink: quicklink,
                argument: placeholder != nil ? trimmedArg : nil,
                url: fileURL,
                isLocalFile: true
            )
        }

        let resolvedString: String
        if let placeholder, let trimmedArg {
            guard let substituted = substituteURLTemplate(
                trimmedTarget,
                token: "{\(placeholder)}",
                value: trimmedArg
            ) else {
                return nil
            }
            resolvedString = substituted
        } else {
            resolvedString = trimmedTarget
        }

        guard let url = URL(string: resolvedString),
              let scheme = url.scheme?.lowercased(),
              !scheme.isEmpty,
              !blockedSchemes.contains(scheme)
        else {
            return nil
        }

        if scheme == "http" || scheme == "https" {
            guard let host = url.host, !host.isEmpty else { return nil }
        }

        return QuicklinkResolution(
            quicklink: quicklink,
            argument: placeholder != nil ? trimmedArg : nil,
            url: url,
            isLocalFile: false
        )
    }

    private nonisolated static func substituteURLTemplate(
        _ template: String,
        token: String,
        value: String
    ) -> String? {
        guard let queryEncoded = value.addingPercentEncoding(withAllowedCharacters: queryValueAllowed),
              let pathEncoded = value.addingPercentEncoding(withAllowedCharacters: pathSegmentAllowed)
        else {
            return nil
        }

        let queryStart = template.firstIndex(of: "?")
        let fragmentStart = template.firstIndex(of: "#")
        let boundary = [queryStart, fragmentStart].compactMap { $0 }.min()

        var result = ""
        var searchStart = template.startIndex
        while let matchRange = template.range(of: token, range: searchStart..<template.endIndex) {
            result.append(contentsOf: template[searchStart..<matchRange.lowerBound])
            let isInQueryOrFragment: Bool
            if let boundary {
                isInQueryOrFragment = matchRange.lowerBound >= boundary
            } else {
                isInQueryOrFragment = false
            }
            result.append(isInQueryOrFragment ? queryEncoded : pathEncoded)
            searchStart = matchRange.upperBound
        }
        result.append(contentsOf: template[searchStart..<template.endIndex])
        return result
    }

    nonisolated static func matchInlineAlias(
        query: String,
        in quicklinks: [Quicklink]
    ) -> [QuicklinkResolution] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let spaceIdx = trimmed.firstIndex(where: { $0.isWhitespace }) else {
            return []
        }

        let prefix = String(trimmed[..<spaceIdx])
        let arg = trimmed[spaceIdx...].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prefix.isEmpty, !arg.isEmpty else { return [] }

        return quicklinks.compactMap { link in
            guard link.isParameterized,
                  !link.normalizedAlias.isEmpty,
                  link.normalizedAlias.caseInsensitiveCompare(prefix) == .orderedSame
            else {
                return nil
            }
            return resolve(link, argument: arg)
        }
    }

    static func open(_ resolution: QuicklinkResolution) {
        NSWorkspace.shared.open(resolution.url)
    }

    static func revealInFinder(_ resolution: QuicklinkResolution) {
        NSWorkspace.shared.activateFileViewerSelecting([resolution.url])
    }
}
