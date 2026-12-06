import AppKit
import Foundation
import Observation

@Observable
final class LauncherViewModel {
    var query: String = "" {
        didSet {
            if query != oldValue {
                cachedGeneratorQuery = nil
                cachedGeneratorPreview = nil
                rebuildResults()
            }
        }
    }

    private(set) var results: [SearchResult] = []
    var selectedIndex: Int = 0
    var statusMessage: String?

    let settings: SettingsStore
    let appLauncher: AppLauncher
    let clipboardStore: ClipboardStore
    let clipboardMonitor: ClipboardMonitor

    private(set) var previousApp: NSRunningApplication?
    private var openWindows: [OpenWindowItem] = []

    private var cachedGeneratorQuery: String?
    private var cachedGeneratorPreview: RandomStringPreview?

    var onDismiss: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onQuit: (() -> Void)?

    init(
        settings: SettingsStore,
        appLauncher: AppLauncher,
        clipboardStore: ClipboardStore,
        clipboardMonitor: ClipboardMonitor
    ) {
        self.settings = settings
        self.appLauncher = appLauncher
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        rebuildResults()
    }

    var selectedResult: SearchResult? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    func prepareForShow(previousApp: NSRunningApplication?) {
        self.previousApp = previousApp
        self.query = ""
        self.selectedIndex = 0
        self.statusMessage = nil
        self.cachedGeneratorQuery = nil
        self.cachedGeneratorPreview = nil
        self.openWindows = WindowManager.listOpenWindows()
        self.clipboardStore.pruneExpired(retentionDays: settings.clipboardRetentionDays)
        self.clipboardStore.reloadEntries()
        rebuildResults()
    }

    func moveSelection(delta: Int) {
        guard !results.isEmpty else {
            selectedIndex = 0
            return
        }
        let next = (selectedIndex + delta + results.count) % results.count
        selectedIndex = next
    }

    func regenerateRandomString() {
        cachedGeneratorQuery = nil
        cachedGeneratorPreview = nil
        rebuildResults()
    }

    func deleteSelectedClipboardEntry() {
        guard let selected = selectedResult,
              case .clipboard(let entry) = selected.kind
        else { return }

        deleteClipboardEntry(entry)
    }

    func deleteClipboardEntry(_ entry: ClipboardEntry) {
        clipboardStore.delete(id: entry.id)
        let prevIndex = selectedIndex
        rebuildResults()
        if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
    }

    func executeSelected(copyOnly: Bool = false) {
        guard let selected = selectedResult else { return }
        execute(selected, copyOnly: copyOnly)
    }

    func execute(_ result: SearchResult, copyOnly: Bool = false) {
        switch result.kind {
        case .app(let app):
            onDismiss?()
            appLauncher.launch(app)

        case .windowAction(let action):
            onDismiss?()
            let target = previousApp
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                _ = WindowManager.applyLayout(action, to: target)
            }

        case .openWindow(let window):
            onDismiss?()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                WindowManager.focusWindow(window)
            }

