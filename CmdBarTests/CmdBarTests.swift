import AppKit
import AVFoundation
import CoreGraphics
import Foundation
import iTunesLibrary
import PDFKit
import SQLite3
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

    // MARK: - Generator

    @Test func generatorRespectsLengthAndCharacterSet() {
        var opts = GeneratorOptions()
        opts.stringLength = 32
        opts.includeLowercase = false
        opts.includeUppercase = false
        opts.includeDigits = true
        opts.includeSymbols = false

        let value = Generator.generateString(options: opts)
        #expect(value.count == 32)
        #expect(value.allSatisfy { $0.isNumber })
    }

    @Test func generatorExcludesAmbiguousCharacters() {
        var opts = GeneratorOptions()
        opts.stringLength = 128
        opts.includeLowercase = true
        opts.includeUppercase = true
        opts.includeDigits = true
        opts.includeSymbols = false
        opts.excludeAmbiguous = true

        let value = Generator.generateString(options: opts)
        let ambiguous: Set<Character> = ["0", "O", "o", "1", "l", "I", "|"]
        #expect(value.count == 128)
        #expect(value.allSatisfy { !ambiguous.contains($0) })
    }

    @Test func generatorSubcommandsGenerateExpectedFormats() {
        let defaults = GeneratorOptions()
        #expect(defaults.stringLength == 32)
        #expect(defaults.pinLength == 6)
        #expect(defaults.hexLength == 32)

        let randVal = GeneratorSubcommand.string.generate(options: defaults)
        #expect(randVal.count == 32)

        let randCustom = GeneratorSubcommand.string.generate(lengthOverride: 12, options: defaults)
        #expect(randCustom.count == 12)

        let pinVal = GeneratorSubcommand.pin.generate(options: defaults)
        #expect(pinVal.count == 6)
        #expect(pinVal.allSatisfy { $0.isNumber })

        let uuidVal = GeneratorSubcommand.uuid.generate(options: defaults)
        #expect(uuidVal.count == 36)
        #expect(UUID(uuidString: uuidVal) != nil)

        let hexVal = GeneratorSubcommand.hex.generate(lengthOverride: 16, options: defaults)
        #expect(hexVal.count == 16)
        #expect(hexVal.allSatisfy { "0123456789abcdef".contains($0) })
    }

    @Test @MainActor func generatorViewShowsSubcommandsStripsNonDigitsAndDisablesInlineRand32() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Inline command `rand 32` must not produce a generated preview
        vm.query = "rand 32"
        #expect(vm.activeGeneratorPreview == nil)
        #expect(vm.results.allSatisfy {
            if case .generatorValue = $0.kind { return false }
            return true
        })

        // Entering Developer Tools shows all 17 subcommands alphabetically
        vm.enterRootCommand(.developerTools)
        #expect(vm.results.map(\.title) == [
            "Base64 Encode / Decode",
            "Case Converter",
            "Color Converter",
            "Cron Parser",
            "Generate Hex",
            "Generate PIN",
            "Generate String",
            "Generate UUID",
            "Hash",
            "HTML Encode / Decode",
            "JWT Decode",
            "Lorem Ipsum",
            "QR Code Generator",
            "Regex Tester",
            "String Inspector",
            "Timestamp Converter",
            "URL Encode / Decode",
        ])

        // Selecting Hex shows preview with default length 32 and strips non-numeric input
        vm.enterGeneratorSubcommand(.hex)
        #expect(vm.activeGeneratorPreview?.value.count == 32)
        vm.query = "16abc"
        #expect(vm.query == "16")
        #expect(vm.activeGeneratorPreview?.value.count == 16)

        // Navigating back returns to Generator subcommands, then to root
        vm.navigateBack()
        #expect(vm.activeGeneratorSubcommand == nil)
        #expect(vm.activeRootCommand == .developerTools)
        vm.navigateBack()
        #expect(vm.activeRootCommand == nil)

        // UUID ignores input
        vm.enterRootCommand(.developerTools)
        vm.enterGeneratorSubcommand(.uuid)
        #expect(vm.isSearchInputDisabled == true)
        vm.query = "12"
        #expect(vm.query == "")
        #expect(UUID(uuidString: vm.activeGeneratorPreview?.value ?? "") != nil)
    }

    @Test func generatorUUIDVersionsConformToRFC9562() {
        let variantChars: Set<Character> = ["8", "9", "a", "b"]

        let v4 = Generator.generateUUID(version: .v4)
        #expect(v4.count == 36)
        #expect(v4 == v4.lowercased())
        #expect(UUID(uuidString: v4) != nil)
        let v4Chars = Array(v4)
        #expect(v4Chars[14] == "4")
        #expect(variantChars.contains(v4Chars[19]))

        // RFC 9562 Appendix A.6 timestamp: 1_645_557_742_000 ms = 0x017f22e279b0
        let fixedDate = Date(timeIntervalSince1970: 1_645_557_742.0)
        let v7 = Generator.generateUUID(version: .v7, timestamp: fixedDate)
        #expect(v7.count == 36)
        #expect(v7 == v7.lowercased())
        #expect(UUID(uuidString: v7) != nil)
        #expect(v7.hasPrefix("017f22e2-79b0-7"))
        let v7Chars = Array(v7)
        #expect(v7Chars[14] == "7")
        #expect(variantChars.contains(v7Chars[19]))

        // Chronological sortability across distinct millisecond timestamps
        let earlier = Generator.generateUUID(version: .v7, timestamp: Date(timeIntervalSince1970: 1_700_000_000.000))
        let later = Generator.generateUUID(version: .v7, timestamp: Date(timeIntervalSince1970: 1_700_000_001.000))
        #expect(earlier < later)
    }

    @Test @MainActor func generatorUUIDCyclesVersionWithTab() {
        let suiteName = "cmdbar.test.uuid.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.enterGeneratorSubcommand(.uuid)
        #expect(vm.activeUUIDVersion == .v4)
        #expect(vm.activeGeneratorPreview?.label == "UUID v4")
        #expect(vm.searchPlaceholder == "UUID v4")
        #expect(Array(vm.activeGeneratorPreview?.value ?? "")[14] == "4")
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⇥", label: "Version")))

        vm.cycleUUIDVersion(by: 1)
        #expect(vm.activeUUIDVersion == .v7)
        #expect(vm.activeGeneratorPreview?.label == "UUID v7")
        #expect(vm.searchPlaceholder == "UUID v7")
        #expect(Array(vm.activeGeneratorPreview?.value ?? "")[14] == "7")

        vm.cycleUUIDVersion(by: -1)
        #expect(vm.activeUUIDVersion == .v4)
        #expect(Array(vm.activeGeneratorPreview?.value ?? "")[14] == "4")

        // Wraps backwards from v4 to v7
        vm.cycleUUIDVersion(by: -1)
        #expect(vm.activeUUIDVersion == .v7)
        #expect(Array(vm.activeGeneratorPreview?.value ?? "")[14] == "7")
    }

    @Test @MainActor func generatorStringSessionOptionsAndShellSafeSymbols() {
        let suiteName = "cmdbar.test.stringoptions.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.generatorOptions = GeneratorOptions(
            stringLength: 64,
            includeLowercase: true,
            includeUppercase: false,
            includeDigits: false,
            includeSymbols: false,
            excludeAmbiguous: false,
            excludeShellUnsafeSymbols: false
        )

        let shellSafeOptions = GeneratorOptions(
            includeSymbols: true,
            excludeAmbiguous: false,
            excludeShellUnsafeSymbols: true
        )
        let shellUnsafe: Set<Character> = ["!", "#", "$", "%", "^", "&", "*", "(", ")", "[", "]", "{", "}", "|", ";", "<", ">", "?"]
        #expect(Set(shellSafeOptions.effectiveCharacterSet).isDisjoint(with: shellUnsafe))
        #expect(shellSafeOptions.effectiveCharacterSet.contains("@"))
        #expect(shellSafeOptions.effectiveCharacterSet.contains("-"))

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.enterGeneratorSubcommand(.string)
        #expect(vm.activeStringOptions == settings.generatorOptions)
        let initialValue = vm.activeGeneratorPreview?.value ?? ""
        #expect(initialValue.count == 64)
        #expect(initialValue.allSatisfy { $0.isLowercase })

        // Session-only override: switch to digits only with excludeAmbiguous without mutating Settings
        vm.activeStringOptions.includeLowercase = false
        vm.activeStringOptions.includeDigits = true
        vm.activeStringOptions.excludeAmbiguous = true
        let overriddenValue = vm.activeGeneratorPreview?.value ?? ""
        #expect(overriddenValue.count == 64)
        #expect(overriddenValue.allSatisfy { $0.isNumber && $0 != "0" && $0 != "1" })
        #expect(settings.generatorOptions.includeLowercase == true)
        #expect(settings.generatorOptions.includeDigits == false)
        #expect(settings.generatorOptions.excludeAmbiguous == false)

        // Re-entering Generate String resets session options back to Settings defaults
        vm.navigateBack()
        vm.enterGeneratorSubcommand(.string)
        #expect(vm.activeStringOptions == settings.generatorOptions)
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

    @Test @MainActor func clipboardStoreTouchPromotesEntryWithoutOverwritingMetadata() {
        let tempPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-touch-test-\(UUID().uuidString).sqlite")
            .path
        defer { try? FileManager.default.removeItem(atPath: tempPath) }

        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let t1 = now.addingTimeInterval(-180)
        let t2 = now.addingTimeInterval(-120)
        let t3 = now.addingTimeInterval(-60)

        let store = ClipboardStore(databasePath: tempPath, retentionDays: 30)
        store.addText("first", sourceApp: "Notes", timestamp: t1, retentionDays: 30)
        store.addText("second", sourceApp: "Safari", timestamp: t2, retentionDays: 30)

        #expect(store.entries.map(\.content) == ["second", "first"])
        let firstEntry = store.entries[1]

        store.touch(id: firstEntry.id, timestamp: t3)

        #expect(store.entries.map(\.content) == ["first", "second"])
        #expect(store.entries[0].id == firstEntry.id)
        #expect(store.entries[0].sourceApp == "Notes")
        #expect(store.entries[0].createdAt == t1)
        #expect(store.entries[0].updatedAt == t3)

        let reopened = ClipboardStore(databasePath: tempPath, retentionDays: 30)
        #expect(reopened.entries.map(\.content) == ["first", "second"])
        #expect(reopened.entries[0].sourceApp == "Notes")
    }

    @Test @MainActor func selectingClipboardEntryPromotesItToTop() {
        let suiteName = "com.ricoberger.CmdBar.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.autoPasteOnSelect = false

        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let t1 = now.addingTimeInterval(-120)
        let t2 = now.addingTimeInterval(-60)

        let store = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        store.addText("older item", sourceApp: "Notes", timestamp: t1, retentionDays: 30)
        store.addText("newer item", sourceApp: "Safari", timestamp: t2, retentionDays: 30)
        let monitor = ClipboardMonitor(store: store, settings: settings)

        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: store,
            clipboardMonitor: monitor
        )
        vm.enterRootCommand(.clipboard)
        #expect(vm.results.count == 2)
        #expect(vm.results[0].title == "newer item")
        #expect(vm.results[1].title == "older item")

        // Select the older entry (index 1)
        vm.selectedIndex = 1
        vm.executeSelected(copyOnly: false)

        #expect(store.entries.map(\.content) == ["older item", "newer item"])
        #expect(store.entries[0].sourceApp == "Notes")
        #expect(store.entries[0].createdAt == t1)

        // Copy-only selection also promotes the entry to the top
        vm.enterRootCommand(.clipboard)
        vm.selectedIndex = 1
        vm.executeSelected(copyOnly: true)

        #expect(store.entries.map(\.content) == ["newer item", "older item"])
        #expect(store.entries[0].sourceApp == "Safari")
        #expect(store.entries[0].createdAt == t2)
    }

    // MARK: - Windows Geometry

    @Test func windowsCalculatesHalvesThirdsMaxAndCenter() {
        let visible = CGRect(x: 0, y: 25, width: 1500, height: 900)

        #expect(Windows.targetFrame(for: .leftHalf, in: visible) == CGRect(x: 0, y: 25, width: 750, height: 900))
        #expect(Windows.targetFrame(for: .rightHalf, in: visible) == CGRect(x: 750, y: 25, width: 750, height: 900))
        #expect(Windows.targetFrame(for: .topHalf, in: visible) == CGRect(x: 0, y: 25, width: 1500, height: 450))
        #expect(Windows.targetFrame(for: .bottomHalf, in: visible) == CGRect(x: 0, y: 475, width: 1500, height: 450))

        #expect(Windows.targetFrame(for: .leftThird, in: visible) == CGRect(x: 0, y: 25, width: 500, height: 900))
        #expect(Windows.targetFrame(for: .centerThird, in: visible) == CGRect(x: 500, y: 25, width: 500, height: 900))
        #expect(Windows.targetFrame(for: .rightThird, in: visible) == CGRect(x: 1000, y: 25, width: 500, height: 900))

        #expect(Windows.targetFrame(for: .topThird, in: visible) == CGRect(x: 0, y: 25, width: 1500, height: 300))
        #expect(Windows.targetFrame(for: .middleThird, in: visible) == CGRect(x: 0, y: 325, width: 1500, height: 300))
        #expect(Windows.targetFrame(for: .bottomThird, in: visible) == CGRect(x: 0, y: 625, width: 1500, height: 300))

        #expect(Windows.targetFrame(for: .maximize, in: visible) == visible)

        // Default center: 75% width (1125) x 75% height (675), centered in (0, 25, 1500, 900)
        let defaultCentered = Windows.targetFrame(for: .center, in: visible)
        #expect(defaultCentered == CGRect(x: 187, y: 137, width: 1125, height: 675))

        // Custom center: 50% x 50%
        let customCentered = Windows.targetFrame(
            for: .center,
            in: visible,
            centerWidthPercent: 50,
            centerHeightPercent: 50
        )
        #expect(customCentered == CGRect(x: 375, y: 250, width: 750, height: 450))
    }

    @Test func windowsConvertsCocoaToQuartzRect() {
        // Primary screen height 1000, menu bar 25 at top, dock 75 at bottom -> Cocoa visibleFrame y=75, h=900
        let cocoaVisible = CGRect(x: 0, y: 75, width: 1440, height: 900)
        let quartz = Windows.cocoaToQuartzRect(cocoaVisible, primaryScreenHeight: 1000)
        #expect(quartz == CGRect(x: 0, y: 25, width: 1440, height: 900))
    }

    @Test func windowsCalculatesQuartersAndSeamlessEdgeRounding() {
        let visible = CGRect(x: 0, y: 25, width: 1500, height: 900)
        #expect(Windows.targetFrame(for: .topLeftQuarter, in: visible) == CGRect(x: 0, y: 25, width: 750, height: 450))
        #expect(Windows.targetFrame(for: .topRightQuarter, in: visible) == CGRect(x: 750, y: 25, width: 750, height: 450))
        #expect(Windows.targetFrame(for: .bottomLeftQuarter, in: visible) == CGRect(x: 0, y: 475, width: 750, height: 450))
        #expect(Windows.targetFrame(for: .bottomRightQuarter, in: visible) == CGRect(x: 750, y: 475, width: 750, height: 450))

        // Indivisible width/height: adjacent thirds and quarters must share exact boundaries with no seams
        let oddVisible = CGRect(x: 0, y: 25, width: 1441, height: 901)
        let t1 = Windows.targetFrame(for: .leftThird, in: oddVisible)
        let t2 = Windows.targetFrame(for: .centerThird, in: oddVisible)
        let t3 = Windows.targetFrame(for: .rightThird, in: oddVisible)
        #expect(t1.maxX == t2.minX)
        #expect(t2.maxX == t3.minX)
        #expect(t1.width + t2.width + t3.width == oddVisible.width)

        let tl = Windows.targetFrame(for: .topLeftQuarter, in: oddVisible)
        let tr = Windows.targetFrame(for: .topRightQuarter, in: oddVisible)
        let bl = Windows.targetFrame(for: .bottomLeftQuarter, in: oddVisible)
        let br = Windows.targetFrame(for: .bottomRightQuarter, in: oddVisible)
        #expect(tl.maxX == tr.minX)
        #expect(bl.maxX == br.minX)
        #expect(tl.maxY == bl.minY)
        #expect(tr.maxY == br.minY)
        #expect(tl.width + tr.width == oddVisible.width)
        #expect(tl.height + bl.height == oddVisible.height)
    }

    @Test func windowsCalculatesHalfCyclingSteps() {
        let visible = CGRect(x: 0, y: 25, width: 1500, height: 900)

        #expect(Windows.targetFrame(for: .leftHalf, in: visible, cycleStep: 0) == CGRect(x: 0, y: 25, width: 750, height: 900))
        #expect(Windows.targetFrame(for: .leftHalf, in: visible, cycleStep: 1) == CGRect(x: 0, y: 25, width: 500, height: 900))
        #expect(Windows.targetFrame(for: .leftHalf, in: visible, cycleStep: 2) == CGRect(x: 0, y: 25, width: 1000, height: 900))

        #expect(Windows.targetFrame(for: .rightHalf, in: visible, cycleStep: 0) == CGRect(x: 750, y: 25, width: 750, height: 900))
        #expect(Windows.targetFrame(for: .rightHalf, in: visible, cycleStep: 1) == CGRect(x: 1000, y: 25, width: 500, height: 900))
        #expect(Windows.targetFrame(for: .rightHalf, in: visible, cycleStep: 2) == CGRect(x: 500, y: 25, width: 1000, height: 900))

        #expect(Windows.targetFrame(for: .topHalf, in: visible, cycleStep: 0) == CGRect(x: 0, y: 25, width: 1500, height: 450))
        #expect(Windows.targetFrame(for: .topHalf, in: visible, cycleStep: 1) == CGRect(x: 0, y: 25, width: 1500, height: 300))
        #expect(Windows.targetFrame(for: .topHalf, in: visible, cycleStep: 2) == CGRect(x: 0, y: 25, width: 1500, height: 600))

        #expect(Windows.targetFrame(for: .bottomHalf, in: visible, cycleStep: 0) == CGRect(x: 0, y: 475, width: 1500, height: 450))
        #expect(Windows.targetFrame(for: .bottomHalf, in: visible, cycleStep: 1) == CGRect(x: 0, y: 625, width: 1500, height: 300))
        #expect(Windows.targetFrame(for: .bottomHalf, in: visible, cycleStep: 2) == CGRect(x: 0, y: 325, width: 1500, height: 600))
    }

    @Test func windowActionMemoryCyclesAndResetsOnDriftOrCommandChange() {
        var memory = WindowActionMemory<Int>()
        let key = 42
        let frame0 = CGRect(x: 0, y: 25, width: 750, height: 900)
        let frame1 = CGRect(x: 0, y: 25, width: 500, height: 900)
        let frame2 = CGRect(x: 0, y: 25, width: 1000, height: 900)

        // First press starts at step 0
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: frame0, screenID: 1, cycleEnabled: true) == 0)
        memory.record(key: key, action: .leftHalf, cycleStep: 0, screenID: 1, observedFrame: frame0)

        // Repeat press with <=2pt drift advances to step 1
        let slightlyShifted = CGRect(x: 1, y: 25, width: 749, height: 900)
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: slightlyShifted, screenID: 1, cycleEnabled: true) == 1)
        memory.record(key: key, action: .leftHalf, cycleStep: 1, screenID: 1, observedFrame: frame1)

        // Repeat press advances to step 2, then wraps to 0
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: frame1, screenID: 1, cycleEnabled: true) == 2)
        memory.record(key: key, action: .leftHalf, cycleStep: 2, screenID: 1, observedFrame: frame2)
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: frame2, screenID: 1, cycleEnabled: true) == 0)

        // Cycling disabled always returns 0
        memory.record(key: key, action: .leftHalf, cycleStep: 0, screenID: 1, observedFrame: frame0)
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: frame0, screenID: 1, cycleEnabled: false) == 0)

        // Manual move (>2pt drift) resets to step 0 and clears rememberedLayout
        let drifted = CGRect(x: 20, y: 25, width: 750, height: 900)
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: drifted, screenID: 1, cycleEnabled: true) == 0)
        #expect(memory.rememberedLayout(for: key, currentFrame: drifted, screenID: 1) == nil)

        // Different command or display resets to step 0
        #expect(memory.decideCycleStep(for: key, action: .rightHalf, currentFrame: frame0, screenID: 1, cycleEnabled: true) == 0)
        #expect(memory.decideCycleStep(for: key, action: .leftHalf, currentFrame: frame0, screenID: 2, cycleEnabled: true) == 0)

        // Matching frame returns remembered layout
        let remembered = memory.rememberedLayout(for: key, currentFrame: frame0, screenID: 1)
        #expect(remembered?.action == .leftHalf)
        #expect(remembered?.cycleStep == 0)

        // removeAll prunes matching keys
        memory.removeAll { $0 == key }
        #expect(memory.rememberedLayout(for: key, currentFrame: frame0, screenID: 1) == nil)
    }

    @Test func windowsDisplayOrderingAndMoveTargetFrame() {
        let left = WindowDisplay(
            id: 1,
            frame: CGRect(x: -1440, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: -1440, y: 25, width: 1440, height: 875)
        )
        let center = WindowDisplay(
            id: 2,
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: CGRect(x: 0, y: 25, width: 2560, height: 1415)
        )
        let right = WindowDisplay(
            id: 3,
            frame: CGRect(x: 2560, y: 0, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 2560, y: 25, width: 1920, height: 1055)
        )

        let unordered = [right, left, center]
        #expect(Windows.orderedDisplays(unordered).map(\.id) == [1, 2, 3])

        // Next/Previous with wrap-around
        #expect(Windows.destinationDisplay(from: left, direction: 1, in: unordered)?.id == 2)
        #expect(Windows.destinationDisplay(from: right, direction: 1, in: unordered)?.id == 1)
        #expect(Windows.destinationDisplay(from: left, direction: -1, in: unordered)?.id == 3)

        // Single display is a no-op
        #expect(Windows.destinationDisplay(from: center, direction: 1, in: [center]) == nil)

        // Smart tile re-application preserves cycled half step on destination display
        let tiledMove = Windows.displayMoveTargetFrame(
            currentFrame: CGRect(x: -1440, y: 25, width: 480, height: 875),
            from: left,
            to: center,
            rememberedLayout: (.leftHalf, 1)
        )
        #expect(tiledMove.frame == Windows.targetFrame(for: .leftHalf, in: center.visibleFrame, cycleStep: 1))

        // Untiled window scales proportionally and stays clamped within destination visibleFrame
        let untiled = CGRect(x: -1080, y: 200, width: 720, height: 438) // 25% from left, 50% width on left display
        let scaledMove = Windows.displayMoveTargetFrame(
            currentFrame: untiled,
            from: left,
            to: center,
            rememberedLayout: nil
        )
        #expect(scaledMove.frame.minX == 640)
        #expect(scaledMove.frame.width == 1280)
        #expect(center.visibleFrame.contains(scaledMove.frame))
    }

    @Test func windowAnchorReanchorsOversizedStubbornWindow() {
        let visible = CGRect(x: 0, y: 25, width: 1440, height: 875)
        let rightHalf = Windows.targetFrame(for: .rightHalf, in: visible) // x: 720, w: 720
        // Stubborn app refuses to shrink below 900pt wide
        let stubbornSize = CGSize(width: 900, height: 875)
        let placed = Windows.clamped(Windows.anchor(for: .rightHalf).place(stubbornSize, in: rightHalf), into: visible)
        #expect(placed == CGRect(x: 540, y: 25, width: 900, height: 875))
        #expect(placed.maxX == visible.maxX)
    }

    @Test func windowFocusEventPayloadEncodesWindowIDAndEdges() {
        let wid: CGWindowID = 0x1234_5678
        let down = Windows.makeWindowFocusEventPayload(windowID: wid, eventEdge: 0x01, leftButtonDown: false)
        let up = Windows.makeWindowFocusEventPayload(windowID: wid, eventEdge: 0x02, leftButtonDown: true)

        #expect(down.count == 0x100)
        #expect(down[0x04] == 0xF8)
        #expect(down[0x08] == 0x01)
        #expect(down[0x3A] == 0x10)
        #expect(down[0xC4] == 0)

        let decodedWID = down.withUnsafeBytes { raw in
            raw.load(fromByteOffset: 0x3C, as: CGWindowID.self)
        }
        #expect(decodedWID == wid)

        let point1 = down.withUnsafeBytes { raw in
            raw.load(fromByteOffset: 0x10, as: CGPoint.self)
        }
        let point2 = down.withUnsafeBytes { raw in
            raw.load(fromByteOffset: 0x20, as: CGPoint.self)
        }
        #expect(point1 == CGPoint(x: 300_000, y: 300_000))
        #expect(point2 == CGPoint(x: 300_000, y: 300_000))

        #expect(up[0x08] == 0x02)
        #expect(up[0xC4] == 1)
    }

    @Test func windowSwitchablePolicyIncludesMinimizedDialogWithMinimizeButton() {
        #expect(Windows.isSwitchableAXWindow(isStandardWindow: true, isMinimized: false, hasMinimizeButton: false))
        #expect(Windows.isSwitchableAXWindow(isStandardWindow: true, isMinimized: true, hasMinimizeButton: false))
        // Minimized Finder/dialog windows with a minimize button remain switchable
        #expect(Windows.isSwitchableAXWindow(isStandardWindow: false, isMinimized: true, hasMinimizeButton: true))
        // Non-minimized dialogs/sheets and non-minimizable popovers stay excluded
        #expect(!Windows.isSwitchableAXWindow(isStandardWindow: false, isMinimized: false, hasMinimizeButton: true))
        #expect(!Windows.isSwitchableAXWindow(isStandardWindow: false, isMinimized: true, hasMinimizeButton: false))
    }

    @Test func openWindowsSortByMRUZOrderWithMinimizedLast() {
        let items = [
            OpenWindowItem(id: "min", title: "Minimized", appName: "Finder", pid: 10, windowIndex: 0, appIcon: nil, axWindow: nil, windowID: 100, isMinimized: true),
            OpenWindowItem(id: "off-b", title: "Mail", appName: "Mail", pid: 20, windowIndex: 0, appIcon: nil, axWindow: nil, windowID: 200),
            OpenWindowItem(id: "off-a", title: "Calendar", appName: "Calendar", pid: 30, windowIndex: 0, appIcon: nil, axWindow: nil, windowID: 300),
            OpenWindowItem(id: "back", title: "Back Window", appName: "Safari", pid: 40, windowIndex: 1, appIcon: nil, axWindow: nil, windowID: 401),
            OpenWindowItem(id: "front", title: "Front Window", appName: "Xcode", pid: 50, windowIndex: 0, appIcon: nil, axWindow: nil, windowID: 501),
        ]

        let sorted = Windows.sortOpenWindows(
            items,
            windowRanks: [501: 0, 401: 2],
            pidRanks: [50: 0, 40: 2]
        )

        #expect(sorted.map(\.id) == ["front", "back", "off-a", "off-b", "min"])
    }

    @Test @MainActor func settingsPersistsWindowCycleHalves() throws {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.windowCycleHalves == true)

        settings.windowCycleHalves = false
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.windowCycleHalves == false)

        let data = try settings.exportSettingsData()
        let freshSuite = "cmdbar.test.\(UUID().uuidString)"
        let freshDefaults = UserDefaults(suiteName: freshSuite)!
        defer { freshDefaults.removePersistentDomain(forName: freshSuite) }

        let imported = SettingsStore(defaults: freshDefaults)
        #expect(imported.windowCycleHalves == true)
        try imported.importSettingsData(data)
        #expect(imported.windowCycleHalves == false)
    }

    // MARK: - Navigation

    @Test @MainActor func navigationShowsRootCommandsAndExcludesClipboardFromRootSearch() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps()
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        clipboardStore.addText("secret-clip-token-xyz", sourceApp: "Notes", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)

        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root overview shows exactly the 26 root commands (alphabetical, Settings last)
        #expect(vm.activeRootCommand == nil)
        #expect(vm.results.count == 26)
        #expect(vm.results.map(\.title) == [
            "AI",
            "Apps",
            "Calendar",
            "Clipboard",
            "Contacts",
            "Developer Tools",
            "Dictation",
            "Emoji",
            "Files",
            "Mail",
            "Maps",
            "Menu Bar",
            "Music",
            "Notes",
            "Podcasts",
            "Quicklinks",
            "Reminders",
            "Safari",
            "Scripts",
            "Stocks",
            "System",
            "Timer",
            "Translator",
            "Weather",
            "Windows",
            "Settings",
        ])

        // Root search excludes clipboard entries and open windows
        vm.query = "secret-clip-token-xyz"
        #expect(vm.results.allSatisfy { $0.category != .clipboard && $0.category != .openWindow })

        // Root search still finds window layouts and root commands
        vm.query = "left half"
        #expect(vm.results.contains { $0.category == .windowAction })

        // Entering Clipboard scopes to clipboard entries
        vm.enterRootCommand(.clipboard)
        #expect(vm.activeRootCommand == .clipboard)
        #expect(vm.query.isEmpty)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].category == .clipboard)

        // Exiting returns to the 26 root commands
        vm.exitToRoot()
        #expect(vm.activeRootCommand == nil)
        #expect(vm.results.count == 26)
    }

    // MARK: - Transform

    @Test func transformBase64URLAndHTMLEncodeDecode() {
        #expect(Transform.run(.base64, input: "", direction: .encode) == .empty)
        #expect(Transform.run(.html, input: "", direction: .encode) == .empty)

        // Base64 encode & decode (standard, URL-safe, unpadded, multiline)
        let b64Enc = Transform.run(.base64, input: "Hello, CmdBar!", direction: .encode)
        #expect(b64Enc.output == "SGVsbG8sIENtZEJhciE=")
        #expect(b64Enc.errorMessage == nil)

        let b64Dec = Transform.run(.base64, input: "SGVsbG8s\nIENtZEJhciE", direction: .decode)
        #expect(b64Dec.output == "Hello, CmdBar!")
        #expect(b64Dec.errorMessage == nil)

        // Base64URL with `-` and `_` (encodes bytes for "?>?")
        let b64UrlDec = Transform.run(.base64, input: "Pz4_", direction: .decode)
        #expect(b64UrlDec.output == "?>?")

        let b64Invalid = Transform.run(.base64, input: "not!valid!base64", direction: .decode)
        #expect(b64Invalid.errorMessage == "Invalid Base64 string")

        // Non-UTF-8 binary bytes (0xff, 0xfe)
        let b64Binary = Transform.run(.base64, input: "//4=", direction: .decode)
        #expect(b64Binary.errorMessage == "Decoded bytes are not valid UTF-8")

        // URL encode & decode (RFC 3986 component encoding; `+` stays literal on decode)
        let urlEnc = Transform.run(.url, input: "a b/c?d=1&e+f~_.-", direction: .encode)
        #expect(urlEnc.output == "a%20b%2Fc%3Fd%3D1%26e%2Bf~_.-")

        let urlDec = Transform.run(.url, input: "a%20b%2Fc%3Fd%3D1%26e+f", direction: .decode)
        #expect(urlDec.output == "a b/c?d=1&e+f")

        let urlInvalid = Transform.run(.url, input: "%ZZ", direction: .decode)
        #expect(urlInvalid.errorMessage == "Invalid percent-encoded URL")

        // HTML encode & decode (named entities, numeric decimal/hex, single-pass)
        let htmlEnc = Transform.run(.html, input: #"<div class="a">Tom & 'Jerry'</div>"#, direction: .encode)
        #expect(htmlEnc.output == "&lt;div class=&quot;a&quot;&gt;Tom &amp; &#39;Jerry&#39;&lt;/div&gt;")

        let htmlDec = Transform.run(
            .html,
            input: "&lt;p&gt;&quot;Hi&quot; &amp; &apos;bye&apos; &#39;&#x1F600; &copy; &unknown;&lt;/p&gt;",
            direction: .decode
        )
        #expect(htmlDec.output == #"<p>"Hi" & 'bye' '😀 © &unknown;</p>"#)

        // Single-pass decode does not double-decode &amp;lt;
        let singlePass = Transform.run(.html, input: "&amp;lt;", direction: .decode)
        #expect(singlePass.output == "&lt;")
    }

    @Test func transformJWTDecodeParsesHeaderPayloadAndExpiry() {
        // {"alg":"HS256","typ":"JWT"} . {"exp":1800000000,"sub":"1234"} . sig
        let header = Data(#"{"alg":"HS256","typ":"JWT"}"#.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let payload = Data(#"{"exp":1800000000,"sub":"1234"}"#.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let token = "Bearer \(header).\(payload).signature"

        let beforeExp = Date(timeIntervalSince1970: 1_799_996_400) // 1h before exp
        let futureResult = Transform.run(.jwtDecode, input: token, now: beforeExp)
        #expect(futureResult.errorMessage == nil)
        #expect(futureResult.output.contains("\"alg\" : \"HS256\""))
        #expect(futureResult.output.contains("\"sub\" : \"1234\""))
        #expect(futureResult.metadataLine?.hasPrefix("Expires ") == true)
        #expect(futureResult.metadataLine?.contains("(in 1h)") == true)

        let afterExp = Date(timeIntervalSince1970: 1_800_003_600) // 1h after exp
        let expiredResult = Transform.run(.jwtDecode, input: token, now: afterExp)
        #expect(expiredResult.metadataLine?.hasPrefix("Expired ") == true)
        #expect(expiredResult.metadataLine?.contains("(1h ago)") == true)

        let malformed = Transform.run(.jwtDecode, input: "not-a-jwt")
        #expect(malformed.errorMessage != nil)
        #expect(malformed.output.isEmpty)
    }

    @Test @MainActor func transformViewModelNavigationTabCyclingAndSettingsRoundTrip() throws {
        let suiteName = "cmdbar.test.transform.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Developer Tools and its subcommands
        vm.query = "dev"
        #expect(vm.results.contains { $0.title == "Developer Tools" })
        vm.query = "dev tools"
        #expect(vm.results.first?.title == "Developer Tools")
        vm.query = "jwt"
        #expect(vm.results.first?.title == "JWT Decode")

        // Entering Developer Tools shows all 17 subcommands alphabetically
        vm.enterRootCommand(.developerTools)
        #expect(vm.results.map(\.title) == [
            "Base64 Encode / Decode",
            "Case Converter",
            "Color Converter",
            "Cron Parser",
            "Generate Hex",
            "Generate PIN",
            "Generate String",
            "Generate UUID",
            "Hash",
            "HTML Encode / Decode",
            "JWT Decode",
            "Lorem Ipsum",
            "QR Code Generator",
            "Regex Tester",
            "String Inspector",
            "Timestamp Converter",
            "URL Encode / Decode",
        ])

        // Base64 supports direction cycling with Tab and live updates
        vm.enterTransformSubcommand(.base64)
        #expect(vm.isSearchInputDisabled == true)
        #expect(vm.activeTransformDirection == .encode)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⇥", label: "Mode")))

        vm.transformInputText = "abc"
        #expect(vm.transformResult.output == "YWJj")

        vm.transformInputText = "YWJj"
        vm.cycleTransformDirection(by: 1)
        #expect(vm.activeTransformDirection == .decode)
        #expect(vm.transformResult.output == "abc")

        // JWT Decode does not show Mode hint
        vm.navigateBack()
        #expect(vm.activeTransformSubcommand == nil)
        #expect(vm.activeRootCommand == .developerTools)
        vm.enterTransformSubcommand(.jwtDecode)
        #expect(!vm.footerHints.contains(FooterShortcutHint(key: "⇥", label: "Mode")))

        // Settings export/import round-trip
        let data = try settings.exportSettingsData()
        let destSuite = "cmdbar.test.transform.import.\(UUID().uuidString)"
        let destDefaults = UserDefaults(suiteName: destSuite)!
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        #expect(destSettings.developerToolsAutoFillSelectedText == true)
        try destSettings.importSettingsData(data)
        #expect(destSettings.developerToolsAutoFillSelectedText == false)
    }

    // MARK: - Unified Hash Generator

    @Test func hashGeneratorComputesDigestsHMACCompareAndFile() throws {
        #expect(HashGenerator.compute(text: "") == .empty)

        // Known digests for "hello"
        let result = HashGenerator.compute(text: "hello")
        #expect(result.isHMAC == false)
        #expect(result.compareStatus == .none)
        #expect(result.items.count == 5)
        let byAlgo = Dictionary(uniqueKeysWithValues: result.items.map { ($0.algorithm, $0.value) })
        #expect(byAlgo[.md5] == "5d41402abc4b2a76b9719d911017c592")
        #expect(byAlgo[.sha1] == "aaf4c61ddcc5e8a2dabede0f3b482cd9aea9434d")
        #expect(byAlgo[.sha256] == "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
        #expect(byAlgo[.sha384] == "59e1748777448c69de6b800d7a33bbfb9ff1b463e44354c3553bcdb9c666fa90125a3c79f90397bdf5f6a13de828684f")
        #expect(byAlgo[.sha512] == "9b71d224bd62f3785d96d46ad3ea3d73319bfbc2890caadae2dff72519673ca72323c3d99ba5c11d7c7acc6e14b8c5da0c4663475c2e5c3adef46f73bcdec043")

        // Checksum compare (case-insensitive & whitespace-tolerant)
        let matched = HashGenerator.compute(
            text: "hello",
            compareHash: "  2CF24DBA5FB0A30E26E83B2AC5B9E29E1B161E5C1FA7425E73043362938B9824 \n"
        )
        #expect(matched.compareStatus == .matched(.sha256))
        #expect(matched.items.first(where: { $0.algorithm == .sha256 })?.isMatch == true)
        #expect(matched.items.first(where: { $0.algorithm == .md5 })?.isMatch == false)

        let mismatched = HashGenerator.compute(text: "hello", compareHash: "deadbeef")
        #expect(mismatched.compareStatus == .mismatch)

        // HMAC-SHA256 known vector (key="secret", message="hello")
        let hmacResult = HashGenerator.compute(text: "hello", hmacKey: "secret")
        #expect(hmacResult.isHMAC == true)
        #expect(hmacResult.items.first(where: { $0.algorithm == .sha256 })?.label == "HMAC-SHA-256")
        #expect(
            hmacResult.items.first(where: { $0.algorithm == .sha256 })?.value
                == "88aab3ede8d3adf94d26ab90d3bafd4a2083070c3bcce9c014ee04a443847c0b"
        )

        // Streaming file hash matches in-memory hash
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-hash-test-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        try Data("hello".utf8).write(to: tmpURL)
        let fileResult = try HashGenerator.computeFile(at: tmpURL)
        #expect(fileResult == result)
    }

    @Test @MainActor func hashGeneratorViewModelSearchAndCompare() {
        let suiteName = "cmdbar.test.hash.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "sha256"
        #expect(vm.results.first?.title == HashGenerator.title)
        vm.query = "md5"
        #expect(vm.results.first?.title == HashGenerator.title)

        vm.enterHashGenerator()
        #expect(vm.isShowingHashGenerator == true)
        vm.query = "hello"
        #expect(vm.results.count == 5)
        vm.hashCompareText = "5d41402abc4b2a76b9719d911017c592"
        #expect(vm.hashResult.compareStatus == .matched(.md5))
        #expect(vm.results.first?.badge == "Match")

        vm.navigateBack()
        #expect(vm.isShowingHashGenerator == false)
    }

    // MARK: - QR Code Generator

    @Test func qrCodeGeneratorProducesValidPNGAndHandlesErrors() throws {
        // Empty input returns error
        switch QRCodeGenerator.generate(text: "") {
        case .success:
            Issue.record("Expected empty input to fail")
        case .failure(let error):
            #expect(error == .emptyInput)
        }

        // Valid URL produces a PNG with magic header bytes
        let output = try QRCodeGenerator.generate(text: "https://github.com/ricoberger/CmdBar", correctionLevel: .high).get()
        #expect(output.correctionLevel == .high)
        #expect(output.byteCount == 36)
        #expect(output.pixelSize >= 256)
        let pngMagic: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        #expect(Array(output.pngData.prefix(8)) == pngMagic)

        // Excessively large payload fails cleanly
        let huge = String(repeating: "A", count: 5_000)
        switch QRCodeGenerator.generate(text: huge, correctionLevel: .high) {
        case .success:
            Issue.record("Expected oversized payload to fail")
        case .failure(let error):
            #expect(error == .payloadTooLarge(.high))
        }
    }

    @Test @MainActor func qrCodeGeneratorViewModelNavigationAndHints() {
        let suiteName = "cmdbar.test.qr.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "qr"
        #expect(vm.results.first?.title == QRCodeGenerator.title)

        vm.enterQRCodeGenerator()
        #expect(vm.isShowingQRCodeGenerator == true)
        #expect(vm.activeQRCorrectionLevel == .medium)
        vm.query = "https://example.com"
        #expect(vm.qrCodeOutput != nil)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "↩", label: "Save PNG…")))
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘↩", label: "Copy")))

        vm.cycleQRCorrectionLevel(by: 1)
        #expect(vm.activeQRCorrectionLevel == .quartile)

        vm.navigateBack()
        #expect(vm.isShowingQRCodeGenerator == false)
    }

    // MARK: - String Inspector

    @Test func stringInspectorComputesMetricsAndEntropy() {
        #expect(StringInspector.inspect("") == nil)

        // Single-character string has 0 entropy
        let uniform = StringInspector.inspect("aaaa")!
        #expect(uniform.characters == 4)
        #expect(uniform.words == 1)
        #expect(uniform.lines == 1)
        #expect(uniform.utf8Bytes == 4)
        #expect(uniform.isASCII == true)
        #expect(uniform.lineEndings == "None")
        #expect(uniform.entropyBitsPerChar == 0.0)

        // Two equally frequent characters → 1.0 bit/char
        let binary = StringInspector.inspect("abab")!
        #expect(abs(binary.entropyBitsPerChar - 1.0) < 0.0001)
        #expect(abs(binary.totalEntropyBits - 4.0) < 0.0001)

        // Multiline with CRLF (each \r\n is 1 grapheme cluster / 2 scalars), blank line, and emoji
        let multi = StringInspector.inspect("Hello 👋\r\n\r\nWorld\r\n")!
        #expect(multi.characters == 15)
        #expect(multi.unicodeScalars == 18)
        #expect(multi.words == 2)
        #expect(multi.lines == 3)
        #expect(multi.nonEmptyLines == 2)
        #expect(multi.lineEndings == "CRLF")
        #expect(multi.isASCII == false)
        #expect(multi.utf8Bytes > multi.characters)

        // Mixed line endings
        let mixed = StringInspector.inspect("a\nb\r\nc")!
        #expect(mixed.lineEndings == "Mixed")
        #expect(mixed.lines == 3)
    }

    // MARK: - Timestamp Converter

    @Test func timestampConverterParsesAndFormatsAllUnits() {
        let utc = TimeZone(secondsFromGMT: 0)!
        let cet = TimeZone(secondsFromGMT: 3_600)!
        let fixedNow = Date(timeIntervalSince1970: 1_700_003_600) // 1h after 1_700_000_000

        // Empty input shows `now` with 8 rows (no Relative row)
        let nowItems = TimestampConverter.convert("", now: fixedNow, timeZone: cet)
        #expect(nowItems.count == 8)
        #expect(nowItems.map(\.label) == [
            "Local",
            "ISO 8601 (UTC)",
            "ISO 8601 (Local)",
            "Unix Seconds",
            "Unix Milliseconds",
            "Unix Microseconds",
            "Unix Nanoseconds",
            "RFC 2822",
        ])
        #expect(nowItems.first { $0.label == "Unix Seconds" }?.value == "1700003600")

        // Bare Unix seconds shows 9 rows including Relative
        let secItems = TimestampConverter.convert("1700000000", now: fixedNow, timeZone: utc)
        #expect(secItems.count == 9)
        #expect(secItems.first { $0.label == "ISO 8601 (UTC)" }?.value == "2023-11-14T22:13:20Z")
        #expect(secItems.first { $0.label == "Unix Milliseconds" }?.value == "1700000000000")
        #expect(secItems.first { $0.label == "RFC 2822" }?.value == "Tue, 14 Nov 2023 22:13:20 GMT")
        #expect(secItems.first { $0.label == "Relative" }?.value == "1h ago")

        // Zero, negative, ISO 8601, and RFC 2822 inputs parse cleanly
        let epochZero = TimestampConverter.convert("0", now: fixedNow, timeZone: utc)
        #expect(epochZero.first { $0.label == "ISO 8601 (UTC)" }?.value == "1970-01-01T00:00:00Z")

        let isoItems = TimestampConverter.convert("2023-11-14T22:13:20Z", now: fixedNow, timeZone: utc)
        #expect(isoItems.first { $0.label == "Unix Seconds" }?.value == "1700000000")

        let rfcItems = TimestampConverter.convert("Tue, 14 Nov 2023 22:13:20 GMT", now: fixedNow, timeZone: utc)
        #expect(rfcItems.first { $0.label == "Unix Seconds" }?.value == "1700000000")

        // Unrecognized input returns empty
        #expect(TimestampConverter.convert("not a date", now: fixedNow, timeZone: utc).isEmpty)
        #expect(TimestampConverter.parse("not a date") == nil)
    }

    @Test @MainActor func timestampConverterViewModelNavigationAndSearch() {
        let suiteName = "cmdbar.test.timestamp.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Timestamp Converter
        vm.query = "timestamp"
        #expect(vm.results.first?.title == "Timestamp Converter")
        #expect(RecentCommandID.identifier(for: .timestampConverterSubcommand) == "developer-tools:timestamp")

        // Entering from Developer Tools shows 8 `now` rows and Refresh footer hint
        vm.enterRootCommand(.developerTools)
        vm.enterTimestampConverter()
        #expect(vm.isShowingTimestampConverter == true)
        #expect(vm.breadcrumbTitle == "Timestamp Converter")
        #expect(vm.results.count == 8)
        #expect(vm.emptyStateMessage == nil)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘R", label: "Refresh")))

        // Typing a timestamp updates rows live; invalid input shows empty state
        vm.query = "1700000000"
        #expect(vm.results.count == 9)
        #expect(vm.results.first { $0.subtitle == "ISO 8601 (UTC)" }?.title == "2023-11-14T22:13:20Z")

        vm.query = "invalid"
        #expect(vm.results.isEmpty)
        #expect(vm.emptyStateMessage != nil)

        // Back navigates to Developer Tools
        vm.navigateBack()
        #expect(vm.isShowingTimestampConverter == false)
        #expect(vm.activeRootCommand == .developerTools)
    }

    // MARK: - Cron Parser

    @Test func cronParserHandlesStandardExpressionsMacrosAndErrors() {
        let utc = TimeZone(secondsFromGMT: 0)!
        // 2026-01-01 00:00:00 UTC (Thursday)
        let fixedNow = Date(timeIntervalSince1970: 1_767_225_600)

        let every5 = CronParser.parse("*/5 * * * *", now: fixedNow, timeZone: utc)
        #expect(every5.isValid)
        #expect(every5.description == "Every 5 minutes.")
        #expect(every5.fields.count == 5)
        #expect(every5.nextRuns.count == 5)
        #expect(every5.nextRuns[0].date == Date(timeIntervalSince1970: 1_767_225_900)) // 00:05
        #expect(every5.nextRuns[1].date == Date(timeIntervalSince1970: 1_767_226_200)) // 00:10

        let weekdays = CronParser.parse("0 9 * * MON-FRI", now: fixedNow, timeZone: utc)
        #expect(weekdays.isValid)
        #expect(weekdays.description == "At 09:00 on every day-of-week from Monday through Friday.")
        #expect(weekdays.nextRuns.count == 5)
        #expect(weekdays.nextRuns[0].formatted.contains("2026-01-01 09:00"))

        // Sunday as 7 and range 5-7
        let sun7 = CronParser.parse("5 4 * * 7", now: fixedNow, timeZone: utc)
        #expect(sun7.isValid)
        #expect(sun7.description == "At 04:05 on Sunday.")
        #expect(sun7.nextRuns[0].formatted.contains("2026-01-04 04:05"))

        // Macro expansion
        let daily = CronParser.parse("@daily", now: fixedNow, timeZone: utc)
        #expect(daily.isValid)
        #expect(daily.expandedExpression == "0 0 * * *")
        #expect(daily.description == "At 00:00.")
        #expect(daily.nextRuns[0].formatted.contains("2026-01-02 00:00"))

        // Vixie OR semantics when both dom and dow are restricted
        let vixieOr = CronParser.parse("0 0 15 * MON", now: fixedNow, timeZone: utc)
        #expect(vixieOr.isValid)
        #expect(vixieOr.description == "At 00:00 on day-of-month 15 and on Monday.")
        // Jan 5 is Monday (before Jan 15)
        #expect(vixieOr.nextRuns[0].formatted.contains("2026-01-05 00:00"))

        // Impossible date (Feb 31) terminates cleanly with 0 runs
        let impossible = CronParser.parse("0 0 31 2 *", now: fixedNow, timeZone: utc)
        #expect(impossible.isValid)
        #expect(impossible.nextRuns.isEmpty)

        // Validation errors
        let badFieldCount = CronParser.parse("* * * *")
        #expect(!badFieldCount.isValid)
        #expect(badFieldCount.errorMessage?.contains("Expected 5 fields") == true)

        let badMinute = CronParser.parse("99 * * * *")
        #expect(!badMinute.isValid)
        #expect(badMinute.fields[0].errorMessage != nil)
        #expect(badMinute.fields[1].errorMessage == nil)

        let badMacro = CronParser.parse("@every5m")
        #expect(!badMacro.isValid)
        #expect(badMacro.errorMessage?.contains("Unknown cron macro") == true)
    }

    @Test @MainActor func cronParserViewModelNavigationAndTimezoneCycling() {
        let suiteName = "cmdbar.test.cron.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Cron Parser
        vm.query = "crontab"
        #expect(vm.results.first?.title == "Cron Parser")
        #expect(RecentCommandID.identifier(for: .cronParserSubcommand) == "developer-tools:cron")

        // Enter from Developer Tools
        vm.enterRootCommand(.developerTools)
        vm.enterCronParser()
        #expect(vm.isShowingCronParser == true)
        #expect(vm.breadcrumbTitle == "Cron Parser")
        #expect(vm.activeCronTimeZoneMode == .local)
        #expect(!vm.cronResult.isValid)

        // Selecting a preset populates query and computes runs
        vm.selectCronPreset(CronParser.presets[0])
        #expect(vm.query == "*/5 * * * *")
        #expect(vm.cronResult.isValid)
        #expect(vm.cronResult.nextRuns.count == 5)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⇥", label: "Timezone")))
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘R", label: "Refresh")))

        // Tab cycles Local -> UTC -> Local
        vm.cycleCronTimeZoneMode(by: 1)
        #expect(vm.activeCronTimeZoneMode == .utc)
        #expect(vm.cronResult.nextRuns.first?.formatted.hasSuffix("GMT") == true || vm.cronResult.nextRuns.first?.formatted.hasSuffix("UTC") == true)
        vm.cycleCronTimeZoneMode(by: 1)
        #expect(vm.activeCronTimeZoneMode == .local)

        // Back returns to Developer Tools
        vm.navigateBack()
        #expect(vm.isShowingCronParser == false)
        #expect(vm.activeRootCommand == .developerTools)
    }

    // MARK: - Regex Tester

    @Test func regexTesterMatchesFlagsNamedGroupsAndErrors() {
        // Basic matching & numbered/named capture groups
        let groupResult = RegexTester.evaluate(
            pattern: #"(?<user>[a-z]+)@(\w+)\.com"#,
            text: "Contact alice@example.com or bob@test.com"
        )
        #expect(groupResult.errorMessage == nil)
        #expect(groupResult.matches.count == 2)
        #expect(groupResult.matches[0].value == "alice@example.com")
        #expect(groupResult.matches[0].groups.count == 2)
        #expect(groupResult.matches[0].groups[0].displayLabel == "1: user")
        #expect(groupResult.matches[0].groups[0].value == "alice")
        #expect(groupResult.matches[0].groups[1].displayLabel == "2")
        #expect(groupResult.matches[0].groups[1].value == "example")

        // Case-insensitive flag (multiline `m` is on by default like Rubular)
        let noFlags = RegexTester.evaluate(pattern: "hello", text: "HELLO")
        #expect(noFlags.matches.isEmpty)
        var ciFlags = RegexFlags()
        ciFlags.caseInsensitive = true
        #expect(ciFlags.badgeTitle == "/im")
        let ciResult = RegexTester.evaluate(pattern: "hello", text: "HELLO", flags: ciFlags)
        #expect(ciResult.matches.count == 1)

        // Multiline is enabled by default so ^ and $ match each line like Rubular
        let multiDefault = RegexTester.evaluate(pattern: #"^\w+$"#, text: "one\ntwo")
        #expect(multiDefault.matches.map(\.value) == ["one", "two"])

        // Disabling multiline restricts ^ and $ to whole-string boundaries
        var singleLineFlags = RegexFlags()
        singleLineFlags.multiline = false
        let singleLineResult = RegexTester.evaluate(pattern: #"^\w+$"#, text: "one\ntwo", flags: singleLineFlags)
        #expect(singleLineResult.matches.isEmpty)

        // Invalid regex reports error
        let invalid = RegexTester.evaluate(pattern: "[unclosed", text: "abc")
        #expect(invalid.errorMessage != nil)
        #expect(invalid.matches.isEmpty)
    }

    @Test @MainActor func regexTesterViewModelNavigationAndFlags() {
        let suiteName = "cmdbar.test.regex.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Regex Tester
        vm.query = "rubular"
        #expect(vm.results.first?.title == "Regex Tester")
        #expect(RecentCommandID.identifier(for: .regexTesterSubcommand) == "developer-tools:regex")

        // Enter from Developer Tools
        vm.enterRootCommand(.developerTools)
        vm.enterRegexTester()
        #expect(vm.isShowingRegexTester == true)
        #expect(vm.breadcrumbTitle == "Regex Tester")
        #expect(vm.regexFlags.badgeTitle == "/m")

        // Live evaluation on pattern, test text, and flag updates
        vm.regexTestText = "Foo bar FOO"
        vm.query = "foo"
        #expect(vm.regexResult.matches.isEmpty)
        vm.regexFlags.caseInsensitive = true
        #expect(vm.regexResult.matches.count == 2)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⇥", label: "Switch Field")))

        // Focus toggle increments token
        let tokenBefore = vm.regexFocusToggleToken
        vm.toggleRegexFocus()
        #expect(vm.regexFocusToggleToken == tokenBefore + 1)

        // Back returns to Developer Tools and clears state
        vm.navigateBack()
        #expect(vm.isShowingRegexTester == false)
        #expect(vm.regexTestText.isEmpty)
        #expect(vm.activeRootCommand == .developerTools)
    }

    // MARK: - Color Converter

    @Test func colorConverterParsesFormatsAndComputesWCAGContrast() {
        // HEX (6-digit, 3-digit, 8-digit with alpha)
        let blue = ColorConverter.convert("#3B82F6")
        #expect(blue != nil)
        #expect(blue?.items.map(\.label) == ["HEX", "RGB", "HSL", "HSB / HSV", "OKLCH", "CMYK", "SwiftUI", "Flutter"])
        #expect(blue?.color.hexString == "#3B82F6")
        #expect(blue?.color.rgbString == "rgb(59, 130, 246)")
        #expect(blue?.color.hslString == "hsl(217, 91%, 60%)")
        #expect(blue?.color.hsbString == "hsb(217, 76%, 96%)")
        #expect(blue?.color.cmykString == "cmyk(76%, 47%, 0%, 4%)")
        #expect(blue?.color.flutterString == "Color(0xFF3B82F6)")

        let shortHex = ColorConverter.parse("#f0a")
        #expect(shortHex?.hexString == "#FF00AA")

        let alphaHex = ColorConverter.parse("#FF000080")
        #expect(alphaHex?.hasAlpha == true)
        #expect(alphaHex?.rgbString == "rgba(255, 0, 0, 0.5)")

        // Functional CSS formats (RGB, HSL, HSB, OKLCH, CMYK) & named colors
        #expect(ColorConverter.parse("rgb(59, 130, 246)")?.hexString == "#3B82F6")
        #expect(ColorConverter.parse("hsl(217, 91%, 60%)")?.rByte == 60 || ColorConverter.parse("hsl(217, 91%, 60%)")?.rByte == 59)
        #expect(ColorConverter.parse("hsb(0, 100%, 100%)")?.hexString == "#FF0000")
        #expect(ColorConverter.parse("cmyk(0%, 100%, 100%, 0%)")?.hexString == "#FF0000")
        #expect(ColorConverter.parse("oklch(0.623 0.214 259.8)")?.rByte ?? 0 > 40)

        let purple = ColorConverter.convert("rebeccapurple")
        #expect(purple?.color.hexString == "#663399")
        #expect(purple?.cssName == "rebeccapurple")

        // WCAG contrast: pure black on white is 21:1 (AAA)
        let black = ColorConverter.parse("#000000")!
        #expect(abs(black.contrastOnWhite - 21.0) < 0.01)
        #expect(ParsedColor.wcagBadge(for: black.contrastOnWhite) == "AAA")
        #expect(abs(black.contrastOnBlack - 1.0) < 0.01)
        #expect(ParsedColor.wcagBadge(for: black.contrastOnBlack) == "Fail")

        // Invalid input returns nil
        #expect(ColorConverter.convert("not-a-color") == nil)
    }

    @Test @MainActor func colorConverterViewModelNavigationAndSearch() {
        let suiteName = "cmdbar.test.color.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Color Converter
        vm.query = "color"
        #expect(vm.results.first?.title == "Color Converter")
        #expect(RecentCommandID.identifier(for: .colorConverterSubcommand) == "developer-tools:color")

        // Enter from Developer Tools
        vm.enterRootCommand(.developerTools)
        vm.enterColorConverter()
        #expect(vm.isShowingColorConverter == true)
        #expect(vm.breadcrumbTitle == "Color Converter")
        #expect(vm.colorOutput == nil)
        #expect(vm.results.isEmpty)

        // Entering a color populates swatch + 8 rows + Pick Color footer hint
        vm.query = "coral"
        #expect(vm.colorOutput?.cssName == "coral")
        #expect(vm.results.count == 8)
        #expect(vm.results.first?.title == "#FF7F50")
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘P", label: "Pick Color")))

        // Invalid input clears swatch and shows empty state
        vm.query = "invalid-color"
        #expect(vm.colorOutput == nil)
        #expect(vm.results.isEmpty)
        #expect(vm.emptyStateMessage != nil)

        // Back returns to Developer Tools
        vm.navigateBack()
        #expect(vm.isShowingColorConverter == false)
        #expect(vm.activeRootCommand == .developerTools)
    }

    @Test func caseConverterTokenizesAndConvertsAllFormats() {
        let items = CaseConverter.convert("hello world example")
        #expect(items.map(\.label) == [
            "camelCase",
            "PascalCase",
            "snake_case",
            "SCREAMING_SNAKE_CASE",
            "kebab-case",
            "Train-Case",
            "dot.case",
            "path/case",
            "Title Case",
            "Title Case (APA)",
            "Sentence case",
            "UPPERCASE",
            "lowercase",
        ])
        let byId = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.value) })
        #expect(byId["case-camel"] == "helloWorldExample")
        #expect(byId["case-pascal"] == "HelloWorldExample")
        #expect(byId["case-snake"] == "hello_world_example")
        #expect(byId["case-screaming-snake"] == "HELLO_WORLD_EXAMPLE")
        #expect(byId["case-kebab"] == "hello-world-example")
        #expect(byId["case-train"] == "Hello-World-Example")
        #expect(byId["case-dot"] == "hello.world.example")
        #expect(byId["case-path"] == "hello/world/example")
        #expect(byId["case-title"] == "Hello World Example")
        #expect(byId["case-title-apa"] == "Hello World Example")
        #expect(byId["case-sentence"] == "Hello world example")
        #expect(byId["case-upper"] == "HELLO WORLD EXAMPLE")
        #expect(byId["case-lower"] == "hello world example")

        // APA Title Case lowercases minor words except first and last
        let apaTest = Dictionary(uniqueKeysWithValues: CaseConverter.convert("this is a test").map { ($0.id, $0.value) })
        #expect(apaTest["case-title"] == "This Is A Test")
        #expect(apaTest["case-title-apa"] == "This Is a Test")

        let apaEdges = Dictionary(uniqueKeysWithValues: CaseConverter.convert("a tale of two cities to live for").map { ($0.id, $0.value) })
        #expect(apaEdges["case-title-apa"] == "A Tale of Two Cities to Live For")

        let apaFromSnake = Dictionary(uniqueKeysWithValues: CaseConverter.convert("the_lord_of_the_rings").map { ($0.id, $0.value) })
        #expect(apaFromSnake["case-title-apa"] == "The Lord of the Rings")

        // Acronyms
        #expect(CaseConverter.tokenize("HTTPServer") == ["HTTP", "Server"])
        #expect(CaseConverter.tokenize("getURLPath") == ["get", "URL", "Path"])
        #expect(CaseConverter.tokenize("XMLHttpRequest") == ["XML", "Http", "Request"])
        let httpItems = Dictionary(uniqueKeysWithValues: CaseConverter.convert("HTTPServer").map { ($0.id, $0.value) })
        #expect(httpItems["case-camel"] == "httpServer")
        #expect(httpItems["case-snake"] == "http_server")
        #expect(httpItems["case-screaming-snake"] == "HTTP_SERVER")

        // Digits attached to preceding letters, split on digit -> Uppercase
        #expect(CaseConverter.tokenize("v2Api") == ["v2", "Api"])
        #expect(CaseConverter.tokenize("base64Encode") == ["base64", "Encode"])
        #expect(CaseConverter.tokenize("user2FA") == ["user2", "FA"])
        #expect(CaseConverter.tokenize("HTML5Parser") == ["HTML5", "Parser"])
        let digitItems = Dictionary(uniqueKeysWithValues: CaseConverter.convert("base64Encode").map { ($0.id, $0.value) })
        #expect(digitItems["case-snake"] == "base64_encode")
        #expect(digitItems["case-kebab"] == "base64-encode")

        // Mixed separators & Unicode
        #expect(CaseConverter.tokenize("foo_bar-baz.qux/quux") == ["foo", "bar", "baz", "qux", "quux"])
        let unicodeItems = Dictionary(uniqueKeysWithValues: CaseConverter.convert("über_straße").map { ($0.id, $0.value) })
        #expect(unicodeItems["case-camel"] == "überStraße")
        #expect(unicodeItems["case-title"] == "Über Straße")

        // UPPERCASE & lowercase preserve raw punctuation and separators
        let punctItems = Dictionary(uniqueKeysWithValues: CaseConverter.convert("  Hello, World!  ").map { ($0.id, $0.value) })
        #expect(punctItems["case-upper"] == "HELLO, WORLD!")
        #expect(punctItems["case-lower"] == "hello, world!")
        #expect(punctItems["case-snake"] == "hello_world")

        // Empty & punctuation-only inputs return empty
        #expect(CaseConverter.convert("").isEmpty)
        #expect(CaseConverter.convert("   \n  ").isEmpty)
        #expect(CaseConverter.convert("---!!!").isEmpty)

        // Auto-fill sanitization
        #expect(CaseConverter.sanitizedAutoFill("hello\n  world\t!") == "hello world !")
        #expect(CaseConverter.sanitizedAutoFill("   \n  ") == nil)
        #expect(CaseConverter.sanitizedAutoFill(String(repeating: "a", count: 500))?.count == 500)
        #expect(CaseConverter.sanitizedAutoFill(String(repeating: "a", count: 501)) == nil)
    }

    @Test @MainActor func caseConverterViewModelNavigationAndSearch() {
        let suiteName = "cmdbar.test.case.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.developerToolsAutoFillSelectedText = false
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search finds Case Converter
        vm.query = "case converter"
        #expect(vm.results.first?.title == "Case Converter")
        #expect(RecentCommandID.identifier(for: .caseConverterSubcommand) == "developer-tools:case")

        // Enter from Developer Tools
        vm.enterRootCommand(.developerTools)
        vm.enterCaseConverter()
        #expect(vm.isShowingCaseConverter == true)
        #expect(vm.breadcrumbTitle == "Case Converter")
        #expect(vm.results.isEmpty)
        #expect(vm.emptyStateMessage == "Enter text to convert between cases")

        // Entering text populates all 13 rows
        vm.query = "hello_world"
        #expect(vm.results.count == 13)
        #expect(vm.results.first?.title == "helloWorld")
        #expect(vm.results.first?.subtitle == "camelCase")
        #expect(vm.emptyStateMessage == nil)

        // Punctuation-only input shows empty state
        vm.query = "---"
        #expect(vm.results.isEmpty)
        #expect(vm.emptyStateMessage == "Enter text with letters or numbers to convert")

        // Back returns to Developer Tools
        vm.navigateBack()
        #expect(vm.isShowingCaseConverter == false)
        #expect(vm.activeRootCommand == .developerTools)
    }

    // MARK: - Apps Settings & Custom Search Paths

    @Test @MainActor func appsUsesConfiguredSearchPathsAndDirectShortcutScope() throws {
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
        settings.appsHotkey = HotkeyCombo(keyCode: 0, modifiers: 2048)

        // Verify persistence
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.appSearchPaths == [tempDir.path])
        #expect(reloaded.appsHotkey == HotkeyCombo(keyCode: 0, modifiers: 2048))

        let apps = Apps(searchPaths: reloaded.appSearchPaths)
        #expect(apps.apps.count == 1)
        #expect(apps.apps[0].name == "TestUtility")

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.prepareForShow(previousApp: nil, initialRootCommand: .apps)
        #expect(vm.activeRootCommand == .apps)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].title == "TestUtility")
    }

    @Test @MainActor func clipboardHotkeyPersistsAndOpensScopedView() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let combo = HotkeyCombo(keyCode: 9, modifiers: 2048)
        settings.clipboardHotkey = combo

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.clipboardHotkey == combo)

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        clipboardStore.addText("copied snippet", sourceApp: "Notes", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.prepareForShow(previousApp: nil, initialRootCommand: .clipboard)
        #expect(vm.activeRootCommand == .clipboard)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].title == "copied snippet")
    }

    @Test @MainActor func windowManagerSettingsPersistAndWindowSwitcherExcludesLayouts() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.windowCenterWidthPercent == 75)
        #expect(settings.windowCenterHeightPercent == 75)

        let switcherCombo = HotkeyCombo(keyCode: 13, modifiers: 2048)
        let leftHalfCombo = HotkeyCombo(keyCode: 123, modifiers: 2048)
        settings.windowSwitcherHotkey = switcherCombo
        settings.windowLayoutHotkeys[WindowLayoutAction.leftHalf.rawValue] = leftHalfCombo
        settings.windowCenterWidthPercent = 50
        settings.windowCenterHeightPercent = 60

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.windowSwitcherHotkey == switcherCombo)
        #expect(reloaded.windowLayoutHotkeys[WindowLayoutAction.leftHalf.rawValue] == leftHalfCombo)
        #expect(reloaded.windowCenterWidthPercent == 50)
        #expect(reloaded.windowCenterHeightPercent == 60)

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Regular Windows mode shows "Window: Switch" first + layout actions (no inline open windows)
        vm.enterRootCommand(.windows)
        #expect(vm.windowSwitcherOnly == false)
        #expect(vm.results.first?.title == "Window: Switch")
        #expect(vm.results.contains { $0.category == .windowAction })
        #expect(vm.results.allSatisfy {
            if case .openWindow = $0.kind { return false }
            return true
        })

        // Window: Switch mode shows only open windows (excludes layout actions)
        vm.prepareForShow(previousApp: nil, initialRootCommand: .windows, windowSwitcherOnly: true)
        #expect(vm.activeRootCommand == .windows)
        #expect(vm.windowSwitcherOnly == true)
        #expect(vm.breadcrumbTitle == "Window: Switch")
        #expect(vm.results.allSatisfy { $0.category == .openWindow })

        // Esc in Window: Switch goes back to Windows, then to root
        vm.navigateBack()
        #expect(vm.activeRootCommand == .windows)
        #expect(vm.windowSwitcherOnly == false)
        #expect(vm.results.first?.title == "Window: Switch")

        vm.navigateBack()
        #expect(vm.activeRootCommand == nil)
    }

    // MARK: - Safari

    @Test func safariParsesTabsOutputAndBookmarksPlist() throws {
        let rawTabs = "1\u{1F}1\u{1F}Apple\u{1F}https://www.apple.com\u{1E}1\u{1F}2\u{1F}GitHub\u{1F}https://github.com\u{1E}"
        let tabs = Safari.parseTabsOutput(rawTabs)
        #expect(tabs.count == 2)
        #expect(tabs[0].windowIndex == 1)
        #expect(tabs[0].tabIndex == 1)
        #expect(tabs[0].title == "Apple")
        #expect(tabs[0].url == "https://www.apple.com")
        #expect(tabs[1].title == "GitHub")

        let plistDict: [String: Any] = [
            "Children": [
                [
                    "Title": "BookmarksBar",
                    "WebBookmarkType": "WebBookmarkTypeList",
                    "Children": [
                        [
                            "WebBookmarkType": "WebBookmarkTypeLeaf",
                            "URLString": "https://swift.org",
                            "URIDictionary": ["title": "Swift.org"],
                        ],
                        [
                            "Title": "Dev",
                            "WebBookmarkType": "WebBookmarkTypeList",
                            "Children": [
                                [
                                    "WebBookmarkType": "WebBookmarkTypeLeaf",
                                    "URLString": "https://developer.apple.com",
                                    "URIDictionary": ["title": "Apple Developer"],
                                ],
                            ],
                        ],
                    ],
                ],
                [
                    "Title": "History",
                    "WebBookmarkType": "WebBookmarkTypeList",
                    "Children": [
                        [
                            "WebBookmarkType": "WebBookmarkTypeLeaf",
                            "URLString": "https://ignored.example",
                            "URIDictionary": ["title": "Ignored History"],
                        ],
                    ],
                ],
                [
                    "Title": "com.apple.ReadingList",
                    "WebBookmarkType": "WebBookmarkTypeList",
                    "Children": [
                        [
                            "WebBookmarkType": "WebBookmarkTypeLeaf",
                            "URLString": "https://older.example/article",
                            "URIDictionary": ["title": "Older Article"],
                            "ReadingList": [
                                "DateAdded": Date(timeIntervalSince1970: 1_700_000_000),
                                "PreviewText": "First saved article",
                            ],
                        ],
                        [
                            "WebBookmarkType": "WebBookmarkTypeLeaf",
                            "URLString": "https://newer.example/post",
                            "URIDictionary": ["title": "Newer Post"],
                            "ReadingList": [
                                "DateAdded": Date(timeIntervalSince1970: 1_710_000_000),
                                "PreviewText": "Most recent article",
                            ],
                        ],
                    ],
                ],
            ],
        ]

        let data = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .binary, options: 0)
        let bookmarks = Safari.parseBookmarksPlist(data: data)
        #expect(bookmarks.count == 2)
        #expect(bookmarks[0].title == "Swift.org")
        #expect(bookmarks[0].folderPath == "Favorites")
        #expect(bookmarks[1].title == "Apple Developer")
        #expect(bookmarks[1].folderPath == "Favorites › Dev")

        let readingList = Safari.parseReadingListPlist(data: data)
        #expect(readingList.count == 2)
        #expect(readingList[0].title == "Newer Post")
        #expect(readingList[0].url == "https://newer.example/post")
        #expect(readingList[0].previewText == "Most recent article")
        #expect(readingList[1].title == "Older Article")
    }

    @Test @MainActor func safariSettingsPersistAndSubcommandNavigationWorks() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let tabsCombo = HotkeyCombo(keyCode: 17, modifiers: 2048)
        let bmCombo = HotkeyCombo(keyCode: 11, modifiers: 2048)
        let rlCombo = HotkeyCombo(keyCode: 15, modifiers: 2048)
        let historyCombo = HotkeyCombo(keyCode: 4, modifiers: 2048)
        settings.safariTabsHotkey = tabsCombo
        settings.safariBookmarksHotkey = bmCombo
        settings.safariReadingListHotkey = rlCombo
        settings.safariHistoryHotkey = historyCombo

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.safariTabsHotkey == tabsCombo)
        #expect(reloaded.safariBookmarksHotkey == bmCombo)
        #expect(reloaded.safariReadingListHotkey == rlCombo)
        #expect(reloaded.safariHistoryHotkey == historyCombo)

        let snapshot = reloaded.makeSnapshot()
        #expect(snapshot.safariHistoryHotkey == historyCombo)

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.enterRootCommand(.safari)
        #expect(vm.activeRootCommand == .safari)
        #expect(vm.results.map(\.title) == ["Safari: Tabs", "Safari: Bookmarks", "Safari: Reading List", "Safari: History"])

        vm.enterSafariSubcommand(.readingList)
        #expect(vm.activeSafariSubcommand == .readingList)
        #expect(vm.breadcrumbTitle == "Safari: Reading List")

        vm.navigateBack()
        #expect(vm.activeSafariSubcommand == nil)
        #expect(vm.activeRootCommand == .safari)

        vm.enterSafariSubcommand(.history)
        #expect(vm.activeSafariSubcommand == .history)
        #expect(vm.breadcrumbTitle == "Safari: History")
        #expect(vm.activeSafariHistoryRange == .allTime)
        #expect(vm.footerHints.contains { $0.key == "⇥" && $0.label == "Range" })

        vm.cycleSafariHistoryRange(by: 1)
        #expect(vm.activeSafariHistoryRange == .today)
        vm.cycleSafariHistoryRange(by: 1)
        #expect(vm.activeSafariHistoryRange == .yesterday)
        vm.cycleSafariHistoryRange(by: -1)
        #expect(vm.activeSafariHistoryRange == .today)
        vm.cycleSafariHistoryRange(by: -1)
        #expect(vm.activeSafariHistoryRange == .allTime)

        vm.navigateBack()
        #expect(vm.activeSafariSubcommand == nil)
        #expect(vm.activeRootCommand == .safari)

        vm.navigateBack()
        #expect(vm.activeRootCommand == nil)
    }

    @Test func safariHistorySearchOrdersMergesProfilesAndMatchesTokens() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-safari-history-\(UUID().uuidString)", isDirectory: true)
        let safariDir = tempDir.appendingPathComponent("Safari", isDirectory: true)
        let containerSafariDir = tempDir.appendingPathComponent("ContainerSafari", isDirectory: true)
        let profileDir = containerSafariDir.appendingPathComponent("Profiles/WorkProfile", isDirectory: true)
        try FileManager.default.createDirectory(at: safariDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: profileDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let defaultDBPath = safariDir.appendingPathComponent("History.db").path
        let profileDBPath = profileDir.appendingPathComponent("History.db").path

        func createHistoryDB(at path: String, setupSQL: String) throws {
            var db: OpaquePointer?
            #expect(sqlite3_open(path, &db) == SQLITE_OK)
            defer { sqlite3_close(db) }
            let schemaSQL = """
                CREATE TABLE history_items (
                    id INTEGER PRIMARY KEY,
                    url TEXT NOT NULL UNIQUE,
                    visit_count INTEGER NOT NULL DEFAULT 0
                );
                CREATE TABLE history_visits (
                    id INTEGER PRIMARY KEY,
                    history_item INTEGER NOT NULL,
                    visit_time REAL NOT NULL,
                    title TEXT
                );
                """
            #expect(sqlite3_exec(db, schemaSQL, nil, nil, nil) == SQLITE_OK)
            #expect(sqlite3_exec(db, setupSQL, nil, nil, nil) == SQLITE_OK)
        }

        try createHistoryDB(
            at: defaultDBPath,
            setupSQL: """
                INSERT INTO history_items (id, url, visit_count) VALUES
                    (1, 'https://swift.org/documentation/', 5),
                    (2, 'https://example.com/100%_test', 2),
                    (3, 'https://untitled.example.com', 1);
                INSERT INTO history_visits (id, history_item, visit_time, title) VALUES
                    (1, 1, 700000000.0, 'Swift Documentation'),
                    (2, 1, 700000500.0, NULL),
                    (3, 2, 700000300.0, 'Percent_Literal Guide'),
                    (4, 3, 700000100.0, '   ');
                """
        )

        try createHistoryDB(
            at: profileDBPath,
            setupSQL: """
                INSERT INTO history_items (id, url, visit_count) VALUES
                    (1, 'https://swift.org/documentation/', 3),
                    (2, 'https://github.com/ricoberger/CmdBar', 10);
                INSERT INTO history_visits (id, history_item, visit_time, title) VALUES
                    (1, 1, 700000900.0, 'Swift Docs Updated'),
                    (2, 2, 700000800.0, 'CmdBar Repository');
                """
        )

        let discovered = Safari.defaultHistoryPaths(
            safariDirectory: safariDir,
            containerSafariDirectory: containerSafariDir
        ).map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
        let expectedPaths = [defaultDBPath, profileDBPath]
            .map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
        #expect(discovered == expectedPaths)

        // Empty query merges profiles, deduplicates by URL, sums visit counts, and sorts by latest visit
        let allResult = Safari.searchHistory(query: "", limit: 20, databasePaths: discovered)
        guard case .success(let allItems) = allResult else {
            Issue.record("Expected .success from Safari.searchHistory")
            return
        }
        #expect(allItems.count == 4)
        #expect(allItems[0].url == "https://swift.org/documentation/")
        #expect(allItems[0].title == "Swift Docs Updated")
        #expect(allItems[0].visitCount == 8)
        #expect(allItems[1].url == "https://github.com/ricoberger/CmdBar")
        #expect(allItems[2].url == "https://example.com/100%_test")
        #expect(allItems[3].url == "https://untitled.example.com")
        #expect(allItems[3].title == "https://untitled.example.com")

        // Multi-token query matches across title and URL
        let tokenResult = Safari.searchHistory(query: "cmdbar github", limit: 20, databasePaths: discovered)
        guard case .success(let tokenItems) = tokenResult else {
            Issue.record("Expected .success for token query")
            return
        }
        #expect(tokenItems.map(\.url) == ["https://github.com/ricoberger/CmdBar"])

        // Wildcard characters % and _ are escaped literally in LIKE queries
        let wildcardResult = Safari.searchHistory(query: "100%_test", limit: 20, databasePaths: discovered)
        guard case .success(let wildcardItems) = wildcardResult else {
            Issue.record("Expected .success for wildcard query")
            return
        }
        #expect(wildcardItems.map(\.url) == ["https://example.com/100%_test"])

        // AI Built-in Tools exposes search_history as a read-only Safari tool
        let safariTools = AIBuiltInToolRegistry.specs(for: .safari)
        let historyTool = safariTools.first { $0.name == "search_history" }
        #expect(historyTool != nil)
        #expect(historyTool?.isWrite == false)
    }

    @Test func safariHistoryRangeFiltersByVisitTimestamp() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-safari-range-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let dbPath = tempDir.appendingPathComponent("History.db").path
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 4, day: 20, hour: 15, minute: 0))!

        let todayVisit = calendar.date(from: DateComponents(year: 2026, month: 4, day: 20, hour: 9, minute: 0))!
        let yesterdayVisit = calendar.date(from: DateComponents(year: 2026, month: 4, day: 19, hour: 18, minute: 0))!
        let fiveDaysAgoVisit = calendar.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 12, minute: 0))!
        let twentyDaysAgoVisit = calendar.date(from: DateComponents(year: 2026, month: 3, day: 31, hour: 12, minute: 0))!
        let oldVisit = calendar.date(from: DateComponents(year: 2026, month: 1, day: 10, hour: 12, minute: 0))!

        var db: OpaquePointer?
        #expect(sqlite3_open(dbPath, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        let sql = """
            CREATE TABLE history_items (
                id INTEGER PRIMARY KEY,
                url TEXT NOT NULL UNIQUE,
                visit_count INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE history_visits (
                id INTEGER PRIMARY KEY,
                history_item INTEGER NOT NULL,
                visit_time REAL NOT NULL,
                title TEXT
            );
            INSERT INTO history_items (id, url, visit_count) VALUES
                (1, 'https://today.example.com', 2),
                (2, 'https://yesterday.example.com', 1),
                (3, 'https://week.example.com', 1),
                (4, 'https://month.example.com', 1),
                (5, 'https://old.example.com', 1);
            INSERT INTO history_visits (id, history_item, visit_time, title) VALUES
                (1, 1, \(todayVisit.timeIntervalSinceReferenceDate), 'Today Page'),
                (2, 1, \(yesterdayVisit.timeIntervalSinceReferenceDate), 'Today Page'),
                (3, 2, \(yesterdayVisit.timeIntervalSinceReferenceDate), 'Yesterday Page'),
                (4, 3, \(fiveDaysAgoVisit.timeIntervalSinceReferenceDate), 'Week Page'),
                (5, 4, \(twentyDaysAgoVisit.timeIntervalSinceReferenceDate), 'Month Page'),
                (6, 5, \(oldVisit.timeIntervalSinceReferenceDate), 'Old Page');
            """
        #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)

        func urls(for range: SafariHistoryRange) -> [String] {
            guard case .success(let items) = Safari.searchHistory(
                range: range,
                limit: 20,
                databasePaths: [dbPath],
                now: now,
                calendar: calendar
            ) else {
                Issue.record("Expected .success for range \(range)")
                return []
            }
            return items.map(\.url)
        }

        #expect(urls(for: .today) == ["https://today.example.com"])
        #expect(Set(urls(for: .yesterday)) == Set(["https://today.example.com", "https://yesterday.example.com"]))
        #expect(urls(for: .last7Days) == [
            "https://today.example.com",
            "https://yesterday.example.com",
            "https://week.example.com",
        ])
        #expect(urls(for: .last30Days) == [
            "https://today.example.com",
            "https://yesterday.example.com",
            "https://week.example.com",
            "https://month.example.com",
        ])
        #expect(urls(for: .allTime).count == 5)
    }

    // MARK: - Calculator

    @Test func calculatorEvaluatesArithmeticPercentagesFunctionsAndRejectsPlainNumbers() {
        #expect(Calculator.evaluate("2 + 2")?.formattedValue == "4")
        #expect(Calculator.evaluate("(10 + 5) * 3")?.formattedValue == "45")
        #expect(Calculator.evaluate("2^3^2")?.formattedValue == "512")
        #expect(Calculator.evaluate("0.1 + 0.2")?.formattedValue == "0.3")
        #expect(Calculator.evaluate("15% of 200")?.formattedValue == "30")
        #expect(Calculator.evaluate("200 * 15%")?.formattedValue == "30")
        #expect(Calculator.evaluate("sqrt(144)")?.formattedValue == "12")
        #expect(Calculator.evaluate("round(pi)")?.formattedValue == "3")
        #expect(Calculator.evaluate("-5 + 12")?.formattedValue == "7")
        #expect(Calculator.evaluate("2(3 + 4)")?.formattedValue == "14")

        // Division by zero, invalid syntax, and plain numbers return nil
        #expect(Calculator.evaluate("10 / 0") == nil)
        #expect(Calculator.evaluate("2026") == nil)
        #expect(Calculator.evaluate("Safari") == nil)
    }

    @Test @MainActor func calculatorResultAppearsAtTopOfRootSearch() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "21 * 2"
        #expect(vm.results.first?.category == .calculator)
        #expect(vm.results.first?.title == "42")
        #expect(vm.results.first?.subtitle == "= 21 * 2")
        #expect(settings.autoPasteOnSelect == true)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        settings.autoPasteOnSelect = false
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])
    }

    // MARK: - Unit Converter

    @Test func unitConverterSupportsConnectorsCategoriesCaseSensitivityAndRejectsInvalidQueries() {
        // Connectors (`in`, `to`, `as`, `->` with/without spaces) and `in` as inch
        #expect(UnitConverter.convert("1m in cm")?.formattedOutput == "100 cm")
        #expect(UnitConverter.convert("1 m to cm")?.formattedOutput == "100 cm")
        #expect(UnitConverter.convert("1m as cm")?.formattedOutput == "100 cm")
        #expect(UnitConverter.convert("1m -> cm")?.formattedOutput == "100 cm")
        #expect(UnitConverter.convert("1m->cm")?.formattedOutput == "100 cm")
        #expect(UnitConverter.convert("10 in to cm")?.formattedOutput == "25.4 cm")
        #expect(UnitConverter.convert("10 in in cm")?.formattedOutput == "25.4 cm")
        #expect(UnitConverter.convert("2.54 cm in in")?.formattedOutput == "1 in")

        // Length & precision (up to 4 fractional digits)
        #expect(UnitConverter.convert("1m to ft")?.formattedOutput == "3.2808 ft")
        #expect(UnitConverter.convert("1 nm to m")?.formattedOutput == "1e-09 m")

        // Mass
        #expect(UnitConverter.convert("2.5 kg to g")?.formattedOutput == "2500 g")
        #expect(UnitConverter.convert("1 lb to oz")?.formattedOutput == "16 oz")

        // Temperature (affine & negative values)
        #expect(UnitConverter.convert("0c to f")?.formattedOutput == "32 °F")
        #expect(UnitConverter.convert("72f to c")?.formattedOutput == "22.2222 °C")
        #expect(UnitConverter.convert("-40c to f")?.formattedOutput == "-40 °F")
        #expect(UnitConverter.convert("0 c to k")?.formattedOutput == "273.15 K")

        // Area
        #expect(UnitConverter.convert("1 ha to m2")?.formattedOutput == "10000 m²")
        #expect(UnitConverter.convert("10 sq ft to m2")?.formattedOutput == "0.929 m²")

        // Volume (US default + explicit Imperial)
        #expect(UnitConverter.convert("1.5 L to ml")?.formattedOutput == "1500 mL")
        #expect(UnitConverter.convert("1 gal to L")?.formattedOutput == "3.7854 L")
        #expect(UnitConverter.convert("1 imp gal to L")?.formattedOutput == "4.5461 L")
        #expect(UnitConverter.convert("10 fl oz to ml")?.formattedOutput == "295.7353 mL")

        // Speed
        #expect(UnitConverter.convert("36 km/h to m/s")?.formattedOutput == "10 m/s")
        #expect(UnitConverter.convert("60 mph to km/h")?.formattedOutput == "96.5606 km/h")

        // Duration
        #expect(UnitConverter.convert("1.5 h to min")?.formattedOutput == "90 min")
        #expect(UnitConverter.convert("1 d to h")?.formattedOutput == "24 h")
        #expect(UnitConverter.convert("1 yr to d")?.formattedOutput == "365 d")

        // Data: exact-case b/B & Mb/MB, lowercase mb -> megabytes, SI decimal vs IEC binary
        #expect(UnitConverter.convert("1B to b")?.formattedOutput == "8 b")
        #expect(UnitConverter.convert("8b to B")?.formattedOutput == "1 B")
        #expect(UnitConverter.convert("100Mb to MB")?.formattedOutput == "12.5 MB")
        #expect(UnitConverter.convert("100mbit to mb")?.formattedOutput == "12.5 MB")
        #expect(UnitConverter.convert("100mb to gb")?.formattedOutput == "0.1 GB")
        #expect(UnitConverter.convert("1024 KiB to MiB")?.formattedOutput == "1 MiB")
        #expect(UnitConverter.convert("1 GiB to MiB")?.formattedOutput == "1024 MiB")
        #expect(UnitConverter.convert("1 GB to GiB")?.formattedOutput == "0.9313 GiB")

        // Energy, Power, Pressure, Angle, Frequency, Fuel Efficiency
        #expect(UnitConverter.convert("1 kWh to kJ")?.formattedOutput == "3600 kJ")
        #expect(UnitConverter.convert("1 kcal to cal")?.formattedOutput == "1000 cal")
        #expect(UnitConverter.convert("1000 mW to W")?.formattedOutput == "1 W")
        #expect(UnitConverter.convert("1 MW to kW")?.formattedOutput == "1000 kW")
        #expect(UnitConverter.convert("1 atm to hPa")?.formattedOutput == "1013.25 hPa")
        #expect(UnitConverter.convert("1 turn to deg")?.formattedOutput == "360°")
        #expect(UnitConverter.convert("180 deg to rad")?.formattedOutput == "3.1416 rad")
        #expect(UnitConverter.convert("1 GHz to MHz")?.formattedOutput == "1000 MHz")
        #expect(UnitConverter.convert("60 rpm to Hz")?.formattedOutput == "1 Hz")
        #expect(UnitConverter.convert("10 L/100km to km/L")?.formattedOutput == "10 km/L")
        #expect(UnitConverter.convert("30 mpg to L/100km")?.formattedOutput == "7.8405 L/100km")

        // Rejects bare values, mismatched categories, invalid numbers, and math expressions
        #expect(UnitConverter.convert("1m") == nil)
        #expect(UnitConverter.convert("72f") == nil)
        #expect(UnitConverter.convert("1m to kg") == nil)
        #expect(UnitConverter.convert("1 foo to bar") == nil)
        #expect(UnitConverter.convert("0 mpg to L/100km") == nil)
        #expect(UnitConverter.convert("(2 + 3) km to m") == nil)
        #expect(UnitConverter.convert("2026") == nil)
    }

    @Test @MainActor func unitConverterResultAppearsAtTopOfRootSearch() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "1m in cm"
        #expect(vm.results.first?.category == .converter)
        #expect(vm.results.first?.title == "100 cm")
        #expect(vm.results.first?.subtitle == "= 1 m")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        settings.autoPasteOnSelect = false
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])
    }

    @Test func epochConverterHandlesBareTimestampsISODatesNowAndExplicitTargets() {
        let fixedNow = Date(timeIntervalSince1970: 1_700_003_600) // 2023-11-14T23:13:20Z
        let tzPlus1 = TimeZone(secondsFromGMT: 3600)!

        // Bare 10-digit seconds -> Local + UTC (2 rows)
        let bareSec = UnitConverter.convertAll("1700000000", now: fixedNow, timeZone: tzPlus1)
        #expect(bareSec.count == 2)
        #expect(bareSec[0].formattedOutput == "2023-11-14 23:13:20 GMT+1")
        #expect(bareSec[0].subtitle == "= 1700000000 (s) · Local · 1h ago")
        #expect(bareSec[1].formattedOutput == "2023-11-14T22:13:20Z")
        #expect(bareSec[1].subtitle == "= 1700000000 (s) · UTC · 1h ago")

        // Bare 13-digit milliseconds (preserves non-zero .SSS)
        let bareMs = UnitConverter.convertAll("1700000000123", now: fixedNow, timeZone: tzPlus1)
        #expect(bareMs.count == 2)
        #expect(bareMs[1].formattedOutput == "2023-11-14T22:13:20.123Z")

        // Bare 16-digit microseconds & 19-digit nanoseconds
        let bareUs = UnitConverter.convertAll("1700000000000000", now: fixedNow, timeZone: tzPlus1)
        #expect(bareUs.count == 2)
        #expect(bareUs[1].formattedOutput == "2023-11-14T22:13:20Z")
        let bareNs = UnitConverter.convertAll("1700000000000000000", now: fixedNow, timeZone: tzPlus1)
        #expect(bareNs.count == 2)
        #expect(bareNs[1].formattedOutput == "2023-11-14T22:13:20Z")

        // Bare ISO datetime -> Unix seconds + milliseconds (2 rows)
        let bareISO = UnitConverter.convertAll("2023-11-14T22:13:20Z", now: fixedNow, timeZone: tzPlus1)
        #expect(bareISO.count == 2)
        #expect(bareISO[0].formattedOutput == "1700000000")
        #expect(bareISO[1].formattedOutput == "1700000000000")

        // Naive datetime uses local timezone (GMT+1 -> 23:13:20+01:00 == 1700000000)
        let naiveLocal = UnitConverter.convertAll("2023-11-14 23:13:20", now: fixedNow, timeZone: tzPlus1)
        #expect(naiveLocal.count == 2)
        #expect(naiveLocal[0].formattedOutput == "1700000000")

        // Explicit UTC suffix overrides local timezone
        let explicitUTC = UnitConverter.convertAll("2023-11-14 22:13:20 UTC to unix", now: fixedNow, timeZone: tzPlus1)
        #expect(explicitUTC.count == 1)
        #expect(explicitUTC[0].formattedOutput == "1700000000")

        // Date-only interpreted as local midnight
        let dateOnly = UnitConverter.convertAll("2023-11-14 to unix", now: fixedNow, timeZone: tzPlus1)
        #expect(dateOnly.count == 1)
        #expect(dateOnly[0].formattedOutput == "1699916400")

        // Bare `epoch` and `unix` + `now to ...`
        let bareEpoch = UnitConverter.convertAll("epoch", now: fixedNow, timeZone: tzPlus1)
        #expect(bareEpoch.count == 2)
        #expect(bareEpoch[0].formattedOutput == "1700003600")
        #expect(bareEpoch[1].formattedOutput == "1700003600000")

        let nowMs = UnitConverter.convertAll("now to ms", now: fixedNow, timeZone: tzPlus1)
        #expect(nowMs.count == 1)
        #expect(nowMs[0].formattedOutput == "1700003600000")

        let nowIso = UnitConverter.convertAll("now -> iso", now: fixedNow, timeZone: tzPlus1)
        #expect(nowIso.count == 1)
        #expect(nowIso[0].formattedOutput == "2023-11-14T23:13:20Z")

        // Explicit edge timestamps (`0`, negative, 9-digit Y2K, decimal, explicit unit)
        #expect(UnitConverter.convertAll("0 to utc", now: fixedNow, timeZone: tzPlus1).first?.formattedOutput == "1970-01-01T00:00:00Z")
        #expect(UnitConverter.convertAll("-86400 to utc", now: fixedNow, timeZone: tzPlus1).first?.formattedOutput == "1969-12-31T00:00:00Z")
        #expect(UnitConverter.convertAll("946684800 to utc", now: fixedNow, timeZone: tzPlus1).first?.formattedOutput == "2000-01-01T00:00:00Z")
        #expect(UnitConverter.convertAll("1700000000.5 to iso", now: fixedNow, timeZone: tzPlus1).first?.formattedOutput == "2023-11-14T22:13:20.500Z")
        #expect(UnitConverter.convertAll("1700000000000 ms to utc", now: fixedNow, timeZone: tzPlus1).first?.formattedOutput == "2023-11-14T22:13:20Z")

        // Rejects short numbers, invalid dates, bare `now`, and ambiguous `5 to s`
        #expect(UnitConverter.convertAll("2026", now: fixedNow, timeZone: tzPlus1).isEmpty)
        #expect(UnitConverter.convertAll("8080", now: fixedNow, timeZone: tzPlus1).isEmpty)
        #expect(UnitConverter.convertAll("123456", now: fixedNow, timeZone: tzPlus1).isEmpty)
        #expect(UnitConverter.convertAll("now", now: fixedNow, timeZone: tzPlus1).isEmpty)
        #expect(UnitConverter.convertAll("5 to s", now: fixedNow, timeZone: tzPlus1).isEmpty)
        #expect(UnitConverter.convertAll("2026-02-30", now: fixedNow, timeZone: tzPlus1).isEmpty)
    }

    @Test @MainActor func epochConverterShowsTwoRowsInRootSearchForBareTimestamp() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "1700000000"
        #expect(vm.results.count >= 2)
        #expect(vm.results[0].category == .converter)
        #expect(vm.results[1].category == .converter)
        #expect(vm.results[1].title == "2023-11-14T22:13:20Z")
    }

    @Test func currencyConverterHandlesCodesSymbolsNamesAndFormatting() {
        let rates = CurrencyRates(
            base: "EUR",
            date: "2026-04-17",
            rates: [
                "USD": 1.10,
                "GBP": 0.85,
                "CHF": 0.96,
                "JPY": 165.0,
            ],
            fetchedAt: Date()
        )

        let usdToEur = UnitConverter.convertAll("100 usd to eur", currencyRates: rates)
        #expect(usdToEur.count == 1)
        #expect(usdToEur[0].formattedOutput == "90.91 EUR")
        #expect(usdToEur[0].subtitle == "= 100 USD · 1 USD = 0.9091 EUR (2026-04-17)")

        let leadingDollar = UnitConverter.convertAll("$100 in eur", currencyRates: rates)
        #expect(leadingDollar.first?.formattedOutput == "90.91 EUR")

        let leadingEuro = UnitConverter.convertAll("€50 -> usd", currencyRates: rates)
        #expect(leadingEuro.first?.formattedOutput == "55.00 USD")

        let leadingPound = UnitConverter.convertAll("£85 as eur", currencyRates: rates)
        #expect(leadingPound.first?.formattedOutput == "100.00 EUR")

        // Thousand separators & zero-decimal currency (JPY)
        let thousandToJpy = UnitConverter.convertAll("1,000 eur to jpy", currencyRates: rates)
        #expect(thousandToJpy.first?.formattedOutput == "165000 JPY")

        // Currency names
        let names = UnitConverter.convertAll("100 euros in dollars", currencyRates: rates)
        #expect(names.first?.formattedOutput == "110.00 USD")

        // Explicit target required; bare currency rejected
        #expect(UnitConverter.convertAll("$100", currencyRates: rates).isEmpty)
        #expect(UnitConverter.convertAll("100 usd", currencyRates: rates).isEmpty)

        // Detection helper for lazy fetching
        #expect(CurrencyConverter.looksLikeCurrencyQuery("100 usd to eur"))
        #expect(CurrencyConverter.looksLikeCurrencyQuery("$50 -> chf"))
        #expect(!CurrencyConverter.looksLikeCurrencyQuery("100 m to cm"))
        #expect(!CurrencyConverter.looksLikeCurrencyQuery("$100"))

        // Physical units still take precedence
        #expect(UnitConverter.convertAll("10 ft to m", currencyRates: rates).first?.formattedOutput == "3.048 m")
    }

    @Test func timeZoneConverterHandlesCitiesCountriesAndTimeConversions() {
        // 2026-04-17T12:00:00Z (Friday, CEST active in Europe/Berlin = UTC+2, EDT in New York = UTC-4)
        let fixedNow = Date(timeIntervalSince1970: 1_776_427_200)
        let berlin = TimeZone(identifier: "Europe/Berlin")!

        // World clock: single city
        let tokyo = UnitConverter.convertAll("time in tokyo", now: fixedNow, timeZone: berlin)
        #expect(tokyo.count == 1)
        #expect(tokyo[0].formattedOutput == "21:00 JST")
        #expect(tokyo[0].subtitle.contains("Tokyo"))
        #expect(tokyo[0].subtitle.contains("UTC+9"))
        #expect(tokyo[0].subtitle.contains("+7h from local"))

        // World clock: single-timezone country matching local timezone
        let germany = UnitConverter.convertAll("time in germany", now: fixedNow, timeZone: berlin)
        #expect(germany.count == 1)
        #expect(germany[0].formattedOutput == "14:00 CEST")
        #expect(germany[0].subtitle.contains("same as local"))

        // World clock: multi-timezone country
        let usa = UnitConverter.convertAll("time in usa", now: fixedNow, timeZone: berlin)
        #expect(usa.count == 4)
        #expect(usa[0].formattedOutput == "08:00 EDT")
        #expect(usa[3].formattedOutput == "05:00 PDT")

        // `now in <place>`
        let nowLondon = UnitConverter.convertAll("now in london", now: fixedNow, timeZone: berlin)
        #expect(nowLondon.count == 1)
        #expect(nowLondon[0].formattedOutput == "13:00 BST")

        // Explicit timezone conversion: 12h & 24h
        let nycToBerlin = UnitConverter.convertAll("3pm nyc in berlin", now: fixedNow, timeZone: berlin)
        #expect(nycToBerlin.count == 1)
        #expect(nycToBerlin[0].formattedOutput == "21:00 CEST")

        let utcToTokyo = UnitConverter.convertAll("15:00 utc to tokyo", now: fixedNow, timeZone: berlin)
        #expect(utcToTokyo.count == 1)
        #expect(utcToTokyo[0].formattedOutput == "00:00 JST")
        #expect(utcToTokyo[0].subtitle.contains("Sat, Apr 18"))

        // Default local source: `<time> in <place>` (15:00 Berlin CEST -> 22:00 Tokyo JST)
        let localToTokyo = UnitConverter.convertAll("15:00 in tokyo", now: fixedNow, timeZone: berlin)
        #expect(localToTokyo.count == 1)
        #expect(localToTokyo[0].formattedOutput == "22:00 JST")

        // Unknown place returns empty
        #expect(UnitConverter.convertAll("time in atlantisxyz", now: fixedNow, timeZone: berlin).isEmpty)
    }

    @Test func dateDurationConverterHandlesUntilSinceFormatsAndUnits() {
        // 2026-04-17T12:00:00Z (Friday, April 17, 2026)
        let fixedNow = Date(timeIntervalSince1970: 1_776_427_200)
        let utc = TimeZone(secondsFromGMT: 0)!

        // Natural calendar breakdown
        let untilEOY = UnitConverter.convertAll("time until 2026-12-31", now: fixedNow, timeZone: utc)
        #expect(untilEOY.count == 1)
        #expect(untilEOY[0].formattedOutput == "8 months, 14 days")
        #expect(untilEOY[0].subtitle.contains("258 days"))

        // Specific units
        #expect(UnitConverter.convertAll("days until 2026-12-31", now: fixedNow, timeZone: utc).first?.formattedOutput == "258 days")
        #expect(UnitConverter.convertAll("weeks until 2026-05-01", now: fixedNow, timeZone: utc).first?.formattedOutput == "2 weeks")
        #expect(UnitConverter.convertAll("days until tomorrow", now: fixedNow, timeZone: utc).first?.formattedOutput == "1 day")

        // Time-of-day targets
        #expect(UnitConverter.convertAll("time until 17:00", now: fixedNow, timeZone: utc).first?.formattedOutput == "5 hours")
        #expect(UnitConverter.convertAll("hours until 5pm", now: fixedNow, timeZone: utc).first?.formattedOutput == "5 hours")

        // European dot DMY, US slash MDY, month names, rolling year, weekdays & holidays
        #expect(UnitConverter.convertAll("days until 25.12.2026", now: fixedNow, timeZone: utc).first?.formattedOutput == "252 days")
        #expect(UnitConverter.convertAll("days until 12/25/2026", now: fixedNow, timeZone: utc).first?.formattedOutput == "252 days")
        #expect(UnitConverter.convertAll("days until Dec 25", now: fixedNow, timeZone: utc).first?.formattedOutput == "252 days")
        #expect(UnitConverter.convertAll("days until 25 Dec 2026", now: fixedNow, timeZone: utc).first?.formattedOutput == "252 days")
        #expect(UnitConverter.convertAll("days until christmas", now: fixedNow, timeZone: utc).first?.formattedOutput == "252 days")
        #expect(UnitConverter.convertAll("days until friday", now: fixedNow, timeZone: utc).first?.formattedOutput == "7 days")

        // Graceful past date in `until` and `since` queries
        #expect(UnitConverter.convertAll("time until 2020-04-17", now: fixedNow, timeZone: utc).first?.formattedOutput == "6 years ago")
        #expect(UnitConverter.convertAll("time since 2020-04-17", now: fixedNow, timeZone: utc).first?.formattedOutput == "6 years")
        #expect(UnitConverter.convertAll("days since 2026-04-10", now: fixedNow, timeZone: utc).first?.formattedOutput == "7 days")

        // Rejects invalid calendar dates
        #expect(UnitConverter.convertAll("time until 2026-02-30", now: fixedNow, timeZone: utc).isEmpty)
    }

    @Test @MainActor func rootSearchIntegratesCurrencyTimeZoneAndDateDurationConverters() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let sampleRates = CurrencyRates(
            base: "EUR",
            date: "2026-04-17",
            rates: ["USD": 1.10],
            fetchedAt: Date()
        )
        let rateStore = CurrencyRateStore(cacheURL: nil, initialRates: sampleRates)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            currencyRateStore: rateStore
        )

        vm.query = "100 usd to eur"
        #expect(vm.results.first?.category == .converter)
        #expect(vm.results.first?.symbolName == "arrow.left.arrow.right")
        #expect(vm.results.first?.title == "90.91 EUR")

        vm.query = "time in tokyo"
        #expect(vm.results.first?.category == .converter)
        #expect(vm.results.first?.symbolName == "arrow.left.arrow.right")
        #expect(vm.results.first?.title.hasSuffix("JST") == true)

        vm.query = "days until tomorrow"
        #expect(vm.results.first?.category == .converter)
        #expect(vm.results.first?.symbolName == "arrow.left.arrow.right")
        #expect(vm.results.first?.title == "1 day")
    }

    @Test @MainActor func footerHintsAdaptToContextAndNeverShowSettings() {
        let suiteName = "cmdbar.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.autoPasteOnSelect = true

        let clipboardStore = ClipboardStore(databasePath: ":memory:", retentionDays: 30)
        clipboardStore.addText("hello", sourceApp: "Notes", retentionDays: 30)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root overview: Select + Close, never Settings
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Select"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        // Generator value with auto-paste enabled
        vm.enterRootCommand(.developerTools)
        vm.enterGeneratorSubcommand(.string)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⌘R", label: "Regenerate"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Generator value with auto-paste disabled
        settings.autoPasteOnSelect = false
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Copy"),
            FooterShortcutHint(key: "⌘R", label: "Regenerate"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Clipboard entry with auto-paste enabled
        settings.autoPasteOnSelect = true
        vm.enterRootCommand(.clipboard)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⌘⌫", label: "Delete"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Unmatched root search falls back to Ask AI first, then Quicklinks
        vm.exitToRoot()
        vm.query = "zzzznonexistentquery"
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Ask AI"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])
        vm.selectedIndex = 1
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open"),
            FooterShortcutHint(key: "⌘↩", label: "Copy URL"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        // Empty sub-view search hides primary action
        vm.enterRootCommand(.apps)
        vm.query = "zzzznonexistentquery"
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])
    }

    @Test func rootSearchRanksSpecificSubcommandsAboveRootCommands() throws {
        let suiteName = "cmdbar.tests.ranking.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "uuid"
        #expect(vm.results.first?.title == "Generate UUID")

        vm.query = "tabs"
        #expect(vm.results.first?.title == "Safari: Tabs")

        vm.query = "bookmarks"
        #expect(vm.results.first?.title == "Safari: Bookmarks")

        vm.query = "switch"
        #expect(vm.results.first?.title == "Window: Switch")

        vm.query = "safari"
        #expect(vm.results.first?.title == "Safari")

        vm.query = "developer tools"
        #expect(vm.results.first?.title == "Developer Tools")
    }

    // MARK: - Update Check

    @Test func updateCheckComparesSemanticVersions() {
        #expect(UpdateCheckService.isNewer(latest: "v1.0.1", current: "1.0.0") == true)
        #expect(UpdateCheckService.isNewer(latest: "v1.2.0", current: "1.1.9") == true)
        #expect(UpdateCheckService.isNewer(latest: "2.0.0", current: "1.9.9") == true)
        #expect(UpdateCheckService.isNewer(latest: "v1.0.0", current: "1.0.0") == false)
        #expect(UpdateCheckService.isNewer(latest: "1.2", current: "1.2.0") == false)
        #expect(UpdateCheckService.isNewer(latest: "v0.9.9", current: "1.0.0") == false)
    }

    @Test func availableUpdateAppearsAtTopOfRootOverviewAndSearch() throws {
        let suiteName = "cmdbar.tests.update.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let updateService = UpdateCheckService()
        updateService.setAvailableUpdateForTesting(
            UpdateCheckService.AvailableUpdate(
                latestVersion: "v1.2.0",
                currentVersion: "1.0.0",
                releaseURL: URL(string: "https://github.com/ricoberger/CmdBar/releases/tag/v1.2.0")!
            )
        )

        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            updateCheckService: updateService
        )

        #expect(vm.results.first?.category == .update)
        #expect(vm.results.first?.title == "Update Available: v1.2.0")
        #expect(vm.results.first?.subtitle == "Current version: 1.0.0")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        vm.query = "update"
        #expect(vm.results.first?.category == .update)
    }

    // MARK: - Timer

    @Test func timerDraftParsesDurationsAndLabels() {
        #expect(TimerDraft.parse("5m") == TimerDraft(duration: 300, label: nil))
        #expect(TimerDraft.parse("90s") == TimerDraft(duration: 90, label: nil))
        #expect(TimerDraft.parse("1h 30m") == TimerDraft(duration: 5400, label: nil))
        #expect(TimerDraft.parse("1h30m15s") == TimerDraft(duration: 5415, label: nil))
        #expect(TimerDraft.parse("5m Tea") == TimerDraft(duration: 300, label: "Tea"))
        #expect(TimerDraft.parse("1:30") == TimerDraft(duration: 90, label: nil))
        #expect(TimerDraft.parse("1:05:30 Deploy") == TimerDraft(duration: 3930, label: "Deploy"))
        #expect(TimerDraft.parse("10") == TimerDraft(duration: 600, label: nil))
        #expect(TimerDraft.parse("10 Standup") == TimerDraft(duration: 600, label: "Standup"))
        #expect(TimerDraft.parse("hello") == nil)
        #expect(TimerDraft.parse("0m") == nil)
    }

    @Test func timerViewStartsPausesCancelsAndShowsInRootOverview() throws {
        let suiteName = "cmdbar.tests.timer.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let timerManager = TimerManager(enableNotifications: false)
        defer { timerManager.stop() }

        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            timerManager: timerManager
        )

        // Enter Timer view: configured presets shown when empty
        vm.enterRootCommand(.timer)
        #expect(vm.results.count == SettingsStore.defaultTimerPresets.count)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Start"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Custom presets & menu bar toggle persist
        settings.showTimerInMenuBar = false
        settings.timerPresets = ["2m Tea", "45m Focus"]
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.showTimerInMenuBar == false)
        #expect(reloaded.timerPresets == ["2m Tea", "45m Focus"])
        vm.rebuildResults()
        #expect(vm.results.map(\.title) == [
            "Start Timer: 02:00 — Tea",
            "Start Timer: 45:00 — Focus",
        ])

        // Type custom duration + label and start it
        vm.query = "5m Tea"
        #expect(vm.results.first?.title == "Start Timer: 05:00 — Tea")
        vm.executeSelected()
        #expect(timerManager.timers.count == 1)
        #expect(timerManager.timers.first?.label == "Tea")

        // Active timer appears at top of root overview with Pause / Cancel hints
        vm.exitToRoot()
        #expect(vm.results.first?.category == .timer)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Pause"),
            FooterShortcutHint(key: "⌘⌫", label: "Cancel"),
            FooterShortcutHint(key: "⎋", label: "Close"),
        ])

        // Pause via Enter toggles to Resume and keeps timer visible in menu bar
        vm.executeSelected()
        #expect(timerManager.timers.first?.isPaused == true)
        #expect(timerManager.shortestActiveTimer == nil)
        #expect(timerManager.menuBarTimer?.isPaused == true)
        #expect(timerManager.menuBarTimer?.label == "Tea")
        #expect(vm.footerHints.first == FooterShortcutHint(key: "↩", label: "Resume"))

        // Cancel via Cmd+Backspace removes timer
        vm.deleteSelectedClipboardEntry()
        #expect(timerManager.timers.isEmpty)
        #expect(timerManager.menuBarTimer == nil)
        #expect(vm.results.first?.category == .command)
    }

    // MARK: - Lorem Ipsum Generator

    @Test func loremIpsumGeneratesExactWordCountAndClampsBounds() {
        let single = Generator.generateLoremIpsum(words: 1)
        #expect(single == "Lorem.")

        let eight = Generator.generateLoremIpsum(words: 8)
        #expect(eight == "Lorem ipsum dolor sit amet, consetetur sadipscing elitr.")

        let fifty = Generator.generateLoremIpsum(words: 50)
        #expect(fifty.split(separator: " ").count == 50)
        #expect(fifty == Generator.generateLoremIpsum(words: 50))
        #expect(fifty.hasPrefix("Lorem ipsum dolor sit amet, consetetur sadipscing elitr,"))
        #expect(fifty.hasSuffix("."))

        let clampedMin = Generator.generateLoremIpsum(words: 0)
        #expect(clampedMin.split(separator: " ").count == 1)

        let clampedMax = Generator.generateLoremIpsum(words: 5000)
        #expect(clampedMax.split(separator: " ").count == Generator.maxLoremWords)
    }

    @Test @MainActor func loremIpsumSubcommandUsesWordCountAndPersistsSetting() throws {
        let suiteName = "cmdbar.tests.lorem.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.generatorOptions.loremWords = 25
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.generatorOptions.loremWords == 25)

        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.enterGeneratorSubcommand(.lorem)
        #expect(vm.searchPlaceholder == "Word count (1–650)…")
        #expect(vm.activeGeneratorPreview?.value.split(separator: " ").count == 25)
        #expect(vm.activeGeneratorPreview?.label == "Lorem Ipsum (25 words)")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        vm.query = "12"
        #expect(vm.activeGeneratorPreview?.value.split(separator: " ").count == 12)
        #expect(vm.activeGeneratorPreview?.label == "Lorem Ipsum (12 words)")
    }

    // MARK: - Files

    @Test func filesScanIncludesFilesFoldersAndHiddenWhileSkippingExclusions() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-files-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        let projectDir = tempDir.appendingPathComponent("Projects/CmdBar", isDirectory: true)
        let gitDir = projectDir.appendingPathComponent(".git", isDirectory: true)
        let nodeDir = projectDir.appendingPathComponent("node_modules/pkg", isDirectory: true)
        try fm.createDirectory(at: gitDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: nodeDir, withIntermediateDirectories: true)

        try "readme".write(to: projectDir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        try "env".write(to: projectDir.appendingPathComponent(".env"), atomically: true, encoding: .utf8)
        try "ds".write(to: projectDir.appendingPathComponent(".DS_Store"), atomically: true, encoding: .utf8)
        try "log".write(to: projectDir.appendingPathComponent("debug.log"), atomically: true, encoding: .utf8)
        try "head".write(to: gitDir.appendingPathComponent("HEAD"), atomically: true, encoding: .utf8)
        try "mod".write(to: nodeDir.appendingPathComponent("index.js"), atomically: true, encoding: .utf8)

        let entries = Files.scan(
            searchPaths: [tempDir.path],
            exclusions: [".git", "node_modules", ".DS_Store", "*.log"]
        )
        let names = Set(entries.map(\.name))

        #expect(names.contains("Projects"))
        #expect(names.contains("CmdBar"))
        #expect(names.contains("README.md"))
        #expect(names.contains(".env"))
        #expect(!names.contains(".git"))
        #expect(!names.contains("HEAD"))
        #expect(!names.contains("node_modules"))
        #expect(!names.contains("index.js"))
        #expect(!names.contains(".DS_Store"))
        #expect(!names.contains("debug.log"))
    }

    @Test @MainActor func filesSearchSupportsFzfMultiTokenIsExcludedFromRootAndPersistsSettings() throws {
        let suiteName = "cmdbar.tests.files.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-files-vm-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        let notesDir = tempDir.appendingPathComponent("Notes", isDirectory: true)
        try fm.createDirectory(at: notesDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        try "hello".write(to: notesDir.appendingPathComponent("meeting-notes.md"), atomically: true, encoding: .utf8)

        let settings = SettingsStore(defaults: defaults)
        let filesCombo = HotkeyCombo(keyCode: 3, modifiers: 2048)
        settings.filesHotkey = filesCombo
        settings.fileSearchPaths = [tempDir.path]
        settings.fileExclusions = [".git", "dist"]

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.filesHotkey == filesCombo)
        #expect(reloaded.fileSearchPaths == [tempDir.path])
        #expect(reloaded.fileExclusions == [".git", "dist"])

        let indexURL = tempDir.appendingPathComponent("test-files.index")
        let files = Files(
            searchPaths: reloaded.fileSearchPaths,
            exclusions: reloaded.fileExclusions,
            scanOnInit: false,
            indexURL: indexURL
        )
        files.refreshSync()

        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            files: files,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Files must NOT appear in root search
        vm.query = "meeting-notes"
        #expect(vm.results.allSatisfy {
            if case .file = $0.kind { return false }
            return true
        })

        // Inside Files, multi-token full-path fzf query matches and shows Open / Reveal hints
        vm.enterRootCommand(.files)
        vm.query = "notes meet"
        #expect(vm.results.first?.title == "meeting-notes.md")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open"),
            FooterShortcutHint(key: "⌘↩", label: "Reveal"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])
    }

    // MARK: - Scripts

    @Test func scriptsParsesHeaderMetadataAndFallbacks() {
        let url = URL(fileURLWithPath: "/tmp/inbox")
        let header = """
        #!/usr/bin/env bash
        # @cmdbar.title Inbox
        # @cmdbar.subtitle Alerts, Slack, GitHub, Jira, and Agents
        # @cmdbar.icon tray
        # @cmdbar.keywords inbox, alerts, prs, jira
        # @cmdbar.menubar true
        echo '[]'
        """

        let parsed = Scripts.parseMetadata(from: header, filename: "inbox", url: url)
        #expect(parsed.id == "inbox")
        #expect(parsed.title == "Inbox")
        #expect(parsed.subtitle == "Alerts, Slack, GitHub, Jira, and Agents")
        #expect(parsed.symbolName == "tray")
        #expect(parsed.keywords == ["inbox", "alerts", "prs", "jira"])
        #expect(parsed.showInMenuBar == true)

        let disabled = Scripts.parseMetadata(
            from: "#!/bin/sh\n# @cmdbar.menubar false\n",
            filename: "disabled",
            url: URL(fileURLWithPath: "/tmp/disabled")
        )
        #expect(disabled.showInMenuBar == false)

        let fallback = Scripts.parseMetadata(from: "#!/bin/sh\necho '[]'\n", filename: "my-tool", url: URL(fileURLWithPath: "/tmp/my-tool"))
        #expect(fallback.title == "my-tool")
        #expect(fallback.symbolName == "terminal")
        #expect(fallback.keywords.isEmpty)
        #expect(fallback.showInMenuBar == false)
    }

    @Test func scriptsDecodesJsonItemsAndDelimitedShellEnv() throws {
        let json = """
        {
          "filters": [
            { "id": "all", "title": "All", "all": true },
            { "id": "alerts", "title": "Alerts" },
            { "id": "alerts", "title": "Duplicate Ignored" },
            { "id": "notes" }
          ],
          "filterMode": "client",
          "selectedFilter": "alerts",
          "items": [
            {
              "id": "alert:1",
              "title": "KubePodCrashLooping",
              "subtitle": "prod · 5m ago",
              "icon": "exclamationmark.triangle",
              "iconColor": "red",
              "badge": "Critical",
              "keywords": ["alert", "prod"],
              "filter": "alerts",
              "filters": ["alerts", "prod"],
              "action": { "type": "run", "label": "Open in Rex", "command": ["echo", "hi"] },
              "secondaryAction": { "type": "open", "label": "Open in Browser", "target": "https://example.com" }
            },
            {
              "title": "Minimal Item"
            }
          ]
        }
        """

        let response = try Scripts.decodeResponse(from: Data(json.utf8))
        #expect(response.filterMode == .client)
        #expect(response.selectedFilter == "alerts")
        #expect(response.filters == [
            ScriptFilter(id: "all", title: "All", isAll: true),
            ScriptFilter(id: "alerts", title: "Alerts", isAll: false),
            ScriptFilter(id: "notes", title: "notes", isAll: false),
        ])

        let items = response.items
        #expect(items.count == 2)
        #expect(items[0].id == "alert:1")
        #expect(items[0].iconColor == .red)
        #expect(items[0].badge == "Critical")
        #expect(items[0].keywords == ["alert", "prod"])
        #expect(items[0].filters == ["alerts", "prod"])
        #expect(items[0].action?.type == .run)
        #expect(items[0].action?.displayLabel == "Open in Rex")
        #expect(items[0].secondaryAction?.type == .open)
        #expect(items[0].secondaryAction?.displayLabel == "Open in Browser")

        #expect(items[1].id == "1-Minimal Item")
        #expect(items[1].subtitle == "")
        #expect(items[1].keywords.isEmpty)
        #expect(items[1].filters.isEmpty)

        // Legacy bare-array format is rejected
        #expect(throws: Error.self) {
            _ = try Scripts.decodeResponse(from: Data("[{\"title\":\"Legacy\"}]".utf8))
        }

        // Delimited null-separated env parsing ignores MOTD noise before/after markers
        var envBytes = Data("welcome motd\n".utf8)
        envBytes.append(Data("__START__\0PATH=/opt/homebrew/bin:/usr/bin\0FOO=bar=baz\0__END__\0".utf8))
        envBytes.append(Data("trailing\n".utf8))
        let env = ShellEnvironmentCache.parseDelimitedNullEnv(envBytes, startMarker: "__START__", endMarker: "__END__")
        #expect(env?["PATH"] == "/opt/homebrew/bin:/usr/bin")
        #expect(env?["FOO"] == "bar=baz")
    }

    @Test @MainActor func scriptsDiscoveryExecutionAndViewModelIntegration() async throws {
        let suiteName = "cmdbar.tests.scripts.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-scripts-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        // Executable script
        let okScript = tempDir.appendingPathComponent("demo")
        let okContent = """
        #!/bin/sh
        # @cmdbar.title Demo Inbox
        # @cmdbar.subtitle Test items
        # @cmdbar.icon tray
        # @cmdbar.keywords inbox, demo
        if [ "$CMDBAR_REFRESH" = "1" ]; then
          printf '{"items":[{"id":"1","title":"Refreshed Item","subtitle":"fresh","badge":"Alert","keywords":["alert"],"action":{"type":"copy","text":"refreshed"}}]}'
        else
          printf '{"items":[{"id":"1","title":"Initial Item","subtitle":"cached","badge":"PR","keywords":["github"],"action":{"type":"run","label":"Open in Rex","command":["true"]},"secondaryAction":{"type":"open","label":"Browser","target":"https://example.com"}}]}'
        fi
        """
        try okContent.write(to: okScript, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: okScript.path)

        // Failing script
        let failScript = tempDir.appendingPathComponent("broken")
        try "#!/bin/sh\n# @cmdbar.title Broken\necho 'boom' >&2\nexit 1\n".write(to: failScript, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: failScript.path)

        // Non-executable file (must be ignored)
        let nonExec = tempDir.appendingPathComponent("README.md")
        try "# ignored".write(to: nonExec, atomically: true, encoding: .utf8)

        let settings = SettingsStore(defaults: defaults)
        let scriptsCombo = HotkeyCombo(keyCode: 1, modifiers: 2048)
        let demoCombo = HotkeyCombo(keyCode: 2, modifiers: 2048)
        settings.scriptsDirectoryPath = tempDir.path
        settings.scriptsHotkey = scriptsCombo
        settings.scriptSourceHotkeys["demo"] = demoCombo

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.scriptsDirectoryPath == tempDir.path)
        #expect(reloaded.scriptsHotkey == scriptsCombo)
        #expect(reloaded.scriptSourceHotkeys["demo"] == demoCombo)

        let scripts = Scripts(directoryPath: reloaded.scriptsDirectoryPath)
        #expect(scripts.sources.map(\.id) == ["broken", "demo"])

        let demoSource = try #require(scripts.sources.first { $0.id == "demo" })
        let initialRun = await scripts.run(demoSource, refresh: false)
        if case .success(let response) = initialRun {
            #expect(response.items.first?.title == "Initial Item")
        } else {
            Issue.record("Expected initial script run to succeed")
        }

        let refreshedRun = await scripts.run(demoSource, refresh: true)
        if case .success(let response) = refreshedRun {
            #expect(response.items.first?.title == "Refreshed Item")
        } else {
            Issue.record("Expected refreshed script run to succeed")
        }

        let brokenSource = try #require(scripts.sources.first { $0.id == "broken" })
        let failedRun = await scripts.run(brokenSource, refresh: false)
        if case .failure(let msg) = failedRun {
            #expect(msg.contains("boom"))
        } else {
            Issue.record("Expected broken script to fail")
        }

        // ViewModel root search discovers script by keyword and enters it
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            scripts: scripts,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "inbox"
        #expect(vm.results.first?.title == "Script: Demo Inbox")

        vm.enterScriptSource(demoSource)
        #expect(vm.breadcrumbTitle == "Script: Demo Inbox")
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.isLoadingScript == false)
        #expect(vm.results.first?.title == "Initial Item")
        #expect(vm.results.first?.badge == "PR")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open in Rex"),
            FooterShortcutHint(key: "⌘↩", label: "Browser"),
            FooterShortcutHint(key: "⌘R", label: "Refresh"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Keyword filtering inside active script
        vm.query = "github"
        #expect(vm.results.count == 1)
        vm.query = "nonexistent"
        #expect(vm.results.isEmpty)
    }

    @Test @MainActor func scriptsClientAndScriptDrivenFiltering() async throws {
        let suiteName = "cmdbar.tests.scripts.filters.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-script-filters-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        // Client-side filtered script
        let clientScript = tempDir.appendingPathComponent("cheats")
        let clientContent = """
        #!/bin/sh
        # @cmdbar.title Cheats
        cat <<'JSON'
        {
          "filters": [
            { "id": "all", "title": "All", "all": true },
            { "id": "git", "title": "Git" },
            { "id": "vim", "title": "Vim" },
            { "id": "empty", "title": "Empty" }
          ],
          "items": [
            { "id": "1", "title": "git status", "filter": "git" },
            { "id": "2", "title": ":wq", "filters": ["vim"] }
          ]
        }
        JSON
        """
        try clientContent.write(to: clientScript, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: clientScript.path)

        // Script-driven filtered script
        let serverScript = tempDir.appendingPathComponent("jira")
        let serverContent = """
        #!/bin/sh
        # @cmdbar.title Jira
        f="${CMDBAR_FILTER:-assigned}"
        r="${CMDBAR_REFRESH:-0}"
        printf '{"filterMode":"script","selectedFilter":"%s","filters":[{"id":"assigned","title":"Assigned"},{"id":"board","title":"Board"}],"items":[{"id":"%s-%s","title":"Issue %s (refresh=%s)"}]}' "$f" "$f" "$r" "$f" "$r"
        """
        try serverContent.write(to: serverScript, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: serverScript.path)

        let settings = SettingsStore(defaults: defaults)
        settings.scriptsDirectoryPath = tempDir.path
        let scripts = Scripts(directoryPath: tempDir.path)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            scripts: scripts,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // 1. Client-side filtering
        let cheatsSource = try #require(scripts.sources.first { $0.id == "cheats" })
        vm.enterScriptSource(cheatsSource)
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.scriptFilterMode == .client)
        #expect(vm.activeScriptFilterID == "all")
        #expect(vm.results.map(\.title) == ["git status", ":wq"])

        vm.cycleScriptFilter(by: 1)
        #expect(vm.activeScriptFilterID == "git")
        #expect(vm.isLoadingScript == false)
        #expect(vm.results.map(\.title) == ["git status"])

        vm.cycleScriptFilter(by: 1)
        #expect(vm.activeScriptFilterID == "vim")
        #expect(vm.results.map(\.title) == [":wq"])

        vm.cycleScriptFilter(by: 1)
        #expect(vm.activeScriptFilterID == "empty")
        #expect(vm.results.isEmpty)
        #expect(vm.emptyStateMessage == "No items in Empty")

        vm.cycleScriptFilter(by: 1)
        #expect(vm.activeScriptFilterID == "all")
        #expect(vm.results.count == 2)
        #expect(vm.emptyStateMessage == nil)

        // 2. Script-driven filtering
        let jiraSource = try #require(scripts.sources.first { $0.id == "jira" })
        vm.enterScriptSource(jiraSource)
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.scriptFilterMode == .script)
        #expect(vm.activeScriptFilterID == "assigned")
        #expect(vm.results.map(\.title) == ["Issue assigned (refresh=0)"])

        vm.cycleScriptFilter(by: 1)
        #expect(vm.activeScriptFilterID == "board")
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.results.map(\.title) == ["Issue board (refresh=0)"])

        // Refresh preserves active filter and passes CMDBAR_REFRESH=1
        vm.refreshActiveScript()
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.activeScriptFilterID == "board")
        #expect(vm.results.map(\.title) == ["Issue board (refresh=1)"])

        // Navigating back clears script filters
        vm.navigateBack()
        #expect(vm.activeScriptSource == nil)
        #expect(vm.scriptFilters.isEmpty)
        #expect(vm.activeScriptFilterID == nil)
    }

    @Test @MainActor func scriptsFormDecodingValidationErrorAndSubmission() async throws {
        // 1. Decoding all 5 field types & defaults
        let formJSON = """
        {
          "form": {
            "title": "New Task",
            "submitLabel": "Create Task",
            "command": ["/bin/echo", "ok"],
            "fields": [
              { "id": "title", "label": "Title", "type": "text", "placeholder": "Task title", "defaultValue": "Draft" },
              { "id": "repo", "label": "Repository", "type": "select", "defaultValue": "", "options": [
                { "id": "", "title": "None" },
                { "id": "ricoberger/CmdBar", "title": "ricoberger/CmdBar" }
              ]},
              { "id": "urgent", "label": "Urgent", "type": "toggle", "defaultValue": true },
              { "id": "when", "label": "When", "type": "datetime", "defaultValue": "2026-12-13T10:30:00Z" },
              { "id": "details", "label": "Details", "type": "textarea", "placeholder": "Optional details" }
            ]
          },
          "items": []
        }
        """
        let decoded = try Scripts.decodeResponse(from: Data(formJSON.utf8))
        let decodedForm = try #require(decoded.form)
        #expect(decodedForm.title == "New Task")
        #expect(decodedForm.submitLabel == "Create Task")
        #expect(decodedForm.command == ["/bin/echo", "ok"])
        #expect(decodedForm.fields.count == 5)
        #expect(decodedForm.fields[1].options == [
            ScriptFormOption(id: "", title: "None"),
            ScriptFormOption(id: "ricoberger/CmdBar", title: "ricoberger/CmdBar"),
        ])
        #expect(decodedForm.fields[2].defaultValue == .bool(true))
        #expect(decodedForm.fields[3].type == .datetime)

        // Empty command or empty fields are ignored cleanly
        let emptyCmdJSON = #"{"form":{"command":[],"fields":[{"id":"a","type":"text"}]},"items":[]}"#
        #expect(try Scripts.decodeResponse(from: Data(emptyCmdJSON.utf8)).form == nil)

        // 2. End-to-end ViewModel integration with a stateful script
        let suiteName = "cmdbar.tests.scripts.form.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-script-form-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        let storeFile = tempDir.appendingPathComponent("created.txt")
        let scriptFile = tempDir.appendingPathComponent("todo")
        let scriptContent = """
        #!/usr/bin/env python3
        # @cmdbar.title Todo
        import json, os, sys

        store = \(String(reflecting: storeFile.path))
        if len(sys.argv) > 1 and sys.argv[1] == "__create":
            data = json.load(sys.stdin)
            title = (data.get("title") or "").strip()
            if not title:
                sys.stderr.write("Title cannot be empty\\n")
                sys.exit(1)
            with open(store, "a") as f:
                f.write(f"{title}|{data.get('repo', '')}|{data.get('flag', False)}|{bool(data.get('when'))}\\n")
            sys.exit(0)

        items = []
        if os.path.exists(store):
            with open(store) as f:
                for i, line in enumerate(f):
                    line = line.strip()
                    if line:
                        items.append({"id": str(i), "title": line})

        print(json.dumps({
            "form": {
                "title": "New Todo",
                "submitLabel": "Save",
                "command": [os.path.realpath(__file__), "__create"],
                "fields": [
                    {"id": "title", "label": "Title", "type": "text", "placeholder": "Enter title"},
                    {"id": "repo", "label": "Repo", "type": "select", "defaultValue": "a", "options": [
                        {"id": "", "title": "None"},
                        {"id": "a", "title": "Repo A"}
                    ]},
                    {"id": "flag", "label": "Flag", "type": "toggle", "defaultValue": False},
                    {"id": "when", "label": "When", "type": "datetime"}
                ]
            },
            "items": items
        }))
        """
        try scriptContent.write(to: scriptFile, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptFile.path)

        let settings = SettingsStore(defaults: defaults)
        settings.scriptsDirectoryPath = tempDir.path
        let scripts = Scripts(directoryPath: tempDir.path)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            scripts: scripts,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        let todoSource = try #require(scripts.sources.first { $0.id == "todo" })
        vm.enterScriptSource(todoSource)
        for _ in 0..<50 where vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.scriptForm != nil)
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘N", label: "New")))

        // Open form
        vm.beginScriptForm()
        #expect(vm.isShowingScriptForm == true)
        #expect(vm.isSearchInputDisabled == true)
        #expect(vm.breadcrumbTitle == "New Todo")
        #expect(vm.scriptFormStringValues["repo"] == "a")
        #expect(vm.scriptFormBoolValues["flag"] == false)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "⌘↩", label: "Save"),
            FooterShortcutHint(key: "⎋", label: "Cancel"),
        ])

        // Submit with empty title -> error shown, form stays open with values intact
        vm.scriptFormBoolValues["flag"] = true
        vm.submitScriptForm()
        for _ in 0..<50 where vm.isSubmittingScriptForm {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.isShowingScriptForm == true)
        #expect(vm.scriptFormErrorMessage == "Title cannot be empty")
        #expect(vm.scriptFormBoolValues["flag"] == true)

        // Submit with valid title -> form closes and list reloads with new item
        vm.scriptFormStringValues["title"] = "Ship forms"
        vm.submitScriptForm()
        for _ in 0..<50 where vm.isSubmittingScriptForm || vm.isLoadingScript {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.isShowingScriptForm == false)
        #expect(vm.scriptFormErrorMessage == nil)
        #expect(vm.results.map(\.title) == ["Ship forms|a|True|True"])

        // Opening and pressing Esc returns to script list, not root
        vm.beginScriptForm()
        #expect(vm.isShowingScriptForm == true)
        vm.navigateBack()
        #expect(vm.isShowingScriptForm == false)
        #expect(vm.activeScriptSource?.id == "todo")
    }

    // MARK: - Emoji

    @Test func emojiCatalogLoadsBundledDatasetAndAppliesSkinTones() {
        let catalog = EmojiCatalog()
        #expect(catalog.items.count > 1500)

        let thumbs = EmojiItem(emoji: "👍", name: "Thumbs Up", category: "People & Body", keywords: ["+1", "thumbsup"], supportsSkinTone: true)
        #expect(thumbs.rendered(skinTone: .none) == "👍")
        #expect(thumbs.rendered(skinTone: .medium) == "👍🏽")

        // VS16 (U+FE0F) is dropped when inserting skin tone
        let victory = EmojiItem(emoji: "✌️", name: "Victory Hand", category: "People & Body", keywords: ["v"], supportsSkinTone: true)
        #expect(victory.rendered(skinTone: .light) == "✌🏻")

        // ZWJ sequence keeps trailing gender/profession scalars
        let shrug = EmojiItem(emoji: "🤷‍♂️", name: "Man Shrugging", category: "People & Body", keywords: ["shrug"], supportsSkinTone: true)
        #expect(shrug.rendered(skinTone: .dark) == "🤷🏿‍♂️")

        // Non-skin-tone emoji is untouched
        let fire = EmojiItem(emoji: "🔥", name: "Fire", category: "Travel & Places", keywords: ["fire"], supportsSkinTone: false)
        #expect(fire.rendered(skinTone: .dark) == "🔥")

        // Colon-wrapped shortcode search works
        let matches = catalog.search(query: ":tada:", usage: [:])
        #expect(matches.first?.item.emoji == "🎉")

        // Frecency ranks frequently used emojis above one-offs and decays stale entries
        let now: TimeInterval = 1_700_000_000
        let usage: [String: EmojiUsage] = [
            "🚀": EmojiUsage(count: 10, lastUsed: now - 3600),            // frequent + recent
            "🐢": EmojiUsage(count: 1, lastUsed: now),                    // one-off just now
            "🎉": EmojiUsage(count: 5, lastUsed: now - 120 * 86_400),     // 120 days old
        ]
        let emptyMatches = catalog.search(query: "", usage: usage, now: now)
        #expect(emptyMatches.prefix(3).map(\.item.emoji) == ["🚀", "🐢", "🎉"])
    }

    @Test @MainActor func emojiViewTracksRecentsSkipsClipboardHistoryAndRespectsSettings() throws {
        let suiteName = "cmdbar.tests.emoji.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let combo = HotkeyCombo(keyCode: 14, modifiers: 2048)
        settings.emojiHotkey = combo
        settings.emojiSkinTone = .medium
        settings.autoPasteOnSelect = true

        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.emojiHotkey == combo)
        #expect(reloaded.emojiSkinTone == .medium)

        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: reloaded)
        let vm = LauncherViewModel(
            settings: reloaded,
            apps: Apps(searchPaths: []),
            emojiCatalog: EmojiCatalog(),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Emojis must NOT appear in root search
        vm.query = "rocket"
        #expect(vm.results.allSatisfy { $0.category != .emoji })

        // Entering Emoji searches by shortcode, applies skin tone, and shows Paste/Copy hints
        vm.enterRootCommand(.emoji)
        vm.query = "thumbsup"
        let first = try #require(vm.results.first)
        #expect(first.emojiGlyph == "👍🏽")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Paste"),
            FooterShortcutHint(key: "⌘↩", label: "Copy"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Selecting records emoji usage count and skips clipboard history
        vm.executeSelected(copyOnly: true)
        #expect(reloaded.emojiUsage["👍"]?.count == 1)
        #expect(clipboardStore.entries.isEmpty)

        // Re-opening Emoji with empty query pins Recent emoji at the top
        vm.enterRootCommand(.emoji)
        #expect(vm.isEmojiGridActive == true)
        #expect(vm.results.first?.badge == "Recent")
        #expect(vm.results.first?.emojiGlyph == "👍🏽")

        // Grid navigation moves by column (left/right) and row (up/down)
        #expect(vm.selectedIndex == 0)
        vm.moveGridSelection(colDelta: 1)
        #expect(vm.selectedIndex == 1)
        vm.moveGridSelection(rowDelta: 1)
        #expect(vm.selectedIndex == 1 + LauncherViewModel.emojiGridColumns)
        vm.moveGridSelection(rowDelta: -1)
        #expect(vm.selectedIndex == 1)
        vm.moveGridSelection(colDelta: -1)
        #expect(vm.selectedIndex == 0)

        reloaded.clearEmojiUsage()
        #expect(reloaded.emojiUsage.isEmpty)
    }

    @Test func displayPreferenceDefaultsToPrimaryAndPersists() throws {
        let suiteName = "cmdbar.tests.display.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.displayPreference == .primary)

        settings.displayPreference = .activeWindow
        let reloaded = SettingsStore(defaults: defaults)
        #expect(reloaded.displayPreference == .activeWindow)

        reloaded.displayPreference = .mouse
        #expect(SettingsStore(defaults: defaults).displayPreference == .mouse)
    }

    @Test func settingsExportImportRoundTripsAndNormalizesHomePaths() throws {
        let srcSuite = "cmdbar.tests.export.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.import.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let source = SettingsStore(defaults: srcDefaults)
        source.autoPasteOnSelect = false
        source.displayPreference = .activeWindow
        source.windowCenterWidthPercent = 80
        source.windowCenterHeightPercent = 70
        source.emojiSkinTone = .medium
        source.timerPresets = ["10m", "25m Focus"]
        source.showTimerInMenuBar = false
        source.clipboardRetentionDays = 14
        source.scriptsDirectoryPath = "\(home)/.config/cmdbar/scripts"
        source.fileSearchPaths = ["\(home)/Documents", "/tmp"]
        source.filesHotkey = HotkeyCombo(keyCode: 3, modifiers: 2048)
        source.scriptSourceHotkeys["inbox"] = HotkeyCombo(keyCode: 34, modifiers: 2048)

        let data = try source.exportSettingsData()
        let jsonString = try #require(String(data: data, encoding: .utf8))
        #expect(jsonString.contains("~/.config/cmdbar/scripts"))
        #expect(jsonString.contains("~/Documents"))
        #expect(!jsonString.contains(home))

        let destination = SettingsStore(defaults: dstDefaults)
        try destination.importSettingsData(data)

        #expect(destination.autoPasteOnSelect == false)
        #expect(destination.displayPreference == .activeWindow)
        #expect(destination.windowCenterWidthPercent == 80)
        #expect(destination.windowCenterHeightPercent == 70)
        #expect(destination.emojiSkinTone == .medium)
        #expect(destination.timerPresets == ["10m", "25m Focus"])
        #expect(destination.showTimerInMenuBar == false)
        #expect(destination.clipboardRetentionDays == 14)
        #expect(destination.scriptsDirectoryPath == "\(home)/.config/cmdbar/scripts")
        #expect(destination.fileSearchPaths == ["\(home)/Documents", "/tmp"])
        #expect(destination.filesHotkey == HotkeyCombo(keyCode: 3, modifiers: 2048))
        #expect(destination.scriptSourceHotkeys["inbox"] == HotkeyCombo(keyCode: 34, modifiers: 2048))
    }

    @Test @MainActor func appsUninstallFindsRelatedLibraryFilesProtectsSystemAppsAndTogglesSelection() async throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("cmdbar-uninstall-\(UUID().uuidString)", isDirectory: true)
        let appsDir = tempRoot.appendingPathComponent("Applications", isDirectory: true)
        let appURL = appsDir.appendingPathComponent("SampleTool.app", isDirectory: true)
        let libDir = tempRoot.appendingPathComponent("Library", isDirectory: true)
        try fm.createDirectory(at: appURL, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempRoot) }

        // Create embedded PlugIn and Framework Helper (with a symlinked Resources sibling, like Chrome.framework)
        let pluginInfo = appURL.appendingPathComponent("Contents/PlugIns/Helper.appex/Contents", isDirectory: true)
        try fm.createDirectory(at: pluginInfo, withIntermediateDirectories: true)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.example.sampletool.extension</string></dict></plist>
        """.write(to: pluginInfo.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        let frameworkDir = appURL.appendingPathComponent("Contents/Frameworks/Sample.framework", isDirectory: true)
        let updaterContents = frameworkDir.appendingPathComponent("Versions/1.0/Helpers/SampleUpdater.app/Contents", isDirectory: true)
        let frameworkResources = frameworkDir.appendingPathComponent("Versions/1.0/Resources", isDirectory: true)
        try fm.createDirectory(at: updaterContents, withIntermediateDirectories: true)
        try fm.createDirectory(at: frameworkResources, withIntermediateDirectories: true)
        try fm.createSymbolicLink(
            at: frameworkDir.appendingPathComponent("Resources"),
            withDestinationURL: frameworkResources
        )
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>com.example.sampleupdater</string></dict></plist>
        """.write(to: updaterContents.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        // Third-party framework helper (like Sparkle's Updater.app) must NOT match ~/Library/Caches/Updater
        let sparkleUpdater = appURL.appendingPathComponent("Contents/Frameworks/Sparkle.framework/Versions/B/Updater.app/Contents", isDirectory: true)
        try fm.createDirectory(at: sparkleUpdater, withIntermediateDirectories: true)
        try """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>org.sparkle-project.Sparkle.Updater</string></dict></plist>
        """.write(to: sparkleUpdater.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        // Create matching Library entries
        let appSupport = libDir.appendingPathComponent("Application Support/SampleTool", isDirectory: true)
        let recentDocsDir = libDir.appendingPathComponent("Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments", isDirectory: true)
        let caches = libDir.appendingPathComponent("Caches/com.example.sampletool", isDirectory: true)
        let updaterCache = libDir.appendingPathComponent("Caches/com.example.sampleupdater", isDirectory: true)
        let genericUpdaterCache = libDir.appendingPathComponent("Caches/Updater", isDirectory: true)
        let containers = libDir.appendingPathComponent("Containers/com.example.sampletool.extension", isDirectory: true)
        let prefsDir = libDir.appendingPathComponent("Preferences", isDirectory: true)
        let groupDir = libDir.appendingPathComponent("Group Containers/ABC123.com.example.sampletool", isDirectory: true)
        let savedState = libDir.appendingPathComponent("Saved Application State/com.example.sampletool.savedState", isDirectory: true)
        let diagDir = libDir.appendingPathComponent("Logs/DiagnosticReports", isDirectory: true)
        let unrelatedDir = libDir.appendingPathComponent("Application Support/OtherApp", isDirectory: true)

        for dir in [appSupport, recentDocsDir, caches, updaterCache, genericUpdaterCache, containers, prefsDir, groupDir, savedState, diagDir, unrelatedDir] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        try "data".write(to: appSupport.appendingPathComponent("db.sqlite"), atomically: true, encoding: .utf8)
        let recentDoc = recentDocsDir.appendingPathComponent("com.example.sampletool.sfl4")
        let installerRecentDoc = recentDocsDir.appendingPathComponent("com.example.sampletool-installer.sfl4")
        let diagFile = diagDir.appendingPathComponent("SampleUpdater_2026-12-07.diag")
        try "sfl".write(to: recentDoc, atomically: true, encoding: .utf8)
        try "sfl".write(to: installerRecentDoc, atomically: true, encoding: .utf8)
        try "diag".write(to: diagFile, atomically: true, encoding: .utf8)
        let plist = prefsDir.appendingPathComponent("com.example.sampletool.plist")
        let unrelatedPlist = prefsDir.appendingPathComponent("com.example.other.plist")
        try "plist".write(to: plist, atomically: true, encoding: .utf8)
        try "other".write(to: unrelatedPlist, atomically: true, encoding: .utf8)

        let app = AppItem(
            id: appURL.path,
            name: "SampleTool",
            url: appURL,
            bundleIdentifier: "com.example.sampletool"
        )
        #expect(app.isUninstallable == true)

        let systemApp = AppItem(
            id: "/System/Applications/Calculator.app",
            name: "Calculator",
            url: URL(fileURLWithPath: "/System/Applications/Calculator.app"),
            bundleIdentifier: "com.apple.calculator"
        )
        #expect(systemApp.isUninstallable == false)

        let found = Apps.findRelatedFiles(
            for: app,
            libraryDirectory: libDir,
            systemLibraryDirectory: nil,
            receiptsDirectory: nil
        )
        let foundPaths = Set(found.map { $0.url.standardizedFileURL.path })
        #expect(foundPaths.contains(appURL.standardizedFileURL.path))
        #expect(foundPaths.contains(appSupport.standardizedFileURL.path))
        #expect(foundPaths.contains(recentDoc.standardizedFileURL.path))
        #expect(foundPaths.contains(installerRecentDoc.standardizedFileURL.path))
        #expect(foundPaths.contains(caches.standardizedFileURL.path))
        #expect(foundPaths.contains(updaterCache.standardizedFileURL.path))
        #expect(foundPaths.contains(diagFile.standardizedFileURL.path))
        #expect(foundPaths.contains(containers.standardizedFileURL.path))
        #expect(foundPaths.contains(plist.standardizedFileURL.path))
        #expect(foundPaths.contains(groupDir.standardizedFileURL.path))
        #expect(foundPaths.contains(savedState.standardizedFileURL.path))
        #expect(!foundPaths.contains(genericUpdaterCache.standardizedFileURL.path))
        #expect(!foundPaths.contains(unrelatedDir.standardizedFileURL.path))
        #expect(!foundPaths.contains(unrelatedPlist.standardizedFileURL.path))
        #expect(found.first(where: { $0.url.standardizedFileURL == groupDir.standardizedFileURL })?.isSelected == false)

        // ViewModel shows Uninstall hint, enters confirmation view, toggles items, and cancels cleanly
        let suiteName = "cmdbar.tests.uninstall.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [appsDir.path])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.enterRootCommand(.apps)
        #expect(vm.results.first?.title == "SampleTool")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open"),
            FooterShortcutHint(key: "⌘⌫", label: "Uninstall"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        vm.deleteSelectedClipboardEntry()
        for _ in 0..<50 where vm.isScanningUninstall {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(vm.uninstallingApp?.name == "SampleTool")
        #expect(vm.breadcrumbTitle == "Uninstall: SampleTool")
        #expect(!vm.uninstallItems.isEmpty)
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Toggle"),
            FooterShortcutHint(key: "⌘↩", label: "Move to Trash"),
            FooterShortcutHint(key: "⎋", label: "Cancel"),
        ])

        // Arrow navigation + Enter toggles checkbox without immediately trashing
        vm.executeSelected(copyOnly: false)
        #expect(vm.uninstallItems.first?.isSelected == false)
        #expect(vm.uninstallingApp != nil)

        vm.moveSelection(delta: 1)
        #expect(vm.uninstallSelectedIndex == 0 || vm.uninstallItems.count > 1)

        vm.navigateBack()
        #expect(vm.uninstallingApp == nil)
        #expect(vm.activeRootCommand == .apps)
    }

    @Test @MainActor func systemCommandsSearchConfirmationAndAudioNavigation() throws {
        // Destructive / session commands require confirmation; immediate commands do not
        #expect(SystemSubcommand.emptyTrash.confirmationPrompt != nil)
        #expect(SystemSubcommand.logOut.confirmationPrompt != nil)
        #expect(SystemSubcommand.quitAllApps.confirmationPrompt != nil)
        #expect(SystemSubcommand.restart.confirmationPrompt != nil)
        #expect(SystemSubcommand.shutDown.confirmationPrompt != nil)
        #expect(SystemSubcommand.lockScreen.confirmationPrompt == nil)
        #expect(SystemSubcommand.sleep.confirmationPrompt == nil)
        #expect(SystemSubcommand.sleepDisplays.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleDarkMode.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleMute.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleMicrophoneMute.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleBluetooth.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleStageManager.confirmationPrompt == nil)
        #expect(SystemSubcommand.toggleHiddenFiles.confirmationPrompt == nil)
        #expect(SystemSubcommand.ejectAllDisks.confirmationPrompt == nil)
        #expect(SystemSubcommand.startScreenSaver.confirmationPrompt == nil)

        // Volume stepping snaps to 5% boundaries and clamps to 0...100
        #expect(SystemCommands.steppedVolumePercent(current: 37, delta: 5) == 40)
        #expect(SystemCommands.steppedVolumePercent(current: 37, delta: -5) == 35)
        #expect(SystemCommands.steppedVolumePercent(current: 40, delta: 5) == 45)
        #expect(SystemCommands.steppedVolumePercent(current: 40, delta: -5) == 35)
        #expect(SystemCommands.steppedVolumePercent(current: 100, delta: 5) == 100)
        #expect(SystemCommands.steppedVolumePercent(current: 0, delta: -5) == 0)

        let suiteName = "cmdbar.tests.system.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Root search surfaces System subcommands directly
        vm.query = "lock screen"
        #expect(vm.results.first?.title == "System: Lock Screen")

        vm.query = "dark mode"
        #expect(vm.results.first?.title == "System: Toggle Dark Mode")

        vm.query = "audio output"
        #expect(vm.results.first?.title == "System: Audio Output")

        vm.query = "bluetooth"
        #expect(vm.results.first?.title == "System: Bluetooth Devices")

        vm.query = "toggle bluetooth"
        #expect(vm.results.first?.title == "System: Toggle Bluetooth")

        vm.query = "caffeinate"
        #expect(vm.results.first?.title == "System: Keep Awake")

        vm.query = "stage manager"
        #expect(vm.results.first?.title == "System: Toggle Stage Manager")

        vm.query = "sleep displays"
        #expect(vm.results.first?.title == "System: Sleep Displays")

        // Entering System lists all subcommands
        vm.enterRootCommand(.system)
        #expect(vm.activeRootCommand == .system)
        #expect(vm.results.count == SystemSubcommand.allCases.count)

        // Entering Audio Output sub-view sets breadcrumb and navigates back cleanly
        vm.enterSystemAudio(.output)
        #expect(vm.activeSystemAudioDirection == .output)
        #expect(vm.breadcrumbTitle == "System: Audio Output")
        vm.navigateBack()
        #expect(vm.activeSystemAudioDirection == nil)
        #expect(vm.activeRootCommand == .system)

        // Entering Set Volume sub-view accepts digits only, clamps to 0...100, and navigates back cleanly
        vm.enterSystemSetVolume()
        #expect(vm.isSettingSystemVolume)
        #expect(vm.breadcrumbTitle == "System: Set Volume")
        vm.query = "ab75cd"
        #expect(vm.query == "75")
        #expect(vm.results.first?.title == "Set Volume to 75%")
        vm.query = "999"
        #expect(vm.results.first?.title == "Set Volume to 100%")
        vm.navigateBack()
        #expect(!vm.isSettingSystemVolume)
        #expect(vm.activeRootCommand == .system)

        // Entering System: Settings sub-view sets breadcrumb, placeholder, and navigates back cleanly
        #expect(SystemSubcommand.settings.opensSubView)
        vm.enterSystemSettings()
        #expect(vm.isBrowsingSystemSettings)
        #expect(vm.breadcrumbTitle == "System: Settings")
        #expect(vm.searchPlaceholder == "Search System Settings…")
        #expect(!vm.results.isEmpty)
        vm.query = "bluetooth"
        #expect(vm.results.contains { $0.title.localizedCaseInsensitiveContains("Bluetooth") })
        vm.navigateBack()
        #expect(!vm.isBrowsingSystemSettings)
        #expect(vm.activeRootCommand == .system)

        // System hotkeys round-trip through Settings export/import
        settings.systemHotkey = HotkeyCombo(keyCode: 1, modifiers: 2048)
        settings.audioOutputHotkey = HotkeyCombo(keyCode: 31, modifiers: 2048)
        settings.audioInputHotkey = HotkeyCombo(keyCode: 34, modifiers: 2048)
        settings.systemActionHotkeys[SystemSubcommand.toggleBluetooth.rawValue] = HotkeyCombo(keyCode: 11, modifiers: 2048)
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.system.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.systemHotkey == HotkeyCombo(keyCode: 1, modifiers: 2048))
        #expect(destSettings.audioOutputHotkey == HotkeyCombo(keyCode: 31, modifiers: 2048))
        #expect(destSettings.audioInputHotkey == HotkeyCombo(keyCode: 34, modifiers: 2048))
        #expect(destSettings.systemActionHotkeys[SystemSubcommand.toggleBluetooth.rawValue] == HotkeyCombo(keyCode: 11, modifiers: 2048))
    }

    @Test func systemSettingsScannerDiscoversExtensionsSearchTermsAndThirdPartyPrefPanes() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("cmdbar-settings-scanner-\(UUID().uuidString)", isDirectory: true)
        let extDir = root.appendingPathComponent("Extensions", isDirectory: true)
        let prefDir = root.appendingPathComponent("PreferencePanes", isDirectory: true)
        try fm.createDirectory(at: extDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: prefDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        func writePlist(_ dict: [String: Any], to url: URL) throws {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
            try data.write(to: url)
        }

        // 1. Valid Apple Settings extension with searchTerms
        let btAppex = extDir.appendingPathComponent("Bluetooth.appex", isDirectory: true)
        try writePlist([
            "CFBundleIdentifier": "com.apple.BluetoothSettings",
            "CFBundleDisplayName": "Bluetooth",
            "EXAppExtensionAttributes": [
                "EXExtensionPointIdentifier": "com.apple.Settings.extension.ui",
                "SettingsExtensionAttributes": [
                    "allowsXAppleSystemPreferencesURLScheme": true,
                    "searchTermsFileName": "Bluetooth"
                ]
            ]
        ], to: btAppex.appendingPathComponent("Contents/Info.plist"))
        try writePlist([
            "Main": [
                "localizableStrings": [
                    ["title": "Bluetooth audio", "index": "wireless, headphones, pair"]
                ]
            ]
        ], to: btAppex.appendingPathComponent("Contents/Resources/en.lproj/Bluetooth.searchTerms"))

        // 2. Battery extension verifying name + icon content-type override
        let batteryAppex = extDir.appendingPathComponent("PowerPreferences.appex", isDirectory: true)
        try writePlist([
            "CFBundleIdentifier": "com.apple.Battery-Settings.extension",
            "CFBundleDisplayName": "PowerPreferences",
            "EXAppExtensionAttributes": [
                "EXExtensionPointIdentifier": "com.apple.Settings.extension.ui",
                "SettingsExtensionAttributes": [
                    "allowsXAppleSystemPreferencesURLScheme": true
                ]
            ]
        ], to: batteryAppex.appendingPathComponent("Contents/Info.plist"))

        // 3. Extension without URL scheme support (should be skipped)
        let internalAppex = extDir.appendingPathComponent("Internal.appex", isDirectory: true)
        try writePlist([
            "CFBundleIdentifier": "com.apple.Internal.extension",
            "CFBundleDisplayName": "Internal",
            "EXAppExtensionAttributes": [
                "EXExtensionPointIdentifier": "com.apple.Settings.extension.ui",
                "SettingsExtensionAttributes": [
                    "allowsXAppleSystemPreferencesURLScheme": false
                ]
            ]
        ], to: internalAppex.appendingPathComponent("Contents/Info.plist"))

        // 4. Non-settings extension (should be skipped)
        let widgetAppex = extDir.appendingPathComponent("Widget.appex", isDirectory: true)
        try writePlist([
            "CFBundleIdentifier": "com.apple.SomeWidget",
            "CFBundleDisplayName": "Widget",
            "EXAppExtensionAttributes": [
                "EXExtensionPointIdentifier": "com.apple.widgetkit-extension"
            ]
        ], to: widgetAppex.appendingPathComponent("Contents/Info.plist"))

        // 5. Third-party preference pane
        let customPane = prefDir.appendingPathComponent("CustomTool.prefPane", isDirectory: true)
        try writePlist([
            "CFBundleIdentifier": "com.example.customtool",
            "NSPrefPaneIconLabel": "Custom\nTool"
        ], to: customPane.appendingPathComponent("Contents/Info.plist"))

        let panes = SystemSettingsScanner.scan(
            extensionsDirectory: extDir,
            preferencePaneDirectories: [prefDir]
        )

        #expect(panes.map(\.title) == ["Battery", "Bluetooth", "Custom Tool"])

        let battery = try #require(panes.first { $0.bundleID == "com.apple.Battery-Settings.extension" })
        #expect(battery.title == "Battery")
        #expect(battery.iconContentTypeIdentifier == "com.apple.graphic-icon.battery")
        #expect(!battery.isThirdParty)

        let bluetooth = try #require(panes.first { $0.bundleID == "com.apple.BluetoothSettings" })
        #expect(bluetooth.keywords.contains("Bluetooth audio"))
        #expect(bluetooth.keywords.contains("headphones"))
        #expect(!bluetooth.isThirdParty)

        let thirdParty = try #require(panes.first { $0.bundleID == "com.example.customtool" })
        #expect(thirdParty.title == "Custom Tool")
        #expect(thirdParty.subtitle == "Third-Party Preference Pane")
        #expect(thirdParty.isThirdParty)
    }

    @Test @MainActor func quicklinksResolveTargetsSearchInRootFallBackInOrderAndRoundTripSettings() throws {
        // Query-string percent encoding handles &, +, #, /, spaces cleanly
        let google = Quicklink(
            title: "Google",
            target: "https://www.google.com/search?q={query}",
            alias: "g",
            isFallback: true
        )
        let googleRes = try #require(Quicklinks.resolve(google, argument: "c++ & swift #1"))
        #expect(googleRes.url.absoluteString == "https://www.google.com/search?q=c%2B%2B%20%26%20swift%20%231")
        #expect(googleRes.isLocalFile == false)

        // Path-segment encoding preserves '/' for owner/repo templates
        let repoLink = Quicklink(
            title: "GitHub Repo",
            target: "https://github.com/{repo}",
            alias: "repo"
        )
        #expect(repoLink.placeholderName == "repo")
        let repoRes = try #require(Quicklinks.resolve(repoLink, argument: "ricoberger/CmdBar"))
        #expect(repoRes.url.absoluteString == "https://github.com/ricoberger/CmdBar")

        // Custom app deep links are supported
        let obsidian = Quicklink(
            title: "Obsidian Note",
            target: "obsidian://open?vault=Notes&file={note}",
            alias: "obs"
        )
        let obsRes = try #require(Quicklinks.resolve(obsidian, argument: "Daily Note"))
        #expect(obsRes.url.absoluteString == "obsidian://open?vault=Notes&file=Daily%20Note")

        // Local paths expand '~' and support parameterized paths
        let projects = Quicklink(title: "Projects", target: "~/Projects", alias: "proj")
        let projectsRes = try #require(Quicklinks.resolve(projects))
        #expect(projectsRes.isLocalFile == true)
        #expect(projectsRes.url.path == ("~/Projects" as NSString).expandingTildeInPath)

        let projectRepo = Quicklink(title: "Project Folder", target: "~/Projects/{repo}", alias: "pf")
        let projectRepoRes = try #require(Quicklinks.resolve(projectRepo, argument: "CmdBar"))
        #expect(projectRepoRes.isLocalFile == true)
        #expect(projectRepoRes.url.path == ("~/Projects/CmdBar" as NSString).expandingTildeInPath)

        // Unsafe schemes and empty arguments are rejected
        #expect(Quicklinks.isValidTarget("javascript:alert({query})") == false)
        #expect(Quicklinks.isValidTarget("data:text/html,{query}") == false)
        #expect(Quicklinks.isValidTarget("vbscript:msgbox(1)") == false)
        #expect(Quicklinks.resolve(google, argument: "   ") == nil)

        let suiteName = "cmdbar.tests.quicklinks.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let ddg = Quicklink(
            title: "DuckDuckGo",
            target: "https://duckduckgo.com/?q={query}",
            alias: "ddg",
            isFallback: true
        )
        let github = Quicklink(
            title: "GitHub",
            target: "https://github.com/search?q={query}",
            alias: "gh",
            isFallback: false
        )
        let kagi = Quicklink(
            title: "Kagi",
            target: "https://kagi.com/search?q={query}",
            alias: "kagi",
            isFallback: true
        )
        settings.quicklinks = [ddg, github, kagi, projects]

        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Quicklinks sub-view lists configured quicklinks
        vm.enterRootCommand(.quicklinks)
        #expect(vm.results.count == 4)
        #expect(vm.results[0].title == "Quicklink: DuckDuckGo")
        #expect(vm.results[3].title == "Quicklink: Projects")

        // Entering a parameterized quicklink opens argument input with contextual placeholder
        vm.enterQuicklink(github, fromRootSearch: false)
        #expect(vm.activeQuicklink?.id == github.id)
        #expect(vm.breadcrumbTitle == "Quicklink: GitHub")
        #expect(vm.searchPlaceholder == "Enter query…")
        #expect(vm.results.isEmpty)

        vm.query = "swift concurrency"
        #expect(vm.results.count == 1)
        #expect(vm.results[0].title == "GitHub: swift concurrency")
        #expect(vm.results[0].subtitle == "https://github.com/search?q=swift%20concurrency")
        #expect(vm.footerHints == [
            FooterShortcutHint(key: "↩", label: "Open"),
            FooterShortcutHint(key: "⌘↩", label: "Copy URL"),
            FooterShortcutHint(key: "⎋", label: "Back"),
        ])

        // Navigating back from quicklink argument prompt returns to Quicklinks list
        vm.navigateBack()
        #expect(vm.activeQuicklink == nil)
        #expect(vm.activeRootCommand == .quicklinks)

        // Typing "quicklinks" in root search shows the Quicklinks command first, followed by configured quicklinks
        vm.exitToRoot()
        vm.query = "quicklinks"
        #expect(vm.results.first?.title == "Quicklinks")
        let quicklinkMatchTitles = Set(vm.results.filter { $0.category == .quicklink }.map(\.title))
        #expect(quicklinkMatchTitles == Set([
            "Quicklink: DuckDuckGo",
            "Quicklink: GitHub",
            "Quicklink: Kagi",
            "Quicklink: Projects",
        ]))

        // Inline alias + argument in root search ranks at top
        vm.query = "gh cmdbar"
        #expect(vm.results.first?.title == "GitHub: cmdbar")
        #expect(vm.results.first?.subtitle == "https://github.com/search?q=cmdbar")

        // Local folder quicklink shows Reveal hint on Cmd+Enter
        vm.query = "proj"
        let projResult = try #require(vm.results.first { $0.title == "Quicklink: Projects" })
        let projIndex = try #require(vm.results.firstIndex { $0.id == projResult.id })
        vm.selectedIndex = projIndex
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘↩", label: "Reveal")))

        // Root search falls back to Ask AI first, then fallback-enabled quicklinks in list order
        vm.query = "zxqv-unmatched-query-xyz"
        #expect(vm.results.count == 3)
        #expect(vm.results[0].title == "Ask AI: \"zxqv-unmatched-query-xyz\"")
        #expect(vm.results[1].title == "DuckDuckGo: zxqv-unmatched-query-xyz")
        #expect(vm.results[2].title == "Kagi: zxqv-unmatched-query-xyz")

        // Root search does NOT show fallback quicklinks when local results match
        vm.query = "timer"
        #expect(vm.results.allSatisfy { $0.category != .quicklink })

        // Settings round-trip via JSON export/import
        let shortcut = HotkeyCombo(keyCode: 13, modifiers: 2048)
        settings.quicklinksHotkey = shortcut
        settings.quicklinks = [
            Quicklink(
                id: ddg.id,
                title: ddg.title,
                target: ddg.target,
                alias: ddg.alias,
                symbolName: "magnifyingglass",
                isFallback: true,
                hotkey: HotkeyCombo(keyCode: 5, modifiers: 2048)
            ),
            projects,
        ]
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.quicklinks.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.quicklinksHotkey == shortcut)
        #expect(destSettings.quicklinks == settings.quicklinks)
    }

    @Test @MainActor func disabledRootCommandsHideFromOverviewSearchFallbackAndRoundTripSettings() throws {
        let suiteName = "cmdbar.tests.disabled.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        // Settings itself cannot be disabled
        settings.setCommandEnabled(.settings, false)
        #expect(settings.isCommandEnabled(.settings) == true)

        settings.setCommandEnabled(.safari, false)
        settings.setCommandEnabled(.system, false)
        settings.setCommandEnabled(.quicklinks, false)
        settings.setCommandEnabled(.ai, false)

        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Disabled commands are omitted from root overview
        vm.prepareForShow(previousApp: nil)
        let rootTitles = Set(vm.results.map(\.title))
        #expect(!rootTitles.contains("Safari"))
        #expect(!rootTitles.contains("System"))
        #expect(!rootTitles.contains("Quicklinks"))
        #expect(rootTitles.contains("Settings"))

        // Disabled subcommands are excluded from root search
        vm.query = "safari tabs"
        #expect(vm.results.allSatisfy { $0.category != .safari })

        vm.query = "lock screen"
        #expect(vm.results.allSatisfy { $0.category != .system })

        // Disabled Quicklinks omits root-search fallback
        vm.query = "zxqv-no-local-match"
        #expect(vm.results.isEmpty)

        // Cannot enter disabled root command directly
        vm.enterRootCommand(.safari)
        #expect(vm.activeRootCommand == nil)

        // Disabled commands round-trip through Settings JSON export/import
        let exported = try settings.exportSettingsData()
        let destSuite = "cmdbar.tests.disabled.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.isCommandEnabled(.safari) == false)
        #expect(destSettings.isCommandEnabled(.system) == false)
        #expect(destSettings.isCommandEnabled(.quicklinks) == false)
        #expect(destSettings.isCommandEnabled(.apps) == true)
    }

    @Test @MainActor func filesMmapIndexPersistsSearchesAndClearsCleanly() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("cmdbar-mmap-\(UUID().uuidString)", isDirectory: true)
        let subDir = tempDir.appendingPathComponent("Projects/Alpha", isDirectory: true)
        let indexURL = tempDir.appendingPathComponent("files.index")
        try fm.createDirectory(at: subDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        let noteURL = subDir.appendingPathComponent("architecture.md")
        try "# Notes".write(to: noteURL, atomically: true, encoding: .utf8)

        let files = Files(
            searchPaths: [tempDir.path],
            exclusions: ["files.index"],
            scanOnInit: false,
            indexURL: indexURL
        )
        files.refreshSync()
        #expect(files.entryCount == 3)
        #expect(fm.fileExists(atPath: indexURL.path))

        // Re-opening from the same indexURL loads mmap index immediately without rescanning
        let reopened = Files(
            searchPaths: [tempDir.path],
            exclusions: ["files.index"],
            scanOnInit: false,
            indexURL: indexURL
        )
        #expect(reopened.entryCount == 3)

        let matches = Files.search(indexData: reopened.indexData, query: "alpha architecture.md", limit: 10)
        #expect(matches.count == 1)
        #expect(matches[0].entry.name == "architecture.md")
        #expect(matches[0].entry.isDirectory == false)

        let emptyQueryMatches = Files.search(indexData: reopened.indexData, query: "", limit: 10)
        #expect(emptyQueryMatches.count == 3)

        // Clearing removes both mapped buffer and disk file
        reopened.clear()
        #expect(reopened.entryCount == 0)
        #expect(reopened.indexData.isEmpty)
        #expect(!fm.fileExists(atPath: indexURL.path))
    }

    @Test @MainActor func calendarRangeMeetingLinksAndSettingsRoundTrip() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 15, minute: 30)))

        let today = CalendarRange.today.dateInterval(relativeTo: now, calendar: cal)
        #expect(today.duration == 86_400)
        #expect(cal.component(.day, from: today.start) == 12)

        let tomorrow = CalendarRange.tomorrow.dateInterval(relativeTo: now, calendar: cal)
        #expect(tomorrow.duration == 86_400)
        #expect(cal.component(.day, from: tomorrow.start) == 13)

        let week = CalendarRange.next7Days.dateInterval(relativeTo: now, calendar: cal)
        #expect(week.duration == 7 * 86_400)

        // Meeting URL extraction prefers known video-call hosts
        let zoomURL = CalendarManager.extractMeetingURL(
            eventURL: URL(string: "https://example.com/agenda"),
            location: "Room 4B",
            notes: "Join at https://company.zoom.us/j/123456789"
        )
        #expect(zoomURL?.absoluteString == "https://company.zoom.us/j/123456789")

        let fallbackURL = CalendarManager.extractMeetingURL(
            eventURL: URL(string: "https://example.com/agenda"),
            location: nil,
            notes: "No video call"
        )
        #expect(fallbackURL?.absoluteString == "https://example.com/agenda")

        let noURL = CalendarManager.extractMeetingURL(
            eventURL: URL(string: "javascript:alert(1)"),
            location: "Office",
            notes: nil
        )
        #expect(noURL == nil)

        // Subtitle formatting
        let allDayEvent = CalendarEventItem(
            id: "1",
            eventIdentifier: "1",
            calendarItemIdentifier: "ITEM-UUID-1",
            title: "Offsite",
            startDate: today.start,
            endDate: today.end,
            isAllDay: true,
            calendarTitle: "Work",
            location: "Berlin",
            meetingURL: nil
        )
        #expect(allDayEvent.formattedSubtitle(relativeTo: now, calendar: cal) == "Today · All-day · Berlin")
        #expect(
            CalendarManager.calendarEventURL(event: allDayEvent)?.absoluteString
                == "ical://ekevent/20261212T000000Z/ITEM-UUID-1?method=show&options=more"
        )

        // Menu bar event selection skips all-day events, prefers running, then next upcoming
        let pastEvent = CalendarEventItem(
            id: "2",
            eventIdentifier: "2",
            calendarItemIdentifier: "ITEM-UUID-2",
            title: "Morning Sync",
            startDate: now.addingTimeInterval(-7200),
            endDate: now.addingTimeInterval(-3600),
            isAllDay: false,
            calendarTitle: "Work",
            location: nil,
            meetingURL: nil
        )
        let runningEvent = CalendarEventItem(
            id: "3",
            eventIdentifier: "3",
            calendarItemIdentifier: "ITEM-UUID-3",
            title: "Design Review",
            startDate: now.addingTimeInterval(-900),
            endDate: now.addingTimeInterval(900),
            isAllDay: false,
            calendarTitle: "Work",
            location: nil,
            meetingURL: nil
        )
        let upcomingEvent = CalendarEventItem(
            id: "4",
            eventIdentifier: "4",
            calendarItemIdentifier: "ITEM-UUID-4",
            title: "1:1",
            startDate: now.addingTimeInterval(1800),
            endDate: now.addingTimeInterval(3600),
            isAllDay: false,
            calendarTitle: "Work",
            location: nil,
            meetingURL: nil
        )
        #expect(CalendarManager.menuBarEvent(from: [allDayEvent, pastEvent, runningEvent, upcomingEvent], now: now)?.id == "3")
        #expect(CalendarManager.menuBarEvent(from: [allDayEvent, pastEvent, upcomingEvent], now: now)?.id == "4")
        #expect(CalendarManager.menuBarEvent(from: [allDayEvent, pastEvent], now: now) == nil)

        // Settings persistence & JSON round-trip
        let suiteName = "cmdbar.tests.calendar.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.calendarRange == .next7Days)
        #expect(settings.showCalendarInMenuBar == false)
        settings.calendarRange = .next14Days
        settings.showCalendarInMenuBar = true
        settings.calendarHotkey = HotkeyCombo(keyCode: 8, modifiers: 2048)
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.calendar.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.calendarRange == .next14Days)
        #expect(destSettings.showCalendarInMenuBar == true)
        #expect(destSettings.calendarHotkey == HotkeyCombo(keyCode: 8, modifiers: 2048))
    }

    @Test func calendarMultiDayEventExpansionAndFormatting() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        func makeDate(_ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) throws -> Date {
            try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute, second: second)))
        }

        // Now is Dec 22, 10:00 UTC; range is Next 7 Days (Dec 22 ..< Dec 29)
        let now = try makeDate(22, 10, 0)
        let weekInterval = CalendarRange.next7Days.dateInterval(relativeTo: now, calendar: cal)

        // Multi-day all-day event starting before the range (Dec 14 – Dec 24 inclusive 23:59:59)
        let vacationInclusive = CalendarEventItem(
            id: "vac-1",
            eventIdentifier: "vac-1",
            calendarItemIdentifier: "VAC-1",
            title: "Vacation - Rico",
            startDate: try makeDate(14, 0, 0),
            endDate: try makeDate(24, 23, 59, 59),
            isAllDay: true,
            calendarTitle: "Team",
            location: nil,
            meetingURL: nil
        )

        // Multi-day all-day event with exclusive midnight end (Dec 22 00:00 – Dec 24 00:00 -> Dec 22 & Dec 23 only)
        let conferenceExclusive = CalendarEventItem(
            id: "conf-1",
            eventIdentifier: "conf-1",
            calendarItemIdentifier: "CONF-1",
            title: "Conference",
            startDate: try makeDate(22, 0, 0),
            endDate: try makeDate(24, 0, 0),
            isAllDay: true,
            calendarTitle: "Work",
            location: nil,
            meetingURL: nil
        )

        // Event that ended at midnight today (Dec 21 00:00 – Dec 22 00:00) should not leak into Today
        let yesterdayAllDay = CalendarEventItem(
            id: "yest-1",
            eventIdentifier: "yest-1",
            calendarItemIdentifier: "YEST-1",
            title: "Yesterday Event",
            startDate: try makeDate(21, 0, 0),
            endDate: try makeDate(22, 0, 0),
            isAllDay: true,
            calendarTitle: "Work",
            location: nil,
            meetingURL: nil
        )

        // Multi-day timed event spanning Dec 22 14:00 – Dec 24 11:00
        let timedMultiDay = CalendarEventItem(
            id: "timed-multi",
            eventIdentifier: "timed-multi",
            calendarItemIdentifier: "TIMED-MULTI",
            title: "On-Call Shift",
            startDate: try makeDate(22, 14, 0),
            endDate: try makeDate(24, 11, 0),
            isAllDay: false,
            calendarTitle: "Ops",
            location: nil,
            meetingURL: nil
        )

        // Single-day timed event on Dec 22 07:15 – 08:15
        let morningSport = CalendarEventItem(
            id: "sport-1",
            eventIdentifier: "sport-1",
            calendarItemIdentifier: "SPORT-1",
            title: "Sport",
            startDate: try makeDate(22, 7, 15),
            endDate: try makeDate(22, 8, 15),
            isAllDay: false,
            calendarTitle: "Privat",
            location: nil,
            meetingURL: nil
        )

        let expanded = CalendarManager.expandEventsByDay(
            [vacationInclusive, conferenceExclusive, yesterdayAllDay, timedMultiDay, morningSport],
            within: weekInterval,
            calendar: cal
        )

        // Yesterday's event is excluded
        #expect(!expanded.contains(where: { $0.eventIdentifier == "yest-1" }))

        // Vacation started Dec 14 but is clamped to Dec 22, 23, 24 within the range
        let vacationDays = expanded
            .filter { $0.eventIdentifier == "vac-1" }
            .map { cal.component(.day, from: $0.displayDate) }
        #expect(vacationDays == [22, 23, 24])
        #expect(Set(expanded.filter { $0.eventIdentifier == "vac-1" }.map(\.id)).count == 3)
        // Original startDate is preserved for ical:// deep links
        for item in expanded where item.eventIdentifier == "vac-1" {
            #expect(
                CalendarManager.calendarEventURL(event: item)?.absoluteString
                    == "ical://ekevent/20261214T000000Z/VAC-1?method=show&options=more"
            )
        }

        // Exclusive-midnight all-day event only appears on Dec 22 and Dec 23
        let conferenceDays = expanded
            .filter { $0.eventIdentifier == "conf-1" }
            .map { cal.component(.day, from: $0.displayDate) }
        #expect(conferenceDays == [22, 23])

        // Day section titles reflect displayDate, not the past startDate
        let dec22Events = expanded.filter { cal.component(.day, from: $0.displayDate) == 22 }
        #expect(dec22Events.allSatisfy { $0.daySectionTitle(relativeTo: now, calendar: cal) == "Today" })
        // Sorting on Dec 22: all-day events alphabetically first, then timed events by start time
        #expect(dec22Events.map(\.title) == ["Conference", "Vacation - Rico", "Sport", "On-Call Shift"])

        // Multi-day timed event formatting & sorting across Dec 22, 23, 24
        let onCallOccurrences = expanded.filter { $0.eventIdentifier == "timed-multi" }
        #expect(onCallOccurrences.map { cal.component(.day, from: $0.displayDate) } == [22, 23, 24])
        #expect(onCallOccurrences[0].formattedSubtitle(relativeTo: now, calendar: cal, includeDay: false).hasPrefix("Starts "))
        #expect(onCallOccurrences[1].formattedSubtitle(relativeTo: now, calendar: cal, includeDay: false) == "All-day")
        #expect(onCallOccurrences[2].formattedSubtitle(relativeTo: now, calendar: cal, includeDay: false).hasPrefix("Ends "))
        #expect(onCallOccurrences[1].isAllDayOnDisplayDate(calendar: cal))
        #expect(!onCallOccurrences[0].isAllDayOnDisplayDate(calendar: cal))
        #expect(!onCallOccurrences[2].isAllDayOnDisplayDate(calendar: cal))

        // Search keywords use displayDate so ongoing multi-day events match "today" and "tomorrow"
        #expect(onCallOccurrences[0].searchKeywords(relativeTo: now, calendar: cal).contains("today"))
        #expect(onCallOccurrences[1].searchKeywords(relativeTo: now, calendar: cal).contains("tomorrow"))
    }

    @Test @MainActor func remindersSortingFormattingURLAndSettingsRoundTrip() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try #require(cal.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 15, minute: 30)))
        let yesterday = try #require(cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: now)))
        let tomorrow = try #require(cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)))

        let overdue = ReminderItem(
            id: "r1",
            calendarItemIdentifier: "REM-1",
            title: "Pay rent",
            dueDate: yesterday,
            hasDueTime: false,
            priority: .high,
            listTitle: "Personal"
        )
        let upcoming = ReminderItem(
            id: "r2",
            calendarItemIdentifier: "REM-2",
            title: "Buy milk",
            dueDate: tomorrow,
            hasDueTime: false,
            priority: .none,
            listTitle: "Groceries"
        )
        let undatedHigh = ReminderItem(
            id: "r3",
            calendarItemIdentifier: "REM-3",
            title: "Review PR",
            priority: .high,
            listTitle: "Work"
        )
        let undatedNone = ReminderItem(
            id: "r4",
            calendarItemIdentifier: "REM-4",
            title: "Clean desk",
            priority: .none,
            listTitle: "Personal"
        )

        #expect(overdue.isOverdue(relativeTo: now, calendar: cal))
        #expect(!upcoming.isOverdue(relativeTo: now, calendar: cal))
        #expect(overdue.formattedSubtitle(relativeTo: now, calendar: cal).contains("Overdue"))
        #expect(overdue.formattedSubtitle(relativeTo: now, calendar: cal).contains("High priority"))
        #expect(undatedNone.formattedSubtitle(relativeTo: now, calendar: cal) == "Personal")

        let sorted = RemindersManager.sortReminders([undatedNone, upcoming, undatedHigh, overdue], filter: .all)
        #expect(sorted.map(\.id) == ["r1", "r2", "r3", "r4"])

        #expect(
            RemindersManager.reminderURL(identifier: "REM-1")?.absoluteString
                == "x-apple-reminderkit://REMCDReminder/REM-1"
        )

        // Priority mapping
        #expect(ReminderPriority(eventKitPriority: 1) == .high)
        #expect(ReminderPriority(eventKitPriority: 5) == .medium)
        #expect(ReminderPriority(eventKitPriority: 9) == .low)
        #expect(ReminderPriority(eventKitPriority: 0) == .none)

        // Settings persistence & JSON round-trip
        let suiteName = "cmdbar.tests.reminders.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.remindersFilter == .all)
        #expect(settings.showRemindersInMenuBar == false)
        settings.remindersFilter = .today
        settings.showRemindersInMenuBar = true
        settings.remindersHotkey = HotkeyCombo(keyCode: 15, modifiers: 2048)
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.reminders.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.remindersFilter == .today)
        #expect(destSettings.showRemindersInMenuBar == true)
        #expect(destSettings.remindersHotkey == HotkeyCombo(keyCode: 15, modifiers: 2048))
    }

    @Test @MainActor func notesSQLiteReaderHTMLAndSettingsRoundTrip() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-notes-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let dbURL = tmpDir.appendingPathComponent("NoteStore.sqlite")
        var db: OpaquePointer?
        #expect(sqlite3_open(dbURL.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }

        let setupSQL = """
            CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER PRIMARY KEY, Z_NAME VARCHAR);
            INSERT INTO Z_PRIMARYKEY VALUES (12, 'ICNote'), (15, 'ICFolder');
            CREATE TABLE ZICCLOUDSYNCINGOBJECT (
                Z_PK INTEGER PRIMARY KEY,
                Z_ENT INTEGER,
                ZIDENTIFIER VARCHAR,
                ZTITLE1 VARCHAR,
                ZTITLE2 VARCHAR,
                ZSNIPPET VARCHAR,
                ZFOLDER INTEGER,
                ZFOLDERTYPE INTEGER,
                ZMODIFICATIONDATE1 REAL,
                ZISPINNED INTEGER,
                ZISPASSWORDPROTECTED INTEGER,
                ZMARKEDFORDELETION INTEGER,
                ZNEEDSINITIALFETCHFROMCLOUD INTEGER
            );
            INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE2, ZFOLDERTYPE, ZMARKEDFORDELETION, ZNEEDSINITIALFETCHFROMCLOUD) VALUES
                (1, 15, 'F-NOTES', 'Notes', 0, 0, 0),
                (2, 15, 'F-WORK', 'Work', 0, 0, 0),
                (3, 15, 'F-TRASH', 'Recently Deleted', 1, 0, 0),
                (4, 15, 'F-SMART', 'Smart Folder', 2, 0, 0),
                (5, 15, 'F-GHOST', 'Old Deleted Folder', 0, 0, 1);
            INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE1, ZSNIPPET, ZFOLDER, ZMODIFICATIONDATE1, ZISPINNED, ZISPASSWORDPROTECTED, ZMARKEDFORDELETION, ZNEEDSINITIALFETCHFROMCLOUD) VALUES
                (10, 12, 'N-PINNED', 'Pinned Note', 'Important body', 2, 700000000, 1, 0, 0, 0),
                (11, 12, 'N-RECENT', 'Recent Note', 'Latest snippet', 1, 800000000, 0, 0, 0, 0),
                (12, 12, 'N-DELETED', 'Deleted Note', 'Gone', 1, 850000000, 0, 0, 1, 0),
                (13, 12, 'N-TRASH', 'Trashed Note', 'In trash', 3, 860000000, 0, 0, 0, 0);
            """
        #expect(sqlite3_exec(db, setupSQL, nil, nil, nil) == SQLITE_OK)

        let manager = NotesManager(databasePath: dbURL.path)
        let loaded = manager.loadNotesAndFolders()
        guard case .success(let notes, let folders) = loaded else {
            Issue.record("Expected NotesManager.loadNotesAndFolders to succeed")
            return
        }

        // Excludes Recently Deleted folder and deleted/trashed notes; pinned sorts first
        #expect(folders.map(\.name) == ["Notes", "Work"])
        #expect(notes.map(\.identifier) == ["N-PINNED", "N-RECENT"])
        #expect(notes[0].isPinned == true)
        #expect(notes[0].folderName == "Work")

        // Deep link URL
        #expect(
            NotesManager.noteURL(identifier: "N-PINNED")?.absoluteString
                == "applenotes://showNote?identifier=N-PINNED"
        )

        // HTML body escaping & basic Markdown formatting
        let html = NotesManager.buildHTMLBody(
            title: "A & B <1>",
            body: "## Tasks\n- **Bold** & *italic* `code`\nLine \"2\""
        )
        #expect(
            html == "<div><h1>A &amp; B &lt;1&gt;</h1></div><div><br></div><div><h2>Tasks</h2></div><ul><li><b>Bold</b> &amp; <i>italic</i> <tt>code</tt></li></ul><div>Line &quot;2&quot;</div>"
        )

        // Settings JSON round-trip
        let suiteName = "cmdbar.tests.notes.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.notesHotkey = HotkeyCombo(keyCode: 45, modifiers: 2048)
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.notes.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.notesHotkey == HotkeyCombo(keyCode: 45, modifiers: 2048))
    }

    @Test @MainActor func translatorLanguageResolutionCycleAndSettingsRoundTrip() throws {
        let en = TranslatorLanguage(identifier: "en")
        let enGB = TranslatorLanguage(identifier: "en-GB")
        let de = TranslatorLanguage(identifier: "de")
        let fr = TranslatorLanguage(identifier: "fr")
        let zhHans = TranslatorLanguage(identifier: "zh-Hans")
        let zhHant = TranslatorLanguage(identifier: "zh-Hant")

        // Language equality
        #expect(TranslatorLanguage.isSameLanguage(en, enGB))
        #expect(!TranslatorLanguage.isSameLanguage(en, de))
        #expect(!TranslatorLanguage.isSameLanguage(zhHans, zhHant))

        // Auto-detect: German text -> English target (no flip)
        let deToEn = TranslatorManager.resolveLanguagePair(
            selectedSource: nil,
            selectedTarget: en,
            detectedSource: de,
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(deToEn == .ready(source: de, target: en, didFlipToFallback: false))

        // Auto-detect: English text -> flips to German fallback
        let enToFallback = TranslatorManager.resolveLanguagePair(
            selectedSource: nil,
            selectedTarget: en,
            detectedSource: en,
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(enToFallback == .ready(source: en, target: de, didFlipToFallback: true))

        // Auto-detect: French text while manually targeting French -> flips to default target (English)
        let frToDefault = TranslatorManager.resolveLanguagePair(
            selectedSource: nil,
            selectedTarget: fr,
            detectedSource: fr,
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(frToDefault == .ready(source: fr, target: en, didFlipToFallback: true))

        // Explicit same language -> sameLanguage
        let explicitSame = TranslatorManager.resolveLanguagePair(
            selectedSource: en,
            selectedTarget: enGB,
            detectedSource: nil,
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(explicitSame == .sameLanguage(en))

        // Undetected source -> undetected
        let undetected = TranslatorManager.resolveLanguagePair(
            selectedSource: nil,
            selectedTarget: en,
            detectedSource: nil,
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(undetected == .undetected)

        // Tab cycling targets
        let quickSwitchCycle = TranslatorManager.cycleTargets(
            quickSwitch: [en, de, fr],
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(quickSwitchCycle == [en, de, fr])

        let fallbackCycle = TranslatorManager.cycleTargets(
            quickSwitch: [],
            defaultTarget: en,
            fallbackTarget: de
        )
        #expect(fallbackCycle == [en, de])

        // NaturalLanguage detection
        let detectedGerman = TranslatorManager.detectLanguage(
            for: "Guten Morgen, wie geht es dir heute?",
            among: TranslatorLanguage.fallbackList
        )
        #expect(detectedGerman != nil)
        #expect(TranslatorLanguage.isSameLanguage(detectedGerman!, de))

        let detectedEnglish = TranslatorManager.detectLanguage(
            for: "Good morning, how are you doing today?",
            among: TranslatorLanguage.fallbackList
        )
        #expect(detectedEnglish != nil)
        #expect(TranslatorLanguage.isSameLanguage(detectedEnglish!, en))

        // Settings persistence & JSON round-trip
        let suiteName = "cmdbar.tests.translator.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.translatorDefaultTargetLanguage == "en")
        #expect(settings.translatorAutoFillSelectedText == true)
        settings.translatorDefaultTargetLanguage = "fr"
        settings.translatorFallbackTargetLanguage = "es"
        settings.translatorQuickSwitchLanguages = ["fr", "es", "de"]
        settings.translatorAutoFillSelectedText = false
        settings.translatorHotkey = HotkeyCombo(keyCode: 17, modifiers: 2048)
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.translator.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.translatorDefaultTargetLanguage == "fr")
        #expect(destSettings.translatorFallbackTargetLanguage == "es")
        #expect(destSettings.translatorQuickSwitchLanguages == ["fr", "es", "de"])
        #expect(destSettings.translatorAutoFillSelectedText == false)
        #expect(destSettings.translatorHotkey == HotkeyCombo(keyCode: 17, modifiers: 2048))
    }

    @Test func menuBarShortcutFormattingAndSettingsRoundTrip() throws {
        // Default modifier (0) implies Command (⌘)
        #expect(MenuBar.formatShortcut(cmdChar: "n", cmdGlyph: nil, modifiers: 0) == "⌘N")
        #expect(MenuBar.formatShortcut(cmdChar: "n", cmdGlyph: nil, modifiers: nil) == "⌘N")

        // Shift (1) + Command -> ⇧⌘
        #expect(MenuBar.formatShortcut(cmdChar: "n", cmdGlyph: nil, modifiers: 1) == "⇧⌘N")

        // Option (2) + Command -> ⌥⌘
        #expect(MenuBar.formatShortcut(cmdChar: "i", cmdGlyph: nil, modifiers: 2) == "⌥⌘I")

        // Control (4) + Option (2) + Shift (1) + Command -> ⌃⌥⇧⌘
        #expect(MenuBar.formatShortcut(cmdChar: "k", cmdGlyph: nil, modifiers: 1 | 2 | 4) == "⌃⌥⇧⌘K")

        // Bit 3 (8) suppresses Command
        #expect(MenuBar.formatShortcut(cmdChar: "f", cmdGlyph: nil, modifiers: 4 | 8) == "⌃F")
        #expect(MenuBar.formatShortcut(cmdChar: nil, cmdGlyph: 111, modifiers: 8) == "F1")

        // Glyphs take precedence over cmdChar
        #expect(MenuBar.formatShortcut(cmdChar: "\r", cmdGlyph: 11, modifiers: 0) == "⌘↩")
        #expect(MenuBar.formatShortcut(cmdChar: nil, cmdGlyph: 23, modifiers: 0) == "⌘⌫")
        #expect(MenuBar.formatShortcut(cmdChar: nil, cmdGlyph: 27, modifiers: 2) == "⌥⌘⎋")

        // Empty / missing key produces nil
        #expect(MenuBar.formatShortcut(cmdChar: nil, cmdGlyph: nil, modifiers: 0) == nil)
        #expect(MenuBar.formatShortcut(cmdChar: "", cmdGlyph: nil, modifiers: 0) == nil)

        // MenuBarItem path formatting
        let item = MenuBarItem(
            id: "test-1",
            title: "Show Sidebar",
            menuPath: ["View", "Sidebar"],
            shortcutDisplay: "⌥⌘S",
            pid: 123,
            axElement: nil
        )
        #expect(item.subtitle == "View › Sidebar")
        #expect(item.fullPath == "View › Sidebar › Show Sidebar")

        // Settings persistence & export/import round-trip
        let srcSuite = "cmdbar.tests.menubar.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.menubar.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let source = SettingsStore(defaults: srcDefaults)
        #expect(source.isCommandEnabled(.menuBar) == true)
        source.menuBarHotkey = HotkeyCombo(keyCode: 46, modifiers: 2048)
        source.setCommandEnabled(.menuBar, false)
        #expect(source.isCommandEnabled(.menuBar) == false)

        let exported = try source.exportSettingsData()
        let dest = SettingsStore(defaults: dstDefaults)
        try dest.importSettingsData(exported)
        #expect(dest.menuBarHotkey == HotkeyCombo(keyCode: 46, modifiers: 2048))
        #expect(dest.isCommandEnabled(.menuBar) == false)
    }

    // MARK: - Dictation

    @Test func dictationLanguageMatchingAndDefaults() {
        let us = DictationLanguage(identifier: "en_US")
        #expect(us.identifier == "en-US")
        #expect(us.shortCode == "en-US")
        #expect(DictationLanguage.isSameLanguage(us, DictationLanguage(identifier: "en-US")))
        #expect(!DictationLanguage.isSameLanguage(us, DictationLanguage(identifier: "en-GB")))

        let supported = [
            DictationLanguage(identifier: "de-DE"),
            DictationLanguage(identifier: "en-GB"),
            DictationLanguage(identifier: "en-US"),
            DictationLanguage(identifier: "fr-FR")
        ]
        #expect(DictationLanguage.defaultLocaleIdentifier(from: supported, current: Locale(identifier: "de_DE")) == "de-DE")
        #expect(DictationLanguage.defaultLocaleIdentifier(from: supported, current: Locale(identifier: "de_AT")) == "de-DE")
        #expect(DictationLanguage.defaultLocaleIdentifier(from: supported, current: Locale(identifier: "en_DE")) == "en-US")
        #expect(DictationLanguage.defaultLocaleIdentifier(from: supported, current: Locale(identifier: "en_GB")) == "en-GB")
        #expect(DictationLanguage.defaultLocaleIdentifier(from: supported, current: Locale(identifier: "ja_JP")) == "en-US")
    }

    @Test func dictationTranscriptJoiningAndAudioLevels() throws {
        #expect(DictationAudioProcessor.joinTranscript(finalized: "", volatile: "") == "")
        #expect(DictationAudioProcessor.joinTranscript(finalized: "Hello", volatile: "") == "Hello")
        #expect(DictationAudioProcessor.joinTranscript(finalized: "", volatile: "world") == "world")
        #expect(DictationAudioProcessor.joinTranscript(finalized: "Hello", volatile: "world") == "Hello world")
        #expect(DictationAudioProcessor.joinTranscript(finalized: "Hello ", volatile: " world ") == "Hello world")

        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let silent = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 256))
        silent.frameLength = 256
        if let samples = silent.floatChannelData?[0] {
            for i in 0..<256 { samples[i] = 0 }
        }
        #expect(DictationAudioProcessor.normalizedLevel(from: silent) == 0)

        let loud = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 256))
        loud.frameLength = 256
        if let samples = loud.floatChannelData?[0] {
            for i in 0..<256 { samples[i] = 0.5 }
        }
        #expect(DictationAudioProcessor.normalizedLevel(from: loud) > 0.5)
    }

    @MainActor
    @Test func dictationSettingsRoundTripAndRootGating() throws {
        let srcSuite = "cmdbar.tests.dictation.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.dictation.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let source = SettingsStore(defaults: srcDefaults)
        #expect(source.isCommandEnabled(.dictation) == true)
        #expect(source.dictationMicrophoneUID == "")
        #expect(source.dictationMuteAudioWhileRecording == true)

        source.dictationHotkey = HotkeyCombo(keyCode: 2, modifiers: 2048)
        source.dictationMicrophoneUID = "BuiltInMicrophoneDevice"
        source.dictationDefaultLanguage = "de-DE"
        source.dictationQuickSwitchLanguages = ["de-DE", "en-US"]
        source.dictationMuteAudioWhileRecording = false
        source.setCommandEnabled(.dictation, false)

        let exported = try source.exportSettingsData()
        let dest = SettingsStore(defaults: dstDefaults)
        try dest.importSettingsData(exported)

        #expect(dest.dictationHotkey == HotkeyCombo(keyCode: 2, modifiers: 2048))
        #expect(dest.dictationMicrophoneUID == "BuiltInMicrophoneDevice")
        #expect(dest.dictationDefaultLanguage == "de-DE")
        #expect(dest.dictationQuickSwitchLanguages == ["de-DE", "en-US"])
        #expect(dest.dictationMuteAudioWhileRecording == false)
        #expect(dest.isCommandEnabled(.dictation) == false)

        // Verify root overview gating & Quick Switch options
        let clipStore = ClipboardStore(databasePath: ":memory:")
        let clipMonitor = ClipboardMonitor(store: clipStore, settings: dest)
        let vm = LauncherViewModel(
            settings: dest,
            apps: Apps(searchPaths: []),
            clipboardStore: clipStore,
            clipboardMonitor: clipMonitor
        )
        #expect(!vm.results.contains(where: { $0.title == "Dictation" }))
        #expect(vm.dictationQuickSwitchOptions.map { $0.identifier } == ["de-DE", "en-US"])

        dest.setCommandEnabled(.dictation, true)
        vm.rebuildResults()
        #expect(vm.results.contains(where: { $0.title == "Dictation" }))
    }

    // MARK: - Stocks

    @Test func stocksParserDecodesChartAndSearchResponses() throws {
        let chartJSON = """
        {
          "chart": {
            "result": [
              {
                "meta": {
                  "symbol": "AAPL",
                  "shortName": "Apple Inc.",
                  "longName": "Apple Inc.",
                  "currency": "USD",
                  "exchangeName": "NMS",
                  "instrumentType": "EQUITY",
                  "regularMarketPrice": 210.50,
                  "chartPreviousClose": 200.00,
                  "regularMarketDayHigh": 212.00,
                  "regularMarketDayLow": 205.25,
                  "fiftyTwoWeekHigh": 237.49,
                  "fiftyTwoWeekLow": 164.08,
                  "regularMarketVolume": 45200000,
                  "regularMarketTime": 1700000000
                },
                "timestamp": [1700000000, 1700000300, 1700000600],
                "indicators": {
                  "quote": [
                    { "close": [206.0, null, 210.5] }
                  ]
                }
              }
            ]
          }
        }
        """
        let chartData = try StocksParser.parseChartResponse(
            Data(chartJSON.utf8),
            requestedSymbol: "aapl",
            range: .oneDay
        )
        #expect(chartData.quote.symbol == "AAPL")
        #expect(chartData.quote.displayName == "Apple Inc.")
        #expect(chartData.quote.price == 210.50)
        #expect(chartData.quote.previousClose == 200.00)
        #expect(chartData.quote.change == 10.50)
        #expect(abs((chartData.quote.changePercent ?? 0) - 5.25) < 0.001)
        #expect(chartData.quote.isPositive == true)
        #expect(chartData.quote.volume == 45_200_000)
        #expect(chartData.points.count == 2)
        #expect(chartData.points.first?.close == 206.0)
        #expect(chartData.points.last?.close == 210.5)

        let searchJSON = """
        {
          "quotes": [
            { "symbol": "SAP.DE", "shortname": "SAP    SE", "exchDisp": "XETRA", "quoteType": "EQUITY" },
            { "symbol": "sap.de", "shortname": "Duplicate", "exchDisp": "XETRA", "quoteType": "EQUITY" },
            { "symbol": "SAP", "longname": "SAP SE ADR", "exchange": "NYQ", "quoteType": "EQUITY" }
          ]
        }
        """
        let matches = try StocksParser.parseSearchResponse(Data(searchJSON.utf8))
        #expect(matches.count == 2)
        #expect(matches[0].symbol == "SAP.DE")
        #expect(matches[0].name == "SAP SE")
        #expect(matches[0].exchange == "XETRA")
        #expect(matches[1].symbol == "SAP")
        #expect(matches[1].name == "SAP SE ADR")
    }

    @Test func stocksFormatterAndLinks() {
        #expect(StocksFormatter.formatPrice(332.32, currency: "USD") == "$332.32")
        #expect(StocksFormatter.formatPrice(142.5, currency: "EUR") == "€142.50")
        #expect(StocksFormatter.formatPrice(450.0, currency: "GBp") == "GBp 450.00")
        #expect(StocksFormatter.formatPrice(0.0452, currency: "USD") == "$0.0452")
        #expect(StocksFormatter.formatSignedDelta(4.12) == "+4.12")
        #expect(StocksFormatter.formatSignedDelta(-6.33) == "-6.33")
        #expect(StocksFormatter.formatPercent(1.234) == "+1.23%")
        #expect(StocksFormatter.formatPercent(-1.876) == "-1.88%")
        #expect(StocksFormatter.formatVolume(33_700_000) == "33.70M")
        #expect(StocksFormatter.formatVolume(1_250_000_000) == "1.25B")
        #expect(StocksFormatter.formatVolume(450_500) == "450.5K")

        #expect(StockChartRange.oneDay.cycled(by: 1) == .oneWeek)
        #expect(StockChartRange.oneDay.cycled(by: -1) == .all)
        #expect(StockChartRange.all.cycled(by: 1) == .oneDay)

        #expect(StocksLinks.yahooFinanceURL(for: "AAPL")?.absoluteString == "https://finance.yahoo.com/quote/AAPL")
        #expect(StocksLinks.yahooFinanceURL(for: "^GSPC")?.absoluteString == "https://finance.yahoo.com/quote/%5EGSPC")
        #expect(StocksLinks.appleStocksURL(for: "AAPL")?.absoluteString == "stocks://?symbol=AAPL")
    }

    @MainActor
    @Test func stocksServiceHostFallbackAndDiskCache() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-stocks-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let cacheURL = tempDir.appendingPathComponent("stocks-cache.json")

        let payload = Data("""
        {
          "chart": {
            "result": [
              {
                "meta": {
                  "symbol": "MSFT",
                  "shortName": "Microsoft",
                  "currency": "USD",
                  "exchangeName": "NMS",
                  "regularMarketPrice": 420.00,
                  "chartPreviousClose": 410.00
                },
                "timestamp": [1700000000, 1700000300],
                "indicators": { "quote": [{ "close": [415.0, 420.0] }] }
              }
            ]
          }
        }
        """.utf8)

        let service = StocksService(cacheURL: cacheURL) { url in
            if url.host == "query1.finance.yahoo.com" {
                return (Data(), 503)
            }
            return (payload, 200)
        }

        await service.refreshWatchlist(symbols: ["MSFT"], force: true)
        let quote = try #require(service.cachedQuote(for: "MSFT"))
        #expect(quote.price == 420.0)
        #expect(quote.displayName == "Microsoft")

        // Reload from disk into a fresh StocksService without hitting network
        let reloaded = StocksService(cacheURL: cacheURL) { _ in
            throw StocksError.httpStatus(500)
        }
        let persisted = try #require(reloaded.cachedQuote(for: "MSFT"))
        #expect(persisted.price == 420.0)
        #expect(persisted.symbol == "MSFT")

        // Removing a symbol clears both memory and disk cache
        reloaded.removeCachedSymbol("MSFT")
        #expect(reloaded.cachedQuote(for: "MSFT") == nil)
        let afterRemoval = StocksService(cacheURL: cacheURL) { _ in
            throw StocksError.httpStatus(500)
        }
        #expect(afterRemoval.cachedQuote(for: "MSFT") == nil)
    }

    @MainActor
    @Test func stocksSettingsRoundTripAndLauncherNavigation() throws {
        let srcSuite = "cmdbar.tests.stocks.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.stocks.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let source = SettingsStore(defaults: srcDefaults)
        #expect(source.isCommandEnabled(.stocks) == true)
        #expect(source.stockWatchlist == StockWatchlistItem.defaultWatchlist)

        let customWatchlist = [
            StockWatchlistItem(symbol: "SAP.DE", name: "SAP SE"),
            StockWatchlistItem(symbol: "AAPL", name: "Apple Inc.")
        ]
        source.stocksHotkey = HotkeyCombo(keyCode: 1, modifiers: 2048)
        source.stockWatchlist = customWatchlist
        source.setCommandEnabled(.stocks, false)

        let exported = try source.exportSettingsData()
        let dest = SettingsStore(defaults: dstDefaults)
        try dest.importSettingsData(exported)

        #expect(dest.stocksHotkey == HotkeyCombo(keyCode: 1, modifiers: 2048))
        #expect(dest.stockWatchlist == customWatchlist)
        #expect(dest.isCommandEnabled(.stocks) == false)

        let clipStore = ClipboardStore(databasePath: ":memory:")
        let clipMonitor = ClipboardMonitor(store: clipStore, settings: dest)
        let stocksService = StocksService(cacheURL: nil) { _ in (Data(), 500) }
        let vm = LauncherViewModel(
            settings: dest,
            apps: Apps(searchPaths: []),
            clipboardStore: clipStore,
            clipboardMonitor: clipMonitor,
            stocksService: stocksService
        )

        #expect(!vm.results.contains(where: { $0.title == "Stocks" }))

        dest.setCommandEnabled(.stocks, true)
        vm.rebuildResults()
        #expect(vm.results.contains(where: { $0.title == "Stocks" }))

        vm.enterRootCommand(.stocks)
        #expect(vm.activeRootCommand == .stocks)
        #expect(vm.results.map(\.title) == ["SAP.DE", "AAPL"])
        #expect(vm.footerHints.contains(where: { $0.key == "⌘S" && $0.label == "Unwatch" }))

        // Cmd+Enter is intentionally unbound in the Stocks list view
        vm.executeSelected(copyOnly: true)
        #expect(vm.isShowingStockDetail == false)
        #expect(dest.stockWatchlist.map(\.symbol) == ["SAP.DE", "AAPL"])

        // Cmd+S toggles watchlist membership (removes selected watchlist item) without opening detail
        vm.toggleSelectedStockWatchlist()
        #expect(vm.isShowingStockDetail == false)
        #expect(dest.stockWatchlist.map(\.symbol) == ["AAPL"])
        #expect(vm.results.map(\.title) == ["AAPL"])
        #expect(vm.statusMessage == "Removed SAP.DE from watchlist")

        // Toggling a non-watchlist symbol adds it back
        vm.toggleStockWatchlist(symbol: "SAP.DE", name: "SAP SE")
        #expect(dest.stockWatchlist.map(\.symbol) == ["AAPL", "SAP.DE"])
        #expect(vm.results.map(\.title) == ["AAPL", "SAP.DE"])
        #expect(vm.statusMessage == "Added SAP.DE to watchlist")

        // Enter opens the in-panel Stock Detail view
        vm.executeSelected(copyOnly: false)
        #expect(vm.isShowingStockDetail == true)
        #expect(vm.stockDetailSymbol == "AAPL")
        #expect(vm.stockDetailRange == .oneDay)
        #expect(vm.isStockDetailInWatchlist == true)
        #expect(vm.footerHints.contains(where: { $0.key == "⌘S" && $0.label == "Unwatch" }))

        // Toggling watchlist from Stock Detail view updates membership and hint
        vm.toggleStockDetailWatchlist()
        #expect(vm.isShowingStockDetail == true)
        #expect(vm.isStockDetailInWatchlist == false)
        #expect(dest.stockWatchlist.map(\.symbol) == ["SAP.DE"])
        #expect(vm.footerHints.contains(where: { $0.key == "⌘S" && $0.label == "Watch" }))

        vm.toggleStockDetailWatchlist()
        #expect(vm.isStockDetailInWatchlist == true)
        #expect(dest.stockWatchlist.map(\.symbol) == ["SAP.DE", "AAPL"])

        // Tab / Shift+Tab cycles chart range
        vm.cycleStockChartRange(by: 1)
        #expect(vm.stockDetailRange == .oneWeek)
        vm.cycleStockChartRange(by: -1)
        #expect(vm.stockDetailRange == .oneDay)

        // Esc returns from detail view to Stocks list, then to root
        vm.navigateBack()
        #expect(vm.isShowingStockDetail == false)
        #expect(vm.activeRootCommand == .stocks)
        #expect(vm.results.map(\.title) == ["SAP.DE", "AAPL"])

        vm.navigateBack()
        #expect(vm.activeRootCommand == nil)
    }

    // MARK: - AI

    @Test func aiURLPolicyAllowsHTTPAndHTTPSAndBuildsEndpoints() throws {
        // Allows HTTPS and HTTP on any host (including LAN / Tailscale local models)
        let lan = try AIURLPolicy.completionURL(baseURL: "http://100.64.0.12:11434/v1", wireFormat: .openAICompatible)
        #expect(lan.absoluteString == "http://100.64.0.12:11434/v1/chat/completions")

        let openai = try AIURLPolicy.completionURL(baseURL: "https://api.openai.com/v1", wireFormat: .openAICompatible)
        #expect(openai.absoluteString == "https://api.openai.com/v1/chat/completions")

        let anthropic = try AIURLPolicy.completionURL(baseURL: "https://api.anthropic.com", wireFormat: .anthropicMessages)
        #expect(anthropic.absoluteString == "https://api.anthropic.com/v1/messages")

        let models = try AIURLPolicy.modelsURL(baseURL: "http://macbook.local:1234/v1", wireFormat: .openAICompatible)
        #expect(models.absoluteString == "http://macbook.local:1234/v1/models")

        #expect(throws: AIProviderError.self) {
            _ = try AIURLPolicy.validateBaseURL("ftp://example.com/v1")
        }
        #expect(throws: AIProviderError.self) {
            _ = try AIURLPolicy.validateBaseURL("file:///etc/passwd")
        }
    }

    @Test func aiContextBudgetTrimsOldestMessagesAndBuildsTitle() {
        let m1 = AIChatMessage(role: .user, content: String(repeating: "a", count: 60))
        let m2 = AIChatMessage(role: .assistant, content: String(repeating: "b", count: 60))
        let m3 = AIChatMessage(role: .user, content: "latest question")

        let bounded = AIContextBudget.boundedMessages([m1, m2, m3], maxCharacters: 100)
        #expect(bounded.count == 2)
        #expect(bounded[0].id == m2.id)
        #expect(bounded[1].id == m3.id)

        let title = AIContextBudget.makeConversationTitle(from: "  First line\nSecond line  ")
        #expect(title == "First line Second line")
    }

    @Test func aiSSEParserDecodesOpenAIAnthropicAndRedactsErrors() throws {
        let openAIData = #"{"choices":[{"delta":{"content":"Hello "}}]}"#
        #expect(AISSEParser.extractOpenAIDelta(from: openAIData) == "Hello ")

        let anthropicData = #"{"type":"content_block_delta","delta":{"type":"text_delta","text":"world"}}"#
        #expect(try AISSEParser.extractAnthropicDelta(from: anthropicData) == "world")

        let anthropicError = #"{"type":"error","error":{"message":"Rate limited"}}"#
        #expect(throws: AIProviderError.self) {
            _ = try AISSEParser.extractAnthropicDelta(from: anthropicError)
        }

        let errBody = Data(#"{"error":{"message":"Invalid key sk-secret-12345678"}}"#.utf8)
        let parsed = AISSEParser.extractErrorMessage(from: errBody, redactKey: "sk-secret-12345678")
        #expect(parsed == "Invalid key [redacted]")

        let geminiArrayErr = Data(#"[{"error":{"code":400,"message":"Missing or invalid Authorization header.","status":"INVALID_ARGUMENT"}}]"#.utf8)
        #expect(AISSEParser.extractErrorMessage(from: geminiArrayErr, redactKey: nil) == "Missing or invalid Authorization header.")
    }

    @Test func aiHTTPProviderBuildsOpenAIAndAnthropicRequests() throws {
        let openAIConn = AIConnection(name: "Local", kind: .custom, baseURL: "http://192.168.1.5:11434/v1", models: ["llama3"])
        let openAIProvider = HTTPAIProvider(connection: openAIConn, modelID: "llama3", apiKey: nil)
        let req1 = try openAIProvider.buildStreamRequest(
            messages: [AIChatMessage(role: .user, content: "Hi")],
            systemPrompt: "Be brief"
        )
        #expect(req1.value(forHTTPHeaderField: "Authorization") == nil)
        let body1 = try JSONSerialization.jsonObject(with: try #require(req1.httpBody)) as? [String: Any]
        #expect(body1?["model"] as? String == "llama3")
        #expect((body1?["messages"] as? [[String: String]])?.first?["role"] == "system")

        let claudeConn = AIConnection(name: "Claude", kind: .anthropic, baseURL: "https://api.anthropic.com", models: ["claude-sonnet-4-5"])
        let claudeProvider = HTTPAIProvider(connection: claudeConn, modelID: "claude-sonnet-4-5", apiKey: "sk-ant-test")
        let req2 = try claudeProvider.buildStreamRequest(
            messages: [AIChatMessage(role: .user, content: "Hi")],
            systemPrompt: "Be concise"
        )
        #expect(req2.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test")
        #expect(req2.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        let body2 = try JSONSerialization.jsonObject(with: try #require(req2.httpBody)) as? [String: Any]
        #expect(body2?["system"] as? String == "Be concise")
    }

    @Test @MainActor func aiChatHistoryStorePersistsSearchesDeletesAndPrunes() {
        let store = AIChatHistoryStore(databasePath: ":memory:", retentionDays: nil)
        let convID = UUID()
        let msgs = [
            AIChatMessage(role: .user, content: "How does Swift concurrency work?"),
            AIChatMessage(role: .assistant, content: "Swift uses actors and structured concurrency."),
        ]
        store.saveConversation(
            id: convID,
            title: "How does Swift concurrency work?",
            modelSelection: .appleIntelligence,
            modelLabel: "Apple Intelligence",
            messages: msgs,
            retentionDays: nil
        )

        #expect(store.conversationCount() == 1)
        let all = store.listConversations()
        #expect(all.count == 1)
        #expect(all[0].title == "How does Swift concurrency work?")
        #expect(all[0].messageCount == 2)

        // Search matches message content as well as title
        #expect(store.listConversations(query: "actors").count == 1)
        #expect(store.listConversations(query: "nonexistent-xyz").isEmpty)

        // Reload messages in order
        let loaded = store.loadMessages(conversationID: convID)
        #expect(loaded.count == 2)
        #expect(loaded[0].role == .user)
        #expect(loaded[1].role == .assistant)

        // Delete removes conversation
        store.deleteConversation(id: convID)
        #expect(store.conversationCount() == 0)
    }

    @Test @MainActor func aiNavigationFallbackHistoryAndQuickActions() throws {
        let suiteName = "cmdbar.tests.ai.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let historyStore = AIChatHistoryStore(databasePath: ":memory:", retentionDays: nil)
        let aiManager = AIManager(settings: settings, historyStore: historyStore)

        let convID = UUID()
        historyStore.saveConversation(
            id: convID,
            title: "Explain SQLite WAL",
            modelSelection: .appleIntelligence,
            modelLabel: "Apple Intelligence",
            messages: [
                AIChatMessage(role: .user, content: "Explain SQLite WAL"),
                AIChatMessage(role: .assistant, content: "Write-ahead logging improves concurrency."),
            ],
            retentionDays: nil
        )

        let apps = Apps(searchPaths: [])
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: apps,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            aiManager: aiManager
        )

        // Selecting AI root command shows AI: New Chat, AI: History, and all Quick Actions directly
        vm.enterRootCommand(.ai)
        #expect(vm.activeRootCommand == .ai)
        #expect(vm.results.map(\.title) == [
            "AI: New Chat",
            "AI: History",
            "AI: Fix Grammar",
            "AI: Rewrite",
            "AI: Summarize",
        ])

        // Entering History shows saved conversation and supports deletion
        vm.enterAISubcommand(.history)
        #expect(vm.results.count == 1)
        #expect(vm.results[0].title == "Explain SQLite WAL")
        #expect(vm.results[0].isDeletable == true)

        vm.deleteSelectedClipboardEntry()
        #expect(vm.results.isEmpty)
        #expect(historyStore.conversationCount() == 0)

        // Root search fallback respects aiSearchFallback toggle
        vm.exitToRoot()
        vm.query = "zxqv-ask-ai-fallback"
        #expect(vm.results.first?.title == "Ask AI: \"zxqv-ask-ai-fallback\"")

        settings.aiSearchFallback = false
        vm.rebuildResults()
        #expect(vm.results.allSatisfy { $0.category != .ai })
    }

    // MARK: - MCP Client

    @Test func mcpToolNameSanitizationUniquenessAndTruncation() {
        let s1 = MCPServerConfig(name: "My GitHub Server!", transport: .stdio)
        let s2 = MCPServerConfig(name: "My GitHub Server?", transport: .http)
        let s3 = MCPServerConfig(name: "   ", transport: .stdio)
        let slugs = MCPToolName.uniqueSlugs(for: [s1, s2, s3])

        #expect(slugs[s1.id] == "my_github_server")
        #expect(slugs[s2.id] == "my_github_server_2")
        #expect(slugs[s3.id] == "mcp")

        let wire = MCPToolName.makeWireName(serverSlug: "my_github_server", toolName: "search.issues/v2")
        #expect(wire == "my_github_server__search_issues_v2")
        #expect(wire.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") })

        let longTool = String(repeating: "very_long_tool_segment_", count: 5)
        let truncated = MCPToolName.makeWireName(serverSlug: "my_github_server", toolName: longTool)
        #expect(truncated.count <= MCPToolName.maxLength)
        #expect(truncated.hasPrefix("my_github_server__"))

        var used: Set<String> = []
        let first = MCPToolName.uniqueWireName(serverSlug: "srv", toolName: longTool, used: &used)
        let second = MCPToolName.uniqueWireName(serverSlug: "srv", toolName: longTool + "_extra", used: &used)
        #expect(first != second)
        #expect(first.count <= MCPToolName.maxLength)
        #expect(second.count <= MCPToolName.maxLength)
        #expect(second.hasPrefix("srv__"))
    }

    @Test func aiProviderToolRequestEncodingAndStreamedToolCallAccumulation() throws {
        let tool = MCPToolDefinition(
            serverID: UUID(),
            serverName: "Web",
            wireName: "web__search",
            originalName: "search",
            description: "Search the web",
            inputSchema: [
                "type": .string("object"),
                "properties": .object([
                    "query": .object(["type": .string("string")]),
                ]),
                "required": .array([.string("query")]),
            ]
        )

        // OpenAI-compatible request includes function tools
        let openAIConn = AIConnection(name: "OpenAI", kind: .openAI, baseURL: "https://api.openai.com/v1", models: ["gpt-4o"])
        let openAIProvider = HTTPAIProvider(connection: openAIConn, modelID: "gpt-4o", apiKey: "sk-test", tools: [tool])
        let openAIReq = try openAIProvider.buildStreamRequest(
            messages: [AIChatMessage(role: .user, content: "Search Swift")],
            systemPrompt: nil
        )
        let openAIBodyData = try #require(openAIReq.httpBody)
        let openAIBody = try #require(try JSONSerialization.jsonObject(with: openAIBodyData) as? [String: Any])
        let openAITools = try #require(openAIBody["tools"] as? [[String: Any]])
        #expect(openAITools.count == 1)
        #expect(openAITools[0]["type"] as? String == "function")
        let fn = try #require(openAITools[0]["function"] as? [String: Any])
        #expect(fn["name"] as? String == "web__search")
        #expect(fn["description"] as? String == "Search the web")

        // OpenAI streamed tool_calls fragment accumulation (including Gemini extra_content thought_signature)
        var openAIAcc = OpenAIStreamAccumulator()
        _ = openAIAcc.ingest(dataLine: #"{"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_1","type":"function","function":{"name":"web__search","arguments":"{\"que"},"extra_content":{"google":{"thought_signature":"sig_abc123"}}}]}}]}"#)
        _ = openAIAcc.ingest(dataLine: #"{"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"ry\":\"swift 6\"}"}}]}}]}"#)
        _ = openAIAcc.ingest(dataLine: #"{"choices":[{"delta":{},"finish_reason":"tool_calls"}]}"#)
        #expect(openAIAcc.finishReason == "tool_calls")
        #expect(openAIAcc.finalizedToolCalls == [
            AIToolCallRequest(
                id: "call_1",
                name: "web__search",
                argumentsJSON: #"{"query":"swift 6"}"#,
                extraContent: ["google": .object(["thought_signature": .string("sig_abc123")])]
            ),
        ])

        let echoedAssistant = HTTPAIProvider.buildOpenAIAssistantToolCallMessage(
            text: openAIAcc.text,
            toolCalls: openAIAcc.finalizedToolCalls,
            extraContent: openAIAcc.messageExtraContent
        )
        let echoedCalls = try #require(echoedAssistant["tool_calls"] as? [[String: Any]])
        let echoedExtra = try #require(echoedCalls[0]["extra_content"] as? [String: Any])
        let echoedGoogle = try #require(echoedExtra["google"] as? [String: Any])
        #expect(echoedGoogle["thought_signature"] as? String == "sig_abc123")

        // Anthropic Messages request includes input_schema tools
        let claudeConn = AIConnection(name: "Claude", kind: .anthropic, baseURL: "https://api.anthropic.com", models: ["claude-sonnet-4-5"])
        let claudeProvider = HTTPAIProvider(connection: claudeConn, modelID: "claude-sonnet-4-5", apiKey: "sk-ant", tools: [tool])
        let claudeReq = try claudeProvider.buildStreamRequest(
            messages: [AIChatMessage(role: .user, content: "Search Swift")],
            systemPrompt: nil
        )
        let claudeBodyData = try #require(claudeReq.httpBody)
        let claudeBody = try #require(try JSONSerialization.jsonObject(with: claudeBodyData) as? [String: Any])
        let claudeTools = try #require(claudeBody["tools"] as? [[String: Any]])
        #expect(claudeTools.count == 1)
        #expect(claudeTools[0]["name"] as? String == "web__search")
        #expect((claudeTools[0]["input_schema"] as? [String: Any])?["type"] as? String == "object")

        // Anthropic streamed tool_use + input_json_delta accumulation
        var anthropicAcc = AnthropicStreamAccumulator()
        let textDelta = try anthropicAcc.ingest(dataLine: #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Checking..."}}"#)
        #expect(textDelta == "Checking...")
        _ = try anthropicAcc.ingest(dataLine: #"{"type":"content_block_start","index":1,"content_block":{"type":"tool_use","id":"toolu_1","name":"web__search","input":{}}}"#)
        _ = try anthropicAcc.ingest(dataLine: #"{"type":"content_block_delta","index":1,"delta":{"type":"input_json_delta","partial_json":"{\"query\":"}}"#)
        _ = try anthropicAcc.ingest(dataLine: #"{"type":"content_block_delta","index":1,"delta":{"type":"input_json_delta","partial_json":"\"mcp\"}"}}"#)
        _ = try anthropicAcc.ingest(dataLine: #"{"type":"message_delta","delta":{"stop_reason":"tool_use"}}"#)
        #expect(anthropicAcc.stopReason == "tool_use")
        #expect(anthropicAcc.finalizedToolCalls == [
            AIToolCallRequest(id: "toolu_1", name: "web__search", argumentsJSON: #"{"query":"mcp"}"#),
        ])

        // Summary extraction helper
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"url":"https://docs.swift.org/swift-book/documentation/the-swift-programming-language"}"#) == "docs.swift.org/swift-book/documentation/the-swift-programmi…")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"query":"swift foundation models"}"#) == "swift foundation models")
    }

    @Test func mcpStdioTransportRoundTripAndStderrReporting() async throws {
        let script = """
        import sys, json
        for line in sys.stdin:
            line = line.strip()
            if not line:
                continue
            msg = json.loads(line)
            method = msg.get("method")
            req_id = msg.get("id")
            if method == "initialize":
                resp = {"jsonrpc": "2.0", "id": req_id, "result": {"protocolVersion": "2025-03-26", "capabilities": {}, "serverInfo": {"name": "mock", "version": "1.0"}}}
                print(json.dumps(resp), flush=True)
            elif method == "notifications/initialized":
                continue
            elif method == "tools/list":
                resp = {"jsonrpc": "2.0", "id": req_id, "result": {"tools": [{"name": "echo", "description": "Echoes text", "inputSchema": {"type": "object", "properties": {"text": {"type": "string"}}}}]}}
                print(json.dumps(resp), flush=True)
            elif method == "tools/call":
                args = msg.get("params", {}).get("arguments", {})
                text = args.get("text", "")
                resp = {"jsonrpc": "2.0", "id": req_id, "result": {"content": [{"type": "text", "text": "echo:" + text}], "isError": False}}
                print(json.dumps(resp), flush=True)
        """

        let config = MCPServerConfig(
            name: "Mock Stdio",
            transport: .stdio,
            command: "/usr/bin/python3",
            args: ["-u", "-c", script]
        )
        let transport = MCPStdioTransport(
            command: config.command,
            args: config.args,
            envOverrides: [:],
            shellEnvProvider: { ProcessInfo.processInfo.environment }
        )
        let client = MCPClient(config: config, transport: transport)
        defer { Task { await client.close() } }

        try await client.initialize()
        let tools = try await client.listTools(serverSlug: "mock_stdio")
        #expect(tools.count == 1)
        #expect(tools[0].originalName == "echo")
        #expect(tools[0].wireName == "mock_stdio__echo")

        let (output, isError) = try await client.callTool(name: "echo", arguments: ["text": .string("hello")])
        #expect(output == "echo:hello")
        #expect(isError == false)

        await client.close()

        // Non-zero exit should surface stderr diagnostics
        let failingTransport = MCPStdioTransport(
            command: "/bin/sh",
            args: ["-c", "echo 'missing API token' >&2; exit 42"],
            envOverrides: [:],
            shellEnvProvider: { ProcessInfo.processInfo.environment }
        )
        let failingClient = MCPClient(
            config: MCPServerConfig(name: "Failing", transport: .stdio, command: "/bin/sh"),
            transport: failingTransport
        )
        do {
            try await failingClient.initialize()
            Issue.record("Expected failing stdio server to throw")
        } catch {
            let desc = error.localizedDescription
            #expect(desc.contains("42") || desc.contains("closed"))
            #expect(desc.contains("missing API token"))
        }
        await failingClient.close()
    }

    @Test @MainActor func mcpOutputTruncationAndErrorAsToolResultRecovery() async throws {
        // Multi-byte UTF-8 safe truncation to 32 KB
        let emojiChunk = String(repeating: "🚀", count: 10_000) // 40,000 UTF-8 bytes
        let truncated = MCPOutputTruncator.truncate(emojiChunk)
        #expect(truncated.utf8.count <= MCPOutputTruncator.maxBytes)
        #expect(truncated.hasSuffix("\n[truncated]"))

        let short = "hello world"
        #expect(MCPOutputTruncator.truncate(short) == short)

        // Calling an unknown / unavailable tool returns (errorMessage, isError: true) without throwing
        let suiteName = "cmdbar.tests.mcp.recovery.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let manager = MCPManager(settings: settings)
        let result = await manager.callTool(wireName: "missing__tool", argumentsJSON: "{}")
        #expect(result.isError == true)
        #expect(result.output.contains("missing__tool"))
    }

    @Test @MainActor func aiChatHistoryStorePersistsRepairsAndCascadesMessageTools() {
        let store = AIChatHistoryStore(databasePath: ":memory:", retentionDays: nil)
        let convID = UUID()
        let tool1 = AIChatToolUse(serverName: "Web", toolName: "web_search", summary: "swift 6", status: .succeeded)
        let tool2 = AIChatToolUse(serverName: "Web", toolName: "web_fetch", summary: "swift.org", status: .running)

        let msgs = [
            AIChatMessage(role: .user, content: "Find Swift 6 info"),
            AIChatMessage(role: .assistant, content: "Here is what I found.", toolUses: [tool1, tool2]),
        ]
        store.saveConversation(
            id: convID,
            title: "Find Swift 6 info",
            modelSelection: .appleIntelligence,
            modelLabel: "Apple Intelligence",
            messages: msgs,
            retentionDays: nil
        )

        #expect(store.toolRowCount() == 2)

        let loaded = store.loadMessages(conversationID: convID)
        #expect(loaded.count == 2)
        #expect(loaded[0].toolUses.isEmpty)
        #expect(loaded[1].toolUses.count == 2)
        #expect(loaded[1].toolUses[0].toolName == "web_search")
        #expect(loaded[1].toolUses[0].status == .succeeded)
        // .running tool rows are repaired to .failed on load
        #expect(loaded[1].toolUses[1].toolName == "web_fetch")
        #expect(loaded[1].toolUses[1].status == .failed)

        // Deleting conversation cascades to messages and message_tools
        store.deleteConversation(id: convID)
        #expect(store.conversationCount() == 0)
        #expect(store.toolRowCount() == 0)
    }

    @Test @MainActor func settingsSnapshotExcludesMCPServers() throws {
        let suiteA = "cmdbar.tests.mcp.export.\(UUID().uuidString)"
        let suiteB = "cmdbar.tests.mcp.import.\(UUID().uuidString)"
        let defaultsA = try #require(UserDefaults(suiteName: suiteA))
        let defaultsB = try #require(UserDefaults(suiteName: suiteB))
        defer {
            defaultsA.removePersistentDomain(forName: suiteA)
            defaultsB.removePersistentDomain(forName: suiteB)
        }

        let settingsA = SettingsStore(defaults: defaultsA)
        settingsA.mcpServers = [
            MCPServerConfig(name: "Secret Server", transport: .http, url: "https://internal.example.com/mcp", authHeaderName: "Authorization"),
        ]

        let exportedData = try settingsA.exportSettingsData()
        let exportedJSON = try #require(String(data: exportedData, encoding: .utf8))
        #expect(!exportedJSON.contains("mcpServers"))
        #expect(!exportedJSON.contains("Secret Server"))

        let settingsB = SettingsStore(defaults: defaultsB)
        let existingServer = MCPServerConfig(name: "Local Server", transport: .stdio, command: "/usr/bin/true")
        settingsB.mcpServers = [existingServer]
        try settingsB.importSettingsData(exportedData)
        #expect(settingsB.mcpServers == [existingServer])
    }

    // MARK: - Split-Pane Preview

    @Test func scriptResponseParsesOptionalMarkdownPreview() throws {
        let json = """
        {
          "items": [
            {
              "id": "pr-1",
              "title": "#1 Fix bug",
              "subtitle": "repo",
              "preview": "## Summary\\n\\n- Fixes crash\\n- Adds test"
            },
            {
              "id": "pr-2",
              "title": "#2 Blank preview",
              "preview": "   \\n\\t  "
            },
            {
              "id": "pr-3",
              "title": "#3 No preview"
            }
          ]
        }
        """
        let response = try Scripts.decodeResponse(from: Data(json.utf8))
        #expect(response.items.count == 3)
        #expect(response.items[0].preview == "## Summary\n\n- Fixes crash\n- Adds test")
        #expect(response.items[1].preview == nil)
        #expect(response.items[2].preview == nil)
    }

    @MainActor
    @Test func filePreviewLoaderHandlesTextTruncationBinaryDirectoryAndMissing() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-preview-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // 1. UTF-8 text file
        let textURL = tempDir.appendingPathComponent("notes.txt")
        try "Hello\nWorld".write(to: textURL, atomically: true, encoding: .utf8)
        let textPreview = await FilePreviewLoader.load(url: textURL)
        if case .text(let content, let truncated) = textPreview.content {
            #expect(content == "Hello\nWorld")
            #expect(truncated == false)
        } else {
            Issue.record("Expected .text preview for notes.txt")
        }

        // 2. Truncated UTF-8 file with multi-byte characters at boundary
        let bigURL = tempDir.appendingPathComponent("big.log")
        let bigText = String(repeating: "a", count: FilePreviewLoader.maxTextPreviewBytes - 1) + "🚀tail"
        try bigText.write(to: bigURL, atomically: true, encoding: .utf8)
        let bigPreview = await FilePreviewLoader.load(url: bigURL)
        if case .text(let content, let truncated) = bigPreview.content {
            #expect(truncated == true)
            #expect(content.utf8.count <= FilePreviewLoader.maxTextPreviewBytes)
        } else {
            Issue.record("Expected truncated .text preview for big.log")
        }

        // 3. Binary file with NUL bytes rejected by readUTF8Preview
        let binURL = tempDir.appendingPathComponent("blob.bin")
        try Data([0x89, 0x50, 0x00, 0x4E, 0x47]).write(to: binURL)
        #expect(FilePreviewLoader.readUTF8Preview(at: binURL) == nil)

        // 4. Directory listing
        let subDir = tempDir.appendingPathComponent("alpha-dir", isDirectory: true)
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
        let dirPreview = await FilePreviewLoader.load(url: tempDir)
        if case .directory(let items, let totalCount) = dirPreview.content {
            #expect(totalCount == 4)
            #expect(items.first?.name == "alpha-dir")
            #expect(items.first?.isDirectory == true)
        } else {
            Issue.record("Expected .directory preview for tempDir")
        }

        // 5. Missing file
        let missingURL = tempDir.appendingPathComponent("does-not-exist.txt")
        let missingPreview = await FilePreviewLoader.load(url: missingURL)
        if case .unavailable = missingPreview.content {
            // expected
        } else {
            Issue.record("Expected .unavailable preview for missing file")
        }
    }

    @MainActor
    @Test func searchResultSupportsPreviewAndViewModelToggle() throws {
        let suite = "cmdbar.tests.preview.vm.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        let clipStore = ClipboardStore(databasePath: ":memory:")
        clipStore.addText("Line 1\nLine 2\nLine 3", sourceApp: "Notes")
        let clipMonitor = ClipboardMonitor(store: clipStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipStore,
            clipboardMonitor: clipMonitor
        )

        // Root overview items do not support preview
        #expect(vm.canShowPreview == false)
        vm.togglePreview()
        #expect(vm.isPreviewVisible == false)

        // Clipboard supports preview; toggle on/off and navigateBack directly resets it
        vm.enterRootCommand(.clipboard)
        #expect(vm.canShowPreview == true)
        vm.togglePreview()
        #expect(vm.isShowingSplitPreview == true)

        vm.togglePreview()
        #expect(vm.isShowingSplitPreview == false)

        vm.togglePreview()
        #expect(vm.isShowingSplitPreview == true)
        vm.navigateBack()
        #expect(vm.activeRootCommand == nil)
        #expect(vm.isPreviewVisible == false)

        // ScriptItem supportsPreview only when preview is non-nil
        let withPreview = SearchResult(
            id: "s1",
            title: "With",
            subtitle: "",
            category: .script,
            symbolName: "terminal",
            appIcon: nil,
            kind: .scriptItem(ScriptItem(
                id: "s1",
                title: "With",
                subtitle: "",
                icon: nil,
                iconColor: nil,
                badge: nil,
                keywords: [],
                preview: "# Hello",
                action: nil,
                secondaryAction: nil
            )),
            score: 1
        )
        let withoutPreview = SearchResult(
            id: "s2",
            title: "Without",
            subtitle: "",
            category: .script,
            symbolName: "terminal",
            appIcon: nil,
            kind: .scriptItem(ScriptItem(
                id: "s2",
                title: "Without",
                subtitle: "",
                icon: nil,
                iconColor: nil,
                badge: nil,
                keywords: [],
                preview: nil,
                action: nil,
                secondaryAction: nil
            )),
            score: 1
        )
        #expect(withPreview.supportsPreview == true)
        #expect(withoutPreview.supportsPreview == false)
    }

    // MARK: - Markdown HTML Comment Stripping

    @Test func markdownStripsSingleAndMultilineHTMLComments() {
        let input = """
        <!-- walkthrough_start -->
        # Fix Bug <!-- internal -->

        <!--
        Please fill out this PR template.
        - Checklist item
        -->

        Actual description<!-- trailing -->.

        <!----><!-- a --><!-- b -->
        - Item 1 <!-- note -->
        """

        let blocks = AIMarkdownView.parse(input)
        #expect(blocks == [
            .heading(id: 0, level: 1, text: "Fix Bug"),
            .paragraph(id: 1, text: "Actual description."),
            .bulletItem(id: 2, indent: 0, text: "Item 1")
        ])
    }

    @Test func markdownPreservesHTMLCommentsInCodeBlocksAndInlineCode() {
        let input = """
        Use `<!-- inline -->` or `` `<!-- double -->` `` in HTML.

        ```html
        <!-- keep in backtick fence -->
        <div>Hello</div>
        ```

        ~~~html
        <!-- keep in tilde fence -->
        ~~~

        <!-- strip after fences -->
        Done
        """

        let stripped = AIMarkdownView.stripHTMLComments(input)
        #expect(stripped.contains("`<!-- inline -->`"))
        #expect(stripped.contains("`` `<!-- double -->` ``"))
        #expect(stripped.contains("<!-- keep in backtick fence -->"))
        #expect(stripped.contains("<!-- keep in tilde fence -->"))
        #expect(!stripped.contains("<!-- strip after fences -->"))

        let blocks = AIMarkdownView.parse(input)
        #expect(blocks.contains(.codeBlock(
            id: 1,
            language: "html",
            code: "<!-- keep in backtick fence -->\n<div>Hello</div>"
        )))
    }

    @Test func markdownHandlesUnclosedCommentAndStrayBacktick() {
        let unclosed = "Before <!-- unclosed comment stays"
        #expect(AIMarkdownView.stripHTMLComments(unclosed) == unclosed)

        let strayBacktick = """
        Stray ` backtick in first paragraph

        <!-- hidden comment -->

        Second paragraph with ` backtick
        """
        let stripped = AIMarkdownView.stripHTMLComments(strayBacktick)
        #expect(!stripped.contains("<!-- hidden comment -->"))
        #expect(stripped.contains("Stray ` backtick"))
        #expect(stripped.contains("Second paragraph with ` backtick"))
    }

    // MARK: - AI Chat File Attachments

    @Test func aiAttachmentProcessorLoadsTextTruncatesAndRejectsBinaryAndFolders() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-ai-attach-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Plain markdown file with truncation
        let mdURL = tempDir.appendingPathComponent("notes.md")
        try String(repeating: "a", count: 500).write(to: mdURL, atomically: true, encoding: .utf8)
        let mdAttachment = try AIAttachmentProcessor.loadAttachment(from: mdURL, maxTextCharacters: 120)
        #expect(mdAttachment.kind == .text)
        #expect(mdAttachment.filename == "notes.md")
        #expect(mdAttachment.extractedText?.count == 120)
        #expect(mdAttachment.wasTruncated == true)

        // Extensionless UTF-8 text file (e.g. Dockerfile)
        let dockerfileURL = tempDir.appendingPathComponent("Dockerfile")
        try "FROM alpine:3.20\nRUN echo hi\n".write(to: dockerfileURL, atomically: true, encoding: .utf8)
        let dockerAttachment = try AIAttachmentProcessor.loadAttachment(from: dockerfileURL)
        #expect(dockerAttachment.kind == .text)
        #expect(dockerAttachment.extractedText?.contains("FROM alpine:3.20") == true)
        #expect(dockerAttachment.wasTruncated == false)

        // Binary file rejected
        let binURL = tempDir.appendingPathComponent("archive.bin")
        try Data([0x50, 0x4B, 0x03, 0x04, 0x00, 0xFF, 0x00]).write(to: binURL)
        #expect(throws: AIAttachmentError.unsupportedFileType("archive.bin")) {
            _ = try AIAttachmentProcessor.loadAttachment(from: binURL)
        }

        // Folder rejected
        #expect(throws: AIAttachmentError.directoryNotSupported(tempDir.lastPathComponent)) {
            _ = try AIAttachmentProcessor.loadAttachment(from: tempDir)
        }
    }

    @Test func aiAttachmentProcessorExtractsPDFTextAndRejectsScannedPDF() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-ai-pdf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Create a real single-page PDF containing selectable text via NSAttributedString + CGContext
        let textPDFURL = tempDir.appendingPathComponent("report.pdf")
        var mediaBox = CGRect(x: 0, y: 0, width: 300, height: 200)
        guard let consumer = CGDataConsumer(url: textPDFURL as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
        else {
            Issue.record("Failed to create PDF CGContext")
            return
        }
        ctx.beginPDFPage(nil)
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx
        let attrStr = NSAttributedString(
            string: "Quarterly Revenue Summary 2026",
            attributes: [.font: NSFont.systemFont(ofSize: 14)]
        )
        attrStr.draw(at: NSPoint(x: 20, y: 120))
        NSGraphicsContext.restoreGraphicsState()
        ctx.endPDFPage()
        ctx.closePDF()

        let pdfAttachment = try AIAttachmentProcessor.loadAttachment(from: textPDFURL)
        #expect(pdfAttachment.kind == .pdf)
        #expect(pdfAttachment.mimeType == "application/pdf")
        #expect(pdfAttachment.extractedText?.contains("Quarterly Revenue Summary 2026") == true)

        // Create a blank/image-only PDF with no text layer
        let blankPDFURL = tempDir.appendingPathComponent("scanned.pdf")
        guard let blankConsumer = CGDataConsumer(url: blankPDFURL as CFURL),
              let blankCtx = CGContext(consumer: blankConsumer, mediaBox: &mediaBox, nil)
        else {
            Issue.record("Failed to create blank PDF CGContext")
            return
        }
        blankCtx.beginPDFPage(nil)
        blankCtx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
        blankCtx.fill(CGRect(x: 10, y: 10, width: 100, height: 100))
        blankCtx.endPDFPage()
        blankCtx.closePDF()

        #expect(throws: AIAttachmentError.scannedPDFNotSupported("scanned.pdf")) {
            _ = try AIAttachmentProcessor.loadAttachment(from: blankPDFURL)
        }
    }

    @Test func aiAttachmentProcessorDownscalesLargeImageAndEncodes() throws {
        // Build a 3000x1500 opaque image
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 3000,
            pixelsHigh: 1500,
            bitsPerSample: 8,
            samplesPerPixel: 3,
            hasAlpha: false,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        let largeImage = NSImage(size: NSSize(width: 3000, height: 1500))
        largeImage.addRepresentation(rep)

        let attachment = try AIAttachmentProcessor.encodeImage(largeImage, filename: "screenshot.png")
        #expect(attachment.kind == .image)
        #expect(attachment.mimeType == "image/jpeg")
        #expect(attachment.imageData != nil)
        #expect(attachment.byteCount <= AIAttachmentProcessor.maxEncodedImageBytes)

        let decoded = NSImage(data: attachment.imageData!)
        let cg = decoded?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #expect(cg != nil)
        #expect(max(cg!.width, cg!.height) == 2048)
    }

    @Test func aiProvidersSerializeAttachmentsForOpenAIAnthropicAndAppleIntelligence() {
        let textAtt = AIChatAttachment(
            kind: .text,
            filename: "log.txt",
            mimeType: "text/plain",
            byteCount: 12,
            extractedText: "ERROR: timeout"
        )
        let imgData = Data([0x89, 0x50, 0x4E, 0x47])
        let imgAtt = AIChatAttachment(
            kind: .image,
            filename: "err.png",
            mimeType: "image/png",
            byteCount: imgData.count,
            imageData: imgData
        )

        // Text-only attachment stays a plain string content in OpenAI-compatible wire format
        let textOnlyMsg = AIChatMessage(role: .user, content: "Explain this", attachments: [textAtt])
        let openAITextPayload = HTTPAIProvider.buildOpenAIMessagePayload(for: textOnlyMsg)
        let openAITextContent = openAITextPayload["content"] as? String
        #expect(openAITextContent?.contains("<file name=\"log.txt\">") == true)
        #expect(openAITextContent?.contains("ERROR: timeout") == true)
        #expect(openAITextContent?.contains("Explain this") == true)

        // Image attachment uses OpenAI multimodal content array
        let imageMsg = AIChatMessage(role: .user, content: "", attachments: [imgAtt])
        let openAIImgPayload = HTTPAIProvider.buildOpenAIMessagePayload(for: imageMsg)
        let openAIParts = openAIImgPayload["content"] as? [[String: Any]]
        #expect(openAIParts?.count == 2)
        #expect(openAIParts?.first?["type"] as? String == "text")
        #expect(openAIParts?.last?["type"] as? String == "image_url")
        let imgURLDict = openAIParts?.last?["image_url"] as? [String: Any]
        #expect((imgURLDict?["url"] as? String)?.hasPrefix("data:image/png;base64,") == true)

        // Anthropic uses base64 image source block + text block
        let anthropicPayload = HTTPAIProvider.buildAnthropicMessagePayload(for: imageMsg)
        let anthropicBlocks = anthropicPayload["content"] as? [[String: Any]]
        #expect(anthropicBlocks?.count == 2)
        #expect(anthropicBlocks?.first?["type"] as? String == "image")
        let source = anthropicBlocks?.first?["source"] as? [String: Any]
        #expect(source?["type"] as? String == "base64")
        #expect(source?["media_type"] as? String == "image/png")
        #expect(source?["data"] as? String == imgData.base64EncodedString())
        #expect(anthropicBlocks?.last?["type"] as? String == "text")

        // Apple Intelligence prompt includes <file> block
        let applePrompt = AppleIntelligenceProvider.composePrompt(from: [textOnlyMsg], latestUser: textOnlyMsg)
        #expect(applePrompt.contains("<file name=\"log.txt\">"))
        #expect(applePrompt.contains("ERROR: timeout"))

        // Conversation title falls back to attachment filename when prompt is empty
        #expect(AIContextBudget.makeConversationTitle(from: "", attachments: [textAtt, imgAtt]) == "log.txt (+1)")
    }

    @Test func aiChatHistoryStorePersistsAndCascadesAttachments() {
        let store = AIChatHistoryStore(databasePath: ":memory:", retentionDays: nil)
        let convID = UUID()
        let imgData = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])
        let pdfAtt = AIChatAttachment(
            kind: .pdf,
            filename: "spec.pdf",
            mimeType: "application/pdf",
            byteCount: 1024,
            extractedText: "Section 1: Architecture",
            wasTruncated: true
        )
        let imgAtt = AIChatAttachment(
            kind: .image,
            filename: "diagram.jpg",
            mimeType: "image/jpeg",
            byteCount: imgData.count,
            imageData: imgData
        )

        let userMsg = AIChatMessage(role: .user, content: "Summarize", attachments: [pdfAtt, imgAtt])
        let assistantMsg = AIChatMessage(role: .assistant, content: "Here is a summary.")

        store.saveConversation(
            id: convID,
            title: "Summarize",
            modelSelection: .appleIntelligence,
            modelLabel: "Apple Intelligence",
            messages: [userMsg, assistantMsg],
            retentionDays: nil
        )

        #expect(store.attachmentRowCount() == 2)
        let loaded = store.loadMessages(conversationID: convID)
        #expect(loaded.count == 2)
        #expect(loaded[0].attachments.count == 2)
        #expect(loaded[0].attachments[0].kind == .pdf)
        #expect(loaded[0].attachments[0].filename == "spec.pdf")
        #expect(loaded[0].attachments[0].extractedText == "Section 1: Architecture")
        #expect(loaded[0].attachments[0].wasTruncated == true)
        #expect(loaded[0].attachments[1].kind == .image)
        #expect(loaded[0].attachments[1].imageData == imgData)

        // Cascade delete removes message_attachments rows
        store.deleteConversation(id: convID)
        #expect(store.attachmentRowCount() == 0)
    }

    @Test @MainActor func recentCommandIdentifierMappingAndExclusions() {
        // Direct leaf workspaces are recorded
        #expect(RecentCommandID.identifier(for: .rootCommand(.clipboard)) == "root:clipboard")
        #expect(RecentCommandID.identifier(for: .rootCommand(.timer)) == "root:timer")
        #expect(RecentCommandID.identifier(for: .rootCommand(.files)) == "root:files")

        // Container root commands and Settings are excluded
        #expect(RecentCommandID.identifier(for: .rootCommand(.apps)) == nil)
        #expect(RecentCommandID.identifier(for: .rootCommand(.developerTools)) == nil)
        #expect(RecentCommandID.identifier(for: .rootCommand(.system)) == nil)
        #expect(RecentCommandID.identifier(for: .rootCommand(.settings)) == nil)

        // Subcommands & launchables are recorded
        #expect(RecentCommandID.identifier(for: .generatorSubcommand(.uuid)) == "developer-tools:generator-uuid")
        #expect(RecentCommandID.identifier(for: .transformSubcommand(.base64)) == "developer-tools:transform-base64")
        #expect(RecentCommandID.identifier(for: .safariSubcommand(.tabs)) == "safari:tabs")
        #expect(RecentCommandID.identifier(for: .aiSubcommand(.newChat)) == "ai:newChat")
        #expect(RecentCommandID.identifier(for: .windowSwitcher) == "window:switch")
        #expect(RecentCommandID.identifier(for: .windowAction(.leftHalf)) == "window-layout:leftHalf")
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.toggleDarkMode)) == "system:toggleDarkMode")

        // Confirmed destructive system commands are excluded
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.restart)) == nil)
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.shutDown)) == nil)
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.logOut)) == nil)
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.emptyTrash)) == nil)
        #expect(RecentCommandID.identifier(for: .systemSubcommand(.quitAllApps)) == nil)

        // Quicklinks (both direct entry and resolution) map to the same canonical ID
        let link = Quicklink(id: UUID(), title: "Docs", target: "https://example.com", alias: "docs")
        #expect(RecentCommandID.identifier(for: .quicklink(link)) == "quicklink:\(link.id.uuidString)")
        if let resolution = Quicklinks.resolve(link) {
            #expect(RecentCommandID.identifier(for: .quicklinkResolution(resolution)) == "quicklink:\(link.id.uuidString)")
        }
    }

    @Test @MainActor func recentCommandStoreOrderingPruningAndSettingsRoundTrip() throws {
        let suiteName = "cmdbar.tests.recent.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.topCommandsMode == .recent)
        #expect(settings.topCommandsLimit == .five)
        #expect(settings.recentCommandUsage.isEmpty)

        // MRU, Most Used, and Suggested ordering
        let day: TimeInterval = 86_400
        settings.recordRecentCommand("root:clipboard", now: 10 * day)
        settings.recordRecentCommand("root:clipboard", now: 10 * day + 10)
        settings.recordRecentCommand("root:clipboard", now: 10 * day + 20) // count=3, old
        settings.recordRecentCommand("developer-tools:generator-uuid", now: 50 * day)       // count=1, very recent
        settings.recordRecentCommand("root:timer", now: 49 * day)
        settings.recordRecentCommand("root:timer", now: 49 * day + 10)      // count=2, recent

        #expect(settings.rankedRecentCommandIDs(mode: .recent, now: 50 * day) == ["developer-tools:generator-uuid", "root:timer", "root:clipboard"])
        #expect(settings.rankedRecentCommandIDs(mode: .mostUsed, now: 50 * day) == ["root:clipboard", "root:timer", "developer-tools:generator-uuid"])
        #expect(settings.rankedRecentCommandIDs(mode: .suggested, now: 50 * day) == ["root:timer", "developer-tools:generator-uuid", "root:clipboard"])
        #expect(settings.rankedRecentCommandIDs(mode: .off, now: 50 * day).isEmpty)

        // Off mode skips recording
        settings.topCommandsMode = .off
        settings.recordRecentCommand("safari:tabs", now: 51 * day)
        #expect(settings.recentCommandUsage["safari:tabs"] == nil)
        settings.topCommandsMode = .recent

        // Per-item removal
        settings.removeRecentCommand("root:clipboard")
        #expect(settings.recentCommandUsage["root:clipboard"] == nil)

        // 128-item cap keeps highest frecency entries
        for i in 1...135 {
            settings.recordRecentCommand("item:\(i)", now: TimeInterval(100 * day) + TimeInterval(i))
        }
        #expect(settings.recentCommandUsage.count == 128)
        #expect(settings.rankedRecentCommandIDs(mode: .recent).first == "item:135")

        // SettingsSnapshot exports topCommandsMode and topCommandsLimit but NOT recentCommandUsage
        settings.topCommandsMode = .mostUsed
        settings.topCommandsLimit = .eight
        let exported = try settings.exportSettingsData()

        let destSuite = "cmdbar.tests.recent.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }

        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.topCommandsMode == .mostUsed)
        #expect(destSettings.topCommandsLimit == .eight)
        #expect(destSettings.recentCommandUsage.isEmpty)

        // Clear wipes local history
        settings.clearRecentCommands()
        #expect(settings.recentCommandUsage.isEmpty)
    }

    @Test @MainActor func recentCommandsAppearInRootOverviewRespectLimitDisableAndRemove() throws {
        let suiteName = "cmdbar.tests.recent.vm.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.topCommandsLimit = .three
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        // Initially no recent items: root overview has only the 21 commands
        #expect(vm.results.count == RootCommand.allCases.count)
        #expect(vm.results.allSatisfy { $0.recentCommandID == nil })

        // Execute a container root command (.developerTools) -> must NOT record
        if let devRoot = vm.results.first(where: { $0.id == "root-developerTools" }) {
            vm.execute(devRoot)
        }
        #expect(settings.recentCommandUsage.isEmpty)

        // Execute leaf subcommand Generate UUID -> records
        if let uuidSub = vm.results.first(where: { $0.id == "gen-sub-uuid" }) {
            vm.execute(uuidSub)
        }
        #expect(settings.rankedRecentCommandIDs() == ["developer-tools:generator-uuid"])

        // Return to root overview: Generate UUID appears at top, Commands remain complete
        vm.prepareForShow(previousApp: nil)
        #expect(vm.results.first?.recentCommandID == "developer-tools:generator-uuid")
        #expect(vm.results.first?.title == "Generate UUID")
        #expect(vm.results.count == 1 + RootCommand.allCases.count)

        // Footer shows Remove for highlighted recent row
        #expect(vm.footerHints.contains(FooterShortcutHint(key: "⌘⌫", label: "Remove")))

        // Add more recent entries to verify limit + disabling backfill
        settings.recordRecentCommand("root:timer", now: 10)
        settings.recordRecentCommand("safari:tabs", now: 20)
        settings.recordRecentCommand("developer-tools:transform-base64", now: 30)
        settings.recordRecentCommand("window:switch", now: 40)
        vm.rebuildResults()

        let recentTitles = vm.results.filter { $0.recentCommandID != nil }.map(\.title)
        #expect(recentTitles.count == 3)
        #expect(recentTitles == ["Generate UUID", "Window: Switch", "Base64 Encode / Decode"])

        // Disabling Developer Tools skips Generate UUID and Base64 and backfills with Safari: Tabs and Timer
        settings.setCommandEnabled(.developerTools, false)
        vm.rebuildResults()
        let afterDisableTitles = vm.results.filter { $0.recentCommandID != nil }.map(\.title)
        #expect(afterDisableTitles == ["Window: Switch", "Safari: Tabs", "Timer"])

        // ⌘⌫ removes the highlighted recent item (Window: Switch)
        vm.selectedIndex = 0
        vm.deleteSelectedClipboardEntry()
        let afterRemoveTitles = vm.results.filter { $0.recentCommandID != nil }.map(\.title)
        #expect(afterRemoveTitles == ["Safari: Tabs", "Timer"])

        // Setting mode to .off hides the top commands section
        settings.topCommandsMode = .off
        vm.rebuildResults()
        #expect(vm.results.allSatisfy { $0.recentCommandID == nil })

        // Switching to .mostUsed orders by count
        settings.topCommandsMode = .mostUsed
        settings.recordRecentCommand("root:timer", now: 50)
        settings.recordRecentCommand("root:timer", now: 51)
        vm.rebuildResults()
        #expect(vm.results.first?.recentCommandID == "root:timer")
    }

    @Test @MainActor func favoriteCommandsEligibilityOrderingDeduplicationAndSettingsRoundTrip() throws {
        // Eligibility: container root commands are allowed for Favorites, Settings is excluded
        #expect(RecentCommandID.favoriteIdentifier(for: .rootCommand(.apps)) == "root:apps")
        #expect(RecentCommandID.favoriteIdentifier(for: .rootCommand(.clipboard)) == "root:clipboard")
        #expect(RecentCommandID.favoriteIdentifier(for: .rootCommand(.settings)) == nil)
        #expect(RecentCommandID.favoriteIdentifier(for: .generatorSubcommand(.uuid)) == "developer-tools:generator-uuid")
        #expect(RecentCommandID.favoriteIdentifier(for: .systemSubcommand(.restart)) == nil)

        let suiteName = "cmdbar.tests.favorites.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.topCommandsMode = .recent
        settings.topCommandsLimit = .three

        // Insertion order, move, and SettingsSnapshot round-trip
        #expect(settings.toggleFavoriteCommand("root:apps") == true)
        #expect(settings.toggleFavoriteCommand("developer-tools:generator-uuid") == true)
        #expect(settings.favoriteCommandIDs == ["root:apps", "developer-tools:generator-uuid"])

        settings.moveFavoriteCommand(at: 1, delta: -1)
        #expect(settings.favoriteCommandIDs == ["developer-tools:generator-uuid", "root:apps"])

        let exported = try settings.exportSettingsData()
        let destSuite = "cmdbar.tests.favorites.import.\(UUID().uuidString)"
        let destDefaults = try #require(UserDefaults(suiteName: destSuite))
        defer { destDefaults.removePersistentDomain(forName: destSuite) }
        let destSettings = SettingsStore(defaults: destDefaults)
        try destSettings.importSettingsData(exported)
        #expect(destSettings.favoriteCommandIDs == ["developer-tools:generator-uuid", "root:apps"])

        // ViewModel: Favorites appear above Top Commands, deduplicated from Top Commands
        settings.recordRecentCommand("developer-tools:generator-uuid", now: 400)
        settings.recordRecentCommand("root:timer", now: 300)
        settings.recordRecentCommand("safari:tabs", now: 200)
        settings.recordRecentCommand("developer-tools:transform-base64", now: 100)

        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        let favoriteTitles = vm.results.filter { $0.favoriteCommandID != nil }.map(\.title)
        #expect(favoriteTitles == ["Generate UUID", "Apps"])

        // Generate UUID is skipped in Recent and backfilled with Base64
        let recentTitles = vm.results.filter { $0.recentCommandID != nil }.map(\.title)
        #expect(recentTitles == ["Timer", "Safari: Tabs", "Base64 Encode / Decode"])

        // Footer does NOT show ⌘S on favorite rows
        vm.selectedIndex = 0
        #expect(!vm.footerHints.contains { $0.key == "⌘S" })

        // Toggling selected favorite removes it from Favorites
        #expect(vm.toggleSelectedFavoriteCommand() == true)
        #expect(settings.favoriteCommandIDs == ["root:apps"])
        #expect(vm.results.filter { $0.favoriteCommandID != nil }.map(\.title) == ["Apps"])

        // Disabling Apps hides it from Favorites
        settings.setCommandEnabled(.apps, false)
        vm.rebuildResults()
        #expect(vm.results.filter { $0.favoriteCommandID != nil }.isEmpty)
    }

    @Test func aiChatInlineDictationMergePromptFormatting() {
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "", transcript: "Hello world") == "Hello world")
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "Explain:", transcript: "this error") == "Explain: this error")
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "Explain: ", transcript: "this error") == "Explain: this error")
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "Line 1\n", transcript: "Line 2") == "Line 1\nLine 2")
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "Existing", transcript: "   ") == "Existing")
        #expect(LauncherViewModel.mergeDictatedPrompt(base: "", transcript: "") == "")
    }

    @Test @MainActor func aiChatInlineDictationGatingAndFooterHints() throws {
        let suiteName = "cmdbar.tests.aichat.dictation.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let aiManager = AIManager(
            settings: settings,
            historyStore: AIChatHistoryStore(databasePath: ":memory:", retentionDays: nil)
        )
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            aiManager: aiManager
        )

        vm.enterAISubcommand(.newChat)
        #expect(vm.isShowingAIChat)
        #expect(vm.canUseAIChatDictation)
        #expect(vm.footerHints.contains { $0.key == "⌘D" && $0.label == "Dictate" })

        settings.setCommandEnabled(.dictation, false)
        #expect(!vm.canUseAIChatDictation)
        #expect(!vm.footerHints.contains { $0.key == "⌘D" })
    }

    @Test func aiSpeechTextCleanerStripsMarkdownAndOmitsCodeBlocks() {
        let markdown = """
        <!-- hidden comment -->
        ## Summary

        Here is **bold**, *italic*, ~~old~~, and `snake_case_name` with [Swift Docs](https://swift.org) and https://example.com.

        - First bullet
        - [x] Done item

        ```swift
        let secret = "do not read aloud"
        print(secret)
        ```

        | Key | Value |
        | --- | --- |
        | Name | CmdBar |

        > Final note
        """

        let cleaned = AISpeechTextCleaner.cleanForSpeech(markdown)
        #expect(cleaned.contains("Summary"))
        #expect(!cleaned.contains("##"))
        #expect(!cleaned.contains("hidden comment"))
        #expect(cleaned.contains("Here is bold, italic, old, and snake_case_name with Swift Docs"))
        #expect(!cleaned.contains("https://"))
        #expect(!cleaned.contains("do not read aloud"))
        #expect(cleaned.contains("First bullet"))
        #expect(cleaned.contains("Done item"))
        #expect(cleaned.contains("Name, CmdBar"))
        #expect(cleaned.contains("Final note"))
        #expect(!cleaned.contains(">"))
    }

    @Test @MainActor func aiSpeechSettingsPersistAndRoundTripSnapshot() throws {
        let srcSuite = "cmdbar.tests.aispeech.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.aispeech.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let src = SettingsStore(defaults: srcDefaults)
        #expect(src.aiAutoSpeak == .off)
        #expect(src.aiSpeechVoiceIdentifier == "")
        #expect(src.aiSpeechRate == .normal)

        src.aiAutoSpeak = .afterDictation
        src.aiSpeechVoiceIdentifier = "com.apple.voice.enhanced.en-US.Samantha"
        src.aiSpeechRate = .fast

        let data = try src.exportSettingsData()
        let dst = SettingsStore(defaults: dstDefaults)
        try dst.importSettingsData(data)

        #expect(dst.aiAutoSpeak == .afterDictation)
        #expect(dst.aiSpeechVoiceIdentifier == "com.apple.voice.enhanced.en-US.Samantha")
        #expect(dst.aiSpeechRate == .fast)
    }

    @Test func aiSpeechDetectsLanguageCodes() {
        let english = AISpeechService.detectedLanguageCode(for: "Swift is a modern programming language created by Apple.")
        let german = AISpeechService.detectedLanguageCode(for: "Das ist ein vollständiger deutscher Satz für die Spracherkennung.")
        #expect(english?.hasPrefix("en") == true)
        #expect(german?.hasPrefix("de") == true)
    }

    @Test func aiSpeechVoiceSelectionExcludesNoveltyAndLegacyVoices() {
        let candidates: [AISpeechService.VoiceCandidate] = [
            .init(identifier: "com.apple.speech.synthesis.voice.Albert", name: "Albert", language: "en-US", qualityRank: 1, isNovelty: true),
            .init(identifier: "com.apple.eloquence.en-US.Eddy", name: "Eddy", language: "en-US", qualityRank: 1, isNovelty: false),
            .init(identifier: "com.apple.speech.synthesis.voice.Fred", name: "Fred", language: "en-US", qualityRank: 1, isNovelty: false),
            .init(identifier: "com.apple.voice.super-compact.en-US.Samantha", name: "Samantha", language: "en-US", qualityRank: 1, isNovelty: false),
            .init(identifier: "com.apple.voice.compact.en-US.Samantha", name: "Samantha", language: "en-US", qualityRank: 1, isNovelty: false),
            .init(identifier: "com.apple.voice.super-compact.en-GB.Daniel", name: "Daniel", language: "en-GB", qualityRank: 1, isNovelty: false),
        ]

        // Non-English region (DE) should pick compact Samantha (en-US) over Albert, Eddy, Fred, and super-compact Samantha
        let bestDE = AISpeechService.bestVoiceCandidate(
            from: candidates,
            targetLangCode: "en",
            currentRegion: "DE",
            systemDefaultIdentifier: "com.apple.voice.compact.en-US.Samantha"
        )
        #expect(bestDE?.identifier == "com.apple.voice.compact.en-US.Samantha")

        // UK region (GB) should prefer modern en-GB voice over en-US
        let bestGB = AISpeechService.bestVoiceCandidate(
            from: candidates,
            targetLangCode: "en",
            currentRegion: "GB",
            systemDefaultIdentifier: "com.apple.voice.compact.en-US.Samantha"
        )
        #expect(bestGB?.identifier == "com.apple.voice.super-compact.en-GB.Daniel")

        // Enhanced / Premium modern voice should win over default-quality compact voice
        let withPremium = candidates + [
            .init(identifier: "com.apple.voice.premium.en-US.Zoe", name: "Zoe", language: "en-US", qualityRank: 3, isNovelty: false),
            .init(identifier: "com.apple.voice.enhanced.en-US.Samantha", name: "Samantha", language: "en-US", qualityRank: 2, isNovelty: false),
        ]
        let bestPremium = AISpeechService.bestVoiceCandidate(
            from: withPremium,
            targetLangCode: "en",
            currentRegion: "DE",
            systemDefaultIdentifier: "com.apple.voice.compact.en-US.Samantha"
        )
        #expect(bestPremium?.identifier == "com.apple.voice.premium.en-US.Zoe")
    }

    @Test func aiSpeechSelectVoiceReturnsNaturalEnglishVoice() {
        let voice = AISpeechService.selectVoice(
            for: "Hello! Here is a clear summary of the changes we made today.",
            preferredVoiceIdentifier: ""
        )
        if let voice {
            #expect(!voice.voiceTraits.contains(.isNoveltyVoice))
            #expect(!AISpeechService.isLegacyVoiceIdentifier(voice.identifier))
        }
    }

    // MARK: - Built-in AI Chat Tools Tests

    @Test @MainActor func aiBuiltInToolSettingsDefaultOffAndRoundTripSnapshot() throws {
        let srcSuite = "cmdbar.tests.builtin-tools.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.builtin-tools.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let src = SettingsStore(defaults: srcDefaults)
        #expect(src.aiEnabledBuiltInTools.isEmpty)
        #expect(src.aiAllowBuiltInToolWrites == false)

        src.setBuiltInAITool(.calendar, enabled: true)
        src.setBuiltInAITool(.timer, enabled: true)
        src.aiAllowBuiltInToolWrites = true

        let exported = try src.exportSettingsData()
        let dst = SettingsStore(defaults: dstDefaults)
        try dst.importSettingsData(exported)

        #expect(dst.isBuiltInAIToolEnabled(.calendar))
        #expect(dst.isBuiltInAIToolEnabled(.timer))
        #expect(!dst.isBuiltInAIToolEnabled(.notes))
        #expect(dst.aiAllowBuiltInToolWrites == true)

        // Unknown feature IDs in imported snapshots are ignored safely
        var snapshot = src.makeSnapshot()
        snapshot.aiEnabledBuiltInTools = ["calendar", "nonexistent_feature"]
        dst.applySnapshot(snapshot)
        #expect(dst.aiEnabledBuiltInTools == ["calendar"])
    }

    @Test @MainActor func aiBuiltInToolRegistryGatesByFeatureRootCommandAndWrites() throws {
        let suite = "cmdbar.tests.builtin-tools.gating.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: ClipboardStore(databasePath: ":memory:"),
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            stocksService: StocksService(cacheURL: nil)
        )

        // All off by default
        #expect(registry.activeSpecs().isEmpty)

        // Enable Calendar & Timer without write permission -> read-only tools only
        settings.setBuiltInAITool(.calendar, enabled: true)
        settings.setBuiltInAITool(.timer, enabled: true)
        let readOnlyNames = Set(registry.activeSpecs().map(\.name))
        #expect(readOnlyNames == ["list_events", "list_calendars", "list_timers"])

        // Enable writes -> write tools appear
        settings.aiAllowBuiltInToolWrites = true
        let readWriteNames = Set(registry.activeSpecs().map(\.name))
        #expect(readWriteNames.contains("create_event"))
        #expect(readWriteNames.contains("start_timer"))
        #expect(readWriteNames.contains("toggle_pause_timer"))
        #expect(readWriteNames.contains("cancel_timer"))

        // Disabling Calendar root command hides Calendar tools even though built-in toggle is on
        settings.setCommandEnabled(.calendar, false)
        let withoutCalendar = Set(registry.activeSpecs().map(\.feature))
        #expect(withoutCalendar == [.timer])

        // Disabling AI root command hides all built-in tools
        settings.setCommandEnabled(.ai, false)
        #expect(registry.activeSpecs().isEmpty)
    }

    @Test @MainActor func aiBuiltInToolPrepareAvoidsMCPWireNameCollisions() throws {
        let suite = "cmdbar.tests.builtin-tools.collision.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        settings.setBuiltInAITool(.timer, enabled: true)
        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: ClipboardStore(databasePath: ":memory:"),
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            stocksService: StocksService(cacheURL: nil)
        )

        let existing: Set<String> = ["cmdbar_timer__list_timers"]
        let prepared = registry.prepareToolsForChat(existingWireNames: existing)
        #expect(prepared.tools.count == 1)
        #expect(prepared.tools[0].wireName == "cmdbar_timer__list_timers_2")
        #expect(prepared.tools[0].serverName == "Timer")
        #expect(prepared.dispatchMap["cmdbar_timer__list_timers_2"]?.name == "list_timers")
    }

    @Test func aiBuiltInToolDateParsingAndSystemPromptContext() throws {
        let utc = try #require(TimeZone(secondsFromGMT: 0))

        let startOnly = try #require(AIBuiltInToolHelpers.parseFlexibleDate("2026-04-21", defaultEndOfDay: false, timeZone: utc))
        #expect(startOnly.hasTime == false)
        #expect(AIBuiltInToolHelpers.formatISO(startOnly.date, timeZone: utc) == "2026-04-21T00:00:00Z")

        let endOnly = try #require(AIBuiltInToolHelpers.parseFlexibleDate("2026-04-21", defaultEndOfDay: true, timeZone: utc))
        #expect(endOnly.hasTime == false)
        #expect(AIBuiltInToolHelpers.formatISO(endOnly.date, timeZone: utc) == "2026-04-22T00:00:00Z")

        let localDateTime = try #require(AIBuiltInToolHelpers.parseFlexibleDate("2026-04-21T14:30", timeZone: utc))
        #expect(localDateTime.hasTime == true)
        #expect(AIBuiltInToolHelpers.formatISO(localDateTime.date, timeZone: utc) == "2026-04-21T14:30:00Z")

        let zonedDateTime = try #require(AIBuiltInToolHelpers.parseFlexibleDate("2026-04-21T14:30:00Z", timeZone: utc))
        #expect(zonedDateTime.hasTime == true)
        #expect(AIBuiltInToolHelpers.formatISO(zonedDateTime.date, timeZone: utc) == "2026-04-21T14:30:00Z")

        #expect(AIBuiltInToolHelpers.parseFlexibleDate("not-a-date", timeZone: utc) == nil)

        // System prompt composition
        #expect(AIBuiltInToolHelpers.composeSystemPrompt(base: "  ", includeRuntimeContext: false) == nil)
        #expect(AIBuiltInToolHelpers.composeSystemPrompt(base: "Be concise.", includeRuntimeContext: false) == "Be concise.")

        let withContext = try #require(
            AIBuiltInToolHelpers.composeSystemPrompt(
                base: "Be concise.",
                includeRuntimeContext: true,
                now: zonedDateTime.date,
                timeZone: utc
            )
        )
        #expect(withContext.hasPrefix("Be concise.\n\nCurrent local date and time:"))
        #expect(withContext.contains("2026-04-21"))
    }

    @Test @MainActor func aiBuiltInToolTimerAndClipboardExecution() async throws {
        let suite = "cmdbar.tests.builtin-tools.exec.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        settings.setBuiltInAITool(.timer, enabled: true)
        settings.setBuiltInAITool(.clipboard, enabled: true)

        let timerManager = TimerManager(enableNotifications: false)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        clipboardStore.addText("Quarterly roadmap notes", sourceApp: "Notes")
        clipboardStore.addText("https://example.com/pr/42", sourceApp: "Safari")

        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: timerManager,
            clipboardStore: clipboardStore,
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            stocksService: StocksService(cacheURL: nil)
        )

        // Write tool is blocked when aiAllowBuiltInToolWrites == false
        let startSpec = try #require(AIBuiltInToolRegistry.specs(for: .timer).first { $0.name == "start_timer" })
        let blocked = await registry.execute(spec: startSpec, argumentsJSON: #"{"duration":"5m","label":"Tea"}"#)
        #expect(blocked.isError == true)
        #expect(timerManager.timers.isEmpty)

        // Enable writes and run start -> list -> toggle_pause -> cancel
        settings.aiAllowBuiltInToolWrites = true
        let started = await registry.execute(spec: startSpec, argumentsJSON: #"{"duration":"5m","label":"Tea"}"#)
        #expect(started.isError == false)
        #expect(timerManager.timers.count == 1)
        let timerID = try #require(timerManager.timers.first?.id.uuidString)

        let listTimersSpec = try #require(AIBuiltInToolRegistry.specs(for: .timer).first { $0.name == "list_timers" })
        let listed = await registry.execute(spec: listTimersSpec, argumentsJSON: "{}")
        #expect(listed.isError == false)
        #expect(listed.output.contains("Tea"))

        let pauseSpec = try #require(AIBuiltInToolRegistry.specs(for: .timer).first { $0.name == "toggle_pause_timer" })
        let paused = await registry.execute(spec: pauseSpec, argumentsJSON: #"{"id":"\#(timerID)"}"#)
        #expect(paused.isError == false)
        #expect(timerManager.timers.first?.isPaused == true)

        let cancelSpec = try #require(AIBuiltInToolRegistry.specs(for: .timer).first { $0.name == "cancel_timer" })
        let cancelled = await registry.execute(spec: cancelSpec, argumentsJSON: #"{"id":"\#(timerID)"}"#)
        #expect(cancelled.isError == false)
        #expect(timerManager.timers.isEmpty)

        // Clipboard search filters properly
        let clipSpec = try #require(AIBuiltInToolRegistry.specs(for: .clipboard).first { $0.name == "list_clipboard_history" })
        let clipFiltered = await registry.execute(spec: clipSpec, argumentsJSON: #"{"query":"roadmap","limit":5}"#)
        #expect(clipFiltered.isError == false)
        #expect(clipFiltered.output.contains("Quarterly roadmap notes"))
        #expect(!clipFiltered.output.contains("example.com"))
    }

    @Test @MainActor func aiBuiltInToolScriptsDiscoveryAndExecution() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-builtin-scripts-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let scriptURL = tempDir.appendingPathComponent("inbox.sh")
        let scriptContent = """
        #!/bin/sh
        # @cmdbar.title Inbox
        # @cmdbar.subtitle Unread messages and notifications
        # @cmdbar.keywords mail, messages, inbox
        cat <<'EOF'
        {
          "filters": [
            {"id": "all", "title": "All", "all": true},
            {"id": "urgent", "title": "Urgent"}
          ],
          "items": [
            {
              "id": "1",
              "title": "Deploy review",
              "subtitle": "From Alice",
              "badge": "Urgent",
              "filters": ["urgent"],
              "preview": "Please review PR #42 before 5pm.",
              "action": {"type": "open", "target": "https://example.com/pr/42"}
            },
            {
              "id": "2",
              "title": "Weekly newsletter",
              "subtitle": "Digest",
              "filters": ["other"]
            }
          ]
        }
        EOF
        """
        try scriptContent.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let suite = "cmdbar.tests.builtin-tools.scripts.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        settings.setBuiltInAITool(.scripts, enabled: true)

        let scripts = Scripts(directoryPath: tempDir.path, scanOnInit: true)
        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: ClipboardStore(databasePath: ":memory:"),
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            scripts: scripts,
            stocksService: StocksService(cacheURL: nil)
        )

        let listSpec = try #require(AIBuiltInToolRegistry.specs(for: .scripts).first { $0.name == "list_scripts" })
        let listed = await registry.execute(spec: listSpec, argumentsJSON: "{}")
        #expect(listed.isError == false)
        #expect(listed.output.contains("Inbox"))
        #expect(listed.output.contains("inbox.sh"))

        let runSpec = try #require(AIBuiltInToolRegistry.specs(for: .scripts).first { $0.name == "run_script" })
        let ranAll = await registry.execute(spec: runSpec, argumentsJSON: #"{"script":"Inbox"}"#)
        #expect(ranAll.isError == false)
        #expect(ranAll.output.contains("Deploy review"))
        #expect(ranAll.output.contains("Weekly newsletter"))
        #expect(ranAll.output.contains("https://example.com/pr/42"))

        // Filter and query narrow returned items
        let ranFiltered = await registry.execute(spec: runSpec, argumentsJSON: #"{"script":"Inbox","filter":"urgent"}"#)
        #expect(ranFiltered.isError == false)
        #expect(ranFiltered.output.contains("Deploy review"))
        #expect(!ranFiltered.output.contains("Weekly newsletter"))

        // Missing script returns helpful error
        let missing = await registry.execute(spec: runSpec, argumentsJSON: #"{"script":"does-not-exist"}"#)
        #expect(missing.isError == true)
        #expect(missing.output.contains("inbox.sh"))

        // Active run_script tool description includes discovered script metadata
        let activeRunSpec = try #require(registry.activeSpecs().first { $0.name == "run_script" })
        #expect(activeRunSpec.description.contains("Inbox (id: inbox.sh — Unread messages and notifications)"))

        // Server-side filter script: verifies selected_filter, filter_mode, secondaryAction URL, @cmdbar.ai, and case-mismatch retry
        let prsURL = tempDir.appendingPathComponent("pull-requests")
        let prsContent = """
        #!/bin/sh
        # @cmdbar.title Pull Requests
        # @cmdbar.subtitle GitHub pull requests
        # @cmdbar.ai Filters: Recent (default), Created (authored by user).
        # @cmdbar.ai Pass filter to switch views.
        SELECTED="${CMDBAR_FILTER:-Recent}"
        if [ "$SELECTED" = "Created" ]; then
          cat <<'EOF'
        {"filterMode":"script","selectedFilter":"Created","filters":[{"id":"Recent","title":"Recent"},{"id":"Created","title":"Created"}],"items":[{"id":"pr-1","title":"My PR","subtitle":"repo · rico","action":{"type":"run","command":["echo"]},"secondaryAction":{"type":"open","target":"https://github.com/org/repo/pull/99"}}]}
        EOF
        else
          cat <<'EOF'
        {"filterMode":"script","selectedFilter":"Recent","filters":[{"id":"Recent","title":"Recent"},{"id":"Created","title":"Created"}],"items":[{"id":"pr-2","title":"Other PR","subtitle":"repo · alice"}]}
        EOF
        fi
        """
        try prsContent.write(to: prsURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: prsURL.path)
        scripts.refresh()

        let prsSource = try #require(scripts.sources.first { $0.id == "pull-requests" })
        #expect(prsSource.aiInstructions == "Filters: Recent (default), Created (authored by user). Pass filter to switch views.")

        let listedWithAI = await registry.execute(spec: listSpec, argumentsJSON: "{}")
        #expect(listedWithAI.output.contains("Filters: Recent (default), Created (authored by user). Pass filter to switch views."))

        let updatedRunSpec = try #require(registry.activeSpecs().first { $0.name == "run_script" })
        #expect(updatedRunSpec.description.contains("instructions: Filters: Recent (default), Created (authored by user). Pass filter to switch views."))

        let prsLowercase = await registry.execute(spec: runSpec, argumentsJSON: #"{"script":"Pull Requests","filter":"created"}"#)
        #expect(prsLowercase.isError == false)
        #expect(prsLowercase.output.contains(#""filter_mode":"script""#))
        #expect(prsLowercase.output.contains(#""selected_filter":"Created""#))
        #expect(prsLowercase.output.contains("My PR"))
        #expect(prsLowercase.output.contains("https://github.com/org/repo/pull/99"))

        // Tool summary formats natural argument pairs cleanly
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"script":"pull-requests"}"#) == "pull-requests")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"script":"pull-requests","filter":"Created"}"#) == "pull-requests · Created")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"script":"notes","filter":"daily","query":"standup"}"#) == "notes · daily · standup")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"duration":"5m","label":"Tea"}"#) == "5m · Tea")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"start_date":"2026-04-21T00:00:00","end_date":"2026-04-28T23:59:59"}"#) == "2026-04-21 → 2026-04-28")
        #expect(AIChatToolUse.makeSummary(fromArgumentsJSON: #"{"title":"Standup","start_date":"2026-04-21T09:00:00"}"#) == "Standup")
    }

    @Test @MainActor func aiBuiltInToolFilesSearchAndRead() async throws {
        let fm = FileManager.default
        let baseDir = fm.temporaryDirectory.appendingPathComponent("cmdbar-builtin-files-\(UUID().uuidString)", isDirectory: true)
        let allowedDir = baseDir.appendingPathComponent("indexed", isDirectory: true)
        let outsideDir = baseDir.appendingPathComponent("outside", isDirectory: true)
        let subDir = allowedDir.appendingPathComponent("notes", isDirectory: true)
        let gitDir = allowedDir.appendingPathComponent(".git", isDirectory: true)
        try fm.createDirectory(at: subDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: gitDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: outsideDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: baseDir) }

        let noteURL = subDir.appendingPathComponent("readme.md")
        try "# Project Notes\nHello from CmdBar!".write(to: noteURL, atomically: true, encoding: .utf8)

        let largeURL = allowedDir.appendingPathComponent("large.txt")
        try String(repeating: "a", count: 30_000).write(to: largeURL, atomically: true, encoding: .utf8)

        let logURL = allowedDir.appendingPathComponent("debug.log")
        try "secret log".write(to: logURL, atomically: true, encoding: .utf8)

        let gitConfigURL = gitDir.appendingPathComponent("config")
        try "[core]\n".write(to: gitConfigURL, atomically: true, encoding: .utf8)

        let binaryURL = allowedDir.appendingPathComponent("blob.bin")
        try Data([0x00, 0x01, 0x02, 0xFF]).write(to: binaryURL)

        let outsideSecretURL = outsideDir.appendingPathComponent("secret.txt")
        try "do not read".write(to: outsideSecretURL, atomically: true, encoding: .utf8)

        let symlinkURL = allowedDir.appendingPathComponent("escape.txt")
        try fm.createSymbolicLink(at: symlinkURL, withDestinationURL: outsideSecretURL)

        let indexURL = baseDir.appendingPathComponent("files.index")
        let files = Files(
            searchPaths: [allowedDir.path],
            exclusions: [".git", "*.log"],
            scanOnInit: false,
            indexURL: indexURL
        )
        files.refreshSync()

        let suite = "cmdbar.tests.builtin-tools.files.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = SettingsStore(defaults: defaults)
        settings.setBuiltInAITool(.files, enabled: true)

        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: ClipboardStore(databasePath: ":memory:"),
            files: files,
            stocksService: StocksService(cacheURL: nil)
        )

        let activeNames = Set(registry.activeSpecs().map(\.name))
        #expect(activeNames == ["search_files", "read_file"])

        let searchSpec = try #require(AIBuiltInToolRegistry.specs(for: .files).first { $0.name == "search_files" })
        let readSpec = try #require(AIBuiltInToolRegistry.specs(for: .files).first { $0.name == "read_file" })

        // Search finds indexed file
        let searchResult = await registry.execute(spec: searchSpec, argumentsJSON: #"{"query":"readme.md"}"#)
        #expect(searchResult.isError == false)
        #expect(searchResult.output.contains("readme.md"))

        // Read indexed text file
        let readArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": noteURL.path]), encoding: .utf8)!
        let readText = await registry.execute(spec: readSpec, argumentsJSON: readArgs)
        #expect(readText.isError == false)
        #expect(readText.output.contains("Hello from CmdBar!"))
        #expect(readText.output.contains(#""truncated":false"#))

        // Large text file is cleanly truncated
        let largeArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": largeURL.path]), encoding: .utf8)!
        let readLarge = await registry.execute(spec: readSpec, argumentsJSON: largeArgs)
        #expect(readLarge.isError == false)
        #expect(readLarge.output.contains(#""truncated":true"#))

        // Read directory lists non-excluded entries
        let dirArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": allowedDir.path]), encoding: .utf8)!
        let readDir = await registry.execute(spec: readSpec, argumentsJSON: dirArgs)
        #expect(readDir.isError == false)
        #expect(readDir.output.contains(#""is_directory":true"#))
        #expect(readDir.output.contains("notes"))
        #expect(!readDir.output.contains("debug.log"))

        // Reject outside path
        let outsideArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": outsideSecretURL.path]), encoding: .utf8)!
        let readOutside = await registry.execute(spec: readSpec, argumentsJSON: outsideArgs)
        #expect(readOutside.isError == true)
        #expect(readOutside.output.contains("Access denied"))

        // Reject .. path traversal
        let traversalPath = allowedDir.path + "/../outside/secret.txt"
        let traversalArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": traversalPath]), encoding: .utf8)!
        let readTraversal = await registry.execute(spec: readSpec, argumentsJSON: traversalArgs)
        #expect(readTraversal.isError == true)
        #expect(readTraversal.output.contains("Access denied"))

        // Reject symlink escaping search root
        let symlinkArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": symlinkURL.path]), encoding: .utf8)!
        let readSymlink = await registry.execute(spec: readSpec, argumentsJSON: symlinkArgs)
        #expect(readSymlink.isError == true)
        #expect(readSymlink.output.contains("Access denied"))

        // Reject excluded file & excluded directory descendant
        let logArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": logURL.path]), encoding: .utf8)!
        let readLog = await registry.execute(spec: readSpec, argumentsJSON: logArgs)
        #expect(readLog.isError == true)
        #expect(readLog.output.contains("Access denied"))

        let gitArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": gitConfigURL.path]), encoding: .utf8)!
        let readGit = await registry.execute(spec: readSpec, argumentsJSON: gitArgs)
        #expect(readGit.isError == true)
        #expect(readGit.output.contains("Access denied"))

        // Reject binary file
        let binArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": binaryURL.path]), encoding: .utf8)!
        let readBin = await registry.execute(spec: readSpec, argumentsJSON: binArgs)
        #expect(readBin.isError == true)
        #expect(readBin.output.contains("binary or unsupported"))

        // Nonexistent file inside allowed folder
        let missingPath = allowedDir.appendingPathComponent("does-not-exist.txt").path
        let missingArgs = String(data: try JSONSerialization.data(withJSONObject: ["path": missingPath]), encoding: .utf8)!
        let readMissing = await registry.execute(spec: readSpec, argumentsJSON: missingArgs)
        #expect(readMissing.isError == true)
        #expect(readMissing.output.contains("not found"))
    }

    // MARK: - Mail

    private func makeTestMailDatabase(at dbURL: URL) throws {
        var db: OpaquePointer?
        #expect(sqlite3_open(dbURL.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }

        let schema = """
        CREATE TABLE addresses (ROWID INTEGER PRIMARY KEY, address TEXT NOT NULL, comment TEXT NOT NULL);
        CREATE TABLE subjects (ROWID INTEGER PRIMARY KEY, subject TEXT NOT NULL);
        CREATE TABLE summaries (ROWID INTEGER PRIMARY KEY, summary TEXT NOT NULL);
        CREATE TABLE mailboxes (ROWID INTEGER PRIMARY KEY, url TEXT NOT NULL);
        CREATE TABLE message_global_data (ROWID INTEGER PRIMARY KEY, message_id_header TEXT);
        CREATE TABLE messages (
            ROWID INTEGER PRIMARY KEY,
            global_message_id INTEGER NOT NULL,
            sender INTEGER,
            subject_prefix TEXT,
            subject INTEGER NOT NULL,
            summary INTEGER,
            date_sent INTEGER,
            date_received INTEGER,
            mailbox INTEGER NOT NULL,
            read INTEGER NOT NULL DEFAULT 0,
            flagged INTEGER NOT NULL DEFAULT 0,
            deleted INTEGER NOT NULL DEFAULT 0
        );

        INSERT INTO addresses (ROWID, address, comment) VALUES
            (1, 'alice@example.com', 'Alice Smith'),
            (2, 'billing@acme.io', 'Acme Billing'),
            (3, 'me@example.com', 'Me');

        INSERT INTO subjects (ROWID, subject) VALUES
            (1, 'Q4 Roadmap'),
            (2, 'Invoice #42'),
            (3, 'Replied Note'),
            (4, 'Deleted Spam');

        INSERT INTO summaries (ROWID, summary) VALUES
            (1, 'Let us review the Q4 milestones tomorrow.'),
            (2, 'Your receipt for October is attached.'),
            (3, 'Sounds good, see you then.');

        INSERT INTO mailboxes (ROWID, url) VALUES
            (1, 'imap://ACCT-1/INBOX'),
            (2, 'imap://ACCT-1/Work/Receipts'),
            (3, 'imap://ACCT-1/Sent%20Messages'),
            (4, 'imap://ACCT-1/Trash'),
            (5, 'imap://ACCT-1/%5BGmail%5D/Spam');

        INSERT INTO message_global_data (ROWID, message_id_header) VALUES
            (10, '<roadmap@example.com>'),
            (20, '<invoice42@acme.io>'),
            (30, '<sent1@example.com>'),
            (40, '<trash1@example.com>');

        INSERT INTO messages (ROWID, global_message_id, sender, subject_prefix, subject, summary, date_sent, date_received, mailbox, read, flagged, deleted) VALUES
            (101, 10, 1, 'Re: ', 1, 1, 1730000000, 1730000100, 1, 0, 1, 0),
            (102, 20, 2, '',     2, 2, 1729900000, 1729900100, 2, 1, 0, 0),
            (103, 30, 3, '',     3, 3, 1729800000, 1729800100, 3, 1, 0, 0),
            (104, 40, 1, '',     4, 1, 1729700000, 1729700100, 4, 0, 0, 0),
            (105, 40, 1, '',     4, 1, 1729600000, 1729600100, 5, 0, 0, 0);
        """
        #expect(sqlite3_exec(db, schema, nil, nil, nil) == SQLITE_OK)
    }

    @Test func mailMailboxURLParsingAndClassification() {
        #expect(MailManager.parseFolderName(from: "imap://ACCT/INBOX") == "Inbox")
        #expect(MailManager.parseFolderName(from: "imap://ACCT/Sent%20Messages") == "Sent")
        #expect(MailManager.parseFolderName(from: "imap://ACCT/%5BGmail%5D/Sent%20Mail") == "Sent")
        #expect(MailManager.parseFolderName(from: "imap://ACCT/Work/Receipts") == "Work/Receipts")

        #expect(MailManager.isInboxMailbox("imap://ACCT/INBOX"))
        #expect(!MailManager.isInboxMailbox("imap://ACCT/Work/Receipts"))
        #expect(MailManager.isSentMailbox("imap://ACCT/Sent%20Messages"))
        #expect(MailManager.isSentMailbox("imap://ACCT/%5BGmail%5D/Sent%20Mail"))
        #expect(MailManager.isExcludedMailbox("imap://ACCT/Trash"))
        #expect(MailManager.isExcludedMailbox("imap://ACCT/%5BGmail%5D/Spam"))
        #expect(MailManager.isExcludedMailbox("imap://ACCT/Drafts"))
        #expect(!MailManager.isExcludedMailbox("imap://ACCT/Work/Receipts"))
    }

    @Test func mailMessageURLAndRecipientParsing() {
        let url = MailManager.messageURL(messageIDHeader: "<abc@example.com>")
        #expect(url?.absoluteString == "message://%3Cabc%40example.com%3E")

        let unwrapped = MailManager.messageURL(messageIDHeader: "abc@example.com")
        #expect(unwrapped?.absoluteString == "message://%3Cabc%40example.com%3E")

        #expect(MailManager.messageURL(messageIDHeader: "") == nil)
        #expect(MailManager.parseRecipients("a@b.com, c@d.com; e@f.com") == ["a@b.com", "c@d.com", "e@f.com"])
    }

    @Test func mailManagerLoadsFiltersSearchesAndReadsEMLX() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-mail-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let dbURL = tempDir.appendingPathComponent("Envelope Index")
        try makeTestMailDatabase(at: dbURL)

        let manager = MailManager(databasePath: dbURL.path, mailRootPath: tempDir.path)

        // Inbox filter
        if case .success(let inbox) = manager.loadMessages(filter: .inbox) {
            #expect(inbox.count == 1)
            #expect(inbox[0].subject == "Re: Q4 Roadmap")
            #expect(inbox[0].folderName == "Inbox")
            #expect(inbox[0].isRead == false)
            #expect(inbox[0].isFlagged == true)
        } else {
            Issue.record("Expected inbox load success")
        }

        // All Mail includes saved folders, excludes Trash & Spam
        if case .success(let all) = manager.loadMessages(filter: .all) {
            #expect(all.count == 3)
            #expect(all.contains { $0.folderName == "Work/Receipts" })
            #expect(!all.contains { $0.subject == "Deleted Spam" })
        } else {
            Issue.record("Expected all mail load success")
        }

        // Direct SQLite search finds archived folder email by folder name or subject
        if case .success(let receiptHits) = manager.loadMessages(filter: .all, query: "invoice october") {
            #expect(receiptHits.count == 1)
            #expect(receiptHits[0].rowID == 102)
            #expect(receiptHits[0].folderName == "Work/Receipts")
        } else {
            Issue.record("Expected search load success")
        }

        // Unread Inbox snapshot
        let snapshot = manager.loadUnreadInboxSnapshot()
        #expect(!snapshot.permissionDenied)
        #expect(snapshot.unreadCount == 1)
        #expect(snapshot.messages.count == 1)

        // EMLX parsing (multipart/alternative prefers text/plain)
        let rfc2822 = """
        From: Alice Smith <alice@example.com>
        Subject: Re: Q4 Roadmap
        Content-Type: multipart/alternative; boundary="b123"

        --b123
        Content-Type: text/plain; charset=utf-8
        Content-Transfer-Encoding: quoted-printable

        Hello =E2=80=94 let's ship Mail support!
        --b123
        Content-Type: text/html; charset=utf-8

        <p>Hello HTML</p>
        --b123--
        """
        let emlxContent = "\(rfc2822.utf8.count)\n\(rfc2822)\n<?xml version=\"1.0\"?><plist></plist>"
        let messagesDir = tempDir.appendingPathComponent("ACCT-1/INBOX.mbox/Messages", isDirectory: true)
        try FileManager.default.createDirectory(at: messagesDir, withIntermediateDirectories: true)
        try emlxContent.write(to: messagesDir.appendingPathComponent("101.emlx"), atomically: true, encoding: .utf8)

        let body = try manager.readMessageBody(rowID: 101)
        #expect(body.contains("Hello — let's ship Mail support!"))
    }

    @Test @MainActor func mailSettingsSnapshotAndAIBuiltInTools() async throws {
        let suiteName = "com.ricoberger.CmdBar.mail-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        settings.mailFilter = .unread
        settings.showMailInMenuBar = true
        settings.mailHotkey = HotkeyCombo(keyCode: 46, modifiers: 0x0100)

        let data = try settings.exportSettingsData()
        let restoredSuite = "com.ricoberger.CmdBar.mail-restore-\(UUID().uuidString)"
        let restoredDefaults = UserDefaults(suiteName: restoredSuite)!
        defer { restoredDefaults.removePersistentDomain(forName: restoredSuite) }

        let restored = SettingsStore(defaults: restoredDefaults)
        try restored.importSettingsData(data)
        #expect(restored.mailFilter == .unread)
        #expect(restored.showMailInMenuBar == true)
        #expect(restored.mailHotkey == settings.mailHotkey)

        // AI Built-in Tools gating
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-mail-ai-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let dbURL = tempDir.appendingPathComponent("Envelope Index")
        try makeTestMailDatabase(at: dbURL)

        let mailManager = MailManager(databasePath: dbURL.path, mailRootPath: tempDir.path)
        settings.aiEnabledBuiltInTools = [AIBuiltInToolFeature.mail.rawValue]
        settings.aiAllowBuiltInToolWrites = false

        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            mailManager: mailManager,
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: ClipboardStore(databasePath: ":memory:"),
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            stocksService: StocksService()
        )

        let readOnlySpecs = registry.activeSpecs().filter { $0.feature == .mail }
        #expect(Set(readOnlySpecs.map(\.name)) == ["list_messages", "get_message"])

        settings.aiAllowBuiltInToolWrites = true
        let allSpecs = registry.activeSpecs().filter { $0.feature == .mail }
        #expect(Set(allSpecs.map(\.name)) == ["list_messages", "get_message", "create_draft", "set_read_status"])
        #expect(!allSpecs.contains { $0.name.contains("trash") || $0.name.contains("delete") })

        let listSpec = try #require(readOnlySpecs.first { $0.name == "list_messages" })
        let listResult = await registry.execute(spec: listSpec, argumentsJSON: #"{"filter":"all","query":"Invoice"}"#)
        #expect(listResult.isError == false)
        #expect(listResult.output.contains("Invoice #42"))
        #expect(listResult.output.contains("Work/Receipts"))
    }

    @Test func mailManagerResolvesAccountsAndSearchesRecipients() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-mail-acct-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let dbURL = tempDir.appendingPathComponent("Envelope Index")
        try makeTestMailDatabase(at: dbURL)

        // Add recipients table to the test Mail DB
        var mdb: OpaquePointer?
        #expect(sqlite3_open(dbURL.path, &mdb) == SQLITE_OK)
        let recipSQL = """
        CREATE TABLE recipients (ROWID INTEGER PRIMARY KEY, message INTEGER NOT NULL, address INTEGER NOT NULL);
        INSERT INTO addresses (ROWID, address, comment) VALUES (4, 'personal@domain.test', 'Personal Inbox');
        INSERT INTO recipients (ROWID, message, address) VALUES (1, 101, 4);
        """
        #expect(sqlite3_exec(mdb, recipSQL, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(mdb)

        // Create a temporary Accounts4.sqlite mapping ACCT-1 -> personal@domain.test
        let acctDBURL = tempDir.appendingPathComponent("Accounts4.sqlite")
        var adb: OpaquePointer?
        #expect(sqlite3_open(acctDBURL.path, &adb) == SQLITE_OK)
        let acctSQL = """
        CREATE TABLE ZACCOUNT (ZIDENTIFIER VARCHAR, ZACCOUNTDESCRIPTION VARCHAR, ZUSERNAME VARCHAR);
        INSERT INTO ZACCOUNT VALUES ('ACCT-1', 'Personal', 'personal@domain.test');
        """
        #expect(sqlite3_exec(adb, acctSQL, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(adb)

        let manager = MailManager(
            databasePath: dbURL.path,
            mailRootPath: tempDir.path,
            accountsDatabasePath: acctDBURL.path
        )

        // Filter by account email
        if case .success(let hits) = manager.loadMessages(filter: .inbox, accountFilter: "personal@domain.test") {
            #expect(hits.count == 1)
            #expect(hits[0].accountName == "Personal")
            #expect(hits[0].accountAddress == "personal@domain.test")
        } else {
            Issue.record("Expected inbox load filtered by account")
        }

        // Non-matching account returns empty
        if case .success(let none) = manager.loadMessages(filter: .inbox, accountFilter: "other@domain.test") {
            #expect(none.isEmpty)
        } else {
            Issue.record("Expected empty result for non-matching account")
        }

        // Searching by account/recipient email in query also matches
        if case .success(let queryHits) = manager.loadMessages(filter: .inbox, query: "personal@domain.test") {
            #expect(queryHits.count == 1)
            #expect(queryHits[0].rowID == 101)
        } else {
            Issue.record("Expected query match on account/recipient email")
        }

        // Sendable accounts returns Mail accounts present in Envelope Index
        let sendable = manager.loadSendableAccounts()
        #expect(sendable.count == 1)
        #expect(sendable[0].email == "personal@domain.test")
        #expect(sendable[0].displayLabel == "Personal (personal@domain.test)")
    }

    @Test func openAIStreamAccumulatorHandlesParallelToolCallsWithReusedOrMissingIndex() {
        var acc = OpenAIStreamAccumulator()
        // Gemini OpenAI-compatible streams can send parallel tool calls in separate chunks
        // with index: 0 (or missing index) and distinct call IDs.
        _ = acc.ingest(dataLine: #"{"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_a","type":"function","function":{"name":"cmdbar_mail__get_message","arguments":"{\"row_id\":1}"}}]}}]}"#)
        _ = acc.ingest(dataLine: #"{"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_b","type":"function","function":{"name":"cmdbar_mail__get_message","arguments":"{\"row_id\":2}"}}]}}]}"#)
        _ = acc.ingest(dataLine: #"{"choices":[{"delta":{"tool_calls":[{"id":"call_c","type":"function","function":{"name":"cmdbar_mail__get_message","arguments":"{\"row_id\":3}"}}]}}]}"#)
        _ = acc.ingest(dataLine: #"{"choices":[{"delta":{},"finish_reason":"tool_calls"}]}"#)

        #expect(acc.finalizedToolCalls.count == 3)
        #expect(acc.finalizedToolCalls[0].id == "call_a")
        #expect(acc.finalizedToolCalls[0].name == "cmdbar_mail__get_message")
        #expect(acc.finalizedToolCalls[0].argumentsJSON == #"{"row_id":1}"#)
        #expect(acc.finalizedToolCalls[1].id == "call_b")
        #expect(acc.finalizedToolCalls[1].name == "cmdbar_mail__get_message")
        #expect(acc.finalizedToolCalls[1].argumentsJSON == #"{"row_id":2}"#)
        #expect(acc.finalizedToolCalls[2].id == "call_c")
        #expect(acc.finalizedToolCalls[2].name == "cmdbar_mail__get_message")
        #expect(acc.finalizedToolCalls[2].argumentsJSON == #"{"row_id":3}"#)
    }

    // MARK: - Music

    @Test func musicPersistentIDAndDurationFormatting() {
        #expect(MusicLibraryBuilder.formatPersistentID(0x1A2B) == "0000000000001A2B")
        #expect(MusicLibraryBuilder.formatPersistentID(0xFEDCBA9876543210) == "FEDCBA9876543210")

        #expect(MusicLibraryBuilder.formatDuration(0) == "")
        #expect(MusicLibraryBuilder.formatDuration(65) == "1:05")
        #expect(MusicLibraryBuilder.formatDuration(3661) == "1:01:01")
    }

    @Test func musicLibraryBuilderGroupsAlbumsAndArtists() {
        let t1 = MusicTrack(
            id: "0000000000000001",
            persistentID: "0000000000000001",
            title: "Track Two",
            artist: "Band A",
            album: "First Album",
            albumArtist: "Band A",
            durationSeconds: 200,
            trackNumber: 2,
            discNumber: 1
        )
        let t2 = MusicTrack(
            id: "0000000000000002",
            persistentID: "0000000000000002",
            title: "Track One",
            artist: "Band A",
            album: "First Album",
            albumArtist: "Band A",
            durationSeconds: 180,
            trackNumber: 1,
            discNumber: 1
        )
        let t3 = MusicTrack(
            id: "0000000000000003",
            persistentID: "0000000000000003",
            title: "Bonus",
            artist: "Band A",
            album: "Second Album",
            albumArtist: "Band A",
            durationSeconds: 240,
            trackNumber: 1,
            discNumber: 1
        )

        let albums = MusicLibraryBuilder.buildAlbums(from: [t1, t2, t3])
        #expect(albums.count == 2)
        #expect(albums[0].title == "First Album")
        #expect(albums[0].tracks.map(\.title) == ["Track One", "Track Two"])

        let artists = MusicLibraryBuilder.buildArtists(from: [t1, t2, t3])
        #expect(artists.count == 1)
        #expect(artists[0].name == "Band A")
        #expect(artists[0].albumCount == 2)
        #expect(artists[0].trackCount == 3)
    }

    @Test func musicPlaylistFilteringExcludesMasterAndSystemPlaylists() {
        #expect(MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: true, kind: .regular, distinguishedKind: .kindNone
        ))
        #expect(MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: true, kind: .smart, distinguishedKind: .kindNone
        ))
        #expect(MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: true, kind: .smart, distinguishedKind: .kindLovedSongs
        ))
        #expect(!MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: true, isVisible: true, kind: .regular, distinguishedKind: .kindNone
        ))
        #expect(!MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: false, kind: .regular, distinguishedKind: .kindNone
        ))
        #expect(!MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: true, kind: .folder, distinguishedKind: .kindNone
        ))
        #expect(!MusicLibraryBuilder.shouldIncludePlaylist(
            isMaster: false, isVisible: true, kind: .regular, distinguishedKind: .kindMusic
        ))
    }

    @Test func musicAppleScriptGenerationAndHexSanitization() {
        let libraryScript = MusicAppleScript.playTrackScript(persistentID: "000000000000abcd")
        #expect(libraryScript != nil)
        #expect(libraryScript!.contains(#"first track of library playlist 1 whose persistent ID is "000000000000ABCD""#))
        #expect(!libraryScript!.contains("activate"))

        let playlistTrackScript = MusicAppleScript.playTrackScript(
            persistentID: "0000000000000001",
            playlistPersistentID: "0000000000000002"
        )
        #expect(playlistTrackScript != nil)
        #expect(playlistTrackScript!.contains(#"first playlist whose persistent ID is "0000000000000002""#))
        #expect(playlistTrackScript!.contains(#"first track of targetPlaylist whose persistent ID is "0000000000000001""#))
        #expect(!playlistTrackScript!.contains("activate"))

        let playlistScript = MusicAppleScript.playPlaylistScript(persistentID: "00000000000000FF")
        #expect(playlistScript != nil)
        #expect(playlistScript!.contains(#"play targetPlaylist"#))

        let orderScript = MusicAppleScript.playlistTrackOrderScript(persistentID: "00000000000000FF")
        #expect(orderScript != nil)
        #expect(orderScript!.contains(#"return persistent ID of tracks of targetPlaylist"#))

        #expect(MusicAppleScript.playTrackScript(persistentID: #"1234"; do shell script "evil"#) == nil)
        #expect(MusicAppleScript.playPlaylistScript(persistentID: "not-hex") == nil)
        #expect(MusicAppleScript.playlistTrackOrderScript(persistentID: "not-hex") == nil)
    }

    @Test func musicTrackReorderingMatchesAppleMusicOrder() {
        let a = MusicTrack(id: "0001", persistentID: "0001", title: "A", artist: "", album: "", albumArtist: "", durationSeconds: 10, trackNumber: 1, discNumber: 1)
        let b = MusicTrack(id: "0002", persistentID: "0002", title: "B", artist: "", album: "", albumArtist: "", durationSeconds: 10, trackNumber: 2, discNumber: 1)
        let c = MusicTrack(id: "0003", persistentID: "0003", title: "C", artist: "", album: "", albumArtist: "", durationSeconds: 10, trackNumber: 3, discNumber: 1)

        let reordered = MusicLibraryBuilder.reorderTracks([a, b, c], byPersistentIDs: ["0003", "0001"])
        #expect(reordered.map(\.id) == ["0003", "0001", "0002"])
    }

    // MARK: - Podcasts

    @Test func podcastsURLBuilderGeneratesDeepLinksAndFallbacks() {
        #expect(
            PodcastsURLBuilder.showURL(storeCollectionID: 12345, webpageURL: nil)?.absoluteString
                == "podcasts://podcasts.apple.com/podcast/id12345"
        )
        #expect(
            PodcastsURLBuilder.episodeURL(showStoreCollectionID: 12345, storeTrackID: 67890, webpageURL: nil)?.absoluteString
                == "podcasts://podcasts.apple.com/podcast/id12345?i=67890"
        )
        #expect(
            PodcastsURLBuilder.episodeURL(showStoreCollectionID: 0, storeTrackID: 0, webpageURL: "https://example.com/ep1")?.absoluteString
                == "https://example.com/ep1"
        )
        #expect(
            PodcastsURLBuilder.showURL(storeCollectionID: 0, webpageURL: nil)?.absoluteString
                == "podcasts://"
        )
    }

    @Test func podcastsDatabaseReaderReadsShowsAndEpisodesFromSQLite() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cmdbar-podcasts-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let dbPath = tempDir.appendingPathComponent("MTLibrary.sqlite").path

        var db: OpaquePointer?
        #expect(sqlite3_open(dbPath, &db) == SQLITE_OK)
        let schemaSQL = """
        CREATE TABLE ZMTPODCAST (
            Z_PK INTEGER PRIMARY KEY,
            ZUUID VARCHAR,
            ZTITLE VARCHAR,
            ZAUTHOR VARCHAR,
            ZSTORECOLLECTIONID INTEGER,
            ZWEBPAGEURL VARCHAR,
            ZSUBSCRIBED INTEGER,
            ZHIDDEN INTEGER,
            ZUPDATEDDATE TIMESTAMP,
            ZLASTDATEPLAYED TIMESTAMP
        );
        CREATE TABLE ZMTMEDIAENCLOSURE (
            Z_PK INTEGER PRIMARY KEY,
            ZDURATION FLOAT
        );
        CREATE TABLE ZMTEPISODE (
            Z_PK INTEGER PRIMARY KEY,
            ZUUID VARCHAR,
            ZPODCAST INTEGER,
            ZTITLE VARCHAR,
            ZITUNESTITLE VARCHAR,
            ZAUTHOR VARCHAR,
            ZSTORETRACKID INTEGER,
            ZWEBPAGEURL VARCHAR,
            ZPUBDATE TIMESTAMP,
            ZCURRENTMEDIAENCLOSURE INTEGER,
            ZPLAYHEAD FLOAT,
            ZHASBEENPLAYED INTEGER,
            ZUSERDELETED INTEGER,
            ZISHIDDEN INTEGER
        );
        INSERT INTO ZMTPODCAST VALUES (1, 'show-1', 'Swift Weekly', 'Apple Dev', 1001, '', 1, 0, 700000000, 700000500);
        INSERT INTO ZMTPODCAST VALUES (2, 'show-2', 'Unsubscribed Show', 'Nobody', 1002, '', 0, 0, 700000000, 0);
        INSERT INTO ZMTMEDIAENCLOSURE VALUES (10, 2700.0);
        INSERT INTO ZMTMEDIAENCLOSURE VALUES (11, 900.0);
        INSERT INTO ZMTEPISODE VALUES (100, 'ep-1', 1, 'Concurrency Deep Dive', NULL, 'Host', 5001, '', 700000200, 10, 0, 1, 0, 0);
        INSERT INTO ZMTEPISODE VALUES (101, 'ep-2', 1, 'SwiftUI Tips', NULL, 'Host', 5002, '', 700000100, 11, 120, 0, 0, 0);
        INSERT INTO ZMTEPISODE VALUES (102, 'ep-3', 1, 'Deleted Ep', NULL, 'Host', 5003, '', 700000300, 11, 0, 0, 1, 0);
        INSERT INTO ZMTEPISODE VALUES (103, 'ep-4', 2, 'Ignored Show Ep', NULL, 'Host', 5004, '', 700000400, 11, 0, 0, 0, 0);
        """
        #expect(sqlite3_exec(db, schemaSQL, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)

        let reader = PodcastsDatabaseReader(databasePath: dbPath)
        let showsResult = reader.fetchShows()
        #expect(showsResult.status == .available)
        #expect(showsResult.shows.count == 1)
        #expect(showsResult.shows[0].title == "Swift Weekly")
        #expect(showsResult.shows[0].episodeCount == 2)

        // All episodes (includes both played and unplayed, excludes deleted & unsubscribed)
        let allEpisodes = reader.fetchEpisodes()
        #expect(allEpisodes.status == .available)
        #expect(allEpisodes.episodes.count == 2)
        #expect(allEpisodes.episodes[0].title == "Concurrency Deep Dive")
        #expect(allEpisodes.episodes[0].formattedDuration == "45m")
        #expect(allEpisodes.episodes[1].title == "SwiftUI Tips")

        // Search query filters episodes
        let filtered = reader.fetchEpisodes(showID: 1, query: "SwiftUI")
        #expect(filtered.episodes.count == 1)
        #expect(filtered.episodes[0].id == 101)
    }

    @Test func settingsSnapshotRoundTripsMusicAndPodcasts() throws {
        let suiteName = "cmdbar.test.music-podcasts.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        store.musicFilter = .albums
        store.podcastsFilter = .episodes
        store.musicHotkey = HotkeyCombo(keyCode: 46, modifiers: 0x100)
        store.podcastsHotkey = HotkeyCombo(keyCode: 35, modifiers: 0x100)

        let data = try store.exportSettingsData()

        let suiteName2 = "cmdbar.test.music-podcasts-import.\(UUID().uuidString)"
        guard let defaults2 = UserDefaults(suiteName: suiteName2) else {
            Issue.record("Failed to create second UserDefaults suite")
            return
        }
        defer { defaults2.removePersistentDomain(forName: suiteName2) }

        let imported = SettingsStore(defaults: defaults2)
        try imported.importSettingsData(data)
        #expect(imported.musicFilter == .albums)
        #expect(imported.podcastsFilter == .episodes)
        #expect(imported.musicHotkey == HotkeyCombo(keyCode: 46, modifiers: 0x100))
        #expect(imported.podcastsHotkey == HotkeyCombo(keyCode: 35, modifiers: 0x100))
    }

    // MARK: - Maps

    @Test func mapsFormattingAndParsing() {
        #expect(MapsFormatting.formatDuration(20) == "< 1 min")
        #expect(MapsFormatting.formatDuration(60) == "1 min")
        #expect(MapsFormatting.formatDuration(840) == "14 min")
        #expect(MapsFormatting.formatDuration(3600) == "1h")
        #expect(MapsFormatting.formatDuration(5100) == "1h 25m")

        #expect(MapsFormatting.isCurrentLocationQuery(nil))
        #expect(MapsFormatting.isCurrentLocationQuery(""))
        #expect(MapsFormatting.isCurrentLocationQuery("  Current Location "))
        #expect(MapsFormatting.isCurrentLocationQuery("here"))
        #expect(!MapsFormatting.isCurrentLocationQuery("Berlin"))

        let coord = MapsFormatting.parseCoordinateString("52.5200, 13.4050")
        #expect(coord?.latitude == 52.52)
        #expect(coord?.longitude == 13.405)
        #expect(MapsFormatting.parseCoordinateString("95.0, 10.0") == nil)
        #expect(MapsFormatting.parseCoordinateString("Berlin") == nil)

        #expect(MapsTransportMode.parse("driving") == .driving)
        #expect(MapsTransportMode.parse("car") == .driving)
        #expect(MapsTransportMode.parse("walk") == .walking)
        #expect(MapsTransportMode.parse("public_transit") == .transit)
        #expect(MapsTransportMode.parse("bike") == .cycling)
        #expect(MapsTransportMode.parse("teleport") == nil)

        let placeURL = MapsFormatting.appleMapsPlaceURL(
            name: "Brandenburg Gate",
            latitude: 52.516275,
            longitude: 13.377704,
            address: "Pariser Platz, Berlin"
        )
        #expect(placeURL?.scheme == "maps")
        #expect(placeURL?.absoluteString.contains("Brandenburg") == true)

        let origin = MapPlace(
            id: "o",
            name: "Berlin",
            formattedAddress: "Berlin, Germany",
            category: nil,
            symbolName: "mappin",
            phoneNumber: nil,
            url: nil,
            latitude: 52.52,
            longitude: 13.405,
            timeZoneIdentifier: nil,
            distanceMeters: nil,
            isCurrentLocation: false
        )
        let dest = MapPlace(
            id: "d",
            name: "Munich",
            formattedAddress: "Munich, Germany",
            category: nil,
            symbolName: "mappin",
            phoneNumber: nil,
            url: nil,
            latitude: 48.1351,
            longitude: 11.582,
            timeZoneIdentifier: nil,
            distanceMeters: nil,
            isCurrentLocation: false
        )
        let dirURL = MapsFormatting.appleMapsDirectionsURL(origin: origin, destination: dest, transportMode: .transit)
        #expect(dirURL?.scheme == "maps")
        #expect(dirURL?.absoluteString.contains("dirflg=r") == true)
        #expect(dirURL?.absoluteString.contains("saddr=Berlin") == true)

        let route = MapRouteOption(
            id: "r0",
            name: "via A9",
            transportMode: .driving,
            distanceMeters: 585_000,
            expectedTravelTime: 20_520,
            expectedDepartureDate: nil,
            expectedArrivalDate: nil,
            advisoryNotices: [],
            hasTolls: false,
            hasHighways: true,
            polylineCoordinates: [],
            steps: []
        )
        let summary = route.copySummary(originName: "Berlin", destinationName: "Munich", locale: Locale(identifier: "en_DE"))
        #expect(summary.contains("Berlin → Munich"))
        #expect(summary.contains("5h 42m"))
        #expect(summary.contains("Driving"))
    }

    @Test func settingsSnapshotRoundTripsMaps() throws {
        let suiteName = "cmdbar.test.maps.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        store.mapsDefaultView = .directions
        store.mapsDefaultTransport = .transit
        store.mapsHotkey = HotkeyCombo(keyCode: 46, modifiers: 0x100)

        let data = try store.exportSettingsData()

        let suiteName2 = "cmdbar.test.maps-import.\(UUID().uuidString)"
        guard let defaults2 = UserDefaults(suiteName: suiteName2) else {
            Issue.record("Failed to create second UserDefaults suite")
            return
        }
        defer { defaults2.removePersistentDomain(forName: suiteName2) }

        let imported = SettingsStore(defaults: defaults2)
        try imported.importSettingsData(data)
        #expect(imported.mapsDefaultView == .directions)
        #expect(imported.mapsDefaultTransport == .transit)
        #expect(imported.mapsHotkey == HotkeyCombo(keyCode: 46, modifiers: 0x100))
    }

    @MainActor
    @Test func mapsAIBuiltInToolsGatingAndValidation() async {
        let suiteName = "cmdbar.test.maps-ai.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            mailManager: MailManager(),
            mapsManager: MapsManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(enableNotifications: false),
            clipboardStore: clipboardStore,
            files: Files(searchPaths: [], exclusions: [], scanOnInit: false),
            scripts: Scripts(directoryPath: Scripts.defaultDirectoryPath, scanOnInit: false),
            stocksService: StocksService()
        )

        // Off by default
        #expect(registry.activeSpecs().filter { $0.feature == .maps }.isEmpty)

        // Enable Maps built-in tools (write toggle remains off — all Maps tools are read-only)
        settings.setBuiltInAITool(.maps, enabled: true)
        settings.aiAllowBuiltInToolWrites = false
        let mapsSpecs = registry.activeSpecs().filter { $0.feature == .maps }
        #expect(mapsSpecs.map(\.name) == ["search_places", "get_directions", "get_current_location"])
        #expect(mapsSpecs.allSatisfy { !$0.isWrite })

        // Disabling the Maps root command disables its AI tools too
        settings.setCommandEnabled(.maps, false)
        #expect(registry.activeSpecs().filter { $0.feature == .maps }.isEmpty)
        settings.setCommandEnabled(.maps, true)

        // Validation errors on missing / invalid arguments
        if let searchSpec = mapsSpecs.first(where: { $0.name == "search_places" }) {
            let result = await registry.execute(spec: searchSpec, argumentsJSON: #"{"query": "  "}"#)
            #expect(result.isError)
        }
        if let dirSpec = mapsSpecs.first(where: { $0.name == "get_directions" }) {
            let missingDest = await registry.execute(spec: dirSpec, argumentsJSON: #"{}"#)
            #expect(missingDest.isError)
            let badTransport = await registry.execute(
                spec: dirSpec,
                argumentsJSON: #"{"destination": "Munich", "transport_type": "rocket"}"#
            )
            #expect(badTransport.isError)
        }
    }

    @MainActor
    @Test func mapsRootCommandOrderingAndNoDirectionsSubcommand() {
        let suiteName = "cmdbar.test.maps-root.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )
        vm.query = ""
        let rootTitles = vm.results.compactMap { result -> String? in
            if case .rootCommand(let cmd) = result.kind { return cmd.title }
            return nil
        }
        if let mailIdx = rootTitles.firstIndex(of: "Mail"),
           let mapsIdx = rootTitles.firstIndex(of: "Maps"),
           let menuBarIdx = rootTitles.firstIndex(of: "Menu Bar") {
            #expect(mailIdx < mapsIdx && mapsIdx < menuBarIdx)
        } else {
            Issue.record("Expected Mail, Maps, and Menu Bar in root overview")
        }

        // Searching "directions" matches Maps root command, not a separate "Maps: Directions" subcommand
        vm.query = "directions"
        #expect(vm.results.contains(where: { $0.title == "Maps" }))
        #expect(!vm.results.contains(where: { $0.title == "Maps: Directions" }))
    }

    // MARK: - Weather

    @Test func weatherUnitsAndCompassFormatting() {
        #expect(WeatherUnits.metric.formatTemperature(20.4, includeUnit: true) == "20°C")
        #expect(WeatherUnits.imperial.formatTemperature(20.0, includeUnit: true) == "68°F")
        #expect(WeatherUnits.metric.formatWindSpeed(15.6) == "16 km/h")
        #expect(WeatherUnits.imperial.formatWindSpeed(16.0934) == "10 mph")

        #expect(WeatherUnits.compassDirection(fromDegrees: 0) == "N")
        #expect(WeatherUnits.compassDirection(fromDegrees: 45) == "NE")
        #expect(WeatherUnits.compassDirection(fromDegrees: 90) == "E")
        #expect(WeatherUnits.compassDirection(fromDegrees: 180) == "S")
        #expect(WeatherUnits.compassDirection(fromDegrees: 270) == "W")
        #expect(WeatherUnits.compassDirection(fromDegrees: 350) == "N")
    }

    @Test func weatherWMOConditionMapping() {
        let clearDay = WeatherCondition.from(wmoCode: 0, isDay: true)
        #expect(clearDay.description == "Clear")
        #expect(clearDay.symbolName == "sun.max")

        let clearNight = WeatherCondition.from(wmoCode: 0, isDay: false)
        #expect(clearNight.symbolName == "moon.stars")

        let partlyNight = WeatherCondition.from(wmoCode: 2, isDay: false)
        #expect(partlyNight.description == "Partly Cloudy")
        #expect(partlyNight.symbolName == "cloud.moon")

        let rain = WeatherCondition.from(wmoCode: 63, isDay: true)
        #expect(rain.description == "Rain")
        #expect(rain.symbolName == "cloud.rain")

        let storm = WeatherCondition.from(wmoCode: 95, isDay: true)
        #expect(storm.description == "Thunderstorm")
        #expect(storm.symbolName == "cloud.bolt.rain")
    }

    @Test func weatherOpenMeteoForecastAndGeocodingDecoding() throws {
        let forecastJSON = """
        {
          "latitude": 52.52,
          "longitude": 13.405,
          "utc_offset_seconds": 7200,
          "timezone": "Europe/Berlin",
          "current": {
            "time": "2026-04-12T14:15",
            "temperature_2m": 18.4,
            "relative_humidity_2m": 55,
            "apparent_temperature": 17.8,
            "is_day": 1,
            "weather_code": 2,
            "wind_speed_10m": 12.6,
            "wind_direction_10m": 225
          },
          "hourly": {
            "time": ["2026-04-12T13:00", "2026-04-12T14:00", "2026-04-12T15:00"],
            "temperature_2m": [17.0, 18.4, 19.2],
            "precipitation_probability": [5, 10, 20],
            "weather_code": [1, 2, 3],
            "is_day": [1, 1, 1]
          },
          "daily": {
            "time": ["2026-04-12", "2026-04-13"],
            "weather_code": [2, 61],
            "temperature_2m_max": [21.1, 16.5],
            "temperature_2m_min": [10.4, 8.2],
            "sunrise": ["2026-04-12T06:18", "2026-04-13T06:16"],
            "sunset": ["2026-04-12T19:58", "2026-04-13T20:00"],
            "uv_index_max": [4.8, 2.3],
            "precipitation_probability_max": [15, 75]
          }
        }
        """

        let forecast = try WeatherService.decodeForecastResponse(
            data: Data(forecastJSON.utf8),
            locationKey: "52.520,13.405"
        )
        #expect(forecast.timezone == "Europe/Berlin")
        #expect(forecast.current.temperatureC == 18.4)
        #expect(forecast.current.humidityPercent == 55)
        #expect(forecast.current.condition.description == "Partly Cloudy")
        // Hourly should start at the 14:00 bucket matching current.time "14:15"
        #expect(forecast.hourly.count == 2)
        #expect(forecast.hourly.first?.time == "2026-04-12T14:00")
        #expect(forecast.daily.count == 2)
        #expect(forecast.daily.first?.sunriseTimeText == "06:18")
        #expect(forecast.daily.first?.sunsetTimeText == "19:58")
        #expect(forecast.summaryText(locationName: "Berlin", units: .metric) == "Berlin: 18°C, Partly Cloudy (H: 21° / L: 10°)")
        #expect(forecast.appleWeatherURL?.absoluteString == "https://weather.apple.com/?lat=52.5200&long=13.4050")

        let geoJSON = """
        {
          "results": [
            {
              "id": 2950159,
              "name": "Berlin",
              "latitude": 52.52437,
              "longitude": 13.41053,
              "country_code": "DE",
              "country": "Germany",
              "admin1": "Berlin",
              "timezone": "Europe/Berlin"
            },
            {
              "id": 5391959,
              "name": "San Francisco",
              "latitude": 37.77493,
              "longitude": -122.41942,
              "country_code": "US",
              "country": "United States",
              "admin1": "California",
              "timezone": "America/Los_Angeles"
            }
          ]
        }
        """

        let locations = try WeatherService.decodeGeocodingResponse(data: Data(geoJSON.utf8))
        #expect(locations.count == 2)
        // Berlin has admin1 == name, so subtitle should avoid "Berlin, Germany" duplication
        #expect(locations[0].subtitle == "Germany")
        #expect(locations[1].subtitle == "California, United States")
        #expect(locations[1].appleWeatherURL?.absoluteString == "https://weather.apple.com/?lat=37.7749&long=-122.4194")
    }

    @MainActor
    @Test func weatherSettingsSnapshotRoundTrip() {
        let suiteName = "cmdbar.test.weather-settings.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.weatherUnits == .system)
        #expect(settings.weatherLocations.isEmpty)
        #expect(settings.showWeatherInMenuBar == false)

        let berlin = WeatherSavedLocation(
            id: "geo:2950159",
            name: "Berlin",
            admin1: "Berlin",
            country: "Germany",
            countryCode: "DE",
            latitude: 52.52437,
            longitude: 13.41053,
            timezone: "Europe/Berlin"
        )
        settings.weatherUnits = .metric
        settings.weatherLocations = [berlin]
        settings.showWeatherInMenuBar = true

        let snapshot = settings.makeSnapshot()
        let restoredSuite = "cmdbar.test.weather-settings-restore.\(UUID().uuidString)"
        guard let restoredDefaults = UserDefaults(suiteName: restoredSuite) else {
            Issue.record("Failed to create restore UserDefaults suite")
            return
        }
        defer { restoredDefaults.removePersistentDomain(forName: restoredSuite) }

        let restored = SettingsStore(defaults: restoredDefaults)
        restored.applySnapshot(snapshot)
        #expect(restored.weatherUnits == .metric)
        #expect(restored.weatherLocations == [berlin])
        #expect(restored.showWeatherInMenuBar == true)
    }

    @MainActor
    @Test func weatherBuiltInToolsGatingAndSavedLocations() async {
        let suiteName = "cmdbar.test.weather-ai.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let registry = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: CalendarManager(),
            remindersManager: RemindersManager(),
            notesManager: NotesManager(),
            timerManager: TimerManager(),
            clipboardStore: clipboardStore,
            files: Files(searchPaths: [], exclusions: []),
            stocksService: StocksService(cacheURL: nil),
            weatherService: WeatherService(cacheURL: nil)
        )

        // Disabled by default
        #expect(!settings.isBuiltInAIToolEnabled(.weather))
        #expect(registry.activeSpecs().filter { $0.feature == .weather }.isEmpty)

        // Enabling Weather exposes get_weather & list_saved_locations (both read-only)
        settings.setBuiltInAITool(.weather, enabled: true)
        let weatherSpecs = registry.activeSpecs().filter { $0.feature == .weather }
        #expect(Set(weatherSpecs.map(\.name)) == Set(["get_weather", "list_saved_locations"]))
        #expect(weatherSpecs.allSatisfy { !$0.isWrite })

        // Disabling Weather root command disables its AI tools too
        settings.setCommandEnabled(.weather, false)
        #expect(registry.activeSpecs().filter { $0.feature == .weather }.isEmpty)
        settings.setCommandEnabled(.weather, true)

        // Execute list_saved_locations
        let berlin = WeatherSavedLocation(
            id: "geo:2950159",
            name: "Berlin",
            admin1: "Berlin",
            country: "Germany",
            countryCode: "DE",
            latitude: 52.52,
            longitude: 13.405,
            timezone: "Europe/Berlin"
        )
        settings.weatherLocations = [berlin]
        if let listSpec = weatherSpecs.first(where: { $0.name == "list_saved_locations" }) {
            let result = await registry.execute(spec: listSpec, argumentsJSON: "{}")
            #expect(!result.isError)
            #expect(result.output.contains("Berlin"))
        } else {
            Issue.record("Missing list_saved_locations spec")
        }
    }

    @MainActor
    @Test func weatherRootCommandOrdering() {
        let suiteName = "cmdbar.test.weather-root.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            weatherService: WeatherService(cacheURL: nil)
        )
        vm.query = ""
        let rootTitles = vm.results.compactMap { result -> String? in
            if case .rootCommand(let cmd) = result.kind { return cmd.title }
            return nil
        }
        if let translatorIdx = rootTitles.firstIndex(of: "Translator"),
           let weatherIdx = rootTitles.firstIndex(of: "Weather"),
           let windowsIdx = rootTitles.firstIndex(of: "Windows") {
            #expect(translatorIdx < weatherIdx && weatherIdx < windowsIdx)
        } else {
            Issue.record("Expected Translator, Weather, and Windows in root overview")
        }
    }

    // MARK: - System: Bluetooth Devices & Keep Awake

    @Test func bluetoothDeviceSortingClassificationAndSubtitle() {
        let disconnectedA = BluetoothDeviceInfo(
            address: "aa-bb-cc-dd-ee-01",
            name: "AirPods Pro",
            isConnected: false,
            deviceType: .headphones,
            batteryPercent: nil
        )
        let connectedZ = BluetoothDeviceInfo(
            address: "aa-bb-cc-dd-ee-02",
            name: "Zebra Mouse",
            isConnected: true,
            deviceType: .mouse,
            batteryPercent: 85
        )
        let connectedB = BluetoothDeviceInfo(
            address: "aa-bb-cc-dd-ee-03",
            name: "Apple Keyboard",
            isConnected: true,
            deviceType: .keyboard,
            batteryPercent: 42
        )

        let sorted = SystemCommands.sortBluetoothDevices([disconnectedA, connectedZ, connectedB])
        #expect(sorted.map(\.name) == ["Apple Keyboard", "Zebra Mouse", "AirPods Pro"])

        #expect(connectedZ.subtitle == "Connected · Mouse · 85%")
        #expect(disconnectedA.subtitle == "Disconnected · Headphones")

        #expect(SystemCommands.normalizeBluetoothAddress("AA:BB:CC:11:22:33") == "aa-bb-cc-11-22-33")
        #expect(SystemCommands.classifyBluetoothDevice(majorClass: 0, minorClass: 0, name: "AirPods Pro") == .headphones)
        #expect(SystemCommands.classifyBluetoothDevice(majorClass: 0, minorClass: 0, name: "Magic Trackpad") == .trackpad)
        #expect(SystemCommands.classifyBluetoothDevice(majorClass: 0, minorClass: 0, name: "Magic Keyboard") == .keyboard)
        #expect(SystemCommands.classifyBluetoothDevice(majorClass: 0, minorClass: 0, name: "DualSense Controller") == .gamepad)
        #expect(SystemCommands.classifyBluetoothDevice(majorClass: 0, minorClass: 0, name: "HomePod Mini") == .speaker)
    }

    @MainActor
    @Test func keepAwakeManagerLifecycle() {
        var nextID: UInt32 = 100
        var createdPolicies: [Bool] = []
        var releasedIDs: [UInt32] = []

        let manager = KeepAwakeManager(
            observeWorkspaceSleep: false,
            createAssertion: { allowDisplaySleep in
                createdPolicies.append(allowDisplaySleep)
                defer { nextID += 1 }
                return nextID
            },
            releaseAssertion: { id in
                releasedIDs.append(id)
            }
        )

        let start = Date(timeIntervalSince1970: 1_000_000)
        #expect(!manager.isActive)

        // Start timed session
        let started = manager.start(duration: 1800, allowDisplaySleep: false, now: start)
        #expect(started)
        #expect(manager.isActive)
        #expect(manager.allowsDisplaySleep == false)
        #expect(createdPolicies == [false])
        #expect(manager.remainingSeconds == 1800)

        // Tick midway
        manager.tick(now: start.addingTimeInterval(600))
        #expect(manager.isActive)
        #expect(manager.remainingSeconds == 1200)

        // Update display sleep policy while active
        manager.updateDisplaySleepPolicy(allowDisplaySleep: true, now: start.addingTimeInterval(600))
        #expect(manager.isActive)
        #expect(manager.allowsDisplaySleep == true)
        #expect(createdPolicies == [false, true])
        #expect(releasedIDs == [100])

        // Extend by 30 minutes
        manager.extend(by: 1800, now: start.addingTimeInterval(600))
        #expect(manager.remainingSeconds == 3000)

        // Switch to indefinite
        manager.extend(by: nil, now: start.addingTimeInterval(600))
        #expect(manager.endDate == nil)
        #expect(manager.remainingSeconds == nil)

        // Start a short timed session and let it expire on tick
        _ = manager.start(duration: 60, allowDisplaySleep: false, now: start)
        manager.tick(now: start.addingTimeInterval(61))
        #expect(!manager.isActive)
        #expect(releasedIDs.contains(102))
    }

    @MainActor
    @Test func keepAwakeSettingsSnapshotRoundTrip() {
        let suiteName = "cmdbar.test.keep-awake-settings.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        #expect(settings.keepAwakeAllowsDisplaySleep == false)
        #expect(settings.showKeepAwakeInMenuBar == true)

        settings.keepAwakeAllowsDisplaySleep = true
        settings.showKeepAwakeInMenuBar = false
        let snapshot = settings.makeSnapshot()
        #expect(snapshot.keepAwakeAllowsDisplaySleep == true)
        #expect(snapshot.showKeepAwakeInMenuBar == false)

        settings.keepAwakeAllowsDisplaySleep = false
        settings.showKeepAwakeInMenuBar = true
        settings.applySnapshot(snapshot)
        #expect(settings.keepAwakeAllowsDisplaySleep == true)
        #expect(settings.showKeepAwakeInMenuBar == false)
    }

    @MainActor
    @Test func keepAwakeLauncherFlow() {
        let suiteName = "cmdbar.test.keep-awake-launcher.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let keepAwake = KeepAwakeManager(
            observeWorkspaceSleep: false,
            createAssertion: { _ in 42 },
            releaseAssertion: { _ in }
        )

        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            keepAwakeManager: keepAwake
        )

        // Sub-view lists presets and parses custom duration
        vm.enterSystemKeepAwake()
        #expect(vm.isShowingKeepAwake)
        #expect(vm.results.count == KeepAwakePreset.defaults.count)

        vm.query = "45m"
        #expect(vm.results.first?.title == "Keep Awake for 45:00")

        // Execute starts Keep Awake
        vm.executeSelected()
        #expect(keepAwake.isActive)

        // Root overview surfaces active Keep Awake row at top
        vm.prepareForShow(previousApp: nil)
        let hasActiveInRoot = vm.results.contains {
            if case .activeKeepAwake = $0.kind { return true }
            return false
        }
        #expect(hasActiveInRoot)

        // Deleting active Keep Awake stops it
        if let idx = vm.results.firstIndex(where: {
            if case .activeKeepAwake = $0.kind { return true }
            return false
        }) {
            vm.selectedIndex = idx
            vm.deleteSelectedClipboardEntry()
            #expect(!keepAwake.isActive)
        } else {
            Issue.record("Expected active Keep Awake item in root overview")
        }
    }

    // MARK: - System: Processes

    @Test func processSnapshotParsingFormattingAndSorting() {
        let sample = """
            1     0  33888   0.9 /sbin/launchd
          200   501  51200  12.5 /Applications/Google Chrome.app/Contents/MacOS/Google Chrome
          201   501 2048000  3,4 /usr/local/bin/node
          202   501    512  45.0 /usr/bin/python3
          203   501  10240   0.0 /Applications/CmdBar.app/Contents/MacOS/CmdBar
          204   502  99999  80.0 /usr/libexec/otheruser
        """

        let parsed = SystemCommands.parseProcessSnapshot(
            sample,
            targetUID: 501,
            excludingPID: 203,
            appNamesByPID: [200: "Google Chrome"]
        )

        #expect(parsed.count == 3)
        #expect(parsed.contains { $0.pid == 200 && $0.name == "Google Chrome" && $0.isApplication })
        #expect(parsed.contains { $0.pid == 201 && $0.name == "node" && !$0.isApplication && $0.cpuPercent == 3.4 })
        #expect(parsed.contains { $0.pid == 202 && $0.name == "python3" && !$0.isApplication })

        let byMemory = SystemCommands.sortProcesses(parsed, by: .memory)
        #expect(byMemory.map(\.pid) == [201, 200, 202])

        let byCPU = SystemCommands.sortProcesses(parsed, by: .cpu)
        #expect(byCPU.map(\.pid) == [202, 200, 201])

        let byName = SystemCommands.sortProcesses(parsed, by: .name)
        #expect(byName.map(\.name) == ["Google Chrome", "node", "python3"])

        #expect(byMemory[0].formattedMemory == "1.95 GB")
        #expect(byMemory[1].formattedMemory == "50 MB")
        #expect(byMemory[2].formattedMemory == "512 KB")
        #expect(byMemory[1].subtitle == "PID 200 · 50 MB · 12.5%")
    }

    @MainActor
    @Test func processesLauncherNavigationAndSortCycling() {
        let suiteName = "cmdbar.test.processes-launcher.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "processes"
        #expect(vm.results.first?.title == "System: Processes")

        vm.enterSystemProcesses()
        #expect(vm.isBrowsingSystemProcesses)
        #expect(vm.breadcrumbTitle == "System: Processes")
        #expect(vm.activeProcessSortOrder == .memory)

        vm.cycleProcessSortOrder(by: 1)
        #expect(vm.activeProcessSortOrder == .cpu)
        vm.cycleProcessSortOrder(by: 1)
        #expect(vm.activeProcessSortOrder == .name)
        vm.cycleProcessSortOrder(by: 1)
        #expect(vm.activeProcessSortOrder == .memory)

        vm.navigateBack()
        #expect(!vm.isBrowsingSystemProcesses)
        #expect(vm.activeRootCommand == .system)
    }

    // MARK: - System: Extract Text (OCR)

    @Test func extractTextAssemblesBaselineGroupedLines() {
        let blocks = [
            RecognizedTextBlock(text: "World", minX: 0.45, minY: 0.79, maxY: 0.85),
            RecognizedTextBlock(text: "Hello", minX: 0.10, minY: 0.80, maxY: 0.86),
            RecognizedTextBlock(text: "Second line", minX: 0.10, minY: 0.50, maxY: 0.56),
            RecognizedTextBlock(text: "   ", minX: 0.20, minY: 0.30, maxY: 0.36),
            RecognizedTextBlock(text: "Third line", minX: 0.10, minY: 0.20, maxY: 0.26),
        ]

        let assembled = SystemCommands.assembleRecognizedText(blocks)
        #expect(assembled == "Hello World\nSecond line\nThird line")
        #expect(SystemCommands.assembleRecognizedText([]) == "")
    }

    @MainActor
    @Test func extractTextLauncherNavigationAndFooterHints() {
        let suiteName = "cmdbar.test.extract-text.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Failed to create UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = SettingsStore(defaults: defaults)
        let clipboardStore = ClipboardStore(databasePath: ":memory:")
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        let vm = LauncherViewModel(
            settings: settings,
            apps: Apps(searchPaths: []),
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor
        )

        vm.query = "ocr"
        #expect(vm.results.first?.title == "System: Extract Text")

        vm.enterSystemExtractText()
        #expect(vm.isShowingExtractText)
        #expect(vm.isSearchInputDisabled)
        #expect(vm.breadcrumbTitle == "System: Extract Text")
        #expect(vm.footerHints.contains { $0.key == "⌘P" && $0.label == "Capture" })
        #expect(vm.footerHints.contains { $0.key == "⌘O" && $0.label == "Open" })
        #expect(!vm.footerHints.contains { $0.key == "↩" })

        vm.extractedText = "Recognized text"
        #expect(vm.footerHints.contains { $0.key == "↩" })

        vm.navigateBack()
        #expect(!vm.isShowingExtractText)
        #expect(vm.extractedText.isEmpty)
        #expect(vm.activeRootCommand == .system)
    }

    // MARK: - Contacts

    @Test func contactsURLBuildersProduceExpectedSchemes() {
        #expect(ContactsURLBuilder.openInContactsURL(identifier: "ABC-123:ABPerson")?.absoluteString == "addressbook://ABC-123:ABPerson")
        #expect(ContactsURLBuilder.openInContactsURL(identifier: "   ") == nil)

        #expect(ContactsURLBuilder.mailtoURL(for: "alex@example.com")?.absoluteString == "mailto:alex@example.com")
        #expect(ContactsURLBuilder.mailtoURL(for: "") == nil)

        #expect(ContactsURLBuilder.telURL(for: "+1 (555) 019-9234")?.absoluteString == "tel:+15550199234")
        #expect(ContactsURLBuilder.telURL(for: "---") == nil)

        let mapsURL = ContactsURLBuilder.mapsURL(for: "1 Apple Park Way, Cupertino")
        #expect(mapsURL?.scheme == "maps")
        #expect(mapsURL?.absoluteString.contains("Apple") == true)

        #expect(ContactsURLBuilder.webURL(for: "example.com")?.absoluteString == "https://example.com")
        #expect(ContactsURLBuilder.webURL(for: "https://apple.com")?.absoluteString == "https://apple.com")
    }

    @Test func contactsSearchMatchesFieldsAndRanksNameHighest() {
        let alex = ContactItem(
            id: "1",
            displayName: "Alex Rivera",
            givenName: "Alex",
            familyName: "Rivera",
            nickname: "Al",
            organizationName: "Acme Corp",
            jobTitle: "Staff Engineer",
            departmentName: "Platform",
            emails: [ContactLabeledValue(label: "Work", value: "alex@acme.example")],
            phoneNumbers: [ContactLabeledValue(label: "Mobile", value: "+1 (555) 019-9234")],
            postalAddresses: [ContactLabeledValue(label: "Work", value: "100 Main St, Berlin")],
            urls: [ContactLabeledValue(label: "Homepage", value: "acme.example")],
            birthdayText: "May 14, 1990",
            note: "Met at Swift conference",
            thumbnailImageData: nil
        )
        let sarah = ContactItem(
            id: "2",
            displayName: "Sarah Chen",
            givenName: "Sarah",
            familyName: "Chen",
            nickname: "",
            organizationName: "Globex",
            jobTitle: "Designer",
            departmentName: "",
            emails: [ContactLabeledValue(label: "Home", value: "sarah.alex@globex.example")],
            phoneNumbers: [ContactLabeledValue(label: "Home", value: "+49 30 123456")],
            postalAddresses: [],
            urls: [],
            birthdayText: nil,
            note: nil,
            thumbnailImageData: nil
        )

        let byName = ContactsManager.search(contacts: [sarah, alex], query: "alex")
        #expect(byName.first?.id == "1")

        let byPhoneDigits = ContactsManager.search(contacts: [alex, sarah], query: "5550199")
        #expect(byPhoneDigits.map(\.id) == ["1"])

        let byCompany = ContactsManager.search(contacts: [alex, sarah], query: "Globex")
        #expect(byCompany.map(\.id) == ["2"])

        let byAddress = ContactsManager.search(contacts: [alex, sarah], query: "Berlin")
        #expect(byAddress.map(\.id) == ["1"])

        let byNote = ContactsManager.search(contacts: [alex, sarah], query: "conference")
        #expect(byNote.map(\.id) == ["1"])
    }

    @Test func contactItemFieldItemsAndInitials() {
        let contact = ContactItem(
            id: "c-1",
            displayName: "Jane Doe",
            givenName: "Jane",
            familyName: "Doe",
            nickname: "",
            organizationName: "Example Inc",
            jobTitle: "CTO",
            departmentName: "",
            emails: [ContactLabeledValue(label: "Work", value: "jane@example.com")],
            phoneNumbers: [ContactLabeledValue(label: "Mobile", value: "+1 555-0100")],
            postalAddresses: [ContactLabeledValue(label: "Home", value: "123 Market St")],
            urls: [ContactLabeledValue(label: "Website", value: "example.com")],
            birthdayText: "January 5",
            note: "VIP",
            thumbnailImageData: nil
        )

        #expect(contact.initials == "JD")
        #expect(contact.organizationSummary == "CTO · Example Inc")

        let fields = contact.fieldItems()
        #expect(fields.map(\.kind) == [.email, .phone, .address, .url, .birthday, .organization, .note, .openInContacts])
        #expect(fields[0].secondaryActionTitle == "Send Email")
        #expect(fields[1].secondaryActionTitle == "Call")
        #expect(fields[2].secondaryActionTitle == "Open in Maps")
        #expect(fields[3].secondaryActionTitle == "Open URL")
        #expect(fields[4].secondaryActionTitle == nil)
        #expect(fields.last?.kind == .openInContacts)

        let contactResult = SearchResult(
            id: "contact-c-1",
            title: contact.displayName,
            subtitle: contact.subtitle,
            category: .contacts,
            symbolName: "person.crop.circle",
            appIcon: nil,
            kind: .contact(contact),
            score: 100
        )
        let fieldResult = SearchResult(
            id: "contact-field-0",
            title: fields[0].value,
            subtitle: fields[0].label,
            category: .contacts,
            symbolName: fields[0].kind.symbolName,
            appIcon: nil,
            kind: .contactField(fields[0]),
            score: 100
        )
        #expect(contactResult.supportsPreview)
        #expect(!fieldResult.supportsPreview)

        // Company-only card should not duplicate company name as organizationSummary.
        let companyCard = ContactItem(
            id: "c-2",
            displayName: "Acme Corp",
            givenName: "",
            familyName: "",
            nickname: "",
            organizationName: "Acme Corp",
            jobTitle: "",
            departmentName: "",
            emails: [],
            phoneNumbers: [],
            postalAddresses: [],
            urls: [],
            birthdayText: nil,
            note: nil,
            thumbnailImageData: nil
        )
        #expect(companyCard.initials == "AC")
        #expect(companyCard.organizationSummary == nil)
    }

    @MainActor
    @Test func contactsSettingsSnapshotRoundTripAndDisabledRootCommand() throws {
        let srcSuite = "cmdbar.tests.contacts.src.\(UUID().uuidString)"
        let dstSuite = "cmdbar.tests.contacts.dst.\(UUID().uuidString)"
        let srcDefaults = try #require(UserDefaults(suiteName: srcSuite))
        let dstDefaults = try #require(UserDefaults(suiteName: dstSuite))
        defer {
            srcDefaults.removePersistentDomain(forName: srcSuite)
            dstDefaults.removePersistentDomain(forName: dstSuite)
        }

        let src = SettingsStore(defaults: srcDefaults)
        let combo = HotkeyCombo(keyCode: 8, modifiers: 0x0100 | 0x0800)
        src.contactsHotkey = combo
        src.setCommandEnabled(.contacts, false)

        let data = try src.exportSettingsData()
        let dst = SettingsStore(defaults: dstDefaults)
        try dst.importSettingsData(data)

        #expect(dst.contactsHotkey == combo)
        #expect(!dst.isCommandEnabled(.contacts))
    }

    @Test func contactsAIBuiltInToolSpecsAreReadOnly() {
        #expect(!AIBuiltInToolFeature.contacts.hasWriteTools)
        #expect(AIBuiltInToolFeature.contacts.rootCommand == .contacts)
        let specs = AIBuiltInToolRegistry.specs(for: .contacts)
        #expect(specs.map(\.name) == ["search_contacts", "get_contact"])
        #expect(specs.allSatisfy { !$0.isWrite })
    }
}
