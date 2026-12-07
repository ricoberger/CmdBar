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

    private(set) var activeRootCommand: RootCommand?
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

    var searchPlaceholder: String {
        activeRootCommand?.searchPlaceholder ?? "Search commands, apps, or layouts…"
    }

    func prepareForShow(previousApp: NSRunningApplication?) {
        self.previousApp = previousApp
        self.activeRootCommand = nil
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

    func enterRootCommand(_ command: RootCommand) {
        if command == .settings {
            onDismiss?()
            onOpenSettings?()
            return
        }

        activeRootCommand = command
        statusMessage = nil
        cachedGeneratorQuery = nil
        cachedGeneratorPreview = nil

        if command == .windowManager {
            openWindows = WindowManager.listOpenWindows()
        } else if command == .clipboardHistory {
            clipboardStore.pruneExpired(retentionDays: settings.clipboardRetentionDays)
            clipboardStore.reloadEntries()
        }

        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func exitToRoot() {
        guard activeRootCommand != nil else { return }
        activeRootCommand = nil
        statusMessage = nil
        cachedGeneratorQuery = nil
        cachedGeneratorPreview = nil
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func moveSelection(delta: Int) {
        guard !results.isEmpty else {
            selectedIndex = 0
            return
        }
        selectedIndex = (selectedIndex + delta + results.count) % results.count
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
        case .rootCommand(let command):
            enterRootCommand(command)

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
            case .refreshApps:
                appLauncher.refresh()
                statusMessage = "Refreshed \(appLauncher.apps.count) apps"
                rebuildResults()
            case .clearClipboardHistory:
                clipboardStore.clearAll()
                statusMessage = "Clipboard history cleared"
                rebuildResults()
            }
        }
    }

    func rebuildResults() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if let activeRootCommand {
            results = buildScopedResults(for: activeRootCommand, query: trimmed)
        } else if trimmed.isEmpty {
            results = buildRootOverviewResults()
        } else {
            results = buildRootSearchResults(query: trimmed)
        }

        if selectedIndex >= results.count {
            selectedIndex = 0
        }
    }

    // MARK: - Root Overview & Global Search

    private func buildRootOverviewResults() -> [SearchResult] {
        RootCommand.allCases.enumerated().map { idx, command in
            SearchResult(
                id: "root-\(command.id)",
                title: command.title,
                subtitle: command.subtitle,
                category: .command,
                symbolName: command.symbolName,
                appIcon: nil,
                kind: .rootCommand(command),
                score: 10_000 - idx
            )
        }
    }

    /// Searches across root commands, apps, window layouts, random string commands, and built-in commands.
    /// Intentionally excludes individual clipboard history entries and open windows.
    private func buildRootSearchResults(query trimmed: String) -> [SearchResult] {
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

        // 2. Root commands
        for command in RootCommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: command.title, keywords: command.keywords) {
                scored.append(
                    SearchResult(
                        id: "root-\(command.id)",
                        title: command.title,
                        subtitle: command.subtitle,
                        category: .command,
                        symbolName: command.symbolName,
                        appIcon: nil,
                        kind: .rootCommand(command),
                        score: s + 500
                    )
                )
            }
        }

        // 3. Applications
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

        // 4. Window Layout Actions
        for action in WindowLayoutAction.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: action.title, keywords: action.keywords) {
                scored.append(
                    SearchResult(
                        id: "layout-\(action.id)",
                        title: action.title,
                        subtitle: action.subtitle,
                        category: .windowAction,
                        symbolName: action.symbolName,
                        appIcon: nil,
                        kind: .windowAction(action),
                        score: s + 150
                    )
                )
            }
        }

        // 5. Built-in Commands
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

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        return Array(scored.prefix(40))
    }

    // MARK: - Scoped Root Command Views

    private func buildScopedResults(for root: RootCommand, query trimmed: String) -> [SearchResult] {
        switch root {
        case .appLauncher:
            return buildAppLauncherResults(query: trimmed)
        case .randomString:
            return buildRandomStringResults(query: trimmed)
        case .clipboardHistory:
            return buildClipboardResults(query: trimmed)
        case .windowManager:
            return buildWindowManagerResults(query: trimmed)
        case .settings:
            return []
        }
    }

    private func buildAppLauncherResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return appLauncher.apps.enumerated().map { idx, app in
                SearchResult(
                    id: "app-\(app.id)",
                    title: app.name,
                    subtitle: app.url.path,
                    category: .app,
                    symbolName: nil,
                    appIcon: appLauncher.icon(for: app),
                    kind: .app(app),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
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
                        score: s
                    )
                )
            }
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        return scored
    }

    private func buildRandomStringResults(query trimmed: String) -> [SearchResult] {
        if !trimmed.isEmpty, let preview = currentGeneratorPreview(for: trimmed) {
            return [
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
            ]
        }

        let presets: [RandomStringPreview] = [
            RandomStringPreview(
                id: "preset-rand",
                value: RandomStringGenerator.generate(options: settings.randomStringOptions),
                label: "Random String (\(settings.randomStringOptions.length))",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            ),
            RandomStringPreview(
                id: "preset-uuid",
                value: RandomStringGenerator.generateUUID(),
                label: "UUID v4",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            ),
            RandomStringPreview(
                id: "preset-hex",
                value: RandomStringGenerator.generateHex(length: 32),
                label: "Random Hex (32)",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            ),
            RandomStringPreview(
                id: "preset-pin",
                value: RandomStringGenerator.generatePIN(length: 6),
                label: "Random PIN (6)",
                subtitle: "Press ↩ to paste/copy · ⌘R to regenerate"
            ),
        ]

        return presets.enumerated().compactMap { idx, preview in
            let score: Int
            if trimmed.isEmpty {
                score = 10_000 - idx
            } else if let s = FuzzyMatcher.bestScore(query: trimmed, primary: preview.label, keywords: [preview.value]) {
                score = s
            } else {
                return nil
            }
            return SearchResult(
                id: preview.id,
                title: preview.value,
                subtitle: "\(preview.label) · \(preview.subtitle)",
                category: .generator,
                symbolName: "key.fill",
                appIcon: nil,
                kind: .randomString(preview),
                score: score
            )
        }
    }

    private func buildClipboardResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return clipboardStore.entries.enumerated().map { idx, entry in
                SearchResult(
                    id: "clip-\(entry.id)",
                    title: entry.displayTitle,
                    subtitle: entry.displaySubtitle,
                    category: .clipboard,
                    symbolName: entry.kind == .files ? "doc.on.doc" : "clipboard",
                    appIcon: nil,
                    kind: .clipboard(entry),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for (idx, entry) in clipboardStore.entries.enumerated() {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: entry.content,
                keywords: entry.filePaths + [entry.sourceApp ?? ""]
            ) {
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
                        score: s + recencyBonus
                    )
                )
            }
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        return scored
    }

    private func buildWindowManagerResults(query trimmed: String) -> [SearchResult] {
        var items: [SearchResult] = []

        if trimmed.isEmpty {
            for (idx, win) in openWindows.enumerated() {
                items.append(
                    SearchResult(
                        id: win.id,
                        title: win.title,
                        subtitle: "Switch to \(win.appName)",
                        category: .openWindow,
                        symbolName: "macwindow",
                        appIcon: win.appIcon,
                        kind: .openWindow(win),
                        score: 10_000 - idx
                    )
                )
            }
            for (idx, action) in WindowLayoutAction.allCases.enumerated() {
                items.append(
                    SearchResult(
                        id: "layout-\(action.id)",
                        title: action.title,
                        subtitle: action.subtitle,
                        category: .windowAction,
                        symbolName: action.symbolName,
                        appIcon: nil,
                        kind: .windowAction(action),
                        score: 5_000 - idx
                    )
                )
            }
            return items
        }

        for win in openWindows {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: win.title,
                keywords: [win.appName, "window", "switch"]
            ) {
                items.append(
                    SearchResult(
                        id: win.id,
                        title: win.title,
                        subtitle: "Switch to \(win.appName)",
                        category: .openWindow,
                        symbolName: "macwindow",
                        appIcon: win.appIcon,
                        kind: .openWindow(win),
                        score: s + 200
                    )
                )
            }
        }

        for action in WindowLayoutAction.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: action.title, keywords: action.keywords) {
                items.append(
                    SearchResult(
                        id: "layout-\(action.id)",
                        title: action.title,
                        subtitle: action.subtitle,
                        category: .windowAction,
                        symbolName: action.symbolName,
                        appIcon: nil,
                        kind: .windowAction(action),
                        score: s
                    )
                )
            }
        }

        items.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        return items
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
}