        case .clipboard(let entry):
            clipboardMonitor.copyToPasteboard(entry: entry)
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .randomString(let preview):
            clipboardMonitor.copyToPasteboard(preview.value, trackInHistory: true)
            clipboardStore.addText(
                preview.value,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .command(let command):
            switch command {
            case .openSettings:
                onDismiss?()
                onOpenSettings?()
            case .refreshApps:
                appLauncher.refresh()
                statusMessage = "Refreshed \(appLauncher.apps.count) apps"
                rebuildResults()
            case .clearClipboardHistory:
                clipboardStore.clearAll()
                statusMessage = "Clipboard history cleared"
                rebuildResults()
            case .quitApp:
                onQuit?()
            }
        }
    }

    func rebuildResults() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            results = buildDefaultResults()
            selectedIndex = 0
            return
        }

        var scored: [SearchResult] = []

        // 1. Inline random string generator
        if let preview = currentGeneratorPreview(for: trimmed) {
            scored.append(
                SearchResult(
                    id: preview.id,
                    title: preview.value,
                    subtitle: "\(preview.label) · \(preview.subtitle)",
                    category: .generator,
                    symbolName: "key.fill",
                    appIcon: nil,
                    kind: .randomString(preview),
                    score: 20_000
                )
            )
        }

        // Check for category-focused prefixes like "clip ..." or "win ..."
        let lower = trimmed.lowercased()
        let clipboardFilterQuery: String? = {
            if lower == "clip" || lower == "clipboard" { return "" }
            if lower.hasPrefix("clip ") { return String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces) }
            if lower.hasPrefix("clipboard ") { return String(trimmed.dropFirst(10)).trimmingCharacters(in: .whitespaces) }
            return nil
        }()

        let windowFilterQuery: String? = {
            if lower == "win" || lower == "window" || lower == "windows" { return "" }
            if lower.hasPrefix("win ") { return String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces) }
            if lower.hasPrefix("window ") { return String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
            return nil
        }()

        // 2. Applications
        if clipboardFilterQuery == nil {
            for app in appLauncher.apps {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: app.name, keywords: [app.bundleIdentifier ?? ""]) {
                    scored.append(
                        SearchResult(
                            id: "app-\(app.id)",
                            title: app.name,
                            subtitle: app.url.path,
                            category: .app,
                            symbolName: nil,
                            appIcon: appLauncher.icon(for: app),
                            kind: .app(app),
                            score: s + 400
                        )
                    )
                }
            }
        }

        // 3. Open Windows (window search)
        if clipboardFilterQuery == nil {
            let effectiveQuery = windowFilterQuery ?? trimmed
            for win in openWindows {
                let s: Int?
                if effectiveQuery.isEmpty {
                    s = 6_500
                } else {
                    s = FuzzyMatcher.bestScore(
                        query: effectiveQuery,
                        primary: win.title,
                        keywords: [win.appName, "window", "switch"]
                    )
                }
                if let s {
                    scored.append(
                        SearchResult(
                            id: win.id,
                            title: win.title,
                            subtitle: "Switch to \(win.appName)",
                            category: .openWindow,
                            symbolName: "macwindow",
                            appIcon: win.appIcon,
                            kind: .openWindow(win),
                            score: s + (windowFilterQuery != nil ? 1_200 : 250)
                        )
                    )
                }
            }
        }

        // 4. Window Layout Actions
        if clipboardFilterQuery == nil {
            let effectiveQuery = windowFilterQuery ?? trimmed
            for action in WindowLayoutAction.allCases {
                let s: Int?
                if effectiveQuery.isEmpty {
                    s = 5_500
                } else {
                    s = FuzzyMatcher.bestScore(
                        query: effectiveQuery,
                        primary: action.title,
                        keywords: action.keywords
                    )
                }
                if let s {
                    scored.append(
                        SearchResult(
                            id: "layout-\(action.id)",
                            title: action.title,
                            subtitle: action.subtitle,
                            category: .windowAction,
                            symbolName: action.symbolName,
                            appIcon: nil,
                            kind: .windowAction(action),
                            score: s + (windowFilterQuery != nil ? 900 : 150)
                        )
                    )
                }
            }
        }

        // 5. Clipboard History
        let clipQuery = clipboardFilterQuery ?? trimmed
        for (idx, entry) in clipboardStore.entries.enumerated() {
            let s: Int?
            if let clipboardFilterQuery {
                if clipboardFilterQuery.isEmpty {
                    s = 9_000 - idx * 5
                } else {
                    s = FuzzyMatcher.bestScore(
                        query: clipboardFilterQuery,
                        primary: entry.content,
                        keywords: entry.filePaths + [entry.sourceApp ?? ""]
                    )
                }
            } else {
                s = FuzzyMatcher.bestScore(
                    query: clipQuery,
                    primary: entry.content,
                    keywords: entry.filePaths + [entry.sourceApp ?? "", "clipboard", "clip"]
                )
            }

            if let s {
                let recencyBonus = max(120 - idx * 4, 0)
                scored.append(
                    SearchResult(
                        id: "clip-\(entry.id)",
                        title: entry.displayTitle,
                        subtitle: entry.displaySubtitle,
                        category: .clipboard,
                        symbolName: entry.kind == .files ? "doc.on.doc" : "clipboard",
                        appIcon: nil,
                        kind: .clipboard(entry),
                        score: s + recencyBonus + (clipboardFilterQuery != nil ? 2_000 : 0)
                    )
                )
            }
        }

        // 6. Built-in Commands
        if clipboardFilterQuery == nil {
            for command in BuiltInCommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: command.title, keywords: command.keywords) {
                    scored.append(
                        SearchResult(
                            id: "cmd-\(command.id)",
                            title: command.title,
                            subtitle: command.subtitle,
                            category: .command,
                            symbolName: command.symbolName,
                            appIcon: nil,
                            kind: .command(command),
                            score: s
                        )
                    )
                }
            }
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        results = Array(scored.prefix(40))
        if selectedIndex >= results.count {
            selectedIndex = 0
        }
    }

    private func currentGeneratorPreview(for query: String) -> RandomStringPreview? {
        if cachedGeneratorQuery == query, let cached = cachedGeneratorPreview {
            return cached
        }
        let preview = RandomStringGenerator.preview(forQuery: query, defaults: settings.randomStringOptions)
        cachedGeneratorQuery = query
        cachedGeneratorPreview = preview
        return preview
    }

    private func buildDefaultResults() -> [SearchResult] {
        var items: [SearchResult] = []

        // Quick random string suggestion
        let quickPreview = RandomStringPreview(
            id: "quick-rand",
            value: RandomStringGenerator.generate(options: settings.randomStringOptions),
            label: "Random String (\(settings.randomStringOptions.length))",
            subtitle: "Type `rand 32`, `uuid`, `hex`, or `pin` · ⌘R to regenerate"
        )
        items.append(
            SearchResult(
                id: quickPreview.id,
                title: quickPreview.value,
                subtitle: "\(quickPreview.label) · \(quickPreview.subtitle)",
                category: .generator,
                symbolName: "key.fill",
                appIcon: nil,
                kind: .randomString(quickPreview),
                score: 1000
            )
        )

        // Recent clipboard entries (up to 5)
        for entry in clipboardStore.entries.prefix(5) {
            items.append(
                SearchResult(
                    id: "clip-\(entry.id)",
                    title: entry.displayTitle,
                    subtitle: entry.displaySubtitle,
                    category: .clipboard,
                    symbolName: entry.kind == .files ? "doc.on.doc" : "clipboard",
                    appIcon: nil,
                    kind: .clipboard(entry),
                    score: 900
                )
            )
        }

        // Open windows (up to 4)
        for win in openWindows.prefix(4) {
            items.append(
                SearchResult(
                    id: win.id,
                    title: win.title,
                    subtitle: "Switch to \(win.appName)",
                    category: .openWindow,
                    symbolName: "macwindow",
                    appIcon: win.appIcon,
                    kind: .openWindow(win),
                    score: 800
                )
            )
        }

        // Common window layouts
        let quickLayouts: [WindowLayoutAction] = [.leftHalf, .rightHalf, .maximize, .center]
        for action in quickLayouts {
            items.append(
                SearchResult(
                    id: "layout-\(action.id)",
                    title: action.title,
                    subtitle: action.subtitle,
                    category: .windowAction,
                    symbolName: action.symbolName,
                    appIcon: nil,
                    kind: .windowAction(action),
                    score: 700
                )
            )
        }

        return items
    }
}
