import AppKit
import Carbon.HIToolbox
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

@main
struct CmdBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem?
    private var timerMenuBar: TimerMenuBarController?
    private var keepAwakeMenuBar: KeepAwakeMenuBarController?
    private var calendarMenuBar: CalendarMenuBarController?
    private var mailMenuBar: MailMenuBarController?
    private var weatherMenuBar: WeatherMenuBarController?
    private var remindersMenuBar: RemindersMenuBarController?
    private var scriptMenuBar: ScriptMenuBarController?
    private var panel: FloatingPanel?
    private var settingsWindow: NSWindow?
    private var keyMonitor: Any?

    private let settings = SettingsStore()
    private let updateCheckService = UpdateCheckService()
    private let timerManager = TimerManager()
    private let keepAwakeManager = KeepAwakeManager()
    private let calendarManager = CalendarManager()
    private let contactsManager = ContactsManager()
    private let mailManager = MailManager()
    private let mapsManager = MapsManager()
    private let musicManager = MusicManager()
    private let notesManager = NotesManager()
    private let podcastsManager = PodcastsManager()
    private let remindersManager = RemindersManager()
    private let translatorManager = TranslatorManager()
    private let dictationManager = DictationManager()
    private let stocksService = StocksService()
    private let weatherService = WeatherService()
    private var aiManager: AIManager!
    private let settingsRouter = SettingsRouter()
    private let emojiCatalog = EmojiCatalog()
    private var apps: Apps!
    private var files: Files!
    private var scripts: Scripts!
    private var clipboardStore: ClipboardStore!
    private var clipboardMonitor: ClipboardMonitor!
    private var viewModel: LauncherViewModel!
    private var hotkeyManager: GlobalHotkeyManager!

    private enum HotkeyID {
        static let toggleLauncher: UInt32 = 1
        static let openApps: UInt32 = 2
        static let openClipboard: UInt32 = 3
        static let openWindowSwitcher: UInt32 = 4
        static let openSafariTabs: UInt32 = 5
        static let openSafariBookmarks: UInt32 = 6
        static let openTimer: UInt32 = 7
        static let openSafariReadingList: UInt32 = 8
        static let openFiles: UInt32 = 9
        static let openScripts: UInt32 = 10
        static let openEmoji: UInt32 = 11
        static let openSystem: UInt32 = 12
        static let openAudioOutput: UInt32 = 13
        static let openAudioInput: UInt32 = 14
        static let openQuicklinks: UInt32 = 15
        static let openCalendar: UInt32 = 16
        static let openReminders: UInt32 = 17
        static let openNotes: UInt32 = 18
        static let openTranslator: UInt32 = 19
        static let openMenuBar: UInt32 = 20
        static let openDictation: UInt32 = 21
        static let openStocks: UInt32 = 22
        static let openAINewChat: UInt32 = 23
        static let openAIHistory: UInt32 = 24
        static let openDeveloperTools: UInt32 = 25
        static let openMail: UInt32 = 26
        static let openMusic: UInt32 = 27
        static let openPodcasts: UInt32 = 28
        static let openMaps: UInt32 = 29
        static let openWeather: UInt32 = 30
        static let openContacts: UInt32 = 31
        static let openSafariHistory: UInt32 = 32
        static let windowLayoutBase: UInt32 = 100
        static let scriptSourceBase: UInt32 = 200
        static let systemActionBase: UInt32 = 300
        static let quicklinkBase: UInt32 = 400
        static let aiQuickActionBase: UInt32 = 500
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        apps = Apps(searchPaths: settings.appSearchPaths)
        files = Files(
            searchPaths: settings.fileSearchPaths,
            exclusions: settings.fileExclusions,
            scanOnInit: settings.isCommandEnabled(.files)
        )
        scripts = Scripts(directoryPath: settings.scriptsDirectoryPath)
        clipboardStore = ClipboardStore(retentionDays: settings.clipboardRetentionDays)
        clipboardMonitor = ClipboardMonitor(store: clipboardStore, settings: settings)
        if settings.isCommandEnabled(.clipboard) {
            clipboardMonitor.start()
        }
        let builtInAITools = AIBuiltInToolRegistry(
            settings: settings,
            calendarManager: calendarManager,
            contactsManager: contactsManager,
            mailManager: mailManager,
            mapsManager: mapsManager,
            remindersManager: remindersManager,
            notesManager: notesManager,
            timerManager: timerManager,
            clipboardStore: clipboardStore,
            files: files,
            scripts: scripts,
            stocksService: stocksService,
            weatherService: weatherService
        )
        aiManager = AIManager(settings: settings, builtInTools: builtInAITools)

        viewModel = LauncherViewModel(
            settings: settings,
            apps: apps,
            files: files,
            scripts: scripts,
            emojiCatalog: emojiCatalog,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            updateCheckService: updateCheckService,
            timerManager: timerManager,
            keepAwakeManager: keepAwakeManager,
            calendarManager: calendarManager,
            contactsManager: contactsManager,
            mailManager: mailManager,
            mapsManager: mapsManager,
            musicManager: musicManager,
            notesManager: notesManager,
            podcastsManager: podcastsManager,
            remindersManager: remindersManager,
            translatorManager: translatorManager,
            dictationManager: dictationManager,
            stocksService: stocksService,
            weatherService: weatherService,
            aiManager: aiManager
        )
        viewModel.onDismiss = { [weak self] in
            self?.hideLauncher()
        }
        viewModel.onOpenSettings = { [weak self] in
            self?.openSettings()
        }
        viewModel.onOpenTranslatorSettings = { [weak self] in
            self?.hideLauncher()
            self?.openSettings(section: .translator)
        }
        viewModel.onOpenDictationSettings = { [weak self] in
            self?.hideLauncher()
            self?.openSettings(section: .dictation)
        }
        viewModel.onPickAIChatAttachments = { [weak self] in
            self?.presentAIChatAttachmentPicker()
        }
        viewModel.onPickHashFile = { [weak self] in
            self?.presentHashFilePicker()
        }
        viewModel.onSaveQRCodePNG = { [weak self] pngData in
            self?.presentQRCodeSavePanel(pngData: pngData)
        }
        viewModel.onCaptureScreenForExtractText = { [weak self] in
            self?.captureScreenForExtractText()
        }
        viewModel.onPickImageForExtractText = { [weak self] in
            self?.presentExtractTextImagePicker()
        }
        viewModel.onMailChanged = { [weak self] in
            self?.mailMenuBar?.refresh()
        }

        UNUserNotificationCenter.current().delegate = self

        setupStatusBar()
        setupMenuBarItems()
        setupPanel()

        files.onEntriesUpdated = { [weak self] in
            guard let self else { return }
            if self.panel?.isVisible == true {
                self.viewModel.refreshFilesIfNeeded()
            }
        }

        timerManager.onTick = { [weak self] in
            guard let self else { return }
            self.timerMenuBar?.update()
            if self.panel?.isVisible == true {
                self.viewModel.refreshTimersIfNeeded()
            }
        }

        keepAwakeManager.onChange = { [weak self] in
            guard let self else { return }
            self.keepAwakeMenuBar?.update()
            if self.panel?.isVisible == true {
                self.viewModel.refreshIfShowingKeepAwake()
            }
        }

        hotkeyManager = GlobalHotkeyManager()
        registerHotkeys()

        settings.onHotkeysChanged = { [weak self] in
            self?.registerHotkeys()
        }
        settings.onDisabledCommandsChanged = { [weak self] in
            guard let self else { return }
            if self.settings.isCommandEnabled(.clipboard) {
                self.clipboardMonitor.start()
            } else {
                self.clipboardMonitor.stop()
            }
            if self.settings.isCommandEnabled(.files) {
                self.files.refreshIfStale()
            } else {
                self.files.clear()
            }
            if !self.settings.isCommandEnabled(.ai) {
                self.aiManager.mcpManager.stopAll()
            }
            if !self.settings.isCommandEnabled(.system) {
                self.keepAwakeManager.stop()
            }
            self.timerMenuBar?.update()
            self.keepAwakeMenuBar?.update()
            self.calendarMenuBar?.update()
            self.mailMenuBar?.update()
            self.weatherMenuBar?.update()
            self.remindersMenuBar?.update()
            self.scriptMenuBar?.sync()
            if self.panel?.isVisible == true {
                if let active = self.viewModel.activeRootCommand, !self.settings.isCommandEnabled(active) {
                    self.viewModel.exitToRoot()
                } else {
                    self.viewModel.rebuildResults()
                }
            }
        }
        settings.onAppSearchPathsChanged = { [weak self] newPaths in
            self?.apps.updateSearchPaths(newPaths)
        }
        settings.onFileConfigChanged = { [weak self] newPaths, newExclusions in
            self?.files.updateConfiguration(searchPaths: newPaths, exclusions: newExclusions)
        }
        settings.onScriptsDirectoryChanged = { [weak self] newPath in
            self?.scripts.updateDirectoryPath(newPath)
        }
        scripts.onSourcesUpdated = { [weak self] in
            self?.registerHotkeys()
            self?.scriptMenuBar?.sync()
        }
        settings.onTimerDisplayChanged = { [weak self] in
            self?.timerMenuBar?.update()
        }
        settings.onCalendarDisplayChanged = { [weak self] in
            self?.calendarMenuBar?.update()
        }
        settings.onMailDisplayChanged = { [weak self] in
            self?.mailMenuBar?.update()
        }
        settings.onWeatherDisplayChanged = { [weak self] in
            self?.weatherMenuBar?.update()
        }
        mapsManager.onLocationAccessChanged = { [weak self] in
            guard let self else { return }
            self.weatherMenuBar?.update()
            if self.panel?.isVisible == true, self.viewModel.activeRootCommand == .weather {
                self.viewModel.loadWeatherLocations(force: false)
            }
        }
        settings.onRemindersDisplayChanged = { [weak self] in
            self?.remindersMenuBar?.update()
        }
        settings.onAIHistoryRetentionChanged = { [weak self] in
            self?.aiManager.applyRetentionPolicy()
        }
        settings.onKeepAwakeSettingChanged = { [weak self] in
            guard let self else { return }
            self.keepAwakeManager.updateDisplaySleepPolicy(
                allowDisplaySleep: self.settings.keepAwakeAllowsDisplaySleep
            )
            self.keepAwakeMenuBar?.update()
            if self.panel?.isVisible == true {
                self.viewModel.refreshIfShowingKeepAwake()
            }
        }

        updateCheckService.checkForUpdate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        aiManager?.mcpManager.terminateAllSync()
        dictationManager.cancel(restoreAudioImmediately: true)
        viewModel?.stopAISpeech()
        timerManager.stop()
        keepAwakeManager.stop()
        timerMenuBar?.removeStatusItem()
        keepAwakeMenuBar?.removeStatusItem()
        calendarMenuBar?.removeStatusItem()
        mailMenuBar?.removeStatusItem()
        weatherMenuBar?.removeStatusItem()
        remindersMenuBar?.removeStatusItem()
        scriptMenuBar?.stopAll()
        clipboardMonitor?.stop()
        hotkeyManager?.unregisterAll()
        removeKeyMonitor()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    private func registerHotkeys() {
        hotkeyManager.unregisterAll()

        hotkeyManager.register(id: HotkeyID.toggleLauncher, hotkey: settings.hotkey) { [weak self] in
            self?.toggleLauncher(rootCommand: nil)
        }

        if settings.isCommandEnabled(.ai) {
            if let combo = settings.aiNewChatHotkey {
                hotkeyManager.register(id: HotkeyID.openAINewChat, hotkey: combo) { [weak self] in
                    self?.toggleLauncher(rootCommand: .ai, aiSubcommand: .newChat)
                }
            }
            if let combo = settings.aiHistoryHotkey {
                hotkeyManager.register(id: HotkeyID.openAIHistory, hotkey: combo) { [weak self] in
                    self?.toggleLauncher(rootCommand: .ai, aiSubcommand: .history)
                }
            }
            for (index, action) in settings.aiQuickActions.enumerated() {
                guard let combo = action.hotkey else { continue }
                let actionID = action.id
                hotkeyManager.register(id: HotkeyID.aiQuickActionBase + UInt32(index), hotkey: combo) { [weak self] in
                    self?.triggerAIQuickActionHotkey(actionID: actionID)
                }
            }
        }

        if settings.isCommandEnabled(.apps), let appsHotkey = settings.appsHotkey {
            hotkeyManager.register(id: HotkeyID.openApps, hotkey: appsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .apps)
            }
        }

        if settings.isCommandEnabled(.calendar), let calendarHotkey = settings.calendarHotkey {
            hotkeyManager.register(id: HotkeyID.openCalendar, hotkey: calendarHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .calendar)
            }
        }

        if settings.isCommandEnabled(.contacts), let contactsHotkey = settings.contactsHotkey {
            hotkeyManager.register(id: HotkeyID.openContacts, hotkey: contactsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .contacts)
            }
        }

        if settings.isCommandEnabled(.mail), let mailHotkey = settings.mailHotkey {
            hotkeyManager.register(id: HotkeyID.openMail, hotkey: mailHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .mail)
            }
        }

        if settings.isCommandEnabled(.maps), let mapsHotkey = settings.mapsHotkey {
            hotkeyManager.register(id: HotkeyID.openMaps, hotkey: mapsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .maps)
            }
        }

        if settings.isCommandEnabled(.menuBar), let menuBarHotkey = settings.menuBarHotkey {
            hotkeyManager.register(id: HotkeyID.openMenuBar, hotkey: menuBarHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .menuBar)
            }
        }

        if settings.isCommandEnabled(.music), let musicHotkey = settings.musicHotkey {
            hotkeyManager.register(id: HotkeyID.openMusic, hotkey: musicHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .music)
            }
        }

        if settings.isCommandEnabled(.notes), let notesHotkey = settings.notesHotkey {
            hotkeyManager.register(id: HotkeyID.openNotes, hotkey: notesHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .notes)
            }
        }

        if settings.isCommandEnabled(.podcasts), let podcastsHotkey = settings.podcastsHotkey {
            hotkeyManager.register(id: HotkeyID.openPodcasts, hotkey: podcastsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .podcasts)
            }
        }

        if settings.isCommandEnabled(.reminders), let remindersHotkey = settings.remindersHotkey {
            hotkeyManager.register(id: HotkeyID.openReminders, hotkey: remindersHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .reminders)
            }
        }

        if settings.isCommandEnabled(.clipboard), let clipboardHotkey = settings.clipboardHotkey {
            hotkeyManager.register(id: HotkeyID.openClipboard, hotkey: clipboardHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .clipboard)
            }
        }

        if settings.isCommandEnabled(.developerTools), let developerToolsHotkey = settings.developerToolsHotkey {
            hotkeyManager.register(id: HotkeyID.openDeveloperTools, hotkey: developerToolsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .developerTools)
            }
        }

        if settings.isCommandEnabled(.windows), let windowSwitcherHotkey = settings.windowSwitcherHotkey {
            hotkeyManager.register(id: HotkeyID.openWindowSwitcher, hotkey: windowSwitcherHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .windows, windowSwitcherOnly: true)
            }
        }

        if settings.isCommandEnabled(.safari), let safariTabsHotkey = settings.safariTabsHotkey {
            hotkeyManager.register(id: HotkeyID.openSafariTabs, hotkey: safariTabsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .safari, safariSubcommand: .tabs)
            }
        }

        if settings.isCommandEnabled(.safari), let safariBookmarksHotkey = settings.safariBookmarksHotkey {
            hotkeyManager.register(id: HotkeyID.openSafariBookmarks, hotkey: safariBookmarksHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .safari, safariSubcommand: .bookmarks)
            }
        }

        if settings.isCommandEnabled(.safari), let safariReadingListHotkey = settings.safariReadingListHotkey {
            hotkeyManager.register(id: HotkeyID.openSafariReadingList, hotkey: safariReadingListHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .safari, safariSubcommand: .readingList)
            }
        }

        if settings.isCommandEnabled(.safari), let safariHistoryHotkey = settings.safariHistoryHotkey {
            hotkeyManager.register(id: HotkeyID.openSafariHistory, hotkey: safariHistoryHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .safari, safariSubcommand: .history)
            }
        }

        if settings.isCommandEnabled(.system), let systemHotkey = settings.systemHotkey {
            hotkeyManager.register(id: HotkeyID.openSystem, hotkey: systemHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .system)
            }
        }

        if settings.isCommandEnabled(.system), let audioOutputHotkey = settings.audioOutputHotkey {
            hotkeyManager.register(id: HotkeyID.openAudioOutput, hotkey: audioOutputHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .system, systemAudioDirection: .output)
            }
        }

        if settings.isCommandEnabled(.system), let audioInputHotkey = settings.audioInputHotkey {
            hotkeyManager.register(id: HotkeyID.openAudioInput, hotkey: audioInputHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .system, systemAudioDirection: .input)
            }
        }

        if settings.isCommandEnabled(.system) {
            for (index, subcommand) in SystemSubcommand.allCases.enumerated() {
                guard subcommand.audioDirection == nil,
                      let combo = settings.systemActionHotkeys[subcommand.rawValue]
                else { continue }
                hotkeyManager.register(id: HotkeyID.systemActionBase + UInt32(index), hotkey: combo) { [weak self] in
                    guard let self else { return }
                    if subcommand == .setVolume {
                        self.toggleLauncher(rootCommand: .system, settingSystemVolume: true)
                    } else if subcommand == .settings {
                        self.toggleLauncher(rootCommand: .system, browsingSystemSettings: true)
                    } else if subcommand == .bluetoothDevices {
                        self.toggleLauncher(rootCommand: .system, browsingBluetoothDevices: true)
                    } else if subcommand == .keepAwake {
                        self.toggleLauncher(rootCommand: .system, showingKeepAwake: true)
                    } else if subcommand == .processes {
                        self.toggleLauncher(rootCommand: .system, browsingSystemProcesses: true)
                    } else if subcommand == .extractText {
                        self.toggleLauncher(rootCommand: .system, showingExtractText: true)
                    } else {
                        let targetApp: NSRunningApplication?
                        if self.panel?.isVisible == true {
                            targetApp = self.viewModel.previousApp
                        } else {
                            targetApp = NSWorkspace.shared.frontmostApplication
                        }
                        _ = SystemCommands.execute(subcommand, frontmostApp: targetApp)
                    }
                }
            }
        }

        if settings.isCommandEnabled(.timer), let timerHotkey = settings.timerHotkey {
            hotkeyManager.register(id: HotkeyID.openTimer, hotkey: timerHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .timer)
            }
        }

        if settings.isCommandEnabled(.translator), let translatorHotkey = settings.translatorHotkey {
            hotkeyManager.register(id: HotkeyID.openTranslator, hotkey: translatorHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .translator)
            }
        }

        if settings.isCommandEnabled(.stocks), let stocksHotkey = settings.stocksHotkey {
            hotkeyManager.register(id: HotkeyID.openStocks, hotkey: stocksHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .stocks)
            }
        }

        if settings.isCommandEnabled(.weather), let weatherHotkey = settings.weatherHotkey {
            hotkeyManager.register(id: HotkeyID.openWeather, hotkey: weatherHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .weather)
            }
        }

        if settings.isCommandEnabled(.dictation), let dictationHotkey = settings.dictationHotkey {
            hotkeyManager.register(id: HotkeyID.openDictation, hotkey: dictationHotkey) { [weak self] in
                guard let self else { return }
                if self.panel?.isVisible == true, self.viewModel.activeRootCommand == .dictation {
                    self.viewModel.finishDictation(copyOnly: false)
                } else if self.panel?.isVisible == true, self.viewModel.isShowingAIChat {
                    self.viewModel.toggleAIChatDictation()
                } else {
                    self.showLauncher(rootCommand: .dictation)
                }
            }
        }

        if settings.isCommandEnabled(.quicklinks), let quicklinksHotkey = settings.quicklinksHotkey {
            hotkeyManager.register(id: HotkeyID.openQuicklinks, hotkey: quicklinksHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .quicklinks)
            }
        }

        if settings.isCommandEnabled(.quicklinks) {
            for (index, link) in settings.quicklinks.enumerated() {
                guard let combo = link.hotkey else { continue }
                let capturedLink = link
                hotkeyManager.register(id: HotkeyID.quicklinkBase + UInt32(index), hotkey: combo) { [weak self] in
                    guard let self else { return }
                    if capturedLink.isParameterized {
                        self.toggleLauncher(rootCommand: .quicklinks, quicklinkID: capturedLink.id)
                    } else if let resolution = Quicklinks.resolve(capturedLink) {
                        Quicklinks.open(resolution)
                    }
                }
            }
        }

        if settings.isCommandEnabled(.emoji), let emojiHotkey = settings.emojiHotkey {
            hotkeyManager.register(id: HotkeyID.openEmoji, hotkey: emojiHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .emoji)
            }
        }

        if settings.isCommandEnabled(.files), let filesHotkey = settings.filesHotkey {
            hotkeyManager.register(id: HotkeyID.openFiles, hotkey: filesHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .files)
            }
        }

        if settings.isCommandEnabled(.scripts), let scriptsHotkey = settings.scriptsHotkey {
            hotkeyManager.register(id: HotkeyID.openScripts, hotkey: scriptsHotkey) { [weak self] in
                self?.toggleLauncher(rootCommand: .scripts)
            }
        }

        if settings.isCommandEnabled(.scripts) {
            for (index, source) in scripts.sources.enumerated() {
                guard let combo = settings.scriptSourceHotkeys[source.id] else { continue }
                let scriptID = source.id
                hotkeyManager.register(id: HotkeyID.scriptSourceBase + UInt32(index), hotkey: combo) { [weak self] in
                    self?.toggleLauncher(rootCommand: .scripts, scriptSourceID: scriptID)
                }
            }
        }

        if settings.isCommandEnabled(.windows) {
            for (index, action) in WindowLayoutAction.allCases.enumerated() {
                guard let combo = settings.windowLayoutHotkeys[action.rawValue] else { continue }
                hotkeyManager.register(id: HotkeyID.windowLayoutBase + UInt32(index), hotkey: combo) { [weak self] in
                    guard let self else { return }
                    let targetApp: NSRunningApplication?
                    if self.panel?.isVisible == true {
                        targetApp = self.viewModel.previousApp
                    } else {
                        targetApp = NSWorkspace.shared.frontmostApplication
                    }
                    _ = Windows.applyLayout(
                        action,
                        to: targetApp,
                        centerWidthPercent: self.settings.windowCenterWidthPercent,
                        centerHeightPercent: self.settings.windowCenterHeightPercent,
                        cycleHalves: self.settings.windowCycleHalves
                    )
                }
            }
        }
    }

    // MARK: - Status Bar

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium, scale: .medium)
            let image = NSImage(systemSymbolName: "command", accessibilityDescription: "CmdBar")?
                .withSymbolConfiguration(config)
            image?.isTemplate = true
            button.image = image
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open CmdBar", action: #selector(menuOpenLauncher), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(menuOpenSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit CmdBar", action: #selector(menuQuit), keyEquivalent: "q"))

        for menuItem in menu.items {
            menuItem.target = self
        }

        item.menu = menu
        self.statusItem = item
    }

    private func setupMenuBarItems() {
        let timerController = TimerMenuBarController(
            settings: settings,
            timerManager: timerManager,
            onOpenTimer: { [weak self] in
                self?.showLauncher(rootCommand: .timer)
            }
        )
        timerController.update()
        self.timerMenuBar = timerController

        let keepAwakeController = KeepAwakeMenuBarController(
            settings: settings,
            keepAwakeManager: keepAwakeManager,
            onOpenKeepAwake: { [weak self] in
                self?.showLauncher(rootCommand: .system, showingKeepAwake: true)
            }
        )
        keepAwakeController.update()
        self.keepAwakeMenuBar = keepAwakeController

        let calendarController = CalendarMenuBarController(
            settings: settings,
            calendarManager: calendarManager,
            onOpenCalendar: { [weak self] in
                self?.showLauncher(rootCommand: .calendar)
            }
        )
        calendarController.update()
        self.calendarMenuBar = calendarController

        let remindersController = RemindersMenuBarController(
            settings: settings,
            remindersManager: remindersManager,
            onOpenReminders: { [weak self] in
                self?.showLauncher(rootCommand: .reminders)
            }
        )
        remindersController.update()
        self.remindersMenuBar = remindersController

        let mailController = MailMenuBarController(
            settings: settings,
            mailManager: mailManager,
            onOpenMail: { [weak self] in
                self?.showLauncher(rootCommand: .mail)
            }
        )
        mailController.update()
        self.mailMenuBar = mailController

        let weatherController = WeatherMenuBarController(
            settings: settings,
            weatherService: weatherService,
            mapsManager: mapsManager,
            onOpenWeather: { [weak self] in
                self?.showLauncher(rootCommand: .weather)
            }
        )
        weatherController.update()
        self.weatherMenuBar = weatherController

        let scriptController = ScriptMenuBarController(
            scripts: scripts,
            settings: settings,
            clipboardStore: clipboardStore,
            clipboardMonitor: clipboardMonitor,
            onOpenScript: { [weak self] scriptID in
                self?.showLauncher(rootCommand: .scripts, scriptSourceID: scriptID)
            }
        )
        scriptController.sync()
        self.scriptMenuBar = scriptController
    }

    @objc private func menuOpenLauncher() {
        showLauncher(rootCommand: nil)
    }

    @objc private func menuOpenSettings() {
        openSettings()
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - Floating Panel

    private func setupPanel() {
        let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 680, height: 460))
        panel.contentView = NSHostingView(rootView: LauncherView(viewModel: viewModel))
        panel.onDismiss = { [weak self] in
            self?.hideLauncher()
        }
        self.panel = panel
    }

    private func triggerAIQuickActionHotkey(actionID: UUID) {
        guard settings.isCommandEnabled(.ai),
              settings.aiQuickActions.contains(where: { $0.id == actionID }) else { return }

        let currentFrontmost = NSWorkspace.shared.frontmostApplication
        let previousApp: NSRunningApplication?
        if currentFrontmost?.bundleIdentifier == Bundle.main.bundleIdentifier {
            previousApp = viewModel.previousApp
        } else {
            previousApp = currentFrontmost
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let captured = await self.clipboardMonitor.captureSelectedText(from: previousApp)
            self.showLauncher(
                rootCommand: .ai,
                aiQuickActionID: actionID,
                capturedQuickActionText: captured
            )
        }
    }

    private func toggleLauncher(
        rootCommand: RootCommand?,
        windowSwitcherOnly: Bool = false,
        safariSubcommand: SafariSubcommand? = nil,
        systemAudioDirection: AudioDirection? = nil,
        settingSystemVolume: Bool = false,
        browsingSystemSettings: Bool = false,
        browsingBluetoothDevices: Bool = false,
        showingKeepAwake: Bool = false,
        browsingSystemProcesses: Bool = false,
        showingExtractText: Bool = false,
        scriptSourceID: String? = nil,
        quicklinkID: UUID? = nil,
        aiSubcommand: AISubcommand? = nil,
        aiQuickActionID: UUID? = nil
    ) {
        if panel?.isVisible == true {
            if rootCommand == nil
                || (viewModel.activeRootCommand == rootCommand
                    && viewModel.windowSwitcherOnly == windowSwitcherOnly
                    && viewModel.activeSafariSubcommand == safariSubcommand
                    && viewModel.activeSystemAudioDirection == systemAudioDirection
                    && viewModel.isSettingSystemVolume == settingSystemVolume
                    && viewModel.isBrowsingSystemSettings == browsingSystemSettings
                    && viewModel.isBrowsingBluetoothDevices == browsingBluetoothDevices
                    && viewModel.isShowingKeepAwake == showingKeepAwake
                    && viewModel.isBrowsingSystemProcesses == browsingSystemProcesses
                    && viewModel.isShowingExtractText == showingExtractText
                    && viewModel.activeScriptSource?.id == scriptSourceID
                    && viewModel.activeQuicklink?.id == quicklinkID
                    && viewModel.activeAISubcommand == aiSubcommand
                    && viewModel.activeAIQuickAction?.id == aiQuickActionID) {
                hideLauncher(restorePreviousApp: true)
                return
            }
        }
        showLauncher(
            rootCommand: rootCommand,
            windowSwitcherOnly: windowSwitcherOnly,
            safariSubcommand: safariSubcommand,
            systemAudioDirection: systemAudioDirection,
            settingSystemVolume: settingSystemVolume,
            browsingSystemSettings: browsingSystemSettings,
            browsingBluetoothDevices: browsingBluetoothDevices,
            showingKeepAwake: showingKeepAwake,
            browsingSystemProcesses: browsingSystemProcesses,
            showingExtractText: showingExtractText,
            scriptSourceID: scriptSourceID,
            quicklinkID: quicklinkID,
            aiSubcommand: aiSubcommand,
            aiQuickActionID: aiQuickActionID
        )
    }

    private func showLauncher(
        rootCommand: RootCommand?,
        windowSwitcherOnly: Bool = false,
        safariSubcommand: SafariSubcommand? = nil,
        systemAudioDirection: AudioDirection? = nil,
        settingSystemVolume: Bool = false,
        browsingSystemSettings: Bool = false,
        browsingBluetoothDevices: Bool = false,
        showingKeepAwake: Bool = false,
        browsingSystemProcesses: Bool = false,
        showingExtractText: Bool = false,
        scriptSourceID: String? = nil,
        quicklinkID: UUID? = nil,
        aiSubcommand: AISubcommand? = nil,
        aiQuickActionID: UUID? = nil,
        capturedQuickActionText: String? = nil
    ) {
        guard let panel else { return }

        let currentFrontmost = NSWorkspace.shared.frontmostApplication
        let previousApp: NSRunningApplication?
        if currentFrontmost?.bundleIdentifier == Bundle.main.bundleIdentifier {
            previousApp = viewModel.previousApp
        } else {
            previousApp = currentFrontmost
        }
        viewModel.prepareForShow(
            previousApp: previousApp,
            initialRootCommand: rootCommand,
            windowSwitcherOnly: windowSwitcherOnly,
            initialSafariSubcommand: safariSubcommand,
            initialSystemAudioDirection: systemAudioDirection,
            initialSettingSystemVolume: settingSystemVolume,
            initialBrowsingSystemSettings: browsingSystemSettings,
            initialBrowsingBluetoothDevices: browsingBluetoothDevices,
            initialShowingKeepAwake: showingKeepAwake,
            initialBrowsingSystemProcesses: browsingSystemProcesses,
            initialShowingExtractText: showingExtractText,
            initialScriptSourceID: scriptSourceID,
            initialQuicklinkID: quicklinkID,
            initialAISubcommand: aiSubcommand,
            initialAIQuickActionID: aiQuickActionID,
            capturedQuickActionText: capturedQuickActionText
        )

        panel.positionOnScreen(
            preference: settings.displayPreference,
            activeApp: previousApp
        )
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    private func presentAIChatAttachmentPicker() {
        guard let panel, viewModel.isShowingAIChat else { return }
        let openPanel = NSOpenPanel()
        openPanel.title = "Attach Files"
        openPanel.prompt = "Attach"
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = true
        openPanel.level = .floating

        panel.suppressDismissOnResignKey = true
        NSApp.activate(ignoringOtherApps: true)
        openPanel.begin { [weak self, weak panel] response in
            DispatchQueue.main.async {
                guard let self else { return }
                panel?.suppressDismissOnResignKey = false
                if response == .OK, !openPanel.urls.isEmpty {
                    self.viewModel.stageAIChatFiles(urls: openPanel.urls)
                }
                if let panel, panel.isVisible {
                    panel.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    private func presentHashFilePicker() {
        guard let panel, viewModel.isShowingHashGenerator else { return }
        let openPanel = NSOpenPanel()
        openPanel.title = "Select File to Hash"
        openPanel.prompt = "Hash"
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = false
        openPanel.level = .floating

        panel.suppressDismissOnResignKey = true
        NSApp.activate(ignoringOtherApps: true)
        openPanel.begin { [weak self, weak panel] response in
            DispatchQueue.main.async {
                guard let self else { return }
                panel?.suppressDismissOnResignKey = false
                if response == .OK, let url = openPanel.url {
                    self.viewModel.setHashFile(url: url)
                }
                if let panel, panel.isVisible {
                    panel.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    private func captureScreenForExtractText() {
        guard let panel, viewModel.isShowingExtractText else { return }
        panel.suppressDismissOnResignKey = true
        panel.orderOut(nil)

        Task { @MainActor [weak self, weak panel] in
            let capturedURL = await Task.detached(priority: .userInitiated) {
                SystemCommands.captureInteractiveScreenImage()
            }.value

            guard let self, let panel else {
                if let capturedURL {
                    try? FileManager.default.removeItem(at: capturedURL)
                }
                return
            }

            panel.suppressDismissOnResignKey = false
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            self.installKeyMonitor()

            if let capturedURL {
                self.viewModel.extractText(
                    fromImageURL: capturedURL,
                    sourceLabel: "Screen Capture",
                    deleteAfterExtraction: true
                )
            }
        }
    }

    private func presentExtractTextImagePicker() {
        guard let panel, viewModel.isShowingExtractText else { return }
        let openPanel = NSOpenPanel()
        openPanel.title = "Select Image for Text Extraction"
        openPanel.prompt = "Extract"
        openPanel.allowedContentTypes = [.image]
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = false
        openPanel.level = .floating

        panel.suppressDismissOnResignKey = true
        NSApp.activate(ignoringOtherApps: true)
        openPanel.begin { [weak self, weak panel] response in
            DispatchQueue.main.async {
                guard let self else { return }
                panel?.suppressDismissOnResignKey = false
                if response == .OK, let url = openPanel.url {
                    self.viewModel.extractText(fromImageURL: url)
                }
                if let panel, panel.isVisible {
                    panel.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    private func presentQRCodeSavePanel(pngData: Data) {
        guard let panel, viewModel.isShowingQRCodeGenerator else { return }
        let savePanel = NSSavePanel()
        savePanel.title = "Save QR Code"
        savePanel.prompt = "Save"
        savePanel.allowedContentTypes = [.png]
        savePanel.nameFieldStringValue = "qr-code.png"
        savePanel.canCreateDirectories = true
        savePanel.level = .floating

        panel.suppressDismissOnResignKey = true
        NSApp.activate(ignoringOtherApps: true)
        savePanel.begin { [weak self, weak panel] response in
            DispatchQueue.main.async {
                guard let self else { return }
                panel?.suppressDismissOnResignKey = false
                if response == .OK, let url = savePanel.url {
                    do {
                        try pngData.write(to: url, options: .atomic)
                        self.hideLauncher(restorePreviousApp: true)
                        return
                    } catch {
                        self.viewModel.statusMessage = "Failed to save QR code: \(error.localizedDescription)"
                    }
                }
                if let panel, panel.isVisible {
                    panel.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    private func hideLauncher(restorePreviousApp: Bool = false) {
        removeKeyMonitor()
        viewModel.cancelActiveScriptRun()
        viewModel.clearUninstallState()
        viewModel.cancelDictation()
        viewModel.stopAISpeech()
        panel?.orderOut(nil)
        if restorePreviousApp {
            viewModel.previousApp?.activate(options: [])
        }
    }

    // MARK: - Keyboard Navigation

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel?.isKeyWindow == true else { return event }

            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            // AI Chat view: top search bar is the 1–3 line prompt input.
            // Return sends, Shift+Return inserts newline, Cmd+Return copies last reply,
            // Cmd+D toggles inline dictation (when enabled), Esc stops dictation/stream or goes back.
            if self.viewModel.isShowingAIChat {
                if self.viewModel.isAIChatDictating {
                    switch Int(event.keyCode) {
                    case kVK_Escape:
                        self.viewModel.cancelAIChatDictation()
                        return nil
                    case kVK_Return, kVK_ANSI_KeypadEnter:
                        if mods.isEmpty {
                            self.viewModel.stopAIChatDictation(send: true)
                        }
                        return nil
                    case kVK_ANSI_D where mods == .command:
                        self.viewModel.stopAIChatDictation(send: false)
                        return nil
                    case kVK_ANSI_R where mods == .command:
                        self.viewModel.restartDictation()
                        return nil
                    case kVK_Tab where mods.isEmpty || mods == .shift:
                        self.viewModel.cycleDictationLanguage(by: mods == .shift ? -1 : 1)
                        return nil
                    case kVK_DownArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty:
                        self.viewModel.scrollAIView(by: 80)
                        return nil
                    case kVK_UpArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty:
                        self.viewModel.scrollAIView(by: -80)
                        return nil
                    case kVK_ANSI_N where mods == .control,
                         kVK_ANSI_J where mods == .control:
                        self.viewModel.scrollAIView(by: 80)
                        return nil
                    case kVK_ANSI_P where mods == .control,
                         kVK_ANSI_K where mods == .control:
                        self.viewModel.scrollAIView(by: -80)
                        return nil
                    case kVK_ANSI_Comma where mods == .command:
                        self.hideLauncher()
                        self.openSettings(section: .dictation)
                        return nil
                    default:
                        return nil
                    }
                }

                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        if let fieldEditor = self.panel?.firstResponder as? NSTextView {
                            fieldEditor.insertNewlineIgnoringFieldEditor(nil)
                        } else {
                            self.viewModel.query.append("\n")
                        }
                        return nil
                    }
                    if mods == .command {
                        self.viewModel.pasteLastAIChatReply(copyOnly: true)
                        return nil
                    }
                    if mods.isEmpty {
                        self.viewModel.sendAIChatMessage()
                        return nil
                    }
                    return event
                case kVK_DownArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty
                    && !self.viewModel.query.contains("\n"):
                    self.viewModel.scrollAIView(by: 80)
                    return nil
                case kVK_UpArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty
                    && !self.viewModel.query.contains("\n"):
                    self.viewModel.scrollAIView(by: -80)
                    return nil
                case kVK_ANSI_N where mods == .control,
                     kVK_ANSI_J where mods == .control:
                    self.viewModel.scrollAIView(by: 80)
                    return nil
                case kVK_ANSI_P where mods == .control,
                     kVK_ANSI_K where mods == .control:
                    self.viewModel.scrollAIView(by: -80)
                    return nil
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.cycleAIChatModel(by: mods == .shift ? -1 : 1)
                    return nil
                case kVK_ANSI_D where mods == .command:
                    if self.viewModel.canUseAIChatDictation {
                        self.viewModel.toggleAIChatDictation()
                        return nil
                    }
                    return event
                case kVK_ANSI_S where mods == .command:
                    if !self.viewModel.aiManager.isStreaming && self.viewModel.aiManager.lastAssistantReply != nil {
                        self.viewModel.toggleAISpeech()
                        return nil
                    }
                    return event
                case kVK_ANSI_O where mods == .command:
                    self.viewModel.pickAIChatAttachments()
                    return nil
                case kVK_ANSI_V where mods == .command:
                    if self.viewModel.pasteAIChatAttachments() {
                        return nil
                    }
                    return event
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .ai)
                    return nil
                default:
                    return event
                }
            }

            // AI Quick Action view: Return submits input (if waiting for input) or pastes result,
            // Cmd+Return copies result only, Esc cancels/goes back.
            if self.viewModel.isShowingAIQuickAction {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_DownArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty
                    && !self.viewModel.aiManager.quickActionNeedsInput:
                    self.viewModel.scrollAIView(by: 80)
                    return nil
                case kVK_UpArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty
                    && !self.viewModel.aiManager.quickActionNeedsInput:
                    self.viewModel.scrollAIView(by: -80)
                    return nil
                case kVK_ANSI_N where mods == .control && !self.viewModel.aiManager.quickActionNeedsInput,
                     kVK_ANSI_J where mods == .control && !self.viewModel.aiManager.quickActionNeedsInput:
                    self.viewModel.scrollAIView(by: 80)
                    return nil
                case kVK_ANSI_P where mods == .control && !self.viewModel.aiManager.quickActionNeedsInput,
                     kVK_ANSI_K where mods == .control && !self.viewModel.aiManager.quickActionNeedsInput:
                    self.viewModel.scrollAIView(by: -80)
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) && self.viewModel.aiManager.quickActionNeedsInput {
                        if let fieldEditor = self.panel?.firstResponder as? NSTextView {
                            fieldEditor.insertNewlineIgnoringFieldEditor(nil)
                        } else {
                            self.viewModel.query.append("\n")
                        }
                        return nil
                    }
                    if mods == .command {
                        self.viewModel.applyAIQuickActionResult(copyOnly: true)
                        return nil
                    }
                    if mods.isEmpty {
                        if self.viewModel.aiManager.quickActionNeedsInput {
                            self.viewModel.submitAIQuickActionInput()
                        } else {
                            self.viewModel.applyAIQuickActionResult(copyOnly: false)
                        }
                        return nil
                    }
                    return event
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .ai)
                    return nil
                default:
                    return event
                }
            }

            // When in Dictation view, handle Esc (cancel/back), Return (paste), Cmd+Return (copy),
            // Cmd+R (restart), Tab/Shift+Tab (cycle Quick Switch language), and Cmd+,.
            if self.viewModel.activeRootCommand == .dictation {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.isEmpty || mods == .command {
                        self.viewModel.finishDictation(copyOnly: mods.contains(.command))
                    }
                    return nil
                case kVK_ANSI_R where mods == .command:
                    self.viewModel.restartDictation()
                    return nil
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.cycleDictationLanguage(by: mods == .shift ? -1 : 1)
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .dictation)
                    return nil
                default:
                    return nil
                }
            }

            // When in Regex Tester view, let Pattern TextField and Test String TextEditor handle
            // normal typing, arrows, and Shift+Return (newline), while intercepting Esc, Return,
            // Cmd+Return, Tab/Shift+Tab (switch field focus), and Cmd+,.
            if self.viewModel.isShowingRegexTester {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        return event
                    }
                    if mods.isEmpty || mods == .command {
                        self.viewModel.copyRegexPattern(copyOnly: mods.contains(.command))
                        return nil
                    }
                    return event
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.toggleRegexFocus()
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .developerTools)
                    return nil
                default:
                    return event
                }
            }

            // When in Extract Text (OCR) sub-view, let the TextEditor handle normal editing, arrows,
            // and Shift+Return (newline), while intercepting Esc, Return, Cmd+Return, Cmd+P, Cmd+O, and Cmd+,.
            if self.viewModel.isShowingExtractText {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        return event
                    }
                    if mods.isEmpty || mods == .command {
                        self.viewModel.copyExtractedText(copyOnly: mods.contains(.command))
                        return nil
                    }
                    return event
                case kVK_ANSI_P where mods == .command:
                    self.viewModel.captureScreenForExtractText()
                    return nil
                case kVK_ANSI_O where mods == .command:
                    self.viewModel.pickImageForExtractText()
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .system)
                    return nil
                default:
                    return event
                }
            }

            // When in String Inspector sub-view, let the TextEditor handle normal typing, arrows, and
            // Shift+Return (newline), while intercepting Esc, Return, Cmd+Return, and Cmd+,.
            if self.viewModel.isShowingStringInspector {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        return event
                    }
                    if mods.isEmpty || mods == .command {
                        self.viewModel.copyStringInspectionSummary(copyOnly: mods.contains(.command))
                        return nil
                    }
                    return event
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .developerTools)
                    return nil
                default:
                    return event
                }
            }

            // When in Transform sub-view, let the source TextEditor handle normal typing, arrows, and
            // Shift+Return (newline), while intercepting Esc, Return, Cmd+Return, Tab/Shift+Tab, and Cmd+,.
            if let transformSub = self.viewModel.activeTransformSubcommand {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        return event
                    }
                    if mods.isEmpty || mods == .command {
                        self.viewModel.copyTransformOutput(copyOnly: mods.contains(.command))
                        return nil
                    }
                    return event
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    if transformSub.supportsDirection {
                        self.viewModel.cycleTransformDirection(by: mods == .shift ? -1 : 1)
                        return nil
                    }
                    return event
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .developerTools)
                    return nil
                default:
                    return event
                }
            }

            // When in Maps Directions view, let Origin/Destination fields handle normal typing,
            // while intercepting Esc, Up/Down (suggestions / fields), Return, Cmd+Return, Tab (mode), Cmd+S, Cmd+1..4, and Cmd+,.
            if self.viewModel.isShowingMapsDirections {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    if !self.viewModel.mapsSuggestions.isEmpty {
                        self.viewModel.dismissMapsSuggestions()
                    } else {
                        self.viewModel.navigateBack()
                    }
                    return nil
                case kVK_DownArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty:
                    self.viewModel.moveMapsSuggestionSelection(delta: 1)
                    return nil
                case kVK_UpArrow where mods.intersection([.command, .option, .control, .shift]).isEmpty:
                    self.viewModel.moveMapsSuggestionSelection(delta: -1)
                    return nil
                case kVK_ANSI_N where mods == .control:
                    self.viewModel.moveMapsSuggestionSelection(delta: 1)
                    return nil
                case kVK_ANSI_P where mods == .control:
                    self.viewModel.moveMapsSuggestionSelection(delta: -1)
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods == .command {
                        self.viewModel.copyMapsDirectionsSummary()
                        return nil
                    }
                    if mods.isEmpty {
                        self.viewModel.handleMapsDirectionsReturn()
                        return nil
                    }
                    return event
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.cycleMapsViewMode(by: mods == .shift ? -1 : 1)
                    return nil
                case kVK_ANSI_S where mods == .command:
                    self.viewModel.swapMapsDirectionsEndpoints()
                    return nil
                case kVK_ANSI_1 where mods == .command:
                    self.viewModel.setMapsTransportMode(.driving)
                    return nil
                case kVK_ANSI_2 where mods == .command:
                    self.viewModel.setMapsTransportMode(.walking)
                    return nil
                case kVK_ANSI_3 where mods == .command:
                    self.viewModel.setMapsTransportMode(.transit)
                    return nil
                case kVK_ANSI_4 where mods == .command:
                    self.viewModel.setMapsTransportMode(.cycling)
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .maps)
                    return nil
                default:
                    return event
                }
            }

            // When in Translator view, let the source TextEditor handle normal typing, arrows, and
            // Shift+Return (newline), while intercepting Esc, Return, Cmd+Return, Tab/Shift+Tab, Cmd+S, and Cmd+,.
            if self.viewModel.activeRootCommand == .translator {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods.contains(.shift) {
                        return event
                    }
                    if mods.isEmpty || mods == .command {
                        self.viewModel.copyTranslation(copyOnly: mods.contains(.command))
                        return nil
                    }
                    return event
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.cycleTranslatorTargetLanguage(by: mods == .shift ? -1 : 1)
                    return nil
                case kVK_ANSI_S where mods == .command:
                    self.viewModel.swapTranslatorLanguages()
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .translator)
                    return nil
                default:
                    return event
                }
            }

            // Stock detail view handles Esc, Return (Yahoo Finance), Cmd+Return (Apple Stocks),
            // Cmd+S (toggle watchlist), Tab/Shift+Tab (cycle chart range), Cmd+R (refresh), and Cmd+,.
            if self.viewModel.isShowingStockDetail {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods == .command {
                        self.viewModel.openStockDetailInAppleStocks()
                    } else if mods.isEmpty {
                        self.viewModel.openStockDetailInYahooFinance()
                    }
                    return nil
                case kVK_ANSI_S where mods == .command:
                    self.viewModel.toggleStockDetailWatchlist()
                    return nil
                case kVK_Tab where mods.isEmpty || mods == .shift:
                    self.viewModel.cycleStockChartRange(by: mods == .shift ? -1 : 1)
                    return nil
                case kVK_ANSI_R where mods == .command:
                    self.viewModel.refreshStockDetail()
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .stocks)
                    return nil
                default:
                    return nil
                }
            }

            if self.viewModel.isShowingWeatherDetail {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter:
                    if mods == .command {
                        self.viewModel.copyWeatherDetailSummary()
                    } else if mods.isEmpty {
                        self.viewModel.openWeatherDetailInAppleWeather()
                    }
                    return nil
                case kVK_ANSI_S where mods == .command:
                    self.viewModel.toggleWeatherDetailSaved()
                    return nil
                case kVK_ANSI_R where mods == .command:
                    self.viewModel.refreshWeatherDetail()
                    return nil
                case kVK_ANSI_Comma where mods == .command:
                    self.hideLauncher()
                    self.openSettings(section: .weather)
                    return nil
                default:
                    return nil
                }
            }

            // When creating a new calendar event, note, reminder, or script form, let text fields & pickers
            // handle normal typing/arrows/Return, while intercepting Esc and Cmd+Return.
            if self.viewModel.isCreatingCalendarEvent
                || self.viewModel.isCreatingMailDraft
                || self.viewModel.isCreatingNote
                || self.viewModel.isCreatingReminder
                || self.viewModel.isShowingScriptForm {
                switch Int(event.keyCode) {
                case kVK_Escape:
                    self.viewModel.navigateBack()
                    return nil
                case kVK_Return, kVK_ANSI_KeypadEnter where mods.contains(.command):
                    if mods.contains(.command) {
                        if self.viewModel.isCreatingCalendarEvent {
                            self.viewModel.saveNewCalendarEvent()
                        } else if self.viewModel.isCreatingMailDraft {
                            self.viewModel.saveNewMailDraft()
                        } else if self.viewModel.isCreatingNote {
                            self.viewModel.saveNewNote()
                        } else if self.viewModel.isCreatingReminder {
                            self.viewModel.saveNewReminder()
                        } else {
                            self.viewModel.submitScriptForm()
                        }
                        return nil
                    }
                    return event
                default:
                    return event
                }
            }

            switch Int(event.keyCode) {
            case kVK_Escape:
                if self.viewModel.isInSubView {
                    self.viewModel.navigateBack()
                } else if !self.viewModel.query.isEmpty {
                    self.viewModel.query = ""
                } else {
                    self.hideLauncher(restorePreviousApp: true)
                }
                return nil

            case kVK_DownArrow:
                if self.viewModel.isEmojiGridActive {
                    self.viewModel.moveGridSelection(rowDelta: 1)
                } else {
                    self.viewModel.moveSelection(delta: 1)
                }
                return nil

            case kVK_UpArrow:
                if self.viewModel.isEmojiGridActive {
                    self.viewModel.moveGridSelection(rowDelta: -1)
                } else {
                    self.viewModel.moveSelection(delta: -1)
                }
                return nil

            case kVK_RightArrow where self.viewModel.isEmojiGridActive
                && mods.intersection([.command, .option, .control, .shift]).isEmpty:
                self.viewModel.moveGridSelection(colDelta: 1)
                return nil

            case kVK_LeftArrow where self.viewModel.isEmojiGridActive
                && mods.intersection([.command, .option, .control, .shift]).isEmpty:
                self.viewModel.moveGridSelection(colDelta: -1)
                return nil

            case kVK_ANSI_N where mods == .control,
                 kVK_ANSI_J where mods == .control:
                if self.viewModel.isEmojiGridActive {
                    self.viewModel.moveGridSelection(rowDelta: 1)
                } else {
                    self.viewModel.moveSelection(delta: 1)
                }
                return nil

            case kVK_ANSI_P where mods == .control,
                 kVK_ANSI_K where mods == .control:
                if self.viewModel.isEmojiGridActive {
                    self.viewModel.moveGridSelection(rowDelta: -1)
                } else {
                    self.viewModel.moveSelection(delta: -1)
                }
                return nil

            case kVK_ANSI_L where mods == .control && self.viewModel.isEmojiGridActive:
                self.viewModel.moveGridSelection(colDelta: 1)
                return nil

            case kVK_ANSI_H where mods == .control && self.viewModel.isEmojiGridActive:
                self.viewModel.moveGridSelection(colDelta: -1)
                return nil

            case kVK_Return, kVK_ANSI_KeypadEnter:
                let copyOnly = mods.contains(.command)
                if self.viewModel.isShowingCronParser {
                    self.viewModel.copyCronExpression(copyOnly: copyOnly)
                    return nil
                }
                if self.viewModel.isShowingQRCodeGenerator {
                    if copyOnly {
                        self.viewModel.copyQRCodeImage()
                    } else {
                        self.viewModel.saveQRCodePNG()
                    }
                    return nil
                }
                self.viewModel.executeSelected(copyOnly: copyOnly)
                return nil

            case kVK_Delete where mods == .command:
                if self.viewModel.isShowingHashGenerator && self.viewModel.hashFileURL != nil {
                    self.viewModel.clearHashFile()
                    return nil
                }
                if self.viewModel.selectedResult?.isDeletable == true {
                    self.viewModel.deleteSelectedClipboardEntry()
                    return nil
                }
                return event

            case kVK_ANSI_O where mods == .command:
                if self.viewModel.isShowingHashGenerator {
                    self.viewModel.pickHashFile()
                    return nil
                }
                return event

            case kVK_ANSI_P where mods == .command:
                if self.viewModel.isShowingColorConverter {
                    self.viewModel.pickScreenColor()
                    return nil
                }
                return event

            case kVK_Tab where mods.isEmpty || mods == .shift:
                if self.viewModel.activeGeneratorSubcommand == .uuid {
                    self.viewModel.cycleUUIDVersion(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.isShowingCronParser {
                    self.viewModel.cycleCronTimeZoneMode(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.isShowingQRCodeGenerator {
                    self.viewModel.cycleQRCorrectionLevel(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.isBrowsingSystemProcesses {
                    self.viewModel.cycleProcessSortOrder(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .calendar && !self.viewModel.isCreatingCalendarEvent {
                    self.viewModel.cycleCalendarRange(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .safari && self.viewModel.activeSafariSubcommand == .history {
                    self.viewModel.cycleSafariHistoryRange(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .mail && !self.viewModel.isCreatingMailDraft {
                    self.viewModel.cycleMailFilter(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .maps && !self.viewModel.isShowingMapsDirections {
                    self.viewModel.cycleMapsViewMode(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .music && !self.viewModel.isMusicDrilledIn {
                    self.viewModel.cycleMusicFilter(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .podcasts && self.viewModel.activePodcastShow == nil {
                    self.viewModel.cyclePodcastsFilter(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .reminders && !self.viewModel.isCreatingReminder {
                    self.viewModel.cycleRemindersFilter(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeRootCommand == .notes && !self.viewModel.isCreatingNote {
                    self.viewModel.cycleNotesFolder(by: mods == .shift ? -1 : 1)
                    return nil
                }
                if self.viewModel.activeScriptSource != nil && self.viewModel.scriptFilters.count > 1 {
                    self.viewModel.cycleScriptFilter(by: mods == .shift ? -1 : 1)
                    return nil
                }
                return event

            case kVK_ANSI_N where mods == .command:
                if self.viewModel.activeRootCommand == .calendar && !self.viewModel.isCreatingCalendarEvent {
                    self.viewModel.beginCreateCalendarEvent()
                    return nil
                }
                if self.viewModel.activeRootCommand == .mail && !self.viewModel.isCreatingMailDraft {
                    self.viewModel.beginCreateMailDraft()
                    return nil
                }
                if self.viewModel.activeRootCommand == .notes && !self.viewModel.isCreatingNote {
                    self.viewModel.beginCreateNote()
                    return nil
                }
                if self.viewModel.activeRootCommand == .reminders && !self.viewModel.isCreatingReminder {
                    self.viewModel.beginCreateReminder()
                    return nil
                }
                if self.viewModel.activeScriptSource != nil
                    && self.viewModel.scriptForm != nil
                    && !self.viewModel.isShowingScriptForm {
                    self.viewModel.beginScriptForm()
                    return nil
                }
                return event

            case kVK_ANSI_D where mods == .command:
                if self.viewModel.activeRootCommand == .maps && !self.viewModel.isShowingMapsDirections {
                    self.viewModel.openDirectionsToSelectedPlace()
                    return nil
                }
                return event

            case kVK_ANSI_R where mods == .command:
                self.viewModel.regenerateValue()
                return nil

            case kVK_ANSI_S where mods == .command:
                if self.viewModel.activeRootCommand == .stocks && !self.viewModel.isShowingStockDetail {
                    self.viewModel.toggleSelectedStockWatchlist()
                    return nil
                }
                if self.viewModel.activeRootCommand == .weather && !self.viewModel.isShowingWeatherDetail {
                    self.viewModel.toggleSelectedWeatherSaved()
                    return nil
                }
                if self.viewModel.toggleSelectedFavoriteCommand() {
                    return nil
                }
                return event

            case kVK_ANSI_Y where mods == .command:
                if self.viewModel.isPreviewVisible || self.viewModel.canShowPreview {
                    self.viewModel.togglePreview()
                    return nil
                }
                return event

            case kVK_ANSI_Comma where mods == .command:
                self.hideLauncher()
                self.openSettings()
                return nil

            default:
                return event
            }
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    // MARK: - Settings Window

    private func openSettings(section: SettingsSection? = nil) {
        if let section {
            settingsRouter.selectedSection = section
        }
        if let window = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 740, height: 460),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "CmdBar Settings"
        window.toolbarStyle = .unified
        window.minSize = NSSize(width: 620, height: 400)
        window.center()
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: SettingsView(
                settings: settings,
                router: settingsRouter,
                apps: apps,
                files: files,
                scripts: scripts,
                clipboardStore: clipboardStore,
                updateCheckService: updateCheckService,
                calendarManager: calendarManager,
                contactsManager: contactsManager,
                mapsManager: mapsManager,
                remindersManager: remindersManager,
                translatorManager: translatorManager,
                dictationManager: dictationManager,
                stocksService: stocksService,
                weatherService: weatherService,
                aiManager: aiManager
            )
        )
        self.settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
