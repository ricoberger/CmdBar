import CoreGraphics
import Foundation
import Testing
@testable import CmdBar

struct CmdBarTests {
    // MARK: - FuzzyMatcher

    @Test func fuzzyMatcherPrioritizesExactAndPrefixOverSubsequence() {
        let exact = FuzzyMatcher.score(query: "Safari", candidate: "Safari")
        let prefix = FuzzyMatcher.score(query: "Saf", candidate: "Safari")
        let subseq = FuzzyMatcher.score(query: "sfr", candidate: "Safari")
        let miss = FuzzyMatcher.score(query: "xyz", candidate: "Safari")

        #expect(exact != nil)
        #expect(prefix != nil)
        #expect(subseq != nil)
        #expect(miss == nil)
        #expect(exact! > prefix!)
        #expect(prefix! > subseq!)
    }

    @Test func fuzzyMatcherMatchesKeywords() {
        let score = FuzzyMatcher.bestScore(
            query: "tile",
            primary: "Window: Left Half",
            keywords: ["left", "half", "tile", "snap"]
        )
        #expect(score != nil)
    }

    // MARK: - RandomStringGenerator

    @Test func randomStringGeneratorRespectsLengthAndCharacterSet() {
        var opts = RandomStringOptions()
        opts.length = 32
        opts.includeLowercase = false
        opts.includeUppercase = false
        opts.includeDigits = true
        opts.includeSymbols = false

        let value = RandomStringGenerator.generate(options: opts)
        #expect(value.count == 32)
        #expect(value.allSatisfy { $0.isNumber })
    }

    @Test func randomStringGeneratorExcludesAmbiguousCharacters() {
        var opts = RandomStringOptions()
        opts.length = 128
        opts.includeLowercase = true
        opts.includeUppercase = true
        opts.includeDigits = true
        opts.includeSymbols = false
        opts.excludeAmbiguous = true

        let value = RandomStringGenerator.generate(options: opts)
        let ambiguous: Set<Character> = ["0", "O", "o", "1", "l", "I", "|"]
        #expect(value.count == 128)
        #expect(value.allSatisfy { !ambiguous.contains($0) })
    }

    @Test func randomStringGeneratorParsesInlineCommands() {
        let defaults = RandomStringOptions()

        let rand32 = RandomStringGenerator.preview(forQuery: "rand 32", defaults: defaults)
        #expect(rand32?.value.count == 32)

        let uuid = RandomStringGenerator.preview(forQuery: "uuid", defaults: defaults)
        #expect(uuid?.value.count == 36)
        #expect(UUID(uuidString: uuid?.value ?? "") != nil)

        let hex16 = RandomStringGenerator.preview(forQuery: "hex 16", defaults: defaults)
        #expect(hex16?.value.count == 16)
        #expect(hex16?.value.allSatisfy { "0123456789abcdef".contains($0) } == true)

        let pin6 = RandomStringGenerator.preview(forQuery: "pin 6", defaults: defaults)
        #expect(pin6?.value.count == 6)
        #expect(pin6?.value.allSatisfy { $0.isNumber } == true)

        let nonCommand = RandomStringGenerator.preview(forQuery: "Safari", defaults: defaults)
        #expect(nonCommand == nil)
    }

    // MARK: - ClipboardStore

    @Test @MainActor func clipboardStorePersistsDeduplicatesDeletesAndPrunes30Days() {
        let tempPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-test-\(UUID().uuidString).sqlite")
            .path
        defer { try? FileManager.default.removeItem(atPath: tempPath) }

        let now = Date()
        let oldDate = now.addingTimeInterval(-31 * 86_400)
        let recentDate = now.addingTimeInterval(-5 * 86_400)

        let store = ClipboardStore(databasePath: tempPath, retentionDays: 30)
        store.addText("expired entry", sourceApp: "Notes", timestamp: oldDate, retentionDays: 30)
        store.addText("hello world", sourceApp: "Safari", timestamp: recentDate, retentionDays: 30)
        store.addFiles(["/tmp/a.txt", "/tmp/b.txt"], sourceApp: "Finder", timestamp: now, retentionDays: 30)

        // Adding duplicate text should deduplicate and bump to top
        let later = now.addingTimeInterval(60)
        store.addText("hello world", sourceApp: "Terminal", timestamp: later, retentionDays: 30)

        #expect(store.entries.count == 2)
        #expect(store.entries[0].content == "hello world")
        #expect(store.entries[0].sourceApp == "Terminal")
        #expect(store.entries[1].kind == .files)
        #expect(store.entries[1].filePaths == ["/tmp/a.txt", "/tmp/b.txt"])

        // Verify persistence by re-opening the same SQLite database
        let reopened = ClipboardStore(databasePath: tempPath, retentionDays: 30)
        #expect(reopened.entries.count == 2)

        // Manual delete
        let idToDelete = reopened.entries[0].id
        reopened.delete(id: idToDelete)
        #expect(reopened.entries.count == 1)
        #expect(reopened.entries[0].kind == .files)

        // Clear all
        reopened.clearAll()
        #expect(reopened.entries.isEmpty)
    }

    // MARK: - WindowManager Geometry

    @Test func windowManagerCalculatesHalvesThirdsMaxAndCenter() {
        let visible = CGRect(x: 0, y: 25, width: 1500, height: 900)

        #expect(WindowManager.targetFrame(for: .leftHalf, in: visible) == CGRect(x: 0, y: 25, width: 750, height: 900))
        #expect(WindowManager.targetFrame(for: .rightHalf, in: visible) == CGRect(x: 750, y: 25, width: 750, height: 900))
        #expect(WindowManager.targetFrame(for: .topHalf, in: visible) == CGRect(x: 0, y: 25, width: 1500, height: 450))
        #expect(WindowManager.targetFrame(for: .bottomHalf, in: visible) == CGRect(x: 0, y: 475, width: 1500, height: 450))

        #expect(WindowManager.targetFrame(for: .leftThird, in: visible) == CGRect(x: 0, y: 25, width: 500, height: 900))
        #expect(WindowManager.targetFrame(for: .centerThird, in: visible) == CGRect(x: 500, y: 25, width: 500, height: 900))
        #expect(WindowManager.targetFrame(for: .rightThird, in: visible) == CGRect(x: 1000, y: 25, width: 500, height: 900))

        #expect(WindowManager.targetFrame(for: .topThird, in: visible) == CGRect(x: 0, y: 25, width: 1500, height: 300))
        #expect(WindowManager.targetFrame(for: .middleThird, in: visible) == CGRect(x: 0, y: 325, width: 1500, height: 300))
        #expect(WindowManager.targetFrame(for: .bottomThird, in: visible) == CGRect(x: 0, y: 625, width: 1500, height: 300))

        #expect(WindowManager.targetFrame(for: .maximize, in: visible) == visible)

        let centered = WindowManager.targetFrame(for: .center, in: visible, currentSize: CGSize(width: 600, height: 400))
        #expect(centered == CGRect(x: 450, y: 275, width: 600, height: 400))
    }

    @Test func windowManagerConvertsCocoaToQuartzRect() {
        // Primary screen height 1000, menu bar 25 at top, dock 75 at bottom -> Cocoa visibleFrame y=75, h=900
        let cocoaVisible = CGRect(x: 0, y: 75, width: 1440, height: 900)
        let quartz = WindowManager.cocoaToQuartzRect(cocoaVisible, primaryScreenHeight: 1000)
        #expect(quartz == CGRect(x: 0, y: 25, width: 1440, height: 900))
    }

    // MARK: - Navigation

    @Test @MainActor func navigationShowsRootCommandsAndExcludesClipboardFromRootSearch() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let appLauncher = AppLauncher()
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        clipboardStore.addText("secret-clip-token-xyz", sourceApp: "Notes", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)

        let vm = LauncherViewModel(
            settings: settings,
            appLauncher: appLauncher,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root overview shows exactly the 5 root commands
        #expect(vm.activeRootCommand == nil)
        #expect(vm.results.count == 5)
        #expect(vm.results.map(\.title) == [
            "Apps",
            "Random String",
            "Clipboard History",
            "Window Manager",
            "Settings",
        ])

        // Root search excludes clipboard entries and open windows
        vm.query = "secret-clip-token-xyz"
        #expect(vm.results.allSatisfy { $0.category != .clipboard && $0.category != .openWindow })

        // Root search still finds window layouts and root commands
        vm.query = "left half"
        #expect(vm.results.contains { $0.category == .windowAction })

        // Entering Clipboard History scopes to clipboard entries
        vm.enterRootCommand(.clipboardHistory)
        #expect(vm.activeRootCommand == .clipboardHistory)
        #expect(vm.query.isEmpty)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].category == .clipboard)

        // Exiting returns to the 5 root commands
        vm.exitToRoot()
        #expect(vm.activeRootCommand == nil)
        #expect(vm.results.count == 5)
    }

    // MARK: - App Launcher Settings & Custom Search Paths

    @Test @MainActor func appLauncherUsesConfiguredSearchPathsAndDirectShortcutScope() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-apps-\(UUID().uuidString)", isDirectory: true)
        let dummyApp = tempDir.appendingPathComponent("TestUtility.app", isDirectory: true)
        try FileManager.default.createDirectory(at: dummyApp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.appSearchPaths = [tempDir.path]
        settings.appLauncherHotkey = HotkeyCombo(keyCode: 0, modifiers: 2048)

        // Verify persistence
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.appSearchPaths == [tempDir.path])
        #expect(reloaded.appLauncherHotkey == HotkeyCombo(keyCode: 0, modifiers: 2048))

        let launcher = AppLauncher(searchPaths: reloaded.appSearchPaths)
        #expect(launcher.apps.count == 1)
        #expect(launcher.apps[0].name == "TestUtility")

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            appLauncher: launcher,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.prepareForShow(previousApp: nil, initialRootCommand: .appLauncher)
        #expect(vm.activeRootCommand == .appLauncher)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].title == "TestUtility")
    }
}
