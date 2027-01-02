import AppKit
import Foundation
import Observation

nonisolated struct AIScrollRequest: Equatable {
    let id = UUID()
    let delta: CGFloat
}

nonisolated struct FooterShortcutHint: Identifiable, Equatable {
    let key: String
    let label: String
    var id: String { "\(key)-\(label)" }
}

@Observable
final class LauncherViewModel {
    var query: String = "" {
        didSet {
            if let subcommand = activeGeneratorSubcommand {
                if !subcommand.acceptsLength {
                    if !query.isEmpty {
                        query = ""
                    }
                    return
                }
                let digitsOnly = query.filter(\.isNumber)
                if digitsOnly != query {
                    query = digitsOnly
                    return
                }
            }

            if isSettingSystemVolume {
                let digitsOnly = String(query.filter(\.isNumber).prefix(3))
                if digitsOnly != query {
                    query = digitsOnly
                    return
                }
            }

            if query != oldValue {
                selectedIndex = 0
                if activeRootCommand == .mail && !isCreatingMailDraft {
                    scheduleMailSearch(query: query)
                } else if activeRootCommand == .maps && activeMapsViewMode == .places {
                    scheduleMapsPlacesSearch(query: query)
                } else if activeRootCommand == .podcasts && (activePodcastShow != nil || activePodcastsFilter == .episodes) {
                    schedulePodcastsSearch(query: query)
                } else if activeRootCommand == .safari && activeSafariSubcommand == .history {
                    scheduleSafariHistorySearch(query: query)
                }
                rebuildResults()
            }
        }
    }

    private(set) var activeRootCommand: RootCommand?
    private(set) var windowSwitcherOnly: Bool = false
    private(set) var activeGeneratorSubcommand: GeneratorSubcommand?
    private(set) var activeTransformSubcommand: TransformSubcommand?
    private(set) var isShowingTimestampConverter: Bool = false
    private(set) var isShowingCronParser: Bool = false
    var activeCronTimeZoneMode: CronTimeZoneMode = .local {
        didSet {
            guard activeCronTimeZoneMode != oldValue, isShowingCronParser else { return }
            recomputeCronResult()
        }
    }
    private(set) var cronResult: CronParseResult = CronParser.parse("")
    private(set) var isShowingRegexTester: Bool = false
    var regexTestText: String = "" {
        didSet {
            guard regexTestText != oldValue, isShowingRegexTester else { return }
            recomputeRegexResult()
        }
    }
    var regexFlags: RegexFlags = RegexFlags() {
        didSet {
            guard regexFlags != oldValue, isShowingRegexTester else { return }
            recomputeRegexResult()
        }
    }
    private(set) var regexResult: RegexTestResult = .empty
    private(set) var regexFocusToggleToken: Int = 0
    private(set) var isShowingColorConverter: Bool = false
    private(set) var colorOutput: ColorConversionOutput?
    private(set) var isShowingCaseConverter: Bool = false
    private(set) var isShowingHashGenerator: Bool = false
    var hashHMACKey: String = "" {
        didSet {
            guard hashHMACKey != oldValue, isShowingHashGenerator else { return }
            recomputeHashResult()
        }
    }
    var hashCompareText: String = "" {
        didSet {
            guard hashCompareText != oldValue, isShowingHashGenerator else { return }
            updateHashComparison()
        }
    }
    private(set) var hashFileURL: URL?
    private(set) var hashFileSizeBytes: Int64?
    private(set) var isComputingFileHash: Bool = false
    private(set) var hashErrorMessage: String?
    private(set) var hashResult: HashComputationResult = .empty
    private var hashFileTask: Task<Void, Never>?

    private(set) var isShowingQRCodeGenerator: Bool = false
    var activeQRCorrectionLevel: QRCorrectionLevel = .medium {
        didSet {
            guard activeQRCorrectionLevel != oldValue, isShowingQRCodeGenerator else { return }
            recomputeQRCode()
        }
    }
    private(set) var qrCodeOutput: QRCodeOutput?
    private(set) var qrCodePreviewImage: NSImage?
    private(set) var qrCodeErrorMessage: String?

    private(set) var isShowingStringInspector: Bool = false
    var stringInspectorInputText: String = "" {
        didSet {
            guard stringInspectorInputText != oldValue, isShowingStringInspector else { return }
            recomputeStringInspection()
        }
    }
    private(set) var stringInspectionResult: StringInspectionResult?
    var activeTransformDirection: TransformDirection = .encode {
        didSet {
            guard activeTransformDirection != oldValue, activeTransformSubcommand != nil else { return }
            recomputeTransformResult()
        }
    }
    var transformInputText: String = "" {
        didSet {
            guard transformInputText != oldValue, activeTransformSubcommand != nil else { return }
            recomputeTransformResult()
        }
    }
    private(set) var transformResult: TransformResult = .empty
    var activeUUIDVersion: UUIDVersion = .v4 {
        didSet {
            guard activeUUIDVersion != oldValue, activeGeneratorSubcommand == .uuid else { return }
            rebuildResults()
        }
    }
    var activeStringOptions: GeneratorOptions = GeneratorOptions() {
        didSet {
            guard activeStringOptions != oldValue, activeGeneratorSubcommand == .string else { return }
            rebuildResults()
        }
    }
    private(set) var activeSafariSubcommand: SafariSubcommand?
    var activeSafariHistoryRange: SafariHistoryRange = .allTime {
        didSet {
            guard activeSafariHistoryRange != oldValue,
                  activeRootCommand == .safari,
                  activeSafariSubcommand == .history
            else { return }
            selectedIndex = 0
            scheduleSafariHistorySearch(query: query, immediate: true)
        }
    }
    private(set) var activeSystemAudioDirection: AudioDirection?
    private(set) var isSettingSystemVolume: Bool = false
    private(set) var isBrowsingSystemSettings: Bool = false
    private(set) var isBrowsingBluetoothDevices: Bool = false
    private(set) var isShowingKeepAwake: Bool = false
    private(set) var isBrowsingSystemProcesses: Bool = false
    private(set) var isShowingExtractText: Bool = false
    var extractedText: String = ""
    private(set) var extractTextSourceLabel: String?
    private(set) var isExtractingText: Bool = false
    private(set) var extractTextErrorMessage: String?
    var activeProcessSortOrder: ProcessSortOrder = .memory {
        didSet {
            guard activeProcessSortOrder != oldValue, isBrowsingSystemProcesses else { return }
            selectedIndex = 0
            rebuildResults()
        }
    }
    private(set) var currentSystemVolumePercent: Int = 50
    private(set) var activeScriptSource: ScriptSource?
    private(set) var activeQuicklink: Quicklink?
    private(set) var isLoadingScript: Bool = false
    private(set) var uninstallingApp: AppItem?
    var uninstallItems: [AppUninstallItem] = []
    var uninstallSelectedIndex: Int = 0
    private(set) var isScanningUninstall: Bool = false
    private(set) var isUninstalling: Bool = false
    private var enteredGeneratorSubcommandFromRootSearch: Bool = false
    private var enteredTransformSubcommandFromRootSearch: Bool = false
    private var enteredTimestampConverterFromRootSearch: Bool = false
    private var enteredCronParserFromRootSearch: Bool = false
    private var enteredRegexTesterFromRootSearch: Bool = false
    private var enteredColorConverterFromRootSearch: Bool = false
    private var enteredCaseConverterFromRootSearch: Bool = false
    private var enteredHashGeneratorFromRootSearch: Bool = false
    private var enteredQRCodeGeneratorFromRootSearch: Bool = false
    private var enteredStringInspectorFromRootSearch: Bool = false
    private var enteredSystemAudioFromRootSearch: Bool = false
    private var enteredSystemVolumeFromRootSearch: Bool = false
    private var enteredSystemSettingsFromRootSearch: Bool = false
    private var enteredBluetoothDevicesFromRootSearch: Bool = false
    private var enteredKeepAwakeFromRootSearch: Bool = false
    private var enteredSystemProcessesFromRootSearch: Bool = false
    private var enteredExtractTextFromRootSearch: Bool = false
    private var enteredScriptSourceFromRootSearch: Bool = false
    private var enteredQuicklinkFromRootSearch: Bool = false
    private var enteredUninstallFromRootSearch: Bool = false

    private(set) var results: [SearchResult] = [] {
        didSet {
            refreshActiveFilePreviewIfNeeded()
        }
    }
    private(set) var activeGeneratorPreview: GeneratorPreview?
    private(set) var emptyStateMessage: String?
    private(set) var emptyStateActionTitle: String?
    private var emptyStateAction: (() -> Void)?
    var selectedIndex: Int = 0 {
        didSet {
            if selectedIndex != oldValue {
                refreshActiveFilePreviewIfNeeded()
            }
        }
    }
    var statusMessage: String?
    private(set) var isPreviewVisible: Bool = false
    private(set) var activeFilePreview: FilePreviewData?
    private(set) var isLoadingFilePreview: Bool = false
    private var filePreviewTask: Task<Void, Never>?
    private var activeFilePreviewTargetURL: URL?

    let settings: SettingsStore
    let apps: Apps
    let files: Files
    let scripts: Scripts
    let emojiCatalog: EmojiCatalog
    let clipboardStore: ClipboardStore
    let clipboardMonitor: ClipboardMonitor
    let updateCheckService: UpdateCheckService
    let currencyRateStore: CurrencyRateStore
    let timerManager: TimerManager
    let keepAwakeManager: KeepAwakeManager
    let calendarManager: CalendarManager
    let contactsManager: ContactsManager
    let mailManager: MailManager
    let mapsManager: MapsManager
    let musicManager: MusicManager
    let notesManager: NotesManager
    let podcastsManager: PodcastsManager
    let remindersManager: RemindersManager
    let translatorManager: TranslatorManager
    let dictationManager: DictationManager
    let stocksService: StocksService
    let weatherService: WeatherService
    let aiManager: AIManager
    let aiSpeechService: AISpeechService
    private var nextAIReplyFromDictation: Bool = false

    private(set) var activeAISubcommand: AISubcommand?
    private(set) var activeAIQuickAction: AIQuickAction?
    private var enteredAISubviewFromRootSearch: Bool = false
    private var enteredAIChatFromHistory: Bool = false
    private(set) var aiHistoryItems: [AIConversationSummary] = []
    private(set) var aiScrollRequest: AIScrollRequest?

    var isShowingAIChat: Bool {
        activeRootCommand == .ai && activeAISubcommand == .newChat && activeAIQuickAction == nil
    }

    var isShowingAIQuickAction: Bool {
        activeRootCommand == .ai && activeAIQuickAction != nil
    }

    private(set) var stockDetailSymbol: String?
    private(set) var stockDetailFallbackName: String?
    var stockDetailRange: StockChartRange = .oneDay
    private(set) var stockDetailChart: StockChartData?
    private(set) var isLoadingStockDetail: Bool = false
    private(set) var stockDetailError: String?
    private(set) var stockSearchMatches: [StockSearchMatch] = []
    private(set) var isSearchingStocks: Bool = false
    private(set) var stockSearchError: String?
    private var stockWatchlistTask: Task<Void, Never>?
    private var stockSearchTask: Task<Void, Never>?
    private var stockDetailTask: Task<Void, Never>?
    private var lastStockSearchQuery: String = ""

    private(set) var weatherCurrentLocation: WeatherSavedLocation?
    private(set) var isLoadingWeatherList: Bool = false
    private(set) var weatherDetailLocation: WeatherSavedLocation?
    private(set) var weatherDetailIsCurrentLocation: Bool = false
    private(set) var weatherDetailForecast: WeatherForecast?
    private(set) var isLoadingWeatherDetail: Bool = false
    private(set) var weatherDetailError: String?
    private(set) var weatherSearchMatches: [WeatherSavedLocation] = []
    private(set) var isSearchingWeather: Bool = false
    private(set) var weatherSearchError: String?
    private var weatherListTask: Task<Void, Never>?
    private var weatherSearchTask: Task<Void, Never>?
    private var weatherDetailTask: Task<Void, Never>?
    private var lastWeatherSearchQuery: String = ""

    var dictationActiveLanguage: DictationLanguage = DictationLanguage(identifier: "en-US")
    private(set) var isAIChatDictating: Bool = false
    private var aiChatDictationBasePrompt: String = ""
    private var dictationTask: Task<Void, Never>?
    private var dictationLanguageRefreshTask: Task<Void, Never>?
    private var isFinishingDictation: Bool = false

    var canUseAIChatDictation: Bool {
        isShowingAIChat && settings.isCommandEnabled(.dictation) && !aiManager.isStreaming
    }

    var translatorInputText: String = "" {
        didSet {
            guard translatorInputText != oldValue else { return }
            scheduleTranslation(debounce: true)
        }
    }
    var translatorSourceLanguage: TranslatorLanguage? = nil {
        didSet {
            guard translatorSourceLanguage != oldValue else { return }
            scheduleTranslation(debounce: false)
        }
    }
    var translatorTargetLanguage: TranslatorLanguage = .english {
        didSet {
            guard translatorTargetLanguage != oldValue else { return }
            scheduleTranslation(debounce: false)
        }
    }
    private(set) var translatorDetectedLanguage: TranslatorLanguage?
    private(set) var translatorEffectiveTarget: TranslatorLanguage?
    private(set) var translatorOutputText: String = ""
    private(set) var isTranslating: Bool = false
    private(set) var translatorErrorMessage: String?
    private(set) var translatorMissingPackPair: (source: TranslatorLanguage, target: TranslatorLanguage)?
    private var translationTask: Task<Void, Never>?
    private var translatorLanguageRefreshTask: Task<Void, Never>?
    private var suppressTranslationSchedule: Bool = false

    private(set) var calendarEvents: [CalendarEventItem] = []
    private(set) var calendarOptions: [CalendarOption] = []
    private(set) var isCreatingCalendarEvent: Bool = false
    var activeCalendarRange: CalendarRange = .next7Days {
        didSet {
            guard activeCalendarRange != oldValue, activeRootCommand == .calendar else { return }
            loadCalendarData()
            selectedIndex = 0
            rebuildResults()
        }
    }
    var newEventTitle: String = ""
    var newEventIsAllDay: Bool = false
    var newEventStartDate: Date = Date()
    var newEventEndDate: Date = Date().addingTimeInterval(3600)
    var newEventCalendarID: String = ""
    var newEventLocation: String = ""
    var newEventNotes: String = ""
    var newEventErrorMessage: String?

    private(set) var reminders: [ReminderItem] = []
    private(set) var reminderListOptions: [ReminderListOption] = []
    private(set) var isLoadingReminders: Bool = false
    private(set) var isCreatingReminder: Bool = false

    private(set) var notes: [NoteItem] = []
    private(set) var noteFolders: [NoteFolderOption] = []
    private(set) var isCreatingNote: Bool = false
    private(set) var mailMessages: [MailMessageItem] = []
    private(set) var mailAccounts: [MailSenderOption] = []
    private(set) var isLoadingMail: Bool = false
    private(set) var isCreatingMailDraft: Bool = false
    var activeMailFilter: MailFilter = .inbox {
        didSet {
            guard activeMailFilter != oldValue, activeRootCommand == .mail else { return }
            selectedIndex = 0
            loadMailData(query: query)
            rebuildResults()
        }
    }
    var newMailFrom: String = ""
    var newMailTo: String = ""
    var newMailSubject: String = ""
    var newMailBody: String = ""
    var newMailErrorMessage: String?
    private var mailSearchTask: Task<Void, Never>?
    var onMailChanged: (() -> Void)?
    var activeMusicFilter: MusicFilter = .playlists {
        didSet {
            guard activeMusicFilter != oldValue, activeRootCommand == .music else { return }
            activeMusicPlaylist = nil
            activeMusicAlbum = nil
            activeMusicArtist = nil
            selectedIndex = 0
            rebuildResults()
        }
    }
    private(set) var activeMusicPlaylist: MusicPlaylist?
    private(set) var activeMusicAlbum: MusicAlbum?
    private(set) var activeMusicArtist: MusicArtist?
    var isMusicDrilledIn: Bool {
        activeMusicPlaylist != nil || activeMusicAlbum != nil || activeMusicArtist != nil
    }
    var activePodcastsFilter: PodcastsFilter = .shows {
        didSet {
            guard activePodcastsFilter != oldValue, activeRootCommand == .podcasts else { return }
            activePodcastShow = nil
            podcastsManager.clearShowEpisodes()
            selectedIndex = 0
            if activePodcastsFilter == .shows {
                podcastsManager.refreshShows(force: false)
            } else {
                podcastsManager.refreshEpisodes(query: query, force: true)
            }
            rebuildResults()
        }
    }
    private(set) var activePodcastShow: PodcastShow?
    private(set) var activeContact: ContactItem?
    private var podcastsSearchTask: Task<Void, Never>?

    // Maps state
    enum MapsDirectionsField: Equatable {
        case origin
        case destination
    }

    var activeMapsViewMode: MapsViewMode = .places {
        didSet {
            guard activeMapsViewMode != oldValue, activeRootCommand == .maps else { return }
            mapsManager.clearAutocomplete()
            if activeMapsViewMode == .places {
                mapsDirectionsFromPlaces = false
                if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    scheduleMapsPlacesSearch(query: query)
                } else {
                    rebuildResults()
                }
            } else {
                mapsActiveDirectionsField = MapsManager.currentLocationAccessState() == .authorized || !mapsOriginText.isEmpty
                    ? .destination
                    : .origin
                rebuildResults()
            }
        }
    }
    var mapsTransportMode: MapsTransportMode = .driving
    var mapsOriginText: String = ""
    var mapsDestinationText: String = ""
    var mapsActiveDirectionsField: MapsDirectionsField = .destination
    var mapsSelectedSuggestionIndex: Int = 0
    var mapsSelectedRouteIndex: Int = 0
    private(set) var mapsDirectionsFromPlaces: Bool = false
    private var mapsPlacesSearchTask: Task<Void, Never>?
    private var mapsDirectionsTask: Task<Void, Never>?
    private var lastMapsDirectionsKey: String?

    var isShowingMapsPlaces: Bool {
        activeRootCommand == .maps && activeMapsViewMode == .places
    }

    var isShowingMapsDirections: Bool {
        activeRootCommand == .maps && activeMapsViewMode == .directions
    }

    var selectedMapPlace: MapPlace? {
        guard isShowingMapsPlaces, let selected = selectedResult else { return nil }
        if case .mapPlace(let place) = selected.kind {
            return place
        }
        return nil
    }

    var mapsSuggestions: [MapPlaceSuggestion] {
        mapsManager.suggestions
    }

    var mapsDirectionsResult: MapDirectionsResult? {
        mapsManager.directionsResult
    }

    var selectedMapsRoute: MapRouteOption? {
        guard let routes = mapsDirectionsResult?.routes, !routes.isEmpty else { return nil }
        let idx = min(max(0, mapsSelectedRouteIndex), routes.count - 1)
        return routes[idx]
    }
    var activeNotesFolderName: String? = nil {
        didSet {
            guard activeNotesFolderName != oldValue, activeRootCommand == .notes else { return }
            selectedIndex = 0
            rebuildResults()
        }
    }
    var newNoteTitle: String = ""
    var newNoteFolderName: String = ""
    var newNoteBody: String = ""
    var newNoteErrorMessage: String?
    var activeRemindersFilter: ReminderFilter = .all {
        didSet {
            guard activeRemindersFilter != oldValue, activeRootCommand == .reminders else { return }
            loadRemindersData()
            selectedIndex = 0
            rebuildResults()
        }
    }
    var newReminderTitle: String = ""
    var newReminderListID: String = ""
    var newReminderHasDueDate: Bool = false
    var newReminderDueDate: Date = Date()
    var newReminderHasDueTime: Bool = false
    var newReminderPriority: ReminderPriority = .none
    var newReminderNotes: String = ""
    var newReminderErrorMessage: String?
    private var remindersTask: Task<Void, Never>?

    private(set) var previousApp: NSRunningApplication?
    private var openWindows: [OpenWindowItem] = []
    private var menuBarItems: [MenuBarItem] = []
    private var menuBarAppName: String?
    private var menuBarAppIcon: NSImage?
    private var safariTabs: [SafariTab] = []
    private var safariBookmarks: [SafariBookmark] = []
    private var safariReadingList: [SafariReadingListItem] = []
    private var safariHistory: [SafariHistoryItem] = []
    private var safariHistorySearchTask: Task<Void, Never>?
    private var audioDevices: [AudioDevice] = []
    private var systemSettingsPanes: [SystemSettingsPane] = []
    private var bluetoothDevices: [BluetoothDeviceInfo] = []
    private var bluetoothPoweredOn: Bool = true
    private var bluetoothConnectingAddress: String?
    private var bluetoothToggleTask: Task<Void, Never>?
    private var systemProcesses: [SystemProcessItem] = []
    private var systemProcessIcons: [Int32: NSImage] = [:]
    private var processLoadTask: Task<Void, Never>?
    private var extractTextTask: Task<Void, Never>?
    private var scriptItems: [ScriptItem] = []
    private(set) var scriptFilters: [ScriptFilter] = []
    private(set) var scriptFilterMode: ScriptFilterMode = .client
    private(set) var scriptForm: ScriptForm?
    private(set) var isShowingScriptForm: Bool = false
    private(set) var isSubmittingScriptForm: Bool = false
    var scriptFormStringValues: [String: String] = [:]
    var scriptFormBoolValues: [String: Bool] = [:]
    var scriptFormDateValues: [String: Date] = [:]
    var scriptFormErrorMessage: String?
    private var scriptFormSubmitTask: Task<Void, Never>?
    private var isApplyingScriptResponse: Bool = false
    var activeScriptFilterID: String? = nil {
        didSet {
            guard activeScriptFilterID != oldValue,
                  activeScriptSource != nil,
                  !isApplyingScriptResponse else { return }
            selectedIndex = 0
            switch scriptFilterMode {
            case .client:
                rebuildResults()
            case .script:
                runActiveScript(refresh: false)
            }
        }
    }
    var activeScriptFilter: ScriptFilter? {
        guard let id = activeScriptFilterID else { return scriptFilters.first }
        return scriptFilters.first(where: { $0.id == id }) ?? scriptFilters.first
    }
    private var scriptRunTask: Task<Void, Never>?
    private var uninstallTask: Task<Void, Never>?
    private var fileSearchTask: Task<Void, Never>?
    private var fileSearchGeneration: UInt64 = 0

    var onDismiss: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onOpenTranslatorSettings: (() -> Void)?
    var onOpenDictationSettings: (() -> Void)?
    var onPickAIChatAttachments: (() -> Void)?
    var onPickHashFile: (() -> Void)?
    var onSaveQRCodePNG: ((Data) -> Void)?
    var onCaptureScreenForExtractText: (() -> Void)?
    var onPickImageForExtractText: (() -> Void)?

    init(
        settings: SettingsStore,
        apps: Apps,
        files: Files = Files(searchPaths: [], exclusions: [], scanOnInit: false),
        scripts: Scripts = Scripts(directoryPath: Scripts.defaultDirectoryPath, scanOnInit: false),
        emojiCatalog: EmojiCatalog = EmojiCatalog(),
        clipboardStore: ClipboardStore,
        clipboardMonitor: ClipboardMonitor,
        updateCheckService: UpdateCheckService = UpdateCheckService(),
        currencyRateStore: CurrencyRateStore = CurrencyRateStore(),
        timerManager: TimerManager = TimerManager(enableNotifications: false),
        keepAwakeManager: KeepAwakeManager = KeepAwakeManager(observeWorkspaceSleep: false),
        calendarManager: CalendarManager = CalendarManager(),
        contactsManager: ContactsManager = ContactsManager(),
        mailManager: MailManager = MailManager(),
        mapsManager: MapsManager? = nil,
        musicManager: MusicManager = MusicManager(),
        notesManager: NotesManager = NotesManager(),
        podcastsManager: PodcastsManager = PodcastsManager(),
        remindersManager: RemindersManager = RemindersManager(),
        translatorManager: TranslatorManager = TranslatorManager(),
        dictationManager: DictationManager = DictationManager(),
        stocksService: StocksService = StocksService(),
        weatherService: WeatherService = WeatherService(),
        aiManager: AIManager? = nil,
        aiSpeechService: AISpeechService = AISpeechService()
    ) {
        self.settings = settings
        self.apps = apps
        self.files = files
        self.scripts = scripts
        self.emojiCatalog = emojiCatalog
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        self.updateCheckService = updateCheckService
        self.currencyRateStore = currencyRateStore
        self.timerManager = timerManager
        self.keepAwakeManager = keepAwakeManager
        let resolvedMapsManager = mapsManager ?? MapsManager()
        self.calendarManager = calendarManager
        self.contactsManager = contactsManager
        self.mailManager = mailManager
        self.mapsManager = resolvedMapsManager
        self.musicManager = musicManager
        self.notesManager = notesManager
        self.podcastsManager = podcastsManager
        self.remindersManager = remindersManager
        self.translatorManager = translatorManager
        self.dictationManager = dictationManager
        self.stocksService = stocksService
        self.weatherService = weatherService
        self.aiManager = aiManager ?? AIManager(
            settings: settings,
            builtInTools: AIBuiltInToolRegistry(
                settings: settings,
                calendarManager: calendarManager,
                contactsManager: contactsManager,
                mailManager: mailManager,
                mapsManager: resolvedMapsManager,
                remindersManager: remindersManager,
                notesManager: notesManager,
                timerManager: timerManager,
                clipboardStore: clipboardStore,
                files: files,
                scripts: scripts,
                stocksService: stocksService,
                weatherService: weatherService
            )
        )
        self.aiSpeechService = aiSpeechService
        self.aiManager.onAssistantReplyCompleted = { [weak self] messageID, content in
            self?.handleCompletedAssistantReply(messageID: messageID, content: content)
        }
        self.activeCalendarRange = settings.calendarRange
        self.activeMailFilter = settings.mailFilter
        self.activeMapsViewMode = settings.mapsDefaultView
        self.mapsTransportMode = settings.mapsDefaultTransport
        self.activeMusicFilter = settings.musicFilter
        self.activePodcastsFilter = settings.podcastsFilter
        self.activeRemindersFilter = settings.remindersFilter
        self.translatorTargetLanguage = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        self.dictationActiveLanguage = DictationLanguage(identifier: settings.dictationDefaultLanguage)
        self.currencyRateStore.onRatesUpdated = { [weak self] in
            self?.rebuildResults()
        }
        self.stocksService.onQuotesUpdated = { [weak self] in
            guard let self, self.activeRootCommand == .stocks else { return }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
        self.mapsManager.onPlacesUpdated = { [weak self] in
            guard let self, self.isShowingMapsPlaces else { return }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
        self.musicManager.onUpdate = { [weak self] in
            guard let self, self.activeRootCommand == .music else { return }
            if let current = self.activeMusicPlaylist {
                self.activeMusicPlaylist = self.musicManager.playlists.first(where: { $0.id == current.id })
                if let updated = self.activeMusicPlaylist, !self.musicManager.isLoading {
                    self.musicManager.syncPlaylistOrderIfRunning(for: updated)
                }
            }
            if let current = self.activeMusicAlbum {
                self.activeMusicAlbum = self.musicManager.albums.first(where: { $0.id == current.id })
            }
            if let current = self.activeMusicArtist {
                self.activeMusicArtist = self.musicManager.artists.first(where: { $0.id == current.id })
            }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
        self.podcastsManager.onUpdate = { [weak self] in
            guard let self, self.activeRootCommand == .podcasts else { return }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
        self.contactsManager.onContactsChanged = { [weak self] in
            guard let self, self.activeRootCommand == .contacts else { return }
            if let current = self.activeContact {
                self.activeContact = self.contactsManager.contact(withIdentifier: current.id)
            }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
        rebuildResults()
    }

    var isInSubView: Bool {
        activeRootCommand != nil
            || activeGeneratorSubcommand != nil
            || activeTransformSubcommand != nil
            || isShowingTimestampConverter
            || isShowingCronParser
            || isShowingRegexTester
            || isShowingColorConverter
            || isShowingCaseConverter
            || isShowingHashGenerator
            || isShowingQRCodeGenerator
            || isShowingStringInspector
            || activeSafariSubcommand != nil
            || activeSystemAudioDirection != nil
            || isSettingSystemVolume
            || isBrowsingSystemSettings
            || isBrowsingBluetoothDevices
            || isShowingKeepAwake
            || isBrowsingSystemProcesses
            || isShowingExtractText
            || activeScriptSource != nil
            || activeQuicklink != nil
            || uninstallingApp != nil
            || isCreatingCalendarEvent
            || isCreatingMailDraft
            || isCreatingNote
            || isCreatingReminder
            || isShowingScriptForm
            || isShowingStockDetail
            || isShowingWeatherDetail
    }

    var isShowingStockDetail: Bool {
        stockDetailSymbol != nil
    }

    var isShowingWeatherDetail: Bool {
        weatherDetailLocation != nil
    }

    var isAppleStocksInstalled: Bool {
        StocksLinks.isAppleStocksInstalled
    }

    var isSearchInputDisabled: Bool {
        activeRootCommand == .translator
            || activeRootCommand == .dictation
            || isAIChatDictating
            || activeGeneratorSubcommand?.acceptsLength == false
            || activeTransformSubcommand != nil
            || isShowingStringInspector
            || isShowingExtractText
            || uninstallingApp != nil
            || isCreatingCalendarEvent
            || isCreatingMailDraft
            || isCreatingNote
            || isCreatingReminder
            || isShowingScriptForm
            || isShowingStockDetail
            || isShowingWeatherDetail
            || isShowingMapsDirections
    }

    var uninstallSelectedCount: Int {
        uninstallItems.filter(\.isSelected).count
    }

    var uninstallSelectedBytes: Int64 {
        uninstallItems.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }

    var breadcrumbTitle: String? {
        if let app = uninstallingApp {
            return "Uninstall: \(app.name)"
        }
        if isCreatingCalendarEvent {
            return "New Event"
        }
        if isCreatingMailDraft {
            return "New Email"
        }
        if isCreatingNote {
            return "New Note"
        }
        if isCreatingReminder {
            return "New Reminder"
        }
        if isShowingScriptForm {
            return scriptForm?.title ?? "New \(activeScriptSource?.title ?? "Item")"
        }
        if let action = activeAIQuickAction {
            return "AI: \(action.name)"
        }
        if let aiSub = activeAISubcommand {
            switch aiSub {
            case .newChat: return "AI: Chat"
            case .history: return "AI: History"
            }
        }
        if let symbol = stockDetailSymbol {
            return "Stocks: \(symbol)"
        }
        if let location = weatherDetailLocation {
            return "Weather: \(location.name)"
        }
        if let sub = activeGeneratorSubcommand {
            return sub.title
        }
        if let sub = activeTransformSubcommand {
            return sub.title
        }
        if isShowingTimestampConverter {
            return TimestampConverter.title
        }
        if isShowingCronParser {
            return CronParser.title
        }
        if isShowingRegexTester {
            return RegexTester.title
        }
        if isShowingColorConverter {
            return ColorConverter.title
        }
        if isShowingCaseConverter {
            return CaseConverter.title
        }
        if isShowingHashGenerator {
            return HashGenerator.title
        }
        if isShowingQRCodeGenerator {
            return QRCodeGenerator.title
        }
        if isShowingStringInspector {
            return StringInspector.title
        }
        if let safariSub = activeSafariSubcommand {
            return safariSub.title
        }
        if let audioDir = activeSystemAudioDirection {
            return audioDir == .output ? "System: Audio Output" : "System: Audio Input"
        }
        if isSettingSystemVolume {
            return "System: Set Volume"
        }
        if isBrowsingSystemSettings {
            return "System: Settings"
        }
        if isBrowsingBluetoothDevices {
            return "System: Bluetooth Devices"
        }
        if isShowingKeepAwake {
            return "System: Keep Awake"
        }
        if isBrowsingSystemProcesses {
            return "System: Processes"
        }
        if isShowingExtractText {
            return "System: Extract Text"
        }
        if let script = activeScriptSource {
            return script.displayTitle
        }
        if let link = activeQuicklink {
            return link.displayTitle
        }
        if activeRootCommand == .windows && windowSwitcherOnly {
            return "Window: Switch"
        }
        if activeRootCommand == .menuBar, let appName = menuBarAppName, !appName.isEmpty {
            return "Menu Bar: \(appName)"
        }
        if let playlist = activeMusicPlaylist {
            return "Music: \(playlist.name)"
        }
        if let album = activeMusicAlbum {
            return "Music: \(album.title)"
        }
        if let artist = activeMusicArtist {
            return "Music: \(artist.name)"
        }
        if let show = activePodcastShow {
            return "Podcasts: \(show.title)"
        }
        if let contact = activeContact {
            return "Contacts: \(contact.displayName)"
        }
        return activeRootCommand?.title
    }

    var selectedResult: SearchResult? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    var footerHints: [FooterShortcutHint] {
        var hints: [FooterShortcutHint] = []

        if uninstallingApp != nil {
            if !isScanningUninstall && !isUninstalling {
                if !uninstallItems.isEmpty {
                    hints.append(FooterShortcutHint(key: "↩", label: "Toggle"))
                }
                if uninstallSelectedCount > 0 {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Move to Trash"))
                }
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isShowingAIChat {
            if isAIChatDictating {
                hints.append(FooterShortcutHint(key: "↩", label: "Send"))
                hints.append(FooterShortcutHint(key: "⌘D", label: "Stop"))
                if dictationQuickSwitchOptions.count > 1 {
                    hints.append(FooterShortcutHint(key: "⇥", label: "Language"))
                }
                hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
                return hints
            }
            if !aiManager.isStreaming {
                hints.append(FooterShortcutHint(key: "↩", label: "Send"))
                hints.append(FooterShortcutHint(key: "⇧↩", label: "Newline"))
                hints.append(FooterShortcutHint(key: "⌘O", label: "Attach"))
                if settings.isCommandEnabled(.dictation) {
                    hints.append(FooterShortcutHint(key: "⌘D", label: "Dictate"))
                }
                if aiManager.lastAssistantReply != nil {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                    hints.append(FooterShortcutHint(
                        key: "⌘S",
                        label: aiSpeechService.isSpeaking ? "Stop" : "Speak"
                    ))
                }
            }
            if aiManager.availableModelOptions().count > 1 {
                hints.append(FooterShortcutHint(key: "⇥", label: "Model"))
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingAIQuickAction {
            if aiManager.quickActionNeedsInput {
                hints.append(FooterShortcutHint(key: "↩", label: "Run"))
            } else if aiManager.isQuickActionStreaming {
                hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
                return hints
            } else if !aiManager.quickActionResultText.isEmpty {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Replace" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingStockDetail {
            hints.append(FooterShortcutHint(key: "↩", label: "Yahoo Finance"))
            if isAppleStocksInstalled {
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Apple Stocks"))
            }
            hints.append(FooterShortcutHint(key: "⌘S", label: isStockDetailInWatchlist ? "Unwatch" : "Watch"))
            hints.append(FooterShortcutHint(key: "⇥", label: "Range"))
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingWeatherDetail {
            hints.append(FooterShortcutHint(key: "↩", label: "Open in Weather"))
            hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy Summary"))
            if !weatherDetailIsCurrentLocation {
                hints.append(FooterShortcutHint(key: "⌘S", label: isWeatherDetailSaved ? "Remove" : "Save"))
            }
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isCreatingCalendarEvent {
            hints.append(FooterShortcutHint(key: "⌘↩", label: "Create"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isCreatingMailDraft {
            hints.append(FooterShortcutHint(key: "⌘↩", label: "Open Draft"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isCreatingNote {
            hints.append(FooterShortcutHint(key: "⌘↩", label: "Create"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isCreatingReminder {
            hints.append(FooterShortcutHint(key: "⌘↩", label: "Create"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isShowingScriptForm {
            let label = isSubmittingScriptForm ? "Submitting…" : (scriptForm?.submitLabel ?? "Create")
            hints.append(FooterShortcutHint(key: "⌘↩", label: label))
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isShowingQRCodeGenerator {
            if qrCodeOutput != nil {
                hints.append(FooterShortcutHint(key: "↩", label: "Save PNG…"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
            }
            hints.append(FooterShortcutHint(key: "⇥", label: "Level"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingStringInspector {
            if stringInspectionResult != nil {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⇧↩", label: "Newline"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingExtractText {
            let hasText = !extractedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if hasText {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⌘P", label: "Capture"))
            hints.append(FooterShortcutHint(key: "⌘O", label: "Open"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if let sub = activeTransformSubcommand {
            if !transformResult.output.isEmpty {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            if sub.supportsDirection {
                hints.append(FooterShortcutHint(key: "⇥", label: "Mode"))
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingMapsDirections {
            if !mapsSuggestions.isEmpty {
                hints.append(FooterShortcutHint(key: "↩", label: "Select"))
                hints.append(FooterShortcutHint(key: "↑↓", label: "Navigate"))
                hints.append(FooterShortcutHint(key: "⎋", label: "Dismiss"))
                return hints
            }
            let currentKey = mapsDirectionsInputKey()
            if mapsDirectionsResult != nil && lastMapsDirectionsKey == currentKey {
                hints.append(FooterShortcutHint(key: "↩", label: "Open in Maps"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
            } else {
                hints.append(FooterShortcutHint(key: "↩", label: "Route"))
            }
            hints.append(FooterShortcutHint(key: "⇥", label: "Mode"))
            hints.append(FooterShortcutHint(key: "⌘S", label: "Swap"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if activeRootCommand == .translator {
            if !translatorOutputText.isEmpty {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⇥", label: "Language"))
            hints.append(FooterShortcutHint(key: "⌘S", label: "Swap"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if activeRootCommand == .dictation {
            hints.append(FooterShortcutHint(
                key: "↩",
                label: settings.autoPasteOnSelect ? "Paste" : "Copy"
            ))
            if settings.autoPasteOnSelect {
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
            }
            hints.append(FooterShortcutHint(key: "⌘R", label: "Restart"))
            if dictationQuickSwitchOptions.count > 1 {
                hints.append(FooterShortcutHint(key: "⇥", label: "Language"))
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Cancel"))
            return hints
        }

        if isShowingCronParser {
            if cronResult.isValid {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⇥", label: "Timezone"))
            if cronResult.isValid {
                hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            }
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if isShowingRegexTester {
            if !query.isEmpty && regexResult.errorMessage == nil {
                hints.append(FooterShortcutHint(
                    key: "↩",
                    label: settings.autoPasteOnSelect ? "Paste" : "Copy"
                ))
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            }
            hints.append(FooterShortcutHint(key: "⇥", label: "Switch Field"))
            hints.append(FooterShortcutHint(key: "⇧↩", label: "Newline"))
            hints.append(FooterShortcutHint(key: "⎋", label: "Back"))
            return hints
        }

        if let selected = selectedResult {
            switch selected.kind {
            case .rootCommand, .aiSubcommand, .generatorSubcommand, .transformSubcommand, .timestampConverterSubcommand, .cronParserSubcommand, .regexTesterSubcommand, .colorConverterSubcommand, .caseConverterSubcommand, .hashGeneratorSubcommand, .qrCodeGeneratorSubcommand, .stringInspectorSubcommand, .windowSwitcher, .safariSubcommand, .scriptSource, .quicklink:
                hints.append(FooterShortcutHint(key: "↩", label: "Select"))
            case .aiAskFallback:
                hints.append(FooterShortcutHint(key: "↩", label: "Ask AI"))
            case .aiQuickAction:
                hints.append(FooterShortcutHint(key: "↩", label: "Run"))
            case .aiHistoryItem:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Delete"))
            case .systemSubcommand(let sub):
                hints.append(FooterShortcutHint(key: "↩", label: sub.opensSubView ? "Select" : "Run"))
            case .systemSettingsPane:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
            case .audioDevice(let device, _):
                hints.append(FooterShortcutHint(key: "↩", label: device.isDefault ? "Active" : "Switch"))
            case .bluetoothDevice(let device):
                if bluetoothConnectingAddress == device.address {
                    hints.append(FooterShortcutHint(key: "↩", label: device.isConnected ? "Disconnecting…" : "Connecting…"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: device.isConnected ? "Disconnect" : "Connect"))
                }
            case .bluetoothTurnOn:
                hints.append(FooterShortcutHint(key: "↩", label: "Turn On"))
            case .startKeepAwake:
                hints.append(FooterShortcutHint(key: "↩", label: "Start"))
            case .activeKeepAwake:
                hints.append(FooterShortcutHint(key: "↩", label: "Stop"))
            case .systemProcess:
                hints.append(FooterShortcutHint(key: "↩", label: "Quit"))
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Force Quit"))
                hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
                hints.append(FooterShortcutHint(key: "⇥", label: "Sort"))
            case .setVolume:
                hints.append(FooterShortcutHint(key: "↩", label: "Set"))
            case .quicklinkResolution(let resolution):
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: resolution.isLocalFile ? "Reveal" : "Copy URL"))
            case .scriptItem(let item):
                if let action = item.action {
                    let primaryLabel: String
                    if action.type == .copy, action.label == nil, settings.autoPasteOnSelect {
                        primaryLabel = "Paste"
                    } else {
                        primaryLabel = action.displayLabel
                    }
                    hints.append(FooterShortcutHint(key: "↩", label: primaryLabel))
                }
                if let secondary = item.secondaryAction {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: secondary.displayLabel))
                } else if item.action?.type == .copy, settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                }
            case .app(let app):
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                if app.isUninstallable && selected.recentCommandID == nil && selected.favoriteCommandID == nil {
                    hints.append(FooterShortcutHint(key: "⌘⌫", label: "Uninstall"))
                }
            case .calendarEvent(let event):
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                if event.meetingURL != nil {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Join"))
                }
            case .contact:
                hints.append(FooterShortcutHint(key: "↩", label: "Details"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Open in Contacts"))
            case .contactField(let field):
                if field.kind == .openInContacts {
                    hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                } else {
                    if settings.autoPasteOnSelect {
                        hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    } else {
                        hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                    }
                    if let secondary = field.secondaryActionTitle {
                        hints.append(FooterShortcutHint(key: "⌘↩", label: secondary))
                    } else if settings.autoPasteOnSelect {
                        hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                    }
                }
            case .note:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
            case .mailMessage(let message):
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: message.isRead ? "Mark Unread" : "Mark Read"))
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Trash"))
            case .mapPlace:
                hints.append(FooterShortcutHint(key: "↩", label: "Open in Maps"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                hints.append(FooterShortcutHint(key: "⌘D", label: "Directions"))
            case .musicPlaylist, .musicAlbum, .musicArtist:
                hints.append(FooterShortcutHint(key: "↩", label: "Play"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Open"))
            case .musicTrack:
                hints.append(FooterShortcutHint(key: "↩", label: "Play"))
            case .podcastShow:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Episodes"))
            case .podcastEpisode:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
            case .reminder(let item):
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: item.isCompleted ? "Uncomplete" : "Complete"))
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Delete"))
            case .updateAvailable:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
            case .safariBookmark, .safariReadingListItem, .safariHistoryItem:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
            case .file:
                hints.append(FooterShortcutHint(key: "↩", label: "Open"))
                hints.append(FooterShortcutHint(key: "⌘↩", label: "Reveal"))
            case .windowAction:
                hints.append(FooterShortcutHint(key: "↩", label: "Apply"))
            case .openWindow, .safariTab:
                hints.append(FooterShortcutHint(key: "↩", label: "Focus"))
            case .menuBarItem:
                hints.append(FooterShortcutHint(key: "↩", label: "Run"))
            case .calculator, .unitConversion, .emoji:
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                }
            case .generatorValue:
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                }
                if activeGeneratorSubcommand == .uuid {
                    hints.append(FooterShortcutHint(key: "⇥", label: "Version"))
                }
                if activeGeneratorSubcommand?.supportsRegenerate == true {
                    hints.append(FooterShortcutHint(key: "⌘R", label: "Regenerate"))
                }
            case .timestampValue:
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                }
                hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            case .colorValue, .caseValue, .hashValue:
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                }
            case .clipboard:
                if settings.autoPasteOnSelect {
                    hints.append(FooterShortcutHint(key: "↩", label: "Paste"))
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy"))
                } else {
                    hints.append(FooterShortcutHint(key: "↩", label: "Copy"))
                }
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Delete"))
            case .startTimer:
                hints.append(FooterShortcutHint(key: "↩", label: "Start"))
            case .activeTimer(let timer):
                hints.append(FooterShortcutHint(key: "↩", label: timer.isPaused ? "Resume" : "Pause"))
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Cancel"))
            case .stockWatchlist:
                hints.append(FooterShortcutHint(key: "↩", label: "Details"))
                hints.append(FooterShortcutHint(key: "⌘S", label: "Unwatch"))
            case .stockSearchMatch:
                hints.append(FooterShortcutHint(key: "↩", label: "Details"))
                hints.append(FooterShortcutHint(key: "⌘S", label: "Watch"))
            case .weatherLocation(let location, let isCurrent, let forecast):
                hints.append(FooterShortcutHint(key: "↩", label: "Forecast"))
                if forecast != nil {
                    hints.append(FooterShortcutHint(key: "⌘↩", label: "Copy Summary"))
                }
                if !isCurrent {
                    let saved = isWeatherLocationSaved(location)
                    hints.append(FooterShortcutHint(key: "⌘S", label: saved ? "Remove" : "Save"))
                }
            case .weatherSearchMatch(let location):
                hints.append(FooterShortcutHint(key: "↩", label: "Forecast"))
                let saved = isWeatherLocationSaved(location)
                hints.append(FooterShortcutHint(key: "⌘S", label: saved ? "Remove" : "Save"))
            }

            if selected.recentCommandID != nil {
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Remove"))
            }
        }

        if activeScriptSource != nil {
            if scriptFilters.count > 1 {
                hints.append(FooterShortcutHint(key: "⇥", label: "Filter"))
            }
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            if scriptForm != nil {
                hints.append(FooterShortcutHint(key: "⌘N", label: "New"))
            }
        }

        if activeRootCommand == .stocks && !isShowingStockDetail {
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
        }

        if activeRootCommand == .weather && !isShowingWeatherDetail {
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
        }

        if activeRootCommand == .menuBar {
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
        }

        if activeRootCommand == .calendar && !isCreatingCalendarEvent {
            hints.append(FooterShortcutHint(key: "⇥", label: "Range"))
            if calendarManager.accessState == .authorized {
                hints.append(FooterShortcutHint(key: "⌘N", label: "New"))
            }
        }

        if activeRootCommand == .safari && activeSafariSubcommand == .history {
            hints.append(FooterShortcutHint(key: "⇥", label: "Range"))
        }

        if activeRootCommand == .mail && !isCreatingMailDraft {
            hints.append(FooterShortcutHint(key: "⇥", label: "Filter"))
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
            hints.append(FooterShortcutHint(key: "⌘N", label: "New"))
        }

        if isShowingMapsPlaces {
            hints.append(FooterShortcutHint(key: "⇥", label: "Mode"))
        }

        if activeRootCommand == .music {
            if !isMusicDrilledIn {
                hints.append(FooterShortcutHint(key: "⇥", label: "View"))
            }
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
        }

        if activeRootCommand == .podcasts {
            if activePodcastShow == nil {
                hints.append(FooterShortcutHint(key: "⇥", label: "View"))
            }
            hints.append(FooterShortcutHint(key: "⌘R", label: "Refresh"))
        }

        if activeRootCommand == .notes && !isCreatingNote {
            if !noteFolders.isEmpty {
                hints.append(FooterShortcutHint(key: "⇥", label: "Folder"))
            }
            hints.append(FooterShortcutHint(key: "⌘N", label: "New"))
        }

        if activeRootCommand == .reminders && !isCreatingReminder {
            hints.append(FooterShortcutHint(key: "⇥", label: "Filter"))
            if remindersManager.accessState == .authorized {
                hints.append(FooterShortcutHint(key: "⌘N", label: "New"))
            }
        }

        if isShowingColorConverter {
            hints.append(FooterShortcutHint(key: "⌘P", label: "Pick Color"))
        }

        if isShowingHashGenerator {
            hints.append(FooterShortcutHint(key: "⌘O", label: "File"))
            if hashFileURL != nil {
                hints.append(FooterShortcutHint(key: "⌘⌫", label: "Clear File"))
            }
        }

        hints.append(FooterShortcutHint(key: "⎋", label: isInSubView ? "Back" : "Close"))
        return hints
    }

    var searchPlaceholder: String {
        if uninstallingApp != nil {
            return "Review files to move to Trash"
        }
        if isCreatingCalendarEvent {
            return "Create a new calendar event"
        }
        if isCreatingMailDraft {
            return "Compose a new email draft"
        }
        if isCreatingNote {
            return "Create a new note"
        }
        if isCreatingReminder {
            return "Create a new reminder"
        }
        if isShowingScriptForm {
            return scriptForm?.title ?? "New \(activeScriptSource?.title ?? "Item")"
        }
        if isShowingAIChat {
            if isAIChatDictating {
                return "Speak into your microphone…"
            }
            return aiManager.stagedAttachments.isEmpty
                ? "Ask anything…"
                : "Ask about attached files…"
        }
        if isShowingAIQuickAction {
            return aiManager.quickActionNeedsInput
                ? "Type or paste text to process…"
                : (activeAIQuickAction?.name ?? "Quick Action")
        }
        if let aiSub = activeAISubcommand {
            switch aiSub {
            case .newChat: return "Ask anything…"
            case .history: return "Search AI history…"
            }
        }
        if let symbol = stockDetailSymbol {
            return stockDetailChart?.quote.displayName ?? stockDetailFallbackName ?? symbol
        }
        if let sub = activeGeneratorSubcommand {
            switch sub {
            case .uuid: return activeUUIDVersion.title
            case .lorem: return "Word count (1–650)…"
            default: return "Length (1–256)…"
            }
        }
        if let sub = activeTransformSubcommand {
            return sub.searchPlaceholder
        }
        if isShowingTimestampConverter {
            return TimestampConverter.searchPlaceholder
        }
        if isShowingCronParser {
            return CronParser.searchPlaceholder
        }
        if isShowingRegexTester {
            return RegexTester.searchPlaceholder
        }
        if isShowingColorConverter {
            return ColorConverter.searchPlaceholder
        }
        if isShowingCaseConverter {
            return CaseConverter.searchPlaceholder
        }
        if isShowingHashGenerator {
            return hashFileURL != nil ? "Hashing file (⌘⌫ to clear)…" : HashGenerator.searchPlaceholder
        }
        if isShowingQRCodeGenerator {
            return QRCodeGenerator.searchPlaceholder
        }
        if isShowingStringInspector {
            return StringInspector.searchPlaceholder
        }
        if let safariSub = activeSafariSubcommand {
            return safariSub.searchPlaceholder
        }
        if let audioDir = activeSystemAudioDirection {
            return audioDir == .output ? "Search audio outputs…" : "Search audio inputs…"
        }
        if isSettingSystemVolume {
            return "Volume (0–100)…"
        }
        if isBrowsingSystemSettings {
            return "Search System Settings…"
        }
        if isBrowsingBluetoothDevices {
            return "Search Bluetooth devices…"
        }
        if isShowingKeepAwake {
            return "Duration (e.g. 30m, 1h 30m)…"
        }
        if isBrowsingSystemProcesses {
            return "Search processes…"
        }
        if isShowingExtractText {
            return "Capture screen or open image…"
        }
        if let script = activeScriptSource {
            return script.searchPlaceholder
        }
        if activeRootCommand == .windows && windowSwitcherOnly {
            return "Search open windows…"
        }
        if let link = activeQuicklink {
            let param = link.placeholderName ?? "query"
            return "Enter \(param)…"
        }
        if activeRootCommand == .music {
            if isMusicDrilledIn { return "Search songs…" }
            switch activeMusicFilter {
            case .playlists: return "Search playlists…"
            case .songs: return "Search songs…"
            case .albums: return "Search albums…"
            case .artists: return "Search artists…"
            }
        }
        if activeRootCommand == .podcasts {
            if activePodcastShow != nil { return "Search episodes…" }
            switch activePodcastsFilter {
            case .shows: return "Search shows…"
            case .episodes: return "Search episodes…"
            }
        }
        if activeRootCommand == .contacts, activeContact != nil {
            return "Search fields…"
        }
        return activeRootCommand?.searchPlaceholder ?? "Search…"
    }

    func triggerEmptyStateAction() {
        emptyStateAction?()
    }

    func prepareForShow(
        previousApp: NSRunningApplication?,
        initialRootCommand: RootCommand? = nil,
        windowSwitcherOnly: Bool = false,
        initialSafariSubcommand: SafariSubcommand? = nil,
        initialSystemAudioDirection: AudioDirection? = nil,
        initialSettingSystemVolume: Bool = false,
        initialBrowsingSystemSettings: Bool = false,
        initialBrowsingBluetoothDevices: Bool = false,
        initialShowingKeepAwake: Bool = false,
        initialBrowsingSystemProcesses: Bool = false,
        initialShowingExtractText: Bool = false,
        initialScriptSourceID: String? = nil,
        initialQuicklinkID: UUID? = nil,
        initialAISubcommand: AISubcommand? = nil,
        initialAIQuickActionID: UUID? = nil,
        capturedQuickActionText: String? = nil
    ) {
        cancelActiveScriptRun()
        closePreview()
        clearUninstallState()
        clearTransformState()
        clearStocksState()
        clearWeatherState()
        aiManager.resetQuickActionState()
        let effectiveRoot: RootCommand? = {
            guard let initialRootCommand,
                  initialRootCommand != .settings,
                  settings.isCommandEnabled(initialRootCommand)
            else { return nil }
            return initialRootCommand
        }()
        self.previousApp = previousApp
        self.activeRootCommand = effectiveRoot
        self.activeAISubcommand = nil
        self.activeAIQuickAction = nil
        self.enteredAISubviewFromRootSearch = false
        self.enteredAIChatFromHistory = false
        self.windowSwitcherOnly = (effectiveRoot == .windows) && windowSwitcherOnly
        self.activeGeneratorSubcommand = nil
        self.isShowingTimestampConverter = false
        self.enteredTimestampConverterFromRootSearch = false
        self.isShowingCronParser = false
        self.enteredCronParserFromRootSearch = false
        self.cronResult = CronParser.parse("")
        self.isShowingRegexTester = false
        self.enteredRegexTesterFromRootSearch = false
        self.regexTestText = ""
        self.regexFlags = RegexFlags()
        self.regexResult = .empty
        self.isShowingColorConverter = false
        self.enteredColorConverterFromRootSearch = false
        self.colorOutput = nil
        self.isShowingCaseConverter = false
        self.enteredCaseConverterFromRootSearch = false
        self.clearHashGeneratorState()
        self.clearQRCodeGeneratorState()
        self.clearStringInspectorState()
        self.activeSafariSubcommand = (effectiveRoot == .safari) ? initialSafariSubcommand : nil
        self.activeSafariHistoryRange = .allTime
        self.activeSystemAudioDirection = (effectiveRoot == .system) ? initialSystemAudioDirection : nil
        self.activeScriptSource = nil
        self.activeQuicklink = nil
        self.scriptItems = []
        self.scriptFilters = []
        self.scriptFilterMode = .client
        self.scriptForm = nil
        self.scriptFormSubmitTask?.cancel()
        self.scriptFormSubmitTask = nil
        self.isShowingScriptForm = false
        self.isSubmittingScriptForm = false
        self.scriptFormErrorMessage = nil
        self.isApplyingScriptResponse = true
        self.activeScriptFilterID = nil
        self.isApplyingScriptResponse = false
        self.isLoadingScript = false
        self.isCreatingCalendarEvent = false
        self.newEventErrorMessage = nil
        self.isCreatingMailDraft = false
        self.newMailErrorMessage = nil
        self.mailSearchTask?.cancel()
        self.mailSearchTask = nil
        self.safariHistorySearchTask?.cancel()
        self.safariHistorySearchTask = nil
        self.activeMusicPlaylist = nil
        self.activeMusicAlbum = nil
        self.activeMusicArtist = nil
        self.activePodcastShow = nil
        self.activeContact = nil
        self.podcastsSearchTask?.cancel()
        self.podcastsSearchTask = nil
        self.podcastsManager.clearShowEpisodes()
        self.isCreatingNote = false
        self.newNoteErrorMessage = nil
        self.isCreatingReminder = false
        self.newReminderErrorMessage = nil
        self.remindersTask?.cancel()
        self.remindersTask = nil
        self.enteredGeneratorSubcommandFromRootSearch = false
        self.enteredSystemAudioFromRootSearch = false
        self.enteredSystemVolumeFromRootSearch = false
        self.enteredSystemSettingsFromRootSearch = false
        self.enteredBluetoothDevicesFromRootSearch = false
        self.enteredKeepAwakeFromRootSearch = false
        self.enteredSystemProcessesFromRootSearch = false
        self.enteredExtractTextFromRootSearch = false
        self.bluetoothToggleTask?.cancel()
        self.bluetoothToggleTask = nil
        self.bluetoothConnectingAddress = nil
        self.processLoadTask?.cancel()
        self.processLoadTask = nil
        self.extractTextTask?.cancel()
        self.extractTextTask = nil
        self.isSettingSystemVolume = (effectiveRoot == .system) && initialSettingSystemVolume
        if self.isSettingSystemVolume {
            self.currentSystemVolumePercent = SystemCommands.currentOutputVolumePercent() ?? 50
        }
        self.isBrowsingSystemSettings = (effectiveRoot == .system) && initialBrowsingSystemSettings
        if self.isBrowsingSystemSettings {
            self.systemSettingsPanes = SystemCommands.systemSettingsPanes()
        } else {
            self.systemSettingsPanes = []
        }
        self.isBrowsingBluetoothDevices = (effectiveRoot == .system) && initialBrowsingBluetoothDevices
        if self.isBrowsingBluetoothDevices {
            self.loadBluetoothDevices()
        } else {
            self.bluetoothDevices = []
            self.bluetoothPoweredOn = true
        }
        self.isShowingKeepAwake = (effectiveRoot == .system) && initialShowingKeepAwake
        self.isBrowsingSystemProcesses = (effectiveRoot == .system) && initialBrowsingSystemProcesses
        self.activeProcessSortOrder = .memory
        if self.isBrowsingSystemProcesses {
            self.loadSystemProcessesSync()
        } else {
            self.systemProcesses = []
            self.systemProcessIcons = [:]
        }
        self.isShowingExtractText = (effectiveRoot == .system) && initialShowingExtractText
        self.extractedText = ""
        self.extractTextSourceLabel = nil
        self.isExtractingText = false
        self.extractTextErrorMessage = nil
        self.enteredScriptSourceFromRootSearch = false
        self.enteredQuicklinkFromRootSearch = false
        self.activeGeneratorPreview = nil
        self.emptyStateMessage = nil
        self.emptyStateActionTitle = nil
        self.emptyStateAction = nil
        self.query = ""
        self.selectedIndex = 0
        self.statusMessage = nil
        self.openWindows = Windows.listOpenWindows()
        self.menuBarItems = []
        self.menuBarAppName = nil
        self.menuBarAppIcon = nil
        self.clipboardStore.pruneExpired(retentionDays: settings.clipboardRetentionDays)
        self.clipboardStore.reloadEntries()

        if settings.isCommandEnabled(.ai),
           let actionID = initialAIQuickActionID,
           let action = settings.aiQuickActions.first(where: { $0.id == actionID }) {
            enterAIQuickAction(action, fromRootSearch: true, preCapturedText: capturedQuickActionText)
            return
        }

        if settings.isCommandEnabled(.ai), let aiSub = initialAISubcommand {
            enterAISubcommand(aiSub, fromRootSearch: true)
            return
        }

        if settings.isCommandEnabled(.scripts),
           let scriptID = initialScriptSourceID,
           let source = scripts.sources.first(where: { $0.id == scriptID }) {
            enterScriptSource(source, fromRootSearch: true)
            return
        }

        if settings.isCommandEnabled(.quicklinks),
           let quicklinkID = initialQuicklinkID,
           let link = settings.quicklinks.first(where: { $0.id == quicklinkID && $0.isParameterized }) {
            enterQuicklink(link, fromRootSearch: true)
            return
        }

        if let audioDir = self.activeSystemAudioDirection {
            self.audioDevices = SystemCommands.audioDevices(direction: audioDir)
        } else {
            self.audioDevices = []
        }

        if let safariSub = self.activeSafariSubcommand {
            loadSafariData(for: safariSub)
        } else if self.activeRootCommand == .calendar {
            activeCalendarRange = settings.calendarRange
            loadCalendarData()
        } else if self.activeRootCommand == .contacts {
            loadContactsData()
        } else if self.activeRootCommand == .mail {
            activeMailFilter = settings.mailFilter
            loadMailData(query: "")
        } else if self.activeRootCommand == .maps {
            enterMaps()
        } else if self.activeRootCommand == .menuBar {
            loadMenuBarData()
        } else if self.activeRootCommand == .music {
            activeMusicFilter = settings.musicFilter
            musicManager.refresh(force: false)
        } else if self.activeRootCommand == .notes {
            activeNotesFolderName = nil
            loadNotesData()
        } else if self.activeRootCommand == .podcasts {
            activePodcastsFilter = settings.podcastsFilter
            if activePodcastsFilter == .shows {
                podcastsManager.refreshShows(force: false)
            } else {
                podcastsManager.refreshEpisodes(query: "", force: true)
            }
        } else if self.activeRootCommand == .reminders {
            activeRemindersFilter = settings.remindersFilter
            loadRemindersData()
        } else if self.activeRootCommand == .files {
            files.refreshIfStale()
        } else if self.activeRootCommand == .scripts {
            scripts.refresh()
        } else if self.activeRootCommand == .stocks {
            loadStocksWatchlist(force: false)
        } else if self.activeRootCommand == .weather {
            loadWeatherLocations(force: false)
        } else if self.activeRootCommand == .translator {
            enterTranslator()
        } else if self.activeRootCommand == .dictation {
            enterDictation()
        }
        rebuildResults()
    }

    func enterRootCommand(_ command: RootCommand) {
        if command == .settings {
            onDismiss?()
            onOpenSettings?()
            return
        }
        guard settings.isCommandEnabled(command) else { return }

        cancelActiveScriptRun()
        closePreview()
        clearUninstallState()
        clearTransformState()
        clearStocksState()
        clearWeatherState()
        activeRootCommand = command
        windowSwitcherOnly = false
        activeGeneratorSubcommand = nil
        isShowingTimestampConverter = false
        enteredTimestampConverterFromRootSearch = false
        isShowingCronParser = false
        enteredCronParserFromRootSearch = false
        cronResult = CronParser.parse("")
        isShowingRegexTester = false
        enteredRegexTesterFromRootSearch = false
        regexTestText = ""
        regexFlags = RegexFlags()
        regexResult = .empty
        isShowingColorConverter = false
        enteredColorConverterFromRootSearch = false
        colorOutput = nil
        isShowingCaseConverter = false
        enteredCaseConverterFromRootSearch = false
        clearHashGeneratorState()
        clearQRCodeGeneratorState()
        clearStringInspectorState()
        activeSafariSubcommand = nil
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        isBrowsingBluetoothDevices = false
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemSettingsPanes = []
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        activeScriptSource = nil
        activeQuicklink = nil
        activeMusicPlaylist = nil
        activeMusicAlbum = nil
        activeMusicArtist = nil
        activePodcastShow = nil
        activeContact = nil
        podcastsSearchTask?.cancel()
        podcastsSearchTask = nil
        podcastsManager.clearShowEpisodes()
        scriptItems = []
        scriptFilters = []
        scriptFilterMode = .client
        scriptForm = nil
        scriptFormSubmitTask?.cancel()
        scriptFormSubmitTask = nil
        isShowingScriptForm = false
        isSubmittingScriptForm = false
        scriptFormErrorMessage = nil
        isApplyingScriptResponse = true
        activeScriptFilterID = nil
        isApplyingScriptResponse = false
        isLoadingScript = false
        enteredGeneratorSubcommandFromRootSearch = false
        enteredSystemAudioFromRootSearch = false
        enteredScriptSourceFromRootSearch = false
        enteredQuicklinkFromRootSearch = false
        activeGeneratorPreview = nil
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil
        statusMessage = nil

        if command == .windows {
            openWindows = Windows.listOpenWindows()
        } else if command == .clipboard {
            clipboardStore.pruneExpired(retentionDays: settings.clipboardRetentionDays)
            clipboardStore.reloadEntries()
        } else if command == .calendar {
            activeCalendarRange = settings.calendarRange
            loadCalendarData()
        } else if command == .contacts {
            loadContactsData()
        } else if command == .mail {
            activeMailFilter = settings.mailFilter
            loadMailData(query: "")
        } else if command == .maps {
            enterMaps()
        } else if command == .menuBar {
            loadMenuBarData()
        } else if command == .music {
            activeMusicFilter = settings.musicFilter
            musicManager.refresh(force: false)
        } else if command == .notes {
            activeNotesFolderName = nil
            loadNotesData()
        } else if command == .podcasts {
            activePodcastsFilter = settings.podcastsFilter
            if activePodcastsFilter == .shows {
                podcastsManager.refreshShows(force: false)
            } else {
                podcastsManager.refreshEpisodes(query: "", force: true)
            }
        } else if command == .reminders {
            activeRemindersFilter = settings.remindersFilter
            loadRemindersData()
        } else if command == .files {
            files.refreshIfStale()
        } else if command == .scripts {
            scripts.refresh()
        } else if command == .stocks {
            loadStocksWatchlist(force: false)
        } else if command == .weather {
            loadWeatherLocations(force: false)
        } else if command == .translator {
            enterTranslator()
        } else if command == .dictation {
            enterDictation()
        }

        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func enterGeneratorSubcommand(_ subcommand: GeneratorSubcommand) {
        enteredGeneratorSubcommandFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        if subcommand == .string {
            activeStringOptions = settings.generatorOptions
        }
        activeGeneratorSubcommand = subcommand
        statusMessage = nil
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func enterTransformSubcommand(_ subcommand: TransformSubcommand) {
        enteredTransformSubcommandFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeTransformSubcommand = subcommand
        activeTransformDirection = .encode
        statusMessage = nil
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            transformInputText = selected
        } else {
            transformInputText = ""
        }
        recomputeTransformResult()
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func enterTimestampConverter() {
        enteredTimestampConverterFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingCaseConverter = false
        isShowingTimestampConverter = true
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            let trimmed = selected.trimmingCharacters(in: .whitespacesAndNewlines)
            if TimestampConverter.parse(trimmed) != nil {
                prefill = trimmed
            }
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func enterCronParser() {
        enteredCronParserFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = true
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            let trimmed = selected.trimmingCharacters(in: .whitespacesAndNewlines)
            if CronParser.isValidExpression(trimmed) {
                prefill = trimmed
            }
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func selectCronPreset(_ preset: CronPreset) {
        query = preset.expression
    }

    func cycleCronTimeZoneMode(by delta: Int) {
        guard isShowingCronParser else { return }
        let all = CronTimeZoneMode.allCases
        let currentIndex = all.firstIndex(of: activeCronTimeZoneMode) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeCronTimeZoneMode = all[nextIndex]
    }

    func copyCronExpression(copyOnly: Bool) {
        guard isShowingCronParser, cronResult.isValid else { return }
        let value = cronResult.expression
        clipboardMonitor.copyToPasteboard(value, trackInHistory: true)
        clipboardStore.addText(
            value,
            sourceApp: "CmdBar",
            retentionDays: settings.clipboardRetentionDays
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    private func recomputeCronResult() {
        cronResult = CronParser.parse(query, timeZone: activeCronTimeZoneMode.timeZone)
    }

    func enterRegexTester() {
        enteredRegexTesterFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = true
        regexFlags = RegexFlags()
        statusMessage = nil

        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            regexTestText = selected
        } else {
            regexTestText = ""
        }

        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func toggleRegexFocus() {
        guard isShowingRegexTester else { return }
        regexFocusToggleToken &+= 1
    }

    func copyRegexPattern(copyOnly: Bool) {
        guard isShowingRegexTester, !query.isEmpty, regexResult.errorMessage == nil else { return }
        let value = query
        clipboardMonitor.copyToPasteboard(value, trackInHistory: true)
        clipboardStore.addText(
            value,
            sourceApp: "CmdBar",
            retentionDays: settings.clipboardRetentionDays
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    private func recomputeRegexResult() {
        regexResult = RegexTester.evaluate(pattern: query, text: regexTestText, flags: regexFlags)
    }

    func enterColorConverter() {
        enteredColorConverterFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = false
        isShowingColorConverter = true
        isShowingCaseConverter = false
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            let trimmed = selected.trimmingCharacters(in: .whitespacesAndNewlines)
            if ColorConverter.parse(trimmed) != nil {
                prefill = trimmed
            }
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func enterCaseConverter() {
        enteredCaseConverterFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = false
        isShowingColorConverter = false
        colorOutput = nil
        clearHashGeneratorState()
        clearQRCodeGeneratorState()
        clearStringInspectorState()
        isShowingCaseConverter = true
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp),
           let sanitized = CaseConverter.sanitizedAutoFill(selected)
        {
            prefill = sanitized
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func enterHashGenerator() {
        enteredHashGeneratorFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = false
        isShowingColorConverter = false
        colorOutput = nil
        isShowingCaseConverter = false
        clearQRCodeGeneratorState()
        clearStringInspectorState()
        hashFileTask?.cancel()
        hashFileTask = nil
        hashFileURL = nil
        hashFileSizeBytes = nil
        isComputingFileHash = false
        hashErrorMessage = nil
        hashHMACKey = ""
        hashCompareText = ""
        hashResult = .empty
        isShowingHashGenerator = true
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp),
           let sanitized = HashGenerator.sanitizedAutoFill(selected)
        {
            prefill = sanitized
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func pickHashFile() {
        guard isShowingHashGenerator else { return }
        onPickHashFile?()
    }

    func setHashFile(url: URL) {
        guard isShowingHashGenerator else { return }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            hashErrorMessage = "Select a regular file to hash"
            return
        }

        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value

        hashFileURL = url
        hashFileSizeBytes = size
        hashErrorMessage = nil
        if !query.isEmpty {
            query = ""
        }
        recomputeHashResult()
    }

    func clearHashFile() {
        guard isShowingHashGenerator else { return }
        hashFileTask?.cancel()
        hashFileTask = nil
        hashFileURL = nil
        hashFileSizeBytes = nil
        isComputingFileHash = false
        hashErrorMessage = nil
        recomputeHashResult()
    }

    func recomputeHashResult() {
        guard isShowingHashGenerator else { return }
        hashFileTask?.cancel()
        hashFileTask = nil

        if let fileURL = hashFileURL {
            isComputingFileHash = true
            hashErrorMessage = nil
            let hmacKey = hashHMACKey
            let compareText = hashCompareText
            hashFileTask = Task { [weak self] in
                let computed: Result<HashComputationResult, Error> = await Task.detached(priority: .userInitiated) {
                    Result {
                        try HashGenerator.computeFile(at: fileURL, hmacKey: hmacKey, compareHash: compareText)
                    }
                }.value

                guard !Task.isCancelled, let self, self.isShowingHashGenerator, self.hashFileURL == fileURL else {
                    return
                }
                self.isComputingFileHash = false
                switch computed {
                case .success(let result):
                    self.hashErrorMessage = nil
                    self.hashResult = result
                    self.applyHashResultsToList()
                case .failure(let error):
                    self.hashResult = .empty
                    self.hashErrorMessage = error.localizedDescription
                    self.applyHashResultsToList()
                }
            }
            return
        }

        isComputingFileHash = false
        hashErrorMessage = nil
        hashResult = HashGenerator.compute(
            text: query,
            hmacKey: hashHMACKey,
            compareHash: hashCompareText
        )
        applyHashResultsToList()
    }

    private func updateHashComparison() {
        guard isShowingHashGenerator else { return }
        if !hashResult.items.isEmpty {
            hashResult = HashGenerator.applyComparison(to: hashResult, compareHash: hashCompareText)
            applyHashResultsToList()
        }
    }

    private func applyHashResultsToList() {
        results = hashResult.items.enumerated().map { idx, item in
            SearchResult(
                id: item.id,
                title: item.value,
                subtitle: item.label,
                category: .developerTools,
                symbolName: item.isMatch ? "checkmark.circle.fill" : HashGenerator.symbolName,
                badge: item.isMatch ? "Match" : "",
                appIcon: nil,
                kind: .hashValue(item),
                score: 10_000 - idx
            )
        }
        if let error = hashErrorMessage {
            emptyStateMessage = error
        } else if isComputingFileHash {
            emptyStateMessage = "Computing file hashes…"
        } else if hashResult.items.isEmpty {
            emptyStateMessage = "Enter text or press ⌘O to hash a file"
        } else {
            emptyStateMessage = nil
        }
        emptyStateActionTitle = nil
        if selectedIndex >= results.count {
            selectedIndex = max(0, results.count - 1)
        }
    }

    private func clearHashGeneratorState() {
        hashFileTask?.cancel()
        hashFileTask = nil
        isShowingHashGenerator = false
        enteredHashGeneratorFromRootSearch = false
        hashHMACKey = ""
        hashCompareText = ""
        hashFileURL = nil
        hashFileSizeBytes = nil
        isComputingFileHash = false
        hashErrorMessage = nil
        hashResult = .empty
    }

    func enterQRCodeGenerator() {
        enteredQRCodeGeneratorFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = false
        isShowingColorConverter = false
        colorOutput = nil
        isShowingCaseConverter = false
        clearHashGeneratorState()
        clearStringInspectorState()
        activeQRCorrectionLevel = .medium
        qrCodeOutput = nil
        qrCodePreviewImage = nil
        qrCodeErrorMessage = nil
        isShowingQRCodeGenerator = true
        statusMessage = nil

        var prefill = ""
        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp),
           let sanitized = QRCodeGenerator.sanitizedAutoFill(selected)
        {
            prefill = sanitized
        }

        if query == prefill {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = prefill
            selectedIndex = 0
        }
    }

    func cycleQRCorrectionLevel(by delta: Int) {
        guard isShowingQRCodeGenerator else { return }
        let all = QRCorrectionLevel.allCases
        let currentIndex = all.firstIndex(of: activeQRCorrectionLevel) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeQRCorrectionLevel = all[nextIndex]
    }

    func saveQRCodePNG() {
        guard isShowingQRCodeGenerator, let pngData = qrCodeOutput?.pngData else { return }
        onSaveQRCodePNG?(pngData)
    }

    func copyQRCodeImage() {
        guard isShowingQRCodeGenerator, let pngData = qrCodeOutput?.pngData else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(pngData, forType: .png)
        if let image = NSImage(data: pngData) {
            pasteboard.writeObjects([image])
        }
        let target = previousApp
        onDismiss?()
        target?.activate(options: [])
    }

    func recomputeQRCode() {
        guard isShowingQRCodeGenerator else { return }
        let input = query
        guard !input.isEmpty else {
            qrCodeOutput = nil
            qrCodePreviewImage = nil
            qrCodeErrorMessage = nil
            return
        }

        switch QRCodeGenerator.generate(text: input, correctionLevel: activeQRCorrectionLevel) {
        case .success(let output):
            qrCodeOutput = output
            qrCodePreviewImage = NSImage(data: output.pngData)
            qrCodeErrorMessage = nil
        case .failure(let error):
            qrCodeOutput = nil
            qrCodePreviewImage = nil
            qrCodeErrorMessage = error.message
        }
    }

    private func clearQRCodeGeneratorState() {
        isShowingQRCodeGenerator = false
        enteredQRCodeGeneratorFromRootSearch = false
        activeQRCorrectionLevel = .medium
        qrCodeOutput = nil
        qrCodePreviewImage = nil
        qrCodeErrorMessage = nil
    }

    func enterStringInspector() {
        enteredStringInspectorFromRootSearch = (activeRootCommand == nil)
        activeRootCommand = .developerTools
        activeGeneratorSubcommand = nil
        clearTransformState()
        isShowingTimestampConverter = false
        isShowingCronParser = false
        isShowingRegexTester = false
        isShowingColorConverter = false
        colorOutput = nil
        isShowingCaseConverter = false
        clearHashGeneratorState()
        clearQRCodeGeneratorState()
        isShowingStringInspector = true
        statusMessage = nil

        if settings.developerToolsAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            stringInspectorInputText = selected
        } else {
            stringInspectorInputText = ""
        }
        recomputeStringInspection()

        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func copyStringInspectionSummary(copyOnly: Bool) {
        guard let summary = stringInspectionResult?.formattedSummary, !summary.isEmpty else { return }
        clipboardMonitor.copyToPasteboard(
            summary,
            trackInHistory: settings.isCommandEnabled(.clipboard)
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    func copyStringInspectionMetric(_ metric: StringInspectionMetric) {
        clipboardMonitor.copyToPasteboard(
            metric.value,
            trackInHistory: settings.isCommandEnabled(.clipboard)
        )
        statusMessage = "Copied \(metric.label): \(metric.value)"
    }

    private func recomputeStringInspection() {
        guard isShowingStringInspector else {
            stringInspectionResult = nil
            return
        }
        stringInspectionResult = StringInspector.inspect(stringInspectorInputText)
    }

    private func clearStringInspectorState() {
        isShowingStringInspector = false
        enteredStringInspectorFromRootSearch = false
        stringInspectorInputText = ""
        stringInspectionResult = nil
    }

    func pickScreenColor() {
        guard isShowingColorConverter else { return }
        let sampler = NSColorSampler()
        sampler.show { [weak self] selectedColor in
            guard let self, let selectedColor,
                  let srgb = selectedColor.usingColorSpace(.sRGB)
            else { return }
            let parsed = ParsedColor(
                red: Double(srgb.redComponent),
                green: Double(srgb.greenComponent),
                blue: Double(srgb.blueComponent),
                alpha: Double(srgb.alphaComponent)
            )
            self.query = parsed.hexString
        }
    }

    func cycleTransformDirection(by delta: Int) {
        guard let sub = activeTransformSubcommand, sub.supportsDirection else { return }
        let all = TransformDirection.allCases
        let currentIndex = all.firstIndex(of: activeTransformDirection) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeTransformDirection = all[nextIndex]
    }

    func copyTransformOutput(copyOnly: Bool) {
        let output = transformResult.output
        guard !output.isEmpty else { return }

        clipboardMonitor.copyToPasteboard(
            output,
            trackInHistory: settings.isCommandEnabled(.clipboard)
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    private func recomputeTransformResult() {
        guard let sub = activeTransformSubcommand else {
            transformResult = .empty
            return
        }
        transformResult = Transform.run(sub, input: transformInputText, direction: activeTransformDirection)
    }

    private func clearTransformState() {
        activeTransformSubcommand = nil
        enteredTransformSubcommandFromRootSearch = false
        activeTransformDirection = .encode
        transformInputText = ""
        transformResult = .empty
    }

    func enterWindowSwitcher() {
        activeRootCommand = .windows
        windowSwitcherOnly = true
        activeGeneratorSubcommand = nil
        enteredGeneratorSubcommandFromRootSearch = false
        activeGeneratorPreview = nil
        statusMessage = nil
        openWindows = Windows.listOpenWindows()
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func enterSafariSubcommand(_ subcommand: SafariSubcommand) {
        activeRootCommand = .safari
        activeSafariSubcommand = subcommand
        windowSwitcherOnly = false
        activeGeneratorSubcommand = nil
        enteredGeneratorSubcommandFromRootSearch = false
        activeGeneratorPreview = nil
        statusMessage = nil
        loadSafariData(for: subcommand)
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    private func loadMenuBarData() {
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil
        menuBarItems = []
        menuBarAppName = nil
        menuBarAppIcon = nil

        switch MenuBar.listMenuItems(for: previousApp) {
        case .success(let items, let appName, let appIcon):
            menuBarItems = items
            menuBarAppName = appName
            menuBarAppIcon = appIcon
        case .permissionDenied:
            emptyStateMessage = "Accessibility permission is required to read menu bar items."
            emptyStateActionTitle = "Open Accessibility Settings"
            emptyStateAction = {
                Windows.requestAccessibilityPermission()
                Windows.openAccessibilitySettings()
            }
        case .noTargetApp:
            emptyStateMessage = "No active application found. Focus an app before opening Menu Bar."
        case .noMenuItems(let appName):
            menuBarAppName = appName
            emptyStateMessage = "No menu bar items available for \(appName)"
        }
    }

    private func loadSafariData(for subcommand: SafariSubcommand) {
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil
        safariHistorySearchTask?.cancel()
        safariHistorySearchTask = nil

        switch subcommand {
        case .tabs:
            switch Safari.listOpenTabs() {
            case .success(let tabs):
                safariTabs = tabs
                if tabs.isEmpty {
                    emptyStateMessage = "No open Safari tabs found"
                }
            case .safariNotRunning:
                safariTabs = []
                emptyStateMessage = "Safari is not currently running"
            case .permissionDenied:
                safariTabs = []
                emptyStateMessage = "Automation permission is required to read Safari tabs."
                emptyStateActionTitle = "Open Automation Settings"
                emptyStateAction = { Safari.openAutomationSettings() }
            case .failure(let msg):
                safariTabs = []
                emptyStateMessage = msg
            }

        case .bookmarks:
            switch Safari.listBookmarks() {
            case .success(let bookmarks):
                safariBookmarks = bookmarks
                if bookmarks.isEmpty {
                    emptyStateMessage = "No Safari bookmarks found"
                }
            case .safariNotRunning:
                safariBookmarks = []
            case .permissionDenied:
                safariBookmarks = []
                emptyStateMessage = "Full Disk Access is required to read Safari bookmarks."
                emptyStateActionTitle = "Open Full Disk Access Settings"
                emptyStateAction = { Safari.openFullDiskAccessSettings() }
            case .failure(let msg):
                safariBookmarks = []
                emptyStateMessage = msg
            }

        case .readingList:
            switch Safari.listReadingList() {
            case .success(let items):
                safariReadingList = items
                if items.isEmpty {
                    emptyStateMessage = "No Safari Reading List items found"
                }
            case .safariNotRunning:
                safariReadingList = []
            case .permissionDenied:
                safariReadingList = []
                emptyStateMessage = "Full Disk Access is required to read Safari Reading List."
                emptyStateActionTitle = "Open Full Disk Access Settings"
                emptyStateAction = { Safari.openFullDiskAccessSettings() }
            case .failure(let msg):
                safariReadingList = []
                emptyStateMessage = msg
            }

        case .history:
            safariHistory = []
            activeSafariHistoryRange = .allTime
            scheduleSafariHistorySearch(query: query, immediate: true)
        }
    }

    func cycleSafariHistoryRange(by delta: Int) {
        guard activeRootCommand == .safari && activeSafariSubcommand == .history else { return }
        let all = SafariHistoryRange.allCases
        let currentIndex = all.firstIndex(of: activeSafariHistoryRange) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeSafariHistoryRange = all[nextIndex]
    }

    private func scheduleSafariHistorySearch(query searchText: String, immediate: Bool = false) {
        safariHistorySearchTask?.cancel()
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let range = activeSafariHistoryRange
        safariHistorySearchTask = Task { [weak self] in
            if !immediate && !trimmed.isEmpty {
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            guard !Task.isCancelled else { return }
            let result = await Task.detached(priority: .userInitiated) {
                Safari.searchHistory(query: trimmed, range: range, limit: 200)
            }.value
            guard !Task.isCancelled, let self else { return }
            self.applySafariHistoryLoadResult(result, forQuery: trimmed, range: range)
        }
    }

    private func applySafariHistoryLoadResult(
        _ result: SafariLoadResult<SafariHistoryItem>,
        forQuery searchedQuery: String,
        range: SafariHistoryRange
    ) {
        guard activeRootCommand == .safari && activeSafariSubcommand == .history else { return }
        switch result {
        case .success(let items):
            safariHistory = items
            if items.isEmpty && searchedQuery.isEmpty {
                emptyStateMessage = range == .allTime
                    ? "No Safari history found"
                    : "No Safari history for \(range.title.lowercased())"
            } else {
                emptyStateMessage = nil
            }
            emptyStateActionTitle = nil
            emptyStateAction = nil

        case .permissionDenied:
            safariHistory = []
            emptyStateMessage = "Full Disk Access is required to read Safari history."
            emptyStateActionTitle = "Open Full Disk Access Settings"
            emptyStateAction = { Safari.openFullDiskAccessSettings() }

        case .failure(let msg):
            safariHistory = []
            emptyStateMessage = msg
            emptyStateActionTitle = nil
            emptyStateAction = nil

        case .safariNotRunning:
            safariHistory = []
        }

        rebuildResults()
    }

    func enterScriptSource(_ source: ScriptSource, fromRootSearch: Bool? = nil) {
        enteredScriptSourceFromRootSearch = fromRootSearch ?? (activeRootCommand == nil)
        activeRootCommand = .scripts
        scriptFilters = []
        scriptFilterMode = .client
        scriptForm = nil
        scriptFormSubmitTask?.cancel()
        scriptFormSubmitTask = nil
        isShowingScriptForm = false
        isSubmittingScriptForm = false
        scriptFormErrorMessage = nil
        isApplyingScriptResponse = true
        activeScriptFilterID = nil
        isApplyingScriptResponse = false
        activeScriptSource = source
        windowSwitcherOnly = false
        activeGeneratorSubcommand = nil
        activeSafariSubcommand = nil
        enteredGeneratorSubcommandFromRootSearch = false
        activeGeneratorPreview = nil
        statusMessage = nil

        if query.isEmpty {
            selectedIndex = 0
        } else {
            query = ""
            selectedIndex = 0
        }
        runActiveScript(refresh: false)
    }

    func cycleScriptFilter(by delta: Int) {
        guard activeScriptSource != nil, !isShowingScriptForm, scriptFilters.count > 1 else { return }
        let currentIndex = scriptFilters.firstIndex(where: { $0.id == activeScriptFilterID }) ?? 0
        let nextIndex = (currentIndex + delta + scriptFilters.count) % scriptFilters.count
        activeScriptFilterID = scriptFilters[nextIndex].id
    }

    func beginScriptForm() {
        guard activeScriptSource != nil, let form = scriptForm, !isShowingScriptForm else { return }
        closePreview()
        scriptFormSubmitTask?.cancel()
        scriptFormSubmitTask = nil
        isSubmittingScriptForm = false
        scriptFormErrorMessage = nil

        var strings: [String: String] = [:]
        var bools: [String: Bool] = [:]
        var dates: [String: Date] = [:]
        let isoParser = ISO8601DateFormatter()
        isoParser.formatOptions = [.withInternetDateTime]
        let isoFractionalParser = ISO8601DateFormatter()
        isoFractionalParser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        for field in form.fields {
            switch field.type {
            case .text, .textarea:
                if case .string(let val) = field.defaultValue {
                    strings[field.id] = val
                } else {
                    strings[field.id] = ""
                }
            case .select:
                if case .string(let val) = field.defaultValue,
                   field.options.contains(where: { $0.id == val }) {
                    strings[field.id] = val
                } else {
                    strings[field.id] = field.options.first?.id ?? ""
                }
            case .toggle:
                if case .bool(let val) = field.defaultValue {
                    bools[field.id] = val
                } else {
                    bools[field.id] = false
                }
            case .datetime:
                if case .string(let val) = field.defaultValue,
                   let parsed = isoFractionalParser.date(from: val) ?? isoParser.date(from: val) {
                    dates[field.id] = parsed
                } else {
                    dates[field.id] = Date()
                }
            }
        }

        scriptFormStringValues = strings
        scriptFormBoolValues = bools
        scriptFormDateValues = dates
        isShowingScriptForm = true
    }

    func cancelScriptForm() {
        scriptFormSubmitTask?.cancel()
        scriptFormSubmitTask = nil
        isShowingScriptForm = false
        isSubmittingScriptForm = false
        scriptFormErrorMessage = nil
    }

    func submitScriptForm() {
        guard isShowingScriptForm,
              !isSubmittingScriptForm,
              let form = scriptForm,
              let source = activeScriptSource else { return }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime]
        isoFormatter.timeZone = TimeZone.current

        var payloadDict: [String: Any] = [:]
        for field in form.fields {
            switch field.type {
            case .text, .textarea, .select:
                payloadDict[field.id] = scriptFormStringValues[field.id] ?? ""
            case .toggle:
                payloadDict[field.id] = scriptFormBoolValues[field.id] ?? false
            case .datetime:
                let date = scriptFormDateValues[field.id] ?? Date()
                payloadDict[field.id] = isoFormatter.string(from: date)
            }
        }

        let payloadData: Data
        do {
            payloadData = try JSONSerialization.data(withJSONObject: payloadDict, options: [.sortedKeys])
        } catch {
            scriptFormErrorMessage = "Failed to encode form data: \(error.localizedDescription)"
            return
        }

        isSubmittingScriptForm = true
        scriptFormErrorMessage = nil
        let sourceID = source.id

        scriptFormSubmitTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.scripts.submitForm(command: form.command, payload: payloadData)
            guard !Task.isCancelled, self.activeScriptSource?.id == sourceID, self.isShowingScriptForm else { return }

            self.isSubmittingScriptForm = false
            switch result {
            case .success:
                self.isShowingScriptForm = false
                self.scriptFormErrorMessage = nil
                self.runActiveScript(refresh: false)
            case .failure(let message):
                self.scriptFormErrorMessage = message
            }
        }
    }

    func refreshActiveScript() {
        guard activeScriptSource != nil else { return }
        runActiveScript(refresh: true)
    }

    func cancelActiveScriptRun() {
        scriptRunTask?.cancel()
        scriptRunTask = nil
        isLoadingScript = false
    }

    func beginUninstall(_ app: AppItem) {
        guard app.isUninstallable else { return }
        cancelActiveScriptRun()
        uninstallTask?.cancel()
        enteredUninstallFromRootSearch = (activeRootCommand == nil)
        uninstallingApp = app
        uninstallItems = []
        uninstallSelectedIndex = 0
        isScanningUninstall = true
        isUninstalling = false
        statusMessage = nil
        if !query.isEmpty {
            query = ""
        }

        let targetID = app.id
        uninstallTask = Task { [weak self] in
            guard let self else { return }
            let found = await self.apps.scanUninstallItems(for: app)
            guard !Task.isCancelled, self.uninstallingApp?.id == targetID else { return }
            self.uninstallItems = found
            self.isScanningUninstall = false
        }
    }

    func toggleUninstallItem(id: String) {
        guard !isUninstalling,
              let idx = uninstallItems.firstIndex(where: { $0.id == id })
        else { return }
        uninstallItems[idx].isSelected.toggle()
    }

    func confirmUninstall() {
        guard let app = uninstallingApp,
              !isScanningUninstall,
              !isUninstalling,
              uninstallSelectedCount > 0
        else { return }

        isUninstalling = true
        statusMessage = "Moving \(app.name) to Trash…"
        let itemsToTrash = uninstallItems

        uninstallTask?.cancel()
        uninstallTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.apps.moveToTrash(app: app, items: itemsToTrash)
            guard !Task.isCancelled else { return }

            switch result {
            case .success(let count):
                let wasFromRoot = self.enteredUninstallFromRootSearch
                self.clearUninstallState()
                self.activeRootCommand = wasFromRoot ? nil : .apps
                self.query = ""
                self.selectedIndex = 0
                self.statusMessage = "Moved \(count) item\(count == 1 ? "" : "s") to Trash"
                self.rebuildResults()

            case .failure(let error):
                self.isUninstalling = false
                self.statusMessage = error.localizedDescription
            }
        }
    }

    func clearUninstallState() {
        uninstallTask?.cancel()
        uninstallTask = nil
        uninstallingApp = nil
        uninstallItems = []
        uninstallSelectedIndex = 0
        isScanningUninstall = false
        isUninstalling = false
        enteredUninstallFromRootSearch = false
    }

    private func runActiveScript(refresh: Bool) {
        guard let source = activeScriptSource else { return }
        scriptRunTask?.cancel()
        isLoadingScript = true
        scriptItems = []
        emptyStateMessage = "Loading \(source.title)…"
        emptyStateActionTitle = nil
        emptyStateAction = nil
        results = []
        selectedIndex = 0

        let sourceID = source.id
        let requestedFilter = activeScriptFilterID
        scriptRunTask = Task { [weak self] in
            guard let self else { return }
            let runResult = await self.scripts.run(source, refresh: refresh, filter: requestedFilter)
            guard !Task.isCancelled, self.activeScriptSource?.id == sourceID else { return }

            self.isLoadingScript = false
            switch runResult {
            case .success(let response):
                self.scriptItems = response.items
                self.scriptFilters = response.filters
                self.scriptFilterMode = response.filterMode
                self.scriptForm = response.form
                let nextFilterID: String?
                if let current = self.activeScriptFilterID,
                   response.filters.contains(where: { $0.id == current }) {
                    nextFilterID = current
                } else if let selected = response.selectedFilter,
                          response.filters.contains(where: { $0.id == selected }) {
                    nextFilterID = selected
                } else {
                    nextFilterID = response.filters.first?.id
                }
                self.isApplyingScriptResponse = true
                self.activeScriptFilterID = nextFilterID
                self.isApplyingScriptResponse = false

                if response.items.isEmpty {
                    self.emptyStateMessage = "No items returned by \(source.title)"
                    self.emptyStateActionTitle = "Refresh"
                    self.emptyStateAction = { [weak self] in
                        self?.refreshActiveScript()
                    }
                } else {
                    self.emptyStateMessage = nil
                    self.emptyStateActionTitle = nil
                    self.emptyStateAction = nil
                }
                self.rebuildResults()

            case .failure(let message):
                self.scriptItems = []
                self.emptyStateMessage = message
                self.emptyStateActionTitle = "Retry"
                self.emptyStateAction = { [weak self] in
                    self?.refreshActiveScript()
                }
                self.rebuildResults()
            }
        }
    }

    func enterSystemAudio(_ direction: AudioDirection, fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredSystemAudioFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = direction
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        isBrowsingBluetoothDevices = false
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemSettingsPanes = []
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        audioDevices = SystemCommands.audioDevices(direction: direction)
        query = ""
        selectedIndex = 0
        statusMessage = nil
        rebuildResults()
    }

    func enterSystemSetVolume(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredSystemVolumeFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = true
        isBrowsingSystemSettings = false
        isBrowsingBluetoothDevices = false
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemSettingsPanes = []
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        currentSystemVolumePercent = SystemCommands.currentOutputVolumePercent() ?? 50
        query = ""
        selectedIndex = 0
        statusMessage = nil
        rebuildResults()
    }

    func enterSystemSettings(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredSystemSettingsFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = true
        isBrowsingBluetoothDevices = false
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemSettingsPanes = SystemCommands.systemSettingsPanes()
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        query = ""
        selectedIndex = 0
        statusMessage = nil
        rebuildResults()
    }

    func enterSystemBluetoothDevices(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredBluetoothDevicesFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        systemSettingsPanes = []
        isBrowsingBluetoothDevices = true
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        query = ""
        selectedIndex = 0
        statusMessage = nil
        loadBluetoothDevices()
        rebuildResults()
    }

    func enterSystemKeepAwake(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredKeepAwakeFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        systemSettingsPanes = []
        isBrowsingBluetoothDevices = false
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        isBrowsingSystemProcesses = false
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        isShowingKeepAwake = true
        query = ""
        selectedIndex = 0
        statusMessage = nil
        rebuildResults()
    }

    func enterSystemProcesses(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredSystemProcessesFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        systemSettingsPanes = []
        isBrowsingBluetoothDevices = false
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        isShowingKeepAwake = false
        clearExtractTextState()
        isBrowsingSystemProcesses = true
        activeProcessSortOrder = .memory
        processLoadTask?.cancel()
        processLoadTask = nil
        query = ""
        selectedIndex = 0
        statusMessage = nil
        loadSystemProcessesSync()
        rebuildResults()
    }

    func enterSystemExtractText(fromRootSearch: Bool = false) {
        cancelActiveScriptRun()
        clearUninstallState()
        enteredExtractTextFromRootSearch = fromRootSearch
        activeRootCommand = .system
        activeSystemAudioDirection = nil
        audioDevices = []
        isSettingSystemVolume = false
        isBrowsingSystemSettings = false
        systemSettingsPanes = []
        isBrowsingBluetoothDevices = false
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        isShowingKeepAwake = false
        isBrowsingSystemProcesses = false
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        extractTextTask?.cancel()
        extractTextTask = nil
        isShowingExtractText = true
        extractedText = ""
        extractTextSourceLabel = nil
        isExtractingText = false
        extractTextErrorMessage = nil
        query = ""
        selectedIndex = 0
        statusMessage = nil
        rebuildResults()
    }

    func captureScreenForExtractText() {
        guard isShowingExtractText, !isExtractingText else { return }
        onCaptureScreenForExtractText?()
    }

    func pickImageForExtractText() {
        guard isShowingExtractText, !isExtractingText else { return }
        onPickImageForExtractText?()
    }

    func extractText(
        fromImageURL url: URL,
        sourceLabel: String? = nil,
        deleteAfterExtraction: Bool = false
    ) {
        guard isShowingExtractText else {
            if deleteAfterExtraction {
                try? FileManager.default.removeItem(at: url)
            }
            return
        }

        let label = sourceLabel ?? url.lastPathComponent
        extractTextSourceLabel = label
        isExtractingText = true
        extractTextErrorMessage = nil
        statusMessage = nil

        extractTextTask?.cancel()
        extractTextTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                defer {
                    if deleteAfterExtraction {
                        try? FileManager.default.removeItem(at: url)
                    }
                }
                return SystemCommands.extractText(fromImageURL: url)
            }.value

            guard !Task.isCancelled, let self, self.isShowingExtractText else { return }
            self.isExtractingText = false
            switch result {
            case .success(let text):
                self.extractedText = text
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.extractTextErrorMessage = "No text found in image."
                } else {
                    self.extractTextErrorMessage = nil
                }
            case .failure(let error):
                self.extractedText = ""
                self.extractTextErrorMessage = error.localizedDescription
            }
        }
    }

    func extractText(fromNSImage image: NSImage, sourceLabel: String = "Dropped Image") {
        guard isShowingExtractText,
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else {
            extractTextErrorMessage = "Could not read dropped image."
            return
        }

        extractTextSourceLabel = sourceLabel
        isExtractingText = true
        extractTextErrorMessage = nil
        statusMessage = nil

        extractTextTask?.cancel()
        extractTextTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                SystemCommands.extractText(from: cgImage)
            }.value

            guard !Task.isCancelled, let self, self.isShowingExtractText else { return }
            self.isExtractingText = false
            switch result {
            case .success(let text):
                self.extractedText = text
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.extractTextErrorMessage = "No text found in image."
                } else {
                    self.extractTextErrorMessage = nil
                }
            case .failure(let error):
                self.extractedText = ""
                self.extractTextErrorMessage = error.localizedDescription
            }
        }
    }

    func copyExtractedText(copyOnly: Bool) {
        let trimmed = extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isShowingExtractText, !trimmed.isEmpty else { return }
        clipboardMonitor.copyToPasteboard(
            extractedText,
            trackInHistory: settings.isCommandEnabled(.clipboard)
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    private func clearExtractTextState() {
        isShowingExtractText = false
        enteredExtractTextFromRootSearch = false
        extractedText = ""
        extractTextSourceLabel = nil
        isExtractingText = false
        extractTextErrorMessage = nil
        extractTextTask?.cancel()
        extractTextTask = nil
    }

    func cycleProcessSortOrder(by delta: Int) {
        guard isBrowsingSystemProcesses else { return }
        let all = ProcessSortOrder.allCases
        let currentIndex = all.firstIndex(of: activeProcessSortOrder) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeProcessSortOrder = all[nextIndex]
    }

    func refreshSystemProcesses() {
        guard isBrowsingSystemProcesses else { return }
        let meta = SystemCommands.runningApplicationMetadata()
        processLoadTask?.cancel()
        processLoadTask = Task { [weak self] in
            let fetched = await Task.detached(priority: .userInitiated) {
                SystemCommands.fetchUserProcesses(appNamesByPID: meta.namesByPID)
            }.value
            guard !Task.isCancelled, let self, self.isBrowsingSystemProcesses else { return }
            self.systemProcessIcons = meta.iconsByPID
            self.systemProcesses = fetched
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
    }

    private func loadSystemProcessesSync() {
        let meta = SystemCommands.runningApplicationMetadata()
        systemProcessIcons = meta.iconsByPID
        systemProcesses = SystemCommands.fetchUserProcesses(appNamesByPID: meta.namesByPID)
    }

    private func terminateSystemProcess(_ item: SystemProcessItem, force: Bool) {
        let result = SystemCommands.terminateProcess(pid: item.pid, name: item.name, force: force)
        if case .failure(let error) = result {
            statusMessage = error.localizedDescription
            return
        }

        statusMessage = nil
        let targetPID = item.pid
        processLoadTask?.cancel()
        processLoadTask = Task { [weak self] in
            // Poll briefly until the terminated process exits (up to ~2s).
            for _ in 0..<10 {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled, let self, self.isBrowsingSystemProcesses else { return }
                let meta = SystemCommands.runningApplicationMetadata()
                let fetched = await Task.detached(priority: .userInitiated) {
                    SystemCommands.fetchUserProcesses(appNamesByPID: meta.namesByPID)
                }.value
                guard !Task.isCancelled, self.isBrowsingSystemProcesses else { return }
                self.systemProcessIcons = meta.iconsByPID
                self.systemProcesses = fetched
                let prevIndex = self.selectedIndex
                self.rebuildResults()
                if !self.results.isEmpty {
                    self.selectedIndex = min(prevIndex, self.results.count - 1)
                }
                if !fetched.contains(where: { $0.pid == targetPID }) {
                    return
                }
            }
        }
    }

    func refreshIfShowingKeepAwake() {
        guard activeRootCommand == nil || isShowingKeepAwake else { return }
        let prevIndex = selectedIndex
        rebuildResults()
        if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
    }

    private func loadBluetoothDevices() {
        bluetoothPoweredOn = SystemCommands.isBluetoothPoweredOn() ?? true
        guard bluetoothPoweredOn else {
            bluetoothDevices = []
            return
        }
        bluetoothDevices = SystemCommands.pairedBluetoothDevices()
    }

    private func toggleBluetoothDevice(_ device: BluetoothDeviceInfo) {
        guard bluetoothConnectingAddress == nil else { return }
        let address = device.address
        let normalizedAddress = SystemCommands.normalizeBluetoothAddress(address)
        let shouldConnect = !device.isConnected
        bluetoothConnectingAddress = address
        statusMessage = nil
        rebuildResults()

        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                SystemCommands.setBluetoothDeviceConnected(address: address, connect: shouldConnect)
            }.value

            guard !Task.isCancelled, let self else { return }

            if case .failure(let error) = result {
                self.bluetoothConnectingAddress = nil
                self.loadBluetoothDevices()
                self.statusMessage = error.localizedDescription
                let prevIndex = self.selectedIndex
                self.rebuildResults()
                if !self.results.isEmpty {
                    self.selectedIndex = min(prevIndex, self.results.count - 1)
                }
                return
            }

            // IOBluetooth can return kIOReturnSuccess before pairedDevices() reflects the new
            // connection state. Poll briefly until the target state is observed (up to ~5s).
            var updatedDevices = await Task.detached(priority: .userInitiated) {
                SystemCommands.pairedBluetoothDevices()
            }.value

            var reachedTargetState = updatedDevices.first(where: {
                SystemCommands.normalizeBluetoothAddress($0.address) == normalizedAddress
            })?.isConnected == shouldConnect

            for _ in 0..<20 where !reachedTargetState {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                updatedDevices = await Task.detached(priority: .userInitiated) {
                    SystemCommands.pairedBluetoothDevices()
                }.value
                reachedTargetState = updatedDevices.first(where: {
                    SystemCommands.normalizeBluetoothAddress($0.address) == normalizedAddress
                })?.isConnected == shouldConnect
            }

            guard !Task.isCancelled else { return }
            self.bluetoothConnectingAddress = nil
            self.bluetoothDevices = updatedDevices
            self.statusMessage = nil
            self.rebuildBluetoothResultsKeepingSelection(forAddress: address)

            // When connecting, IORegistry battery info may populate slightly after the link is up.
            if shouldConnect,
               updatedDevices.first(where: {
                   SystemCommands.normalizeBluetoothAddress($0.address) == normalizedAddress
               })?.batteryPercent == nil {
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled, self.isBrowsingBluetoothDevices else { return }
                let refreshed = await Task.detached(priority: .utility) {
                    SystemCommands.pairedBluetoothDevices()
                }.value
                guard !Task.isCancelled, self.isBrowsingBluetoothDevices else { return }
                self.bluetoothDevices = refreshed
                self.rebuildBluetoothResultsKeepingSelection(forAddress: address)
            }
        }
    }

    private func rebuildBluetoothResultsKeepingSelection(forAddress address: String) {
        let prevIndex = selectedIndex
        rebuildResults()
        let targetID = "bluetooth-\(address)"
        if let newIndex = results.firstIndex(where: { $0.id == targetID }) {
            selectedIndex = newIndex
        } else if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
    }

    func cycleUUIDVersion(by delta: Int) {
        guard activeGeneratorSubcommand == .uuid else { return }
        let all = UUIDVersion.allCases
        let currentIndex = all.firstIndex(of: activeUUIDVersion) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeUUIDVersion = all[nextIndex]
    }

    func cycleCalendarRange(by delta: Int) {
        guard activeRootCommand == .calendar && !isCreatingCalendarEvent else { return }
        let all = CalendarRange.allCases
        let currentIndex = all.firstIndex(of: activeCalendarRange) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeCalendarRange = all[nextIndex]
    }

    func loadCalendarData() {
        switch calendarManager.accessState {
        case .authorized:
            calendarEvents = calendarManager.fetchEvents(range: activeCalendarRange)
            calendarOptions = calendarManager.writableCalendars()
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil

        case .notDetermined:
            calendarEvents = []
            calendarOptions = []
            emptyStateMessage = "Calendar access is required to view and create events."
            emptyStateActionTitle = "Grant Calendar Access"
            emptyStateAction = { [weak self] in
                Task { [weak self] in
                    guard let self else { return }
                    _ = await self.calendarManager.requestAccess()
                    self.loadCalendarData()
                    self.rebuildResults()
                }
            }

        case .denied:
            calendarEvents = []
            calendarOptions = []
            emptyStateMessage = "Calendar access is denied in System Settings."
            emptyStateActionTitle = "Open Calendar Settings"
            emptyStateAction = {
                CalendarManager.openCalendarPrivacySettings()
            }
        }
    }

    func loadContactsData() {
        let state = contactsManager.refreshAccessState()
        switch state {
        case .authorized:
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil
            contactsManager.loadIfNeeded()

        case .notDetermined:
            emptyStateMessage = "Contacts access is required to search your contacts."
            emptyStateActionTitle = "Grant Contacts Access"
            emptyStateAction = { [weak self] in
                Task { [weak self] in
                    guard let self else { return }
                    _ = await self.contactsManager.requestAccess()
                    self.loadContactsData()
                    self.rebuildResults()
                }
            }

        case .denied:
            emptyStateMessage = "Contacts access is denied in System Settings."
            emptyStateActionTitle = "Open Contacts Settings"
            emptyStateAction = {
                ContactsManager.openContactsPrivacySettings()
            }
        }
    }

    func beginCreateCalendarEvent() {
        guard activeRootCommand == .calendar else { return }
        closePreview()
        if calendarManager.accessState != .authorized {
            loadCalendarData()
            rebuildResults()
            return
        }

        calendarOptions = calendarManager.writableCalendars()
        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let truncatedNow = cal.date(from: comps) ?? now
        let minute = comps.minute ?? 0
        let minutesToAdd = minute < 30 ? (30 - minute) : (60 - minute)
        let start = cal.date(byAdding: .minute, value: minutesToAdd, to: truncatedNow) ?? truncatedNow
        let end = start.addingTimeInterval(3600)

        newEventTitle = ""
        newEventIsAllDay = false
        newEventStartDate = start
        newEventEndDate = end
        newEventCalendarID = calendarOptions.first(where: \.isDefault)?.id ?? calendarOptions.first?.id ?? ""
        newEventLocation = ""
        newEventNotes = ""
        newEventErrorMessage = nil
        isCreatingCalendarEvent = true
        statusMessage = nil
    }

    func saveNewCalendarEvent() {
        guard isCreatingCalendarEvent else { return }
        do {
            try calendarManager.createEvent(
                title: newEventTitle,
                startDate: newEventStartDate,
                endDate: newEventEndDate,
                isAllDay: newEventIsAllDay,
                calendarID: newEventCalendarID.isEmpty ? nil : newEventCalendarID,
                location: newEventLocation,
                notes: newEventNotes
            )
            let createdTitle = newEventTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            isCreatingCalendarEvent = false
            newEventErrorMessage = nil
            loadCalendarData()
            selectedIndex = 0
            statusMessage = "Created \"\(createdTitle)\""
            rebuildResults()
        } catch {
            newEventErrorMessage = error.localizedDescription
        }
    }

    func cycleMailFilter(by delta: Int) {
        guard activeRootCommand == .mail && !isCreatingMailDraft else { return }
        let all = MailFilter.allCases
        let currentIndex = all.firstIndex(of: activeMailFilter) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeMailFilter = all[nextIndex]
    }

    func cycleMusicFilter(by delta: Int) {
        guard activeRootCommand == .music && !isMusicDrilledIn else { return }
        let all = MusicFilter.allCases
        let currentIndex = all.firstIndex(of: activeMusicFilter) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeMusicFilter = all[nextIndex]
    }

    func cyclePodcastsFilter(by delta: Int) {
        guard activeRootCommand == .podcasts && activePodcastShow == nil else { return }
        let all = PodcastsFilter.allCases
        let currentIndex = all.firstIndex(of: activePodcastsFilter) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activePodcastsFilter = all[nextIndex]
    }

    func schedulePodcastsSearch(query searchText: String) {
        podcastsSearchTask?.cancel()
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetShowID = activePodcastShow?.id
        podcastsSearchTask = Task { [weak self] in
            if !trimmed.isEmpty {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard !Task.isCancelled, let self, self.activeRootCommand == .podcasts else { return }
            if let showID = targetShowID, self.activePodcastShow?.id == showID {
                self.podcastsManager.loadEpisodes(forShowID: showID, query: trimmed, force: true)
            } else if self.activePodcastShow == nil && self.activePodcastsFilter == .episodes {
                self.podcastsManager.refreshEpisodes(query: trimmed, force: true)
            }
        }
    }

    func scheduleMailSearch(query searchText: String) {
        mailSearchTask?.cancel()
        let filter = activeMailFilter
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let manager = mailManager
        isLoadingMail = true
        mailSearchTask = Task { [weak self] in
            if !trimmed.isEmpty {
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            guard !Task.isCancelled else { return }
            let result = await Task.detached(priority: .userInitiated) {
                manager.loadMessages(filter: filter, query: trimmed, limit: 200)
            }.value
            guard !Task.isCancelled, let self else { return }
            self.applyMailLoadResult(result)
        }
    }

    func loadMailData(query searchText: String = "") {
        mailSearchTask?.cancel()
        let filter = activeMailFilter
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let manager = mailManager
        isLoadingMail = true
        mailSearchTask = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                manager.loadMessages(filter: filter, query: trimmed, limit: 200)
            }.value
            guard !Task.isCancelled, let self else { return }
            self.applyMailLoadResult(result)
        }
    }

    private func applyMailLoadResult(_ result: MailLoadResult) {
        isLoadingMail = false
        switch result {
        case .success(let loaded):
            mailMessages = loaded
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil

        case .permissionDenied:
            mailMessages = []
            emptyStateMessage = "Full Disk Access is required to search Apple Mail."
            emptyStateActionTitle = "Open Full Disk Access Settings"
            emptyStateAction = {
                Safari.openFullDiskAccessSettings()
            }

        case .failure(let message):
            mailMessages = []
            emptyStateMessage = message
            emptyStateActionTitle = nil
            emptyStateAction = nil
        }

        if activeRootCommand == .mail && !isCreatingMailDraft {
            rebuildResults()
        }
    }

    func beginCreateMailDraft() {
        guard activeRootCommand == .mail else { return }
        mailAccounts = mailManager.loadSendableAccounts()
        newMailFrom = ""
        newMailTo = ""
        newMailSubject = ""
        newMailBody = ""
        newMailErrorMessage = nil
        isCreatingMailDraft = true
        statusMessage = nil
    }

    func saveNewMailDraft() {
        guard isCreatingMailDraft else { return }
        let from = newMailFrom.trimmingCharacters(in: .whitespacesAndNewlines)
        let to = newMailTo
        let subject = newMailSubject
        let body = newMailBody
        do {
            try mailManager.createDraft(
                from: from.isEmpty ? nil : from,
                to: to,
                subject: subject,
                body: body
            )
            isCreatingMailDraft = false
            newMailErrorMessage = nil
            onDismiss?()
        } catch {
            newMailErrorMessage = error.localizedDescription
        }
    }

    func cycleNotesFolder(by delta: Int) {
        guard activeRootCommand == .notes && !isCreatingNote, !noteFolders.isEmpty else { return }
        let choices: [String?] = [nil] + noteFolders.map(\.name)
        let currentIndex = choices.firstIndex(of: activeNotesFolderName) ?? 0
        let nextIndex = (currentIndex + delta + choices.count) % choices.count
        activeNotesFolderName = choices[nextIndex]
    }

    func loadNotesData() {
        switch notesManager.loadNotesAndFolders() {
        case .success(let loadedNotes, let loadedFolders):
            notes = loadedNotes
            noteFolders = loadedFolders
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil

        case .permissionDenied:
            notes = []
            noteFolders = []
            emptyStateMessage = "Full Disk Access is required to search Apple Notes."
            emptyStateActionTitle = "Open Full Disk Access Settings"
            emptyStateAction = {
                Safari.openFullDiskAccessSettings()
            }

        case .failure(let message):
            notes = []
            noteFolders = []
            emptyStateMessage = message
            emptyStateActionTitle = nil
            emptyStateAction = nil
        }
    }

    func beginCreateNote() {
        guard activeRootCommand == .notes else { return }
        newNoteTitle = ""
        newNoteFolderName = activeNotesFolderName
            ?? noteFolders.first(where: { $0.name == "Notes" })?.name
            ?? noteFolders.first?.name
            ?? ""
        newNoteBody = ""
        newNoteErrorMessage = nil
        isCreatingNote = true
        statusMessage = nil
    }

    func saveNewNote() {
        guard isCreatingNote else { return }
        do {
            try notesManager.createNote(
                title: newNoteTitle,
                body: newNoteBody,
                folderName: newNoteFolderName.isEmpty ? nil : newNoteFolderName
            )
            let createdTitle = newNoteTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            isCreatingNote = false
            newNoteErrorMessage = nil
            selectedIndex = 0
            statusMessage = "Created \"\(createdTitle)\""
            loadNotesData()
            rebuildResults()
            // Notes.app flushes SQLite WAL shortly after AppleScript returns
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, self.activeRootCommand == .notes, !self.isCreatingNote else { return }
                self.loadNotesData()
                self.rebuildResults()
            }
        } catch {
            newNoteErrorMessage = error.localizedDescription
        }
    }

    func cycleRemindersFilter(by delta: Int) {
        guard activeRootCommand == .reminders && !isCreatingReminder else { return }
        let all = ReminderFilter.allCases
        let currentIndex = all.firstIndex(of: activeRemindersFilter) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        activeRemindersFilter = all[nextIndex]
    }

    func loadRemindersData() {
        remindersTask?.cancel()
        switch remindersManager.accessState {
        case .authorized:
            reminderListOptions = remindersManager.writableLists()
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil
            isLoadingReminders = true
            let filter = activeRemindersFilter
            remindersTask = Task { [weak self] in
                guard let self else { return }
                let fetched = await self.remindersManager.fetchReminders(filter: filter)
                guard !Task.isCancelled else { return }
                self.isLoadingReminders = false
                self.reminders = fetched
                if self.activeRootCommand == .reminders && !self.isCreatingReminder {
                    self.rebuildResults()
                }
            }

        case .notDetermined:
            reminders = []
            reminderListOptions = []
            isLoadingReminders = false
            emptyStateMessage = "Reminders access is required to view and create reminders."
            emptyStateActionTitle = "Grant Reminders Access"
            emptyStateAction = { [weak self] in
                Task { [weak self] in
                    guard let self else { return }
                    _ = await self.remindersManager.requestAccess()
                    self.loadRemindersData()
                    self.rebuildResults()
                }
            }

        case .denied:
            reminders = []
            reminderListOptions = []
            isLoadingReminders = false
            emptyStateMessage = "Reminders access is denied in System Settings."
            emptyStateActionTitle = "Open Reminders Settings"
            emptyStateAction = {
                RemindersManager.openRemindersPrivacySettings()
            }
        }
    }

    func beginCreateReminder() {
        guard activeRootCommand == .reminders else { return }
        closePreview()
        if remindersManager.accessState != .authorized {
            loadRemindersData()
            rebuildResults()
            return
        }

        reminderListOptions = remindersManager.writableLists()
        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let truncatedNow = cal.date(from: comps) ?? now
        let minute = comps.minute ?? 0
        let minutesToAdd = minute < 30 ? (30 - minute) : (60 - minute)
        let defaultDue = cal.date(byAdding: .minute, value: minutesToAdd, to: truncatedNow) ?? truncatedNow

        newReminderTitle = ""
        newReminderListID = reminderListOptions.first(where: \.isDefault)?.id ?? reminderListOptions.first?.id ?? ""
        newReminderHasDueDate = false
        newReminderDueDate = defaultDue
        newReminderHasDueTime = false
        newReminderPriority = .none
        newReminderNotes = ""
        newReminderErrorMessage = nil
        isCreatingReminder = true
        statusMessage = nil
    }

    func saveNewReminder() {
        guard isCreatingReminder else { return }
        do {
            try remindersManager.createReminder(
                title: newReminderTitle,
                hasDueDate: newReminderHasDueDate,
                dueDate: newReminderDueDate,
                hasDueTime: newReminderHasDueTime,
                priority: newReminderPriority,
                listID: newReminderListID.isEmpty ? nil : newReminderListID,
                notes: newReminderNotes
            )
            let createdTitle = newReminderTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            isCreatingReminder = false
            newReminderErrorMessage = nil
            selectedIndex = 0
            statusMessage = "Created \"\(createdTitle)\""
            loadRemindersData()
            rebuildResults()
        } catch {
            newReminderErrorMessage = error.localizedDescription
        }
    }

    func navigateBack() {
        closePreview()
        statusMessage = nil
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil

        if isAIChatDictating {
            cancelAIChatDictation()
            return
        }

        if isShowingAIChat && aiSpeechService.isSpeaking {
            stopAISpeech()
            return
        }

        if isShowingStockDetail {
            stockDetailTask?.cancel()
            stockDetailTask = nil
            stockDetailSymbol = nil
            stockDetailFallbackName = nil
            stockDetailChart = nil
            stockDetailError = nil
            isLoadingStockDetail = false
            return
        }

        if isShowingWeatherDetail {
            weatherDetailTask?.cancel()
            weatherDetailTask = nil
            weatherDetailLocation = nil
            weatherDetailIsCurrentLocation = false
            weatherDetailForecast = nil
            weatherDetailError = nil
            isLoadingWeatherDetail = false
            return
        }

        if isCreatingCalendarEvent {
            isCreatingCalendarEvent = false
            newEventErrorMessage = nil
            loadCalendarData()
            rebuildResults()
            return
        }

        if isCreatingMailDraft {
            isCreatingMailDraft = false
            newMailErrorMessage = nil
            loadMailData(query: query)
            rebuildResults()
            return
        }

        if isCreatingNote {
            isCreatingNote = false
            newNoteErrorMessage = nil
            loadNotesData()
            rebuildResults()
            return
        }

        if isCreatingReminder {
            isCreatingReminder = false
            newReminderErrorMessage = nil
            loadRemindersData()
            rebuildResults()
            return
        }

        if uninstallingApp != nil {
            let wasFromRoot = enteredUninstallFromRootSearch
            clearUninstallState()
            activeRootCommand = wasFromRoot ? nil : .apps
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeSystemAudioDirection != nil {
            let wasFromRoot = enteredSystemAudioFromRootSearch
            activeSystemAudioDirection = nil
            enteredSystemAudioFromRootSearch = false
            audioDevices = []
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isSettingSystemVolume {
            isSettingSystemVolume = false
            let wasFromRoot = enteredSystemVolumeFromRootSearch
            enteredSystemVolumeFromRootSearch = false
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isBrowsingSystemSettings {
            isBrowsingSystemSettings = false
            let wasFromRoot = enteredSystemSettingsFromRootSearch
            enteredSystemSettingsFromRootSearch = false
            systemSettingsPanes = []
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isBrowsingBluetoothDevices {
            isBrowsingBluetoothDevices = false
            let wasFromRoot = enteredBluetoothDevicesFromRootSearch
            enteredBluetoothDevicesFromRootSearch = false
            bluetoothDevices = []
            bluetoothConnectingAddress = nil
            bluetoothToggleTask?.cancel()
            bluetoothToggleTask = nil
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingKeepAwake {
            isShowingKeepAwake = false
            let wasFromRoot = enteredKeepAwakeFromRootSearch
            enteredKeepAwakeFromRootSearch = false
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isBrowsingSystemProcesses {
            isBrowsingSystemProcesses = false
            let wasFromRoot = enteredSystemProcessesFromRootSearch
            enteredSystemProcessesFromRootSearch = false
            systemProcesses = []
            systemProcessIcons = [:]
            processLoadTask?.cancel()
            processLoadTask = nil
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingExtractText {
            let wasFromRoot = enteredExtractTextFromRootSearch
            clearExtractTextState()
            activeRootCommand = wasFromRoot ? nil : .system
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingScriptForm {
            cancelScriptForm()
            return
        }

        if isMusicDrilledIn {
            activeMusicPlaylist = nil
            activeMusicAlbum = nil
            activeMusicArtist = nil
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingMapsDirections && mapsDirectionsFromPlaces {
            mapsDirectionsFromPlaces = false
            mapsManager.clearAutocomplete()
            activeMapsViewMode = .places
            return
        }

        if activePodcastShow != nil {
            activePodcastShow = nil
            podcastsSearchTask?.cancel()
            podcastsSearchTask = nil
            podcastsManager.clearShowEpisodes()
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeContact != nil {
            activeContact = nil
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeScriptSource != nil {
            cancelActiveScriptRun()
            activeScriptSource = nil
            scriptItems = []
            scriptFilters = []
            scriptFilterMode = .client
            scriptForm = nil
            scriptFormSubmitTask?.cancel()
            scriptFormSubmitTask = nil
            isShowingScriptForm = false
            isSubmittingScriptForm = false
            scriptFormErrorMessage = nil
            isApplyingScriptResponse = true
            activeScriptFilterID = nil
            isApplyingScriptResponse = false
            if enteredScriptSourceFromRootSearch {
                activeRootCommand = nil
                enteredScriptSourceFromRootSearch = false
            } else {
                activeRootCommand = .scripts
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeQuicklink != nil {
            activeQuicklink = nil
            if enteredQuicklinkFromRootSearch {
                activeRootCommand = nil
                enteredQuicklinkFromRootSearch = false
            } else {
                activeRootCommand = .quicklinks
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeGeneratorSubcommand != nil {
            activeGeneratorSubcommand = nil
            activeGeneratorPreview = nil
            if enteredGeneratorSubcommandFromRootSearch {
                activeRootCommand = nil
                enteredGeneratorSubcommandFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingStringInspector {
            let wasFromRoot = enteredStringInspectorFromRootSearch
            clearStringInspectorState()
            if wasFromRoot {
                activeRootCommand = nil
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingQRCodeGenerator {
            let wasFromRoot = enteredQRCodeGeneratorFromRootSearch
            clearQRCodeGeneratorState()
            if wasFromRoot {
                activeRootCommand = nil
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingHashGenerator {
            let wasFromRoot = enteredHashGeneratorFromRootSearch
            clearHashGeneratorState()
            emptyStateMessage = nil
            if wasFromRoot {
                activeRootCommand = nil
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingCaseConverter {
            isShowingCaseConverter = false
            emptyStateMessage = nil
            if enteredCaseConverterFromRootSearch {
                activeRootCommand = nil
                enteredCaseConverterFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingColorConverter {
            isShowingColorConverter = false
            colorOutput = nil
            emptyStateMessage = nil
            if enteredColorConverterFromRootSearch {
                activeRootCommand = nil
                enteredColorConverterFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingRegexTester {
            isShowingRegexTester = false
            regexTestText = ""
            regexFlags = RegexFlags()
            regexResult = .empty
            if enteredRegexTesterFromRootSearch {
                activeRootCommand = nil
                enteredRegexTesterFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingCronParser {
            isShowingCronParser = false
            cronResult = CronParser.parse("")
            if enteredCronParserFromRootSearch {
                activeRootCommand = nil
                enteredCronParserFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if isShowingTimestampConverter {
            isShowingTimestampConverter = false
            emptyStateMessage = nil
            if enteredTimestampConverterFromRootSearch {
                activeRootCommand = nil
                enteredTimestampConverterFromRootSearch = false
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeTransformSubcommand != nil {
            let wasFromRoot = enteredTransformSubcommandFromRootSearch
            clearTransformState()
            if wasFromRoot {
                activeRootCommand = nil
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeAIQuickAction != nil {
            let wasFromRoot = enteredAISubviewFromRootSearch
            aiManager.resetQuickActionState()
            activeAIQuickAction = nil
            activeAISubcommand = nil
            enteredAISubviewFromRootSearch = false
            activeRootCommand = wasFromRoot ? nil : .ai
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if let aiSub = activeAISubcommand {
            if aiSub == .newChat && enteredAIChatFromHistory {
                enteredAIChatFromHistory = false
                activeAISubcommand = .history
                refreshAIHistory()
            } else if enteredAISubviewFromRootSearch {
                enteredAISubviewFromRootSearch = false
                enteredAIChatFromHistory = false
                activeAISubcommand = nil
                activeRootCommand = nil
            } else {
                enteredAIChatFromHistory = false
                activeAISubcommand = nil
                activeRootCommand = .ai
            }
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if activeSafariSubcommand != nil {
            safariHistorySearchTask?.cancel()
            safariHistorySearchTask = nil
            activeSafariSubcommand = nil
            activeRootCommand = .safari
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        if windowSwitcherOnly {
            windowSwitcherOnly = false
            activeRootCommand = .windows
            if query.isEmpty {
                selectedIndex = 0
                rebuildResults()
            } else {
                query = ""
                selectedIndex = 0
            }
            return
        }

        guard activeRootCommand != nil else { return }
        if activeRootCommand == .translator {
            clearTranslatorState()
        } else if activeRootCommand == .dictation {
            clearDictationState()
        } else if activeRootCommand == .stocks {
            clearStocksState()
        } else if activeRootCommand == .weather {
            clearWeatherState()
        }
        activeRootCommand = nil
        windowSwitcherOnly = false
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    func exitToRoot() {
        cancelActiveScriptRun()
        clearUninstallState()
        clearTranslatorState()
        clearTransformState()
        clearDictationState()
        stopAISpeech()
        nextAIReplyFromDictation = false
        clearStocksState()
        clearWeatherState()
        aiManager.resetQuickActionState()
        activeAISubcommand = nil
        activeAIQuickAction = nil
        enteredAISubviewFromRootSearch = false
        enteredAIChatFromHistory = false
        activeGeneratorSubcommand = nil
        isShowingTimestampConverter = false
        enteredTimestampConverterFromRootSearch = false
        isShowingCronParser = false
        enteredCronParserFromRootSearch = false
        cronResult = CronParser.parse("")
        isShowingRegexTester = false
        enteredRegexTesterFromRootSearch = false
        regexTestText = ""
        regexFlags = RegexFlags()
        regexResult = .empty
        isShowingColorConverter = false
        enteredColorConverterFromRootSearch = false
        colorOutput = nil
        isShowingCaseConverter = false
        enteredCaseConverterFromRootSearch = false
        clearHashGeneratorState()
        clearQRCodeGeneratorState()
        clearStringInspectorState()
        activeSafariSubcommand = nil
        activeSystemAudioDirection = nil
        enteredSystemAudioFromRootSearch = false
        isSettingSystemVolume = false
        enteredSystemVolumeFromRootSearch = false
        isBrowsingSystemSettings = false
        enteredSystemSettingsFromRootSearch = false
        isBrowsingBluetoothDevices = false
        enteredBluetoothDevicesFromRootSearch = false
        isShowingKeepAwake = false
        enteredKeepAwakeFromRootSearch = false
        isBrowsingSystemProcesses = false
        enteredSystemProcessesFromRootSearch = false
        audioDevices = []
        systemSettingsPanes = []
        bluetoothDevices = []
        bluetoothConnectingAddress = nil
        bluetoothToggleTask?.cancel()
        bluetoothToggleTask = nil
        systemProcesses = []
        systemProcessIcons = [:]
        processLoadTask?.cancel()
        processLoadTask = nil
        clearExtractTextState()
        isCreatingCalendarEvent = false
        newEventErrorMessage = nil
        isCreatingMailDraft = false
        newMailErrorMessage = nil
        mailSearchTask?.cancel()
        mailSearchTask = nil
        safariHistorySearchTask?.cancel()
        safariHistorySearchTask = nil
        activeMusicPlaylist = nil
        activeMusicAlbum = nil
        activeMusicArtist = nil
        activePodcastShow = nil
        activeContact = nil
        podcastsSearchTask?.cancel()
        podcastsSearchTask = nil
        podcastsManager.clearShowEpisodes()
        isCreatingNote = false
        newNoteErrorMessage = nil
        isCreatingReminder = false
        newReminderErrorMessage = nil
        remindersTask?.cancel()
        remindersTask = nil
        activeScriptSource = nil
        scriptItems = []
        scriptFilters = []
        scriptFilterMode = .client
        scriptForm = nil
        scriptFormSubmitTask?.cancel()
        scriptFormSubmitTask = nil
        isShowingScriptForm = false
        isSubmittingScriptForm = false
        scriptFormErrorMessage = nil
        isApplyingScriptResponse = true
        activeScriptFilterID = nil
        isApplyingScriptResponse = false
        enteredGeneratorSubcommandFromRootSearch = false
        enteredScriptSourceFromRootSearch = false
        enteredQuicklinkFromRootSearch = false
        activeQuicklink = nil
        activeGeneratorPreview = nil
        activeRootCommand = nil
        windowSwitcherOnly = false
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil
        statusMessage = nil
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    static let emojiGridColumns = 8

    var isEmojiGridActive: Bool {
        activeRootCommand == .emoji
    }

    var canShowPreview: Bool {
        guard !isEmojiGridActive,
              uninstallingApp == nil,
              !isCreatingCalendarEvent,
              !isCreatingMailDraft,
              !isCreatingNote,
              !isCreatingReminder,
              !isShowingScriptForm,
              !isShowingAIChat,
              !isShowingAIQuickAction,
              !isShowingStockDetail,
              !isShowingWeatherDetail,
              activeGeneratorPreview == nil,
              activeRootCommand != .translator,
              activeRootCommand != .dictation,
              activeTransformSubcommand == nil,
              !isShowingCronParser,
              !isShowingRegexTester
        else { return false }
        return selectedResult?.supportsPreview == true
    }

    var isShowingSplitPreview: Bool {
        isPreviewVisible && canShowPreview
    }

    func togglePreview() {
        if isPreviewVisible {
            closePreview()
        } else if canShowPreview {
            isPreviewVisible = true
            refreshActiveFilePreviewIfNeeded()
        }
    }

    func closePreview() {
        isPreviewVisible = false
        filePreviewTask?.cancel()
        filePreviewTask = nil
        activeFilePreview = nil
        activeFilePreviewTargetURL = nil
        isLoadingFilePreview = false
    }

    private func refreshActiveFilePreviewIfNeeded() {
        guard isShowingSplitPreview, let selected = selectedResult else {
            filePreviewTask?.cancel()
            filePreviewTask = nil
            activeFilePreview = nil
            activeFilePreviewTargetURL = nil
            isLoadingFilePreview = false
            return
        }

        let target: (url: URL, displayPath: String?)? = {
            switch selected.kind {
            case .file(let entry):
                return (entry.url, entry.displayPath)
            case .clipboard(let entry) where entry.kind == .files && entry.filePaths.count == 1:
                guard let path = entry.filePaths.first else { return nil }
                return (URL(fileURLWithPath: path), nil)
            default:
                return nil
            }
        }()

        guard let target else {
            filePreviewTask?.cancel()
            filePreviewTask = nil
            activeFilePreview = nil
            activeFilePreviewTargetURL = nil
            isLoadingFilePreview = false
            return
        }

        if activeFilePreviewTargetURL == target.url && (activeFilePreview != nil || isLoadingFilePreview) {
            return
        }

        filePreviewTask?.cancel()
        activeFilePreviewTargetURL = target.url
        activeFilePreview = nil
        isLoadingFilePreview = true

        let url = target.url
        let displayPath = target.displayPath
        filePreviewTask = Task { [weak self] in
            let loaded = await FilePreviewLoader.load(url: url, displayPath: displayPath)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.activeFilePreviewTargetURL == url else { return }
                self.activeFilePreview = loaded
                self.isLoadingFilePreview = false
            }
        }
    }

    func moveSelection(delta: Int) {
        if uninstallingApp != nil {
            guard !uninstallItems.isEmpty else {
                uninstallSelectedIndex = 0
                return
            }
            uninstallSelectedIndex = (uninstallSelectedIndex + delta + uninstallItems.count) % uninstallItems.count
            return
        }
        guard !results.isEmpty else {
            selectedIndex = 0
            return
        }
        selectedIndex = (selectedIndex + delta + results.count) % results.count
    }

    func moveGridSelection(rowDelta: Int = 0, colDelta: Int = 0) {
        guard !results.isEmpty else {
            selectedIndex = 0
            return
        }
        let count = results.count
        let cols = Self.emojiGridColumns

        if colDelta != 0 {
            selectedIndex = (selectedIndex + colDelta + count) % count
            return
        }

        if rowDelta > 0 {
            let next = selectedIndex + cols
            if next < count {
                selectedIndex = next
            } else {
                let currentRow = selectedIndex / cols
                let lastRow = (count - 1) / cols
                if currentRow < lastRow {
                    selectedIndex = count - 1
                } else {
                    selectedIndex = selectedIndex % cols
                }
            }
        } else if rowDelta < 0 {
            let prev = selectedIndex - cols
            if prev >= 0 {
                selectedIndex = prev
            } else {
                let col = selectedIndex % cols
                let lastRow = (count - 1) / cols
                let candidate = lastRow * cols + col
                selectedIndex = min(candidate, count - 1)
            }
        }
    }

    func regenerateValue() {
        if isShowingStockDetail {
            refreshStockDetail()
            return
        }
        if activeRootCommand == .stocks {
            loadStocksWatchlist(force: true)
            return
        }
        if isShowingWeatherDetail {
            refreshWeatherDetail()
            return
        }
        if activeRootCommand == .weather {
            loadWeatherLocations(force: true)
            return
        }
        if activeScriptSource != nil {
            refreshActiveScript()
            return
        }
        if activeRootCommand == .menuBar {
            loadMenuBarData()
            selectedIndex = 0
            rebuildResults()
            return
        }
        if isBrowsingSystemProcesses {
            refreshSystemProcesses()
            return
        }
        if activeRootCommand == .mail && !isCreatingMailDraft {
            loadMailData(query: query)
            return
        }
        if activeRootCommand == .music {
            musicManager.refresh(force: true)
            return
        }
        if activeRootCommand == .podcasts {
            if let show = activePodcastShow {
                podcastsManager.loadEpisodes(forShowID: show.id, query: query, force: true)
            } else if activePodcastsFilter == .shows {
                podcastsManager.refreshShows(force: true)
            } else {
                podcastsManager.refreshEpisodes(query: query, force: true)
            }
            return
        }
        if isShowingTimestampConverter {
            rebuildResults()
            return
        }
        if isShowingCronParser {
            recomputeCronResult()
            return
        }
        guard activeGeneratorSubcommand?.supportsRegenerate == true else { return }
        rebuildResults()
    }

    @discardableResult
    func toggleSelectedFavoriteCommand() -> Bool {
        guard let selected = selectedResult,
              let favID = RecentCommandID.favoriteIdentifier(for: selected.kind)
        else { return false }

        let prevIndex = selectedIndex
        let added = settings.toggleFavoriteCommand(favID)
        statusMessage = added
            ? "Added \"\(selected.title)\" to Favorites"
            : "Removed \"\(selected.title)\" from Favorites"
        rebuildResults()
        if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
        return true
    }

    func deleteSelectedClipboardEntry() {
        guard let selected = selectedResult else { return }
        if let recentID = selected.recentCommandID {
            let prevIndex = selectedIndex
            settings.removeRecentCommand(recentID)
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
            return
        }
        switch selected.kind {
        case .clipboard(let entry):
            deleteClipboardEntry(entry)
        case .activeTimer(let timer):
            let prevIndex = selectedIndex
            timerManager.cancelTimer(id: timer.id)
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
        case .activeKeepAwake:
            let prevIndex = selectedIndex
            keepAwakeManager.stop()
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
        case .systemProcess(let process):
            terminateSystemProcess(process, force: true)
        case .app(let app):
            guard selected.favoriteCommandID == nil else { return }
            beginUninstall(app)
        case .aiHistoryItem(let summary):
            let prevIndex = selectedIndex
            aiManager.deleteConversation(id: summary.id)
            refreshAIHistory()
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
        case .mailMessage(let message):
            let prevIndex = selectedIndex
            let manager = mailManager
            mailMessages.removeAll { $0.id == message.id }
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
            statusMessage = "Moved \"\(message.subject)\" to Trash"
            Task { [weak self] in
                do {
                    try await Task.detached(priority: .userInitiated) {
                        try manager.trashMessage(messageIDHeader: message.messageIDHeader)
                    }.value
                    guard let self else { return }
                    self.onMailChanged?()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard self.activeRootCommand == .mail, !self.isCreatingMailDraft else { return }
                    self.loadMailData(query: self.query)
                } catch {
                    guard let self else { return }
                    self.statusMessage = error.localizedDescription
                    if self.activeRootCommand == .mail && !self.isCreatingMailDraft {
                        self.loadMailData(query: self.query)
                    }
                }
            }
        case .reminder(let item):
            let prevIndex = selectedIndex
            do {
                try remindersManager.deleteReminder(identifier: item.calendarItemIdentifier)
                statusMessage = "Deleted \"\(item.title)\""
                reminders.removeAll { $0.id == item.id }
                rebuildResults()
                if !results.isEmpty {
                    selectedIndex = min(prevIndex, results.count - 1)
                }
                loadRemindersData()
            } catch {
                statusMessage = error.localizedDescription
            }
        default:
            break
        }
    }

    func refreshTimersIfNeeded() {
        guard activeRootCommand == .timer || (activeRootCommand == nil && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) else {
            return
        }
        let prevIndex = selectedIndex
        rebuildResults()
        if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
    }

    func refreshFilesIfNeeded() {
        guard activeRootCommand == .files else { return }
        let prevIndex = selectedIndex
        rebuildResults()
        if !results.isEmpty {
            selectedIndex = min(prevIndex, results.count - 1)
        }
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
        if uninstallingApp != nil {
            if copyOnly {
                confirmUninstall()
            } else if uninstallItems.indices.contains(uninstallSelectedIndex) {
                toggleUninstallItem(id: uninstallItems[uninstallSelectedIndex].id)
            }
            return
        }
        if let preview = activeGeneratorPreview {
            copyAndPasteGeneratedValue(preview, copyOnly: copyOnly)
            return
        }
        guard let selected = selectedResult else { return }
        execute(selected, copyOnly: copyOnly)
    }

    func execute(_ result: SearchResult, copyOnly: Bool = false) {
        if let recentID = RecentCommandID.identifier(for: result.kind) {
            settings.recordRecentCommand(recentID)
        }
        switch result.kind {
        case .rootCommand(let command):
            enterRootCommand(command)

        case .aiSubcommand(let subcommand):
            enterAISubcommand(subcommand, fromRootSearch: activeRootCommand == nil)

        case .aiAskFallback(let prompt):
            enterAIChatWithPrompt(prompt)

        case .aiQuickAction(let action):
            enterAIQuickAction(action, fromRootSearch: activeRootCommand == nil, preCapturedText: nil)

        case .aiHistoryItem(let summary):
            openAIHistoryConversation(summary)

        case .generatorSubcommand(let subcommand):
            enterGeneratorSubcommand(subcommand)

        case .transformSubcommand(let subcommand):
            enterTransformSubcommand(subcommand)

        case .timestampConverterSubcommand:
            enterTimestampConverter()

        case .cronParserSubcommand:
            enterCronParser()

        case .regexTesterSubcommand:
            enterRegexTester()

        case .colorConverterSubcommand:
            enterColorConverter()

        case .caseConverterSubcommand:
            enterCaseConverter()

        case .hashGeneratorSubcommand:
            enterHashGenerator()

        case .qrCodeGeneratorSubcommand:
            enterQRCodeGenerator()

        case .stringInspectorSubcommand:
            enterStringInspector()

        case .windowSwitcher:
            enterWindowSwitcher()

        case .safariSubcommand(let subcommand):
            enterSafariSubcommand(subcommand)

        case .systemSubcommand(let subcommand):
            if let direction = subcommand.audioDirection {
                enterSystemAudio(direction, fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .setVolume {
                enterSystemSetVolume(fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .settings {
                enterSystemSettings(fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .bluetoothDevices {
                enterSystemBluetoothDevices(fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .keepAwake {
                enterSystemKeepAwake(fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .processes {
                enterSystemProcesses(fromRootSearch: activeRootCommand == nil)
            } else if subcommand == .extractText {
                enterSystemExtractText(fromRootSearch: activeRootCommand == nil)
            } else {
                let targetApp = previousApp
                onDismiss?()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                    _ = SystemCommands.execute(subcommand, frontmostApp: targetApp)
                }
            }

        case .systemSettingsPane(let pane):
            onDismiss?()
            SystemCommands.openSystemSettingsPane(pane)

        case .audioDevice(let device, let direction):
            _ = SystemCommands.setDefaultAudioDevice(device.deviceID, direction: direction)
            onDismiss?()

        case .bluetoothDevice(let device):
            toggleBluetoothDevice(device)

        case .bluetoothTurnOn:
            switch SystemCommands.setBluetoothPower(true) {
            case .success:
                statusMessage = nil
                bluetoothToggleTask?.cancel()
                bluetoothToggleTask = Task { [weak self] in
                    for _ in 0..<12 {
                        try? await Task.sleep(for: .milliseconds(250))
                        guard !Task.isCancelled, let self, self.isBrowsingBluetoothDevices else { return }
                        if SystemCommands.isBluetoothPoweredOn() == true {
                            let devices = await Task.detached(priority: .userInitiated) {
                                SystemCommands.pairedBluetoothDevices()
                            }.value
                            guard !Task.isCancelled, self.isBrowsingBluetoothDevices else { return }
                            self.bluetoothPoweredOn = true
                            self.bluetoothDevices = devices
                            self.rebuildResults()
                            return
                        }
                    }
                    guard !Task.isCancelled, let self, self.isBrowsingBluetoothDevices else { return }
                    self.loadBluetoothDevices()
                    self.rebuildResults()
                }
            case .failure(let error):
                statusMessage = error.localizedDescription
            }

        case .startKeepAwake(let duration):
            let started = keepAwakeManager.start(
                duration: duration,
                allowDisplaySleep: settings.keepAwakeAllowsDisplaySleep
            )
            if started {
                let target = previousApp
                onDismiss?()
                target?.activate(options: [])
            } else {
                statusMessage = "Could not start Keep Awake."
            }

        case .activeKeepAwake:
            let prevIndex = selectedIndex
            keepAwakeManager.stop()
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }

        case .systemProcess(let process):
            terminateSystemProcess(process, force: false)

        case .setVolume(let percent):
            _ = SystemCommands.setOutputVolume(percent: percent)
            onDismiss?()

        case .quicklink(let link):
            enterQuicklink(link, fromRootSearch: activeRootCommand == nil)

        case .quicklinkResolution(let resolution):
            if copyOnly {
                if resolution.isLocalFile {
                    onDismiss?()
                    Quicklinks.revealInFinder(resolution)
                } else {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(resolution.copyValue, forType: .string)
                    onDismiss?()
                }
            } else {
                onDismiss?()
                Quicklinks.open(resolution)
            }

        case .safariTab(let tab):
            onDismiss?()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                Safari.focusTab(tab)
            }

        case .safariBookmark(let bookmark):
            if copyOnly {
                clipboardMonitor.copyToPasteboard(bookmark.url, trackInHistory: true)
                clipboardStore.addText(
                    bookmark.url,
                    sourceApp: "CmdBar",
                    retentionDays: settings.clipboardRetentionDays
                )
                onDismiss?()
            } else {
                onDismiss?()
                Safari.openBookmark(bookmark)
            }

        case .safariReadingListItem(let item):
            if copyOnly {
                clipboardMonitor.copyToPasteboard(item.url, trackInHistory: true)
                clipboardStore.addText(
                    item.url,
                    sourceApp: "CmdBar",
                    retentionDays: settings.clipboardRetentionDays
                )
                onDismiss?()
            } else {
                onDismiss?()
                Safari.openReadingListItem(item)
            }

        case .safariHistoryItem(let item):
            if copyOnly {
                clipboardMonitor.copyToPasteboard(item.url, trackInHistory: true)
                clipboardStore.addText(
                    item.url,
                    sourceApp: "CmdBar",
                    retentionDays: settings.clipboardRetentionDays
                )
                onDismiss?()
            } else {
                onDismiss?()
                Safari.openHistoryItem(item)
            }

        case .calculator(let calc):
            clipboardMonitor.copyToPasteboard(calc.formattedValue, trackInHistory: true)
            clipboardStore.addText(
                calc.formattedValue,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .unitConversion(let conversion):
            clipboardMonitor.copyToPasteboard(conversion.formattedOutput, trackInHistory: true)
            clipboardStore.addText(
                conversion.formattedOutput,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .app(let app):
            onDismiss?()
            apps.launch(app)

        case .calendarEvent(let event):
            onDismiss?()
            if copyOnly && event.meetingURL != nil {
                CalendarManager.joinMeeting(event: event)
            } else {
                CalendarManager.openInCalendar(event: event)
            }

        case .contact(let contact):
            if copyOnly {
                onDismiss?()
                contactsManager.openInContacts(contact)
            } else {
                activeContact = contact
                if query.isEmpty {
                    selectedIndex = 0
                    rebuildResults()
                } else {
                    query = ""
                    selectedIndex = 0
                }
            }

        case .contactField(let field):
            if field.kind == .openInContacts {
                onDismiss?()
                contactsManager.openInContacts(identifier: field.contactIdentifier)
            } else if copyOnly, field.actionURL != nil {
                onDismiss?()
                contactsManager.openActionURL(for: field)
            } else {
                clipboardMonitor.copyToPasteboard(field.value, trackInHistory: true)
                clipboardStore.addText(
                    field.value,
                    sourceApp: "CmdBar",
                    retentionDays: settings.clipboardRetentionDays
                )
                let shouldPaste = !copyOnly && settings.autoPasteOnSelect
                let target = previousApp
                onDismiss?()
                clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
            }

        case .menuBarItem(let item):
            let target = previousApp
            onDismiss?()
            MenuBar.trigger(item, targetApp: target)

        case .note(let note):
            onDismiss?()
            NotesManager.openInNotes(note: note)

        case .musicPlaylist(let playlist):
            if copyOnly {
                activeMusicPlaylist = playlist
                activeMusicAlbum = nil
                activeMusicArtist = nil
                musicManager.syncPlaylistOrderIfRunning(for: playlist)
                if query.isEmpty {
                    selectedIndex = 0
                    rebuildResults()
                } else {
                    query = ""
                    selectedIndex = 0
                }
            } else {
                onDismiss?()
                musicManager.playPlaylist(playlist)
            }

        case .musicAlbum(let album):
            if copyOnly {
                activeMusicPlaylist = nil
                activeMusicAlbum = album
                activeMusicArtist = nil
                if query.isEmpty {
                    selectedIndex = 0
                    rebuildResults()
                } else {
                    query = ""
                    selectedIndex = 0
                }
            } else {
                onDismiss?()
                musicManager.playAlbum(album)
            }

        case .musicArtist(let artist):
            if copyOnly {
                activeMusicPlaylist = nil
                activeMusicAlbum = nil
                activeMusicArtist = artist
                if query.isEmpty {
                    selectedIndex = 0
                    rebuildResults()
                } else {
                    query = ""
                    selectedIndex = 0
                }
            } else {
                onDismiss?()
                musicManager.playArtist(artist)
            }

        case .musicTrack(let track):
            onDismiss?()
            musicManager.playTrack(track, inPlaylist: activeMusicPlaylist)

        case .podcastShow(let show):
            if copyOnly {
                activePodcastShow = show
                podcastsManager.loadEpisodes(forShowID: show.id, query: "", force: true)
                if query.isEmpty {
                    selectedIndex = 0
                    rebuildResults()
                } else {
                    query = ""
                    selectedIndex = 0
                }
            } else {
                onDismiss?()
                PodcastsManager.openShow(show)
            }

        case .mapPlace(let place):
            if copyOnly {
                clipboardMonitor.copyToPasteboard(place.copyAddressText, trackInHistory: true)
                statusMessage = "Copied address"
            } else {
                onDismiss?()
                mapsManager.openPlaceInMaps(place)
            }

        case .podcastEpisode(let episode):
            onDismiss?()
            PodcastsManager.openEpisode(episode)

        case .mailMessage(let message):
            if copyOnly {
                let targetIsRead = !message.isRead
                let prevIndex = selectedIndex
                if let idx = mailMessages.firstIndex(where: { $0.id == message.id }) {
                    let updated = MailMessageItem(
                        id: message.id,
                        rowID: message.rowID,
                        messageIDHeader: message.messageIDHeader,
                        subject: message.subject,
                        senderName: message.senderName,
                        senderAddress: message.senderAddress,
                        snippet: message.snippet,
                        mailboxURL: message.mailboxURL,
                        folderName: message.folderName,
                        dateReceived: message.dateReceived,
                        isRead: targetIsRead,
                        isFlagged: message.isFlagged
                    )
                    if activeMailFilter == .unread && targetIsRead {
                        mailMessages.remove(at: idx)
                    } else {
                        mailMessages[idx] = updated
                    }
                    rebuildResults()
                    if !results.isEmpty {
                        selectedIndex = min(prevIndex, results.count - 1)
                    }
                }
                statusMessage = targetIsRead ? "Marked as read" : "Marked as unread"
                let manager = mailManager
                Task { [weak self] in
                    do {
                        try await Task.detached(priority: .userInitiated) {
                            try manager.setReadStatus(messageIDHeader: message.messageIDHeader, isRead: targetIsRead)
                        }.value
                        guard let self else { return }
                        self.onMailChanged?()
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        guard self.activeRootCommand == .mail, !self.isCreatingMailDraft else { return }
                        self.loadMailData(query: self.query)
                    } catch {
                        guard let self else { return }
                        self.statusMessage = error.localizedDescription
                        if self.activeRootCommand == .mail && !self.isCreatingMailDraft {
                            self.loadMailData(query: self.query)
                        }
                    }
                }
            } else {
                onDismiss?()
                MailManager.openInMail(message: message)
            }

        case .reminder(let item):
            if copyOnly {
                let prevIndex = selectedIndex
                do {
                    let nowCompleted = try remindersManager.toggleComplete(identifier: item.calendarItemIdentifier)
                    statusMessage = nowCompleted ? "Completed \"\(item.title)\"" : "Marked \"\(item.title)\" incomplete"
                    reminders.removeAll { $0.id == item.id }
                    rebuildResults()
                    if !results.isEmpty {
                        selectedIndex = min(prevIndex, results.count - 1)
                    }
                    loadRemindersData()
                } catch {
                    statusMessage = error.localizedDescription
                }
            } else {
                onDismiss?()
                RemindersManager.openInReminders(item: item)
            }

        case .file(let entry):
            onDismiss?()
            if copyOnly {
                files.revealInFinder(entry)
            } else {
                files.open(entry)
            }

        case .windowAction(let action):
            onDismiss?()
            let target = previousApp
            let centerW = settings.windowCenterWidthPercent
            let centerH = settings.windowCenterHeightPercent
            let cycleHalves = settings.windowCycleHalves
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                _ = Windows.applyLayout(
                    action,
                    to: target,
                    centerWidthPercent: centerW,
                    centerHeightPercent: centerH,
                    cycleHalves: cycleHalves
                )
            }

        case .openWindow(let window):
            if let targetApp = NSRunningApplication(processIdentifier: window.pid) {
                NSApp.yieldActivation(to: targetApp)
            }
            onDismiss?()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                Windows.focusWindow(window)
            }

        case .clipboard(let entry):
            clipboardMonitor.copyToPasteboard(entry: entry)
            clipboardStore.touch(id: entry.id)
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .generatorValue(let preview):
            copyAndPasteGeneratedValue(preview, copyOnly: copyOnly)

        case .timestampValue(let item):
            clipboardMonitor.copyToPasteboard(item.value, trackInHistory: true)
            clipboardStore.addText(
                item.value,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .colorValue(let item):
            clipboardMonitor.copyToPasteboard(item.value, trackInHistory: true)
            clipboardStore.addText(
                item.value,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .caseValue(let item):
            clipboardMonitor.copyToPasteboard(item.value, trackInHistory: true)
            clipboardStore.addText(
                item.value,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .hashValue(let item):
            clipboardMonitor.copyToPasteboard(item.value, trackInHistory: true)
            clipboardStore.addText(
                item.value,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .updateAvailable(let update):
            onDismiss?()
            NSWorkspace.shared.open(update.releaseURL)

        case .startTimer(let draft):
            timerManager.startTimer(duration: draft.duration, label: draft.label)
            let target = previousApp
            onDismiss?()
            target?.activate(options: [])

        case .activeTimer(let timer):
            let prevIndex = selectedIndex
            timerManager.togglePause(id: timer.id)
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }

        case .emoji(let item, let rendered):
            settings.recordEmojiUsage(item.id)
            clipboardMonitor.copyToPasteboard(rendered, trackInHistory: false)
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .stockWatchlist(let symbol, let name, let quote):
            guard !copyOnly else { return }
            openStockDetail(symbol: symbol, fallbackName: quote?.displayName ?? name)

        case .stockSearchMatch(let match):
            guard !copyOnly else { return }
            openStockDetail(symbol: match.symbol, fallbackName: match.name)

        case .weatherLocation(let location, let isCurrent, let forecast):
            if copyOnly {
                if let forecast {
                    copyWeatherSummary(location: location, forecast: forecast)
                }
            } else {
                openWeatherDetail(location: location, isCurrentLocation: isCurrent)
            }

        case .weatherSearchMatch(let location):
            guard !copyOnly else { return }
            openWeatherDetail(location: location, isCurrentLocation: false)

        case .scriptSource(let source):
            enterScriptSource(source)

        case .scriptItem(let item):
            if copyOnly {
                if let secondary = item.secondaryAction {
                    executeScriptAction(secondary, copyOnly: true)
                } else if let primary = item.action, primary.type == .copy {
                    executeScriptAction(primary, copyOnly: true)
                }
            } else if let primary = item.action {
                executeScriptAction(primary, copyOnly: false)
            }
        }
    }

    private func executeScriptAction(_ action: ScriptAction, copyOnly: Bool) {
        switch action.type {
        case .open:
            guard let target = action.target, !target.isEmpty else { return }
            onDismiss?()
            scripts.openTarget(target)

        case .copy:
            guard let text = action.text else { return }
            clipboardMonitor.copyToPasteboard(text, trackInHistory: true)
            clipboardStore.addText(
                text,
                sourceApp: "CmdBar",
                retentionDays: settings.clipboardRetentionDays
            )
            let shouldPaste = !copyOnly && settings.autoPasteOnSelect
            let target = previousApp
            onDismiss?()
            clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)

        case .run:
            guard let command = action.command, !command.isEmpty else { return }
            onDismiss?()
            scripts.runCommand(command)
        }
    }

    private func copyAndPasteGeneratedValue(_ preview: GeneratorPreview, copyOnly: Bool) {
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
    }

    func rebuildResults() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if let subcommand = activeGeneratorSubcommand {
            let preview = buildActiveGeneratorPreview(for: subcommand, lengthInput: trimmed)
            activeGeneratorPreview = preview
            results = [
                SearchResult(
                    id: preview.id,
                    title: preview.value,
                    subtitle: preview.label,
                    category: .developerTools,
                    symbolName: subcommand.symbolName,
                    appIcon: nil,
                    kind: .generatorValue(preview),
                    score: 20_000
                )
            ]
            selectedIndex = 0
            return
        }

        activeGeneratorPreview = nil

        if isShowingColorConverter {
            if let output = ColorConverter.convert(trimmed) {
                colorOutput = output
                results = output.items.enumerated().map { idx, item in
                    SearchResult(
                        id: item.id,
                        title: item.value,
                        subtitle: item.label,
                        category: .developerTools,
                        symbolName: ColorConverter.symbolName,
                        badge: "",
                        appIcon: nil,
                        kind: .colorValue(item),
                        score: 10_000 - idx
                    )
                }
                emptyStateMessage = nil
                emptyStateActionTitle = nil
            } else {
                colorOutput = nil
                results = []
                emptyStateMessage = trimmed.isEmpty
                    ? "Enter a color or pick one from the screen"
                    : "Unrecognized color format"
                emptyStateActionTitle = nil
            }
            if selectedIndex >= results.count {
                selectedIndex = max(0, results.count - 1)
            }
            return
        }

        if isShowingRegexTester {
            recomputeRegexResult()
            results = []
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            selectedIndex = 0
            return
        }

        if isShowingCronParser {
            recomputeCronResult()
            results = []
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            selectedIndex = 0
            return
        }

        if isShowingStringInspector {
            results = []
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            selectedIndex = 0
            return
        }

        if isShowingQRCodeGenerator {
            recomputeQRCode()
            results = []
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            selectedIndex = 0
            return
        }

        if isShowingHashGenerator {
            if hashFileURL != nil && !query.isEmpty {
                hashFileTask?.cancel()
                hashFileTask = nil
                hashFileURL = nil
                hashFileSizeBytes = nil
                isComputingFileHash = false
                hashErrorMessage = nil
            }
            recomputeHashResult()
            return
        }

        if isShowingCaseConverter {
            let items = CaseConverter.convert(trimmed)
            results = items.enumerated().map { idx, item in
                SearchResult(
                    id: item.id,
                    title: item.value,
                    subtitle: item.label,
                    category: .developerTools,
                    symbolName: CaseConverter.symbolName,
                    badge: "",
                    appIcon: nil,
                    kind: .caseValue(item),
                    score: 10_000 - idx
                )
            }
            if items.isEmpty {
                emptyStateMessage = trimmed.isEmpty
                    ? "Enter text to convert between cases"
                    : "Enter text with letters or numbers to convert"
            } else {
                emptyStateMessage = nil
            }
            emptyStateActionTitle = nil
            if selectedIndex >= results.count {
                selectedIndex = max(0, results.count - 1)
            }
            return
        }

        if isShowingTimestampConverter {
            let items = TimestampConverter.convert(trimmed)
            results = items.enumerated().map { idx, item in
                SearchResult(
                    id: item.id,
                    title: item.value,
                    subtitle: item.label,
                    category: .developerTools,
                    symbolName: TimestampConverter.symbolName,
                    badge: "",
                    appIcon: nil,
                    kind: .timestampValue(item),
                    score: 10_000 - idx
                )
            }
            emptyStateMessage = items.isEmpty ? "Enter a Unix timestamp, ISO 8601, or RFC 2822 date" : nil
            emptyStateActionTitle = nil
            if selectedIndex >= results.count {
                selectedIndex = max(0, results.count - 1)
            }
            return
        }

        if activeRootCommand == .files {
            scheduleFilesSearch(query: trimmed)
            return
        }

        fileSearchTask?.cancel()
        fileSearchTask = nil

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
        var items: [SearchResult] = []

        if let update = updateCheckService.availableUpdate {
            items.append(
                SearchResult(
                    id: "update-\(update.latestVersion)",
                    title: "Update Available: \(update.latestVersion)",
                    subtitle: "Current version: \(update.currentVersion)",
                    category: .update,
                    symbolName: "arrow.down.circle",
                    appIcon: nil,
                    kind: .updateAvailable(update),
                    score: 20_000
                )
            )
        }

        if settings.isCommandEnabled(.timer) {
            for (idx, timer) in timerManager.timers.enumerated() {
                items.append(
                    SearchResult(
                        id: "timer-\(timer.id.uuidString)",
                        title: timer.displayTitle,
                        subtitle: timer.displaySubtitle,
                        category: .timer,
                        symbolName: timer.isPaused ? "pause.circle" : "timer",
                        appIcon: nil,
                        kind: .activeTimer(timer),
                        score: 15_000 - idx
                    )
                )
            }
        }

        if settings.isCommandEnabled(.system), keepAwakeManager.isActive {
            items.append(
                SearchResult(
                    id: "keep-awake-active",
                    title: keepAwakeManager.displayTitle,
                    subtitle: keepAwakeManager.displaySubtitle,
                    category: .system,
                    symbolName: "cup.and.saucer.fill",
                    badge: "Active",
                    appIcon: nil,
                    kind: .activeKeepAwake,
                    score: 14_500
                )
            )
        }

        var displayedFavoriteIDs: Set<String> = []
        if !settings.favoriteCommandIDs.isEmpty {
            var favoriteItems: [SearchResult] = []
            for favID in settings.favoriteCommandIDs {
                if let resolved = resolveCommandResult(
                    id: favID,
                    score: 13_500 - favoriteItems.count,
                    allowContainerRootCommands: true,
                    idPrefix: "favorite-",
                    recentCommandID: nil,
                    favoriteCommandID: favID
                ) {
                    favoriteItems.append(resolved)
                    displayedFavoriteIDs.insert(favID)
                }
            }
            items.append(contentsOf: favoriteItems)
        }

        let recentLimit = settings.topCommandsLimit.rawValue
        if settings.topCommandsMode != .off, recentLimit > 0 {
            var recentItems: [SearchResult] = []
            for recentID in settings.rankedRecentCommandIDs() where !displayedFavoriteIDs.contains(recentID) {
                if let resolved = resolveCommandResult(
                    id: recentID,
                    score: 12_000 - recentItems.count,
                    allowContainerRootCommands: false,
                    idPrefix: "recent-",
                    recentCommandID: recentID,
                    favoriteCommandID: nil
                ) {
                    recentItems.append(resolved)
                    if recentItems.count >= recentLimit {
                        break
                    }
                }
            }
            items.append(contentsOf: recentItems)
        }

        let enabledCommands = RootCommand.allCases.filter { settings.isCommandEnabled($0) }
        items.append(contentsOf: enabledCommands.enumerated().map { idx, command in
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
        })
        return items
    }

    private func resolveCommandResult(
        id: String,
        score: Int,
        allowContainerRootCommands: Bool,
        idPrefix: String,
        recentCommandID: String?,
        favoriteCommandID: String?
    ) -> SearchResult? {
        guard let separatorIndex = id.firstIndex(of: ":") else { return nil }
        let prefix = id[..<separatorIndex]
        let value = String(id[id.index(after: separatorIndex)...])

        let base: SearchResult?
        switch prefix {
        case "root":
            guard let command = RootCommand(rawValue: value),
                  command != .settings,
                  (allowContainerRootCommands || command.isLeafCommand),
                  settings.isCommandEnabled(command)
            else { return nil }
            base = SearchResult(
                id: "root-\(command.id)",
                title: command.title,
                subtitle: command.subtitle,
                category: .command,
                symbolName: command.symbolName,
                appIcon: nil,
                kind: .rootCommand(command),
                score: score
            )

        case "ai":
            guard settings.isCommandEnabled(.ai),
                  let sub = AISubcommand(rawValue: value)
            else { return nil }
            base = SearchResult(
                id: "ai-sub-\(sub.id)",
                title: sub.rootTitle,
                subtitle: sub.subtitle,
                category: .ai,
                symbolName: sub.symbolName,
                appIcon: nil,
                kind: .aiSubcommand(sub),
                score: score
            )

        case "ai-action":
            guard settings.isCommandEnabled(.ai),
                  let uuid = UUID(uuidString: value),
                  let action = settings.aiQuickActions.first(where: { $0.id == uuid })
            else { return nil }
            base = SearchResult(
                id: "ai-qa-\(action.id.uuidString)",
                title: "AI: \(action.name)",
                subtitle: "AI Quick Action",
                category: .ai,
                symbolName: action.symbolName,
                appIcon: nil,
                kind: .aiQuickAction(action),
                score: score
            )

        case "developer-tools":
            guard settings.isCommandEnabled(.developerTools) else { return nil }
            if value.hasPrefix("generator-"),
               let sub = GeneratorSubcommand(rawValue: String(value.dropFirst("generator-".count)))
            {
                base = SearchResult(
                    id: "gen-sub-\(sub.id)",
                    title: sub.title,
                    subtitle: sub.subtitle,
                    category: .developerTools,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .generatorSubcommand(sub),
                    score: score
                )
            } else if value.hasPrefix("transform-"),
                      let sub = TransformSubcommand(rawValue: String(value.dropFirst("transform-".count)))
            {
                base = SearchResult(
                    id: "transform-sub-\(sub.id)",
                    title: sub.title,
                    subtitle: sub.subtitle,
                    category: .developerTools,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .transformSubcommand(sub),
                    score: score
                )
            } else if value == "timestamp" {
                base = SearchResult(
                    id: "dev-sub-timestamp",
                    title: TimestampConverter.title,
                    subtitle: TimestampConverter.subtitle,
                    category: .developerTools,
                    symbolName: TimestampConverter.symbolName,
                    appIcon: nil,
                    kind: .timestampConverterSubcommand,
                    score: score
                )
            } else if value == "cron" {
                base = SearchResult(
                    id: "dev-sub-cron",
                    title: CronParser.title,
                    subtitle: CronParser.subtitle,
                    category: .developerTools,
                    symbolName: CronParser.symbolName,
                    appIcon: nil,
                    kind: .cronParserSubcommand,
                    score: score
                )
            } else if value == "regex" {
                base = SearchResult(
                    id: "dev-sub-regex",
                    title: RegexTester.title,
                    subtitle: RegexTester.subtitle,
                    category: .developerTools,
                    symbolName: RegexTester.symbolName,
                    appIcon: nil,
                    kind: .regexTesterSubcommand,
                    score: score
                )
            } else if value == "color" {
                base = SearchResult(
                    id: "dev-sub-color",
                    title: ColorConverter.title,
                    subtitle: ColorConverter.subtitle,
                    category: .developerTools,
                    symbolName: ColorConverter.symbolName,
                    appIcon: nil,
                    kind: .colorConverterSubcommand,
                    score: score
                )
            } else if value == "case" {
                base = SearchResult(
                    id: "dev-sub-case",
                    title: CaseConverter.title,
                    subtitle: CaseConverter.subtitle,
                    category: .developerTools,
                    symbolName: CaseConverter.symbolName,
                    appIcon: nil,
                    kind: .caseConverterSubcommand,
                    score: score
                )
            } else if value == "hash" {
                base = SearchResult(
                    id: "dev-sub-hash",
                    title: HashGenerator.title,
                    subtitle: HashGenerator.subtitle,
                    category: .developerTools,
                    symbolName: HashGenerator.symbolName,
                    appIcon: nil,
                    kind: .hashGeneratorSubcommand,
                    score: score
                )
            } else if value == "qrcode" {
                base = SearchResult(
                    id: "dev-sub-qrcode",
                    title: QRCodeGenerator.title,
                    subtitle: QRCodeGenerator.subtitle,
                    category: .developerTools,
                    symbolName: QRCodeGenerator.symbolName,
                    appIcon: nil,
                    kind: .qrCodeGeneratorSubcommand,
                    score: score
                )
            } else if value == "string-inspector" {
                base = SearchResult(
                    id: "dev-sub-string-inspector",
                    title: StringInspector.title,
                    subtitle: StringInspector.subtitle,
                    category: .developerTools,
                    symbolName: StringInspector.symbolName,
                    appIcon: nil,
                    kind: .stringInspectorSubcommand,
                    score: score
                )
            } else {
                return nil
            }

        case "safari":
            guard settings.isCommandEnabled(.safari),
                  let sub = SafariSubcommand(rawValue: value)
            else { return nil }
            base = SearchResult(
                id: "safari-sub-\(sub.id)",
                title: sub.title,
                subtitle: sub.subtitle,
                category: .safari,
                symbolName: sub.symbolName,
                appIcon: nil,
                kind: .safariSubcommand(sub),
                score: score
            )

        case "window":
            guard settings.isCommandEnabled(.windows), value == "switch" else { return nil }
            base = SearchResult(
                id: "window-switch",
                title: "Window: Switch",
                subtitle: "Search and focus an open window",
                category: .openWindow,
                symbolName: "macwindow",
                appIcon: nil,
                kind: .windowSwitcher,
                score: score
            )

        case "window-layout":
            guard settings.isCommandEnabled(.windows),
                  let action = WindowLayoutAction(rawValue: value)
            else { return nil }
            base = SearchResult(
                id: "layout-\(action.id)",
                title: action.title,
                subtitle: action.subtitle,
                category: .windowAction,
                symbolName: action.symbolName,
                appIcon: nil,
                kind: .windowAction(action),
                score: score
            )

        case "app":
            guard settings.isCommandEnabled(.apps),
                  let app = apps.apps.first(where: { $0.id == value })
            else { return nil }
            base = SearchResult(
                id: "app-\(app.id)",
                title: app.name,
                subtitle: app.url.path,
                category: .app,
                symbolName: nil,
                appIcon: apps.icon(for: app),
                kind: .app(app),
                score: score
            )

        case "script":
            guard settings.isCommandEnabled(.scripts),
                  let source = scripts.sources.first(where: { $0.id == value })
            else { return nil }
            base = SearchResult(
                id: "script-source-\(source.id)",
                title: source.displayTitle,
                subtitle: source.subtitle,
                category: .script,
                symbolName: source.symbolName,
                appIcon: nil,
                kind: .scriptSource(source),
                score: score
            )

        case "quicklink":
            guard settings.isCommandEnabled(.quicklinks),
                  let uuid = UUID(uuidString: value),
                  let link = settings.quicklinks.first(where: { $0.id == uuid })
            else { return nil }
            if link.isParameterized {
                base = makeQuicklinkEntryResult(for: link, score: score)
            } else if let resolution = Quicklinks.resolve(link) {
                base = makeQuicklinkResolutionResult(for: resolution, score: score)
            } else {
                base = nil
            }

        case "system":
            guard settings.isCommandEnabled(.system),
                  let sub = SystemSubcommand(rawValue: value),
                  sub.confirmationPrompt == nil
            else { return nil }
            base = SearchResult(
                id: "system-sub-\(sub.id)",
                title: sub.title,
                subtitle: sub.subtitle,
                category: .system,
                symbolName: sub.systemImage,
                appIcon: nil,
                kind: .systemSubcommand(sub),
                score: score
            )

        case "system-pane":
            guard settings.isCommandEnabled(.system),
                  let pane = SystemCommands.systemSettingsPanes().first(where: { $0.id == value })
            else { return nil }
            base = SearchResult(
                id: pane.id,
                title: pane.title,
                subtitle: pane.subtitle,
                category: .system,
                symbolName: pane.symbolName ?? "gearshape",
                appIcon: SystemCommands.icon(for: pane),
                kind: .systemSettingsPane(pane),
                score: score
            )

        default:
            base = nil
        }

        guard let base else { return nil }
        return SearchResult(
            id: "\(idPrefix)\(base.id)",
            title: base.title,
            subtitle: base.subtitle,
            category: base.category,
            symbolName: base.symbolName,
            symbolColor: base.symbolColor,
            emojiGlyph: base.emojiGlyph,
            badge: base.badge,
            appIcon: base.appIcon,
            kind: base.kind,
            score: score,
            recentCommandID: recentCommandID,
            favoriteCommandID: favoriteCommandID
        )
    }

    /// Searches across root commands, random string subcommands, apps, window layouts, and built-in commands.
    /// Intentionally excludes individual clipboard history entries and open windows.
    private func buildRootSearchResults(query trimmed: String) -> [SearchResult] {
        var scored: [SearchResult] = []

        // 0. Inline Calculator & Unit / Epoch Converter
        if let calc = Calculator.evaluate(trimmed) {
            scored.append(
                SearchResult(
                    id: "calc-\(calc.expression)",
                    title: calc.formattedValue,
                    subtitle: "= \(calc.expression)",
                    category: .calculator,
                    symbolName: "plus.forwardslash.minus",
                    appIcon: nil,
                    kind: .calculator(calc),
                    score: 25_000
                )
            )
        } else {
            if CurrencyConverter.looksLikeCurrencyQuery(trimmed) {
                currencyRateStore.refreshIfNeeded()
            }
            let conversions = UnitConverter.convertAll(
                trimmed,
                currencyRates: currencyRateStore.cachedRates
            )
            for (index, conversion) in conversions.enumerated() {
                scored.append(
                    SearchResult(
                        id: "convert-\(conversion.query)-\(index)",
                        title: conversion.formattedOutput,
                        subtitle: conversion.subtitle,
                        category: .converter,
                        symbolName: "arrow.left.arrow.right",
                        appIcon: nil,
                        kind: .unitConversion(conversion),
                        score: 25_000 - index
                    )
                )
            }
        }

        // 0.5. Available Update
        if let update = updateCheckService.availableUpdate,
           let s = FuzzyMatcher.bestScore(
               query: trimmed,
               primary: "Update Available: \(update.latestVersion)",
               keywords: ["update", "upgrade", "release", "version", update.latestVersion]
           ) {
            scored.append(
                SearchResult(
                    id: "update-\(update.latestVersion)",
                    title: "Update Available: \(update.latestVersion)",
                    subtitle: "Current version: \(update.currentVersion)",
                    category: .update,
                    symbolName: "arrow.down.circle",
                    appIcon: nil,
                    kind: .updateAvailable(update),
                    score: s + 600
                )
            )
        }

        // 1. Root commands
        for command in RootCommand.allCases where settings.isCommandEnabled(command) {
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
                        score: s + 420
                    )
                )
            }
        }

        // 1b. AI subcommands & quick actions
        if settings.isCommandEnabled(.ai) {
            for sub in AISubcommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.rootTitle, keywords: sub.keywords) {
                    scored.append(
                        SearchResult(
                            id: "ai-sub-\(sub.id)",
                            title: sub.rootTitle,
                            subtitle: sub.subtitle,
                            category: .ai,
                            symbolName: sub.symbolName,
                            appIcon: nil,
                            kind: .aiSubcommand(sub),
                            score: s + 480
                        )
                    )
                }
            }
            for action in settings.aiQuickActions {
                let displayTitle = "AI: \(action.name)"
                let keywords = (action.builtInKind?.keywords ?? []) + ["ai", "quick", "action", action.name.lowercased()]
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: displayTitle, keywords: keywords) {
                    scored.append(
                        SearchResult(
                            id: "ai-qa-\(action.id.uuidString)",
                            title: displayTitle,
                            subtitle: "AI Quick Action",
                            category: .ai,
                            symbolName: action.symbolName,
                            appIcon: nil,
                            kind: .aiQuickAction(action),
                            score: s + 470
                        )
                    )
                }
            }
        }

        // 2. Developer Tools subcommands
        if settings.isCommandEnabled(.developerTools) {
            for sub in GeneratorSubcommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                    scored.append(
                        SearchResult(
                            id: "gen-sub-\(sub.id)",
                            title: sub.title,
                            subtitle: sub.subtitle,
                            category: .developerTools,
                            symbolName: sub.symbolName,
                            appIcon: nil,
                            kind: .generatorSubcommand(sub),
                            score: s + 480
                        )
                    )
                }
            }

            for sub in TransformSubcommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                    scored.append(
                        SearchResult(
                            id: "transform-sub-\(sub.id)",
                            title: sub.title,
                            subtitle: sub.subtitle,
                            category: .developerTools,
                            symbolName: sub.symbolName,
                            appIcon: nil,
                            kind: .transformSubcommand(sub),
                            score: s + 480
                        )
                    )
                }
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: TimestampConverter.title,
                keywords: TimestampConverter.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-timestamp",
                        title: TimestampConverter.title,
                        subtitle: TimestampConverter.subtitle,
                        category: .developerTools,
                        symbolName: TimestampConverter.symbolName,
                        appIcon: nil,
                        kind: .timestampConverterSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: CronParser.title,
                keywords: CronParser.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-cron",
                        title: CronParser.title,
                        subtitle: CronParser.subtitle,
                        category: .developerTools,
                        symbolName: CronParser.symbolName,
                        appIcon: nil,
                        kind: .cronParserSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: RegexTester.title,
                keywords: RegexTester.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-regex",
                        title: RegexTester.title,
                        subtitle: RegexTester.subtitle,
                        category: .developerTools,
                        symbolName: RegexTester.symbolName,
                        appIcon: nil,
                        kind: .regexTesterSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: ColorConverter.title,
                keywords: ColorConverter.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-color",
                        title: ColorConverter.title,
                        subtitle: ColorConverter.subtitle,
                        category: .developerTools,
                        symbolName: ColorConverter.symbolName,
                        appIcon: nil,
                        kind: .colorConverterSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: CaseConverter.title,
                keywords: CaseConverter.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-case",
                        title: CaseConverter.title,
                        subtitle: CaseConverter.subtitle,
                        category: .developerTools,
                        symbolName: CaseConverter.symbolName,
                        appIcon: nil,
                        kind: .caseConverterSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: HashGenerator.title,
                keywords: HashGenerator.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-hash",
                        title: HashGenerator.title,
                        subtitle: HashGenerator.subtitle,
                        category: .developerTools,
                        symbolName: HashGenerator.symbolName,
                        appIcon: nil,
                        kind: .hashGeneratorSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: QRCodeGenerator.title,
                keywords: QRCodeGenerator.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-qrcode",
                        title: QRCodeGenerator.title,
                        subtitle: QRCodeGenerator.subtitle,
                        category: .developerTools,
                        symbolName: QRCodeGenerator.symbolName,
                        appIcon: nil,
                        kind: .qrCodeGeneratorSubcommand,
                        score: s + 480
                    )
                )
            }

            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: StringInspector.title,
                keywords: StringInspector.keywords
            ) {
                scored.append(
                    SearchResult(
                        id: "dev-sub-string-inspector",
                        title: StringInspector.title,
                        subtitle: StringInspector.subtitle,
                        category: .developerTools,
                        symbolName: StringInspector.symbolName,
                        appIcon: nil,
                        kind: .stringInspectorSubcommand,
                        score: s + 480
                    )
                )
            }
        }

        // 3. Applications
        if settings.isCommandEnabled(.apps) {
            for app in apps.apps {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: app.name, keywords: [app.bundleIdentifier ?? ""]) {
                    scored.append(
                        SearchResult(
                            id: "app-\(app.id)",
                            title: app.name,
                            subtitle: app.url.path,
                            category: .app,
                            symbolName: nil,
                            appIcon: apps.icon(for: app),
                            kind: .app(app),
                            score: s + 400
                        )
                    )
                }
            }
        }

        // 4. Window Switch & Layout Actions
        if settings.isCommandEnabled(.windows) {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: "Window: Switch",
                keywords: ["window", "switch", "switcher", "focus"]
            ) {
                scored.append(
                    SearchResult(
                        id: "window-switch",
                        title: "Window: Switch",
                        subtitle: "Search and focus an open window",
                        category: .openWindow,
                        symbolName: "macwindow",
                        appIcon: nil,
                        kind: .windowSwitcher,
                        score: s + 480
                    )
                )
            }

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
                            score: s + 250
                        )
                    )
                }
            }
        }

        // 5b. System subcommands
        if settings.isCommandEnabled(.system) {
            for sub in SystemSubcommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                    scored.append(
                        SearchResult(
                            id: "system-sub-\(sub.id)",
                            title: sub.title,
                            subtitle: sub.subtitle,
                            category: .system,
                            symbolName: sub.systemImage,
                            appIcon: nil,
                            kind: .systemSubcommand(sub),
                            score: s + 480
                        )
                    )
                }
            }
        }

        // 5. Safari subcommands
        if settings.isCommandEnabled(.safari) {
            for sub in SafariSubcommand.allCases {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                    scored.append(
                        SearchResult(
                            id: "safari-sub-\(sub.id)",
                            title: sub.title,
                            subtitle: sub.subtitle,
                            category: .safari,
                            symbolName: sub.symbolName,
                            appIcon: nil,
                            kind: .safariSubcommand(sub),
                            score: s + 480
                        )
                    )
                }
            }
        }

        // 6. Custom Scripts
        if settings.isCommandEnabled(.scripts) {
            for source in scripts.sources {
                if let s = FuzzyMatcher.bestScore(
                    query: trimmed,
                    primary: source.title,
                    keywords: source.keywords + [source.id, "script", "scripts"]
                ) {
                    scored.append(
                        SearchResult(
                            id: "script-source-\(source.id)",
                            title: source.displayTitle,
                            subtitle: source.subtitle,
                            category: .script,
                            symbolName: source.symbolName,
                            appIcon: nil,
                            kind: .scriptSource(source),
                            score: s + 480
                        )
                    )
                }
            }
        }

        // 7. Quicklinks (inline alias + argument, and fuzzy title/alias search)
        if settings.isCommandEnabled(.quicklinks) {
            let inlineMatches = Quicklinks.matchInlineAlias(query: trimmed, in: settings.quicklinks)
            for (idx, resolution) in inlineMatches.enumerated() {
                scored.append(makeQuicklinkResolutionResult(for: resolution, score: 24_000 - idx))
            }

            let inlineIDs = Set(inlineMatches.map { $0.quicklink.id })
            for link in settings.quicklinks where !inlineIDs.contains(link.id) {
                var keywords = ["quicklink", "quicklinks"]
                if !link.normalizedAlias.isEmpty {
                    keywords.insert(link.normalizedAlias, at: 0)
                }
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: link.title, keywords: keywords) {
                    if link.isParameterized {
                        scored.append(makeQuicklinkEntryResult(for: link, score: s + 480))
                    } else if let resolution = Quicklinks.resolve(link) {
                        scored.append(makeQuicklinkResolutionResult(for: resolution, score: s + 480))
                    }
                }
            }
        }

        if scored.isEmpty {
            if settings.isCommandEnabled(.ai), settings.aiSearchFallback {
                scored.append(
                    SearchResult(
                        id: "ai-fallback",
                        title: "Ask AI: \"\(trimmed)\"",
                        subtitle: aiManager.label(for: aiManager.resolvedSelection(settings.aiDefaultModel)),
                        category: .ai,
                        symbolName: "sparkles",
                        appIcon: nil,
                        kind: .aiAskFallback(trimmed),
                        score: 200
                    )
                )
            }
            if settings.isCommandEnabled(.quicklinks) {
                let fallbacks = settings.quicklinks.filter(\.effectiveIsFallback)
                for (idx, link) in fallbacks.enumerated() {
                    if let resolution = Quicklinks.resolve(link, argument: trimmed) {
                        scored.append(makeQuicklinkResolutionResult(for: resolution, score: 100 - idx))
                    }
                }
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
        case .ai:
            return buildAIResults(query: trimmed)
        case .apps:
            return buildAppsResults(query: trimmed)
        case .calendar:
            return buildCalendarResults(query: trimmed)
        case .contacts:
            return buildContactsResults(query: trimmed)
        case .mail:
            return buildMailResults(query: trimmed)
        case .maps:
            return buildMapsResults(query: trimmed)
        case .menuBar:
            return buildMenuBarResults(query: trimmed)
        case .music:
            return buildMusicResults(query: trimmed)
        case .notes:
            return buildNotesResults(query: trimmed)
        case .podcasts:
            return buildPodcastsResults(query: trimmed)
        case .reminders:
            return buildRemindersResults(query: trimmed)
        case .files:
            return buildFilesResults(query: trimmed)
        case .developerTools:
            return activeTransformSubcommand == nil
                ? buildDeveloperToolsSubcommandResults(query: trimmed)
                : []
        case .clipboard:
            return buildClipboardResults(query: trimmed)
        case .windows:
            return buildWindowsResults(query: trimmed)
        case .safari:
            return buildSafariResults(query: trimmed)
        case .timer:
            return buildTimerResults(query: trimmed)
        case .translator:
            return []
        case .dictation:
            return []
        case .emoji:
            return buildEmojiResults(query: trimmed)
        case .scripts:
            return buildScriptsResults(query: trimmed)
        case .stocks:
            return buildStocksResults(query: trimmed)
        case .weather:
            return buildWeatherResults(query: trimmed)
        case .system:
            return buildSystemResults(query: trimmed)
        case .quicklinks:
            return buildQuicklinksResults(query: trimmed)
        case .settings:
            return []
        }
    }

    private func buildMenuBarResults(query trimmed: String) -> [SearchResult] {
        guard !menuBarItems.isEmpty else { return [] }

        if trimmed.isEmpty {
            return menuBarItems.enumerated().map { index, item in
                SearchResult(
                    id: item.id,
                    title: item.title,
                    subtitle: item.subtitle,
                    category: .menuBar,
                    symbolName: menuBarAppIcon == nil ? "menubar.rectangle" : nil,
                    badge: item.shortcutDisplay ?? "",
                    appIcon: menuBarAppIcon,
                    kind: .menuBarItem(item),
                    score: 10000 - index
                )
            }
        }

        var matches: [SearchResult] = []
        for item in menuBarItems {
            let titleScore = FuzzyMatcher.score(query: trimmed, candidate: item.title)
            let pathScore = FuzzyMatcher.score(query: trimmed, candidate: item.fullPath)

            let bestScore: Int?
            switch (titleScore, pathScore) {
            case let (t?, p?):
                bestScore = max(t + 200, p)
            case let (t?, nil):
                bestScore = t + 200
            case let (nil, p?):
                bestScore = p
            case (nil, nil):
                bestScore = nil
            }

            if let score = bestScore {
                matches.append(
                    SearchResult(
                        id: item.id,
                        title: item.title,
                        subtitle: item.subtitle,
                        category: .menuBar,
                        symbolName: menuBarAppIcon == nil ? "menubar.rectangle" : nil,
                        badge: item.shortcutDisplay ?? "",
                        appIcon: menuBarAppIcon,
                        kind: .menuBarItem(item),
                        score: score
                    )
                )
            }
        }

        return matches.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
    }

    private func buildEmojiResults(query trimmed: String) -> [SearchResult] {
        let skinTone = settings.emojiSkinTone
        let matches = emojiCatalog.search(query: trimmed, usage: settings.emojiUsage)
        return matches.map { match in
            let rendered = match.item.rendered(skinTone: skinTone)
            return SearchResult(
                id: "emoji-\(match.item.id)",
                title: match.item.name,
                subtitle: match.item.subtitle,
                category: .emoji,
                symbolName: nil,
                emojiGlyph: rendered,
                badge: match.isRecent ? "Recent" : match.item.category,
                appIcon: nil,
                kind: .emoji(match.item, rendered),
                score: match.score
            )
        }
    }

    private func buildScriptsResults(query trimmed: String) -> [SearchResult] {
        if let activeScriptSource {
            if isLoadingScript {
                return []
            }
            let visibleItems: [ScriptItem]
            if scriptFilterMode == .client, let filter = activeScriptFilter, !filter.isAll {
                visibleItems = scriptItems.filter { $0.filters.contains(filter.id) }
            } else {
                visibleItems = scriptItems
            }

            if !scriptItems.isEmpty {
                if visibleItems.isEmpty && trimmed.isEmpty, let filter = activeScriptFilter {
                    emptyStateMessage = "No items in \(filter.title)"
                    emptyStateActionTitle = nil
                    emptyStateAction = nil
                } else {
                    emptyStateMessage = nil
                    emptyStateActionTitle = nil
                    emptyStateAction = nil
                }
            }

            if trimmed.isEmpty {
                return visibleItems.enumerated().map { idx, item in
                    SearchResult(
                        id: "script-item-\(activeScriptSource.id)-\(item.id)-\(idx)",
                        title: item.title,
                        subtitle: item.subtitle,
                        category: .script,
                        symbolName: item.icon ?? activeScriptSource.symbolName,
                        symbolColor: item.iconColor,
                        badge: item.badge,
                        appIcon: nil,
                        kind: .scriptItem(item),
                        score: 10_000 - idx
                    )
                }
            }

            var scored: [SearchResult] = []
            for (idx, item) in visibleItems.enumerated() {
                var extraKeywords = item.keywords
                if !item.subtitle.isEmpty {
                    extraKeywords.append(item.subtitle)
                }
                if let badge = item.badge, !badge.isEmpty {
                    extraKeywords.append(badge)
                }
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: item.title, keywords: extraKeywords) {
                    scored.append(
                        SearchResult(
                            id: "script-item-\(activeScriptSource.id)-\(item.id)-\(idx)",
                            title: item.title,
                            subtitle: item.subtitle,
                            category: .script,
                            symbolName: item.icon ?? activeScriptSource.symbolName,
                            symbolColor: item.iconColor,
                            badge: item.badge,
                            appIcon: nil,
                            kind: .scriptItem(item),
                            score: s
                        )
                    )
                }
            }
            return scored.sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }

        if scripts.sources.isEmpty {
            emptyStateMessage = "No executable scripts found in \(scripts.directoryPath)"
            emptyStateActionTitle = "Open Scripts Settings"
            emptyStateAction = { [weak self] in
                self?.onDismiss?()
                self?.onOpenSettings?()
            }
            return []
        }

        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil

        if trimmed.isEmpty {
            return scripts.sources.enumerated().map { idx, source in
                SearchResult(
                    id: "script-source-\(source.id)",
                    title: source.displayTitle,
                    subtitle: source.subtitle,
                    category: .script,
                    symbolName: source.symbolName,
                    appIcon: nil,
                    kind: .scriptSource(source),
                    score: 10_000 - idx
                )
            }
        }

        return scripts.sources.compactMap { source in
            guard let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: source.title,
                keywords: source.keywords + [source.id, "script", "scripts"]
            ) else {
                return nil
            }
            return SearchResult(
                id: "script-source-\(source.id)",
                title: source.displayTitle,
                subtitle: source.subtitle,
                category: .script,
                symbolName: source.symbolName,
                appIcon: nil,
                kind: .scriptSource(source),
                score: s
            )
        }.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private func buildTimerResults(query trimmed: String) -> [SearchResult] {
        var items: [SearchResult] = []

        if !trimmed.isEmpty {
            if let draft = TimerDraft.parse(trimmed) {
                items.append(
                    SearchResult(
                        id: "timer-start-\(Int(draft.duration))-\(draft.label ?? "")",
                        title: draft.displayTitle,
                        subtitle: "Countdown timer",
                        category: .timer,
                        symbolName: "timer",
                        appIcon: nil,
                        kind: .startTimer(draft),
                        score: 20_000
                    )
                )
            }

            for timer in timerManager.timers {
                if let s = FuzzyMatcher.bestScore(
                    query: trimmed,
                    primary: timer.displayTitle,
                    keywords: [timer.label ?? "", timer.isPaused ? "paused" : "running"]
                ) {
                    items.append(
                        SearchResult(
                            id: "timer-\(timer.id.uuidString)",
                            title: timer.displayTitle,
                            subtitle: timer.displaySubtitle,
                            category: .timer,
                            symbolName: timer.isPaused ? "pause.circle" : "timer",
                            appIcon: nil,
                            kind: .activeTimer(timer),
                            score: s + 500
                        )
                    )
                }
            }
            return items
        }

        // Empty query: show active timers first, then quick-start presets
        for (idx, timer) in timerManager.timers.enumerated() {
            items.append(
                SearchResult(
                    id: "timer-\(timer.id.uuidString)",
                    title: timer.displayTitle,
                    subtitle: timer.displaySubtitle,
                    category: .timer,
                    symbolName: timer.isPaused ? "pause.circle" : "timer",
                    appIcon: nil,
                    kind: .activeTimer(timer),
                    score: 15_000 - idx
                )
            )
        }

        let presets = settings.timerPresets.compactMap { TimerDraft.parse($0) }
        for (idx, preset) in presets.enumerated() {
            items.append(
                SearchResult(
                    id: "timer-preset-\(idx)-\(Int(preset.duration))-\(preset.label ?? "")",
                    title: preset.displayTitle,
                    subtitle: "Quick preset",
                    category: .timer,
                    symbolName: "timer",
                    appIcon: nil,
                    kind: .startTimer(preset),
                    score: 10_000 - idx
                )
            )
        }

        return items
    }

    func enterQuicklink(_ link: Quicklink, fromRootSearch: Bool = false) {
        guard settings.isCommandEnabled(.quicklinks), link.isParameterized else { return }
        activeRootCommand = .quicklinks
        activeQuicklink = link
        enteredQuicklinkFromRootSearch = fromRootSearch
        emptyStateMessage = nil
        emptyStateActionTitle = nil
        emptyStateAction = nil
        statusMessage = nil
        if query.isEmpty {
            selectedIndex = 0
            rebuildResults()
        } else {
            query = ""
            selectedIndex = 0
        }
    }

    private func buildQuicklinksResults(query trimmed: String) -> [SearchResult] {
        if let active = activeQuicklink {
            guard !trimmed.isEmpty else {
                let param = active.placeholderName ?? "query"
                emptyStateMessage = "Type a \(param) for \(active.title)."
                return []
            }
            guard let resolution = Quicklinks.resolve(active, argument: trimmed) else {
                emptyStateMessage = "Invalid target template for \(active.title)."
                return []
            }
            emptyStateMessage = nil
            return [makeQuicklinkResolutionResult(for: resolution, score: 10_000)]
        }

        guard !settings.quicklinks.isEmpty else {
            emptyStateMessage = "No quicklinks configured. Add one in Settings → Quicklinks."
            return []
        }

        if trimmed.isEmpty {
            emptyStateMessage = nil
            return settings.quicklinks.enumerated().compactMap { idx, link in
                let score = 10_000 - idx
                if link.isParameterized {
                    return makeQuicklinkEntryResult(for: link, score: score)
                } else if let resolution = Quicklinks.resolve(link) {
                    return makeQuicklinkResolutionResult(for: resolution, score: score)
                }
                return nil
            }
        }

        var scored: [SearchResult] = []
        let inlineMatches = Quicklinks.matchInlineAlias(query: trimmed, in: settings.quicklinks)
        for (idx, resolution) in inlineMatches.enumerated() {
            scored.append(makeQuicklinkResolutionResult(for: resolution, score: 24_000 - idx))
        }

        let inlineIDs = Set(inlineMatches.map { $0.quicklink.id })
        for link in settings.quicklinks where !inlineIDs.contains(link.id) {
            var keywords: [String] = [link.target]
            if !link.normalizedAlias.isEmpty {
                keywords.insert(link.normalizedAlias, at: 0)
            }
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: link.title, keywords: keywords) {
                if link.isParameterized {
                    scored.append(makeQuicklinkEntryResult(for: link, score: s + 480))
                } else if let resolution = Quicklinks.resolve(link) {
                    scored.append(makeQuicklinkResolutionResult(for: resolution, score: s + 480))
                }
            }
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        emptyStateMessage = scored.isEmpty ? "No matching quicklinks" : nil
        return scored
    }

    private func makeQuicklinkEntryResult(for link: Quicklink, score: Int) -> SearchResult {
        SearchResult(
            id: "quicklink-entry-\(link.id.uuidString)",
            title: link.displayTitle,
            subtitle: link.displaySubtitle,
            category: .quicklink,
            symbolName: link.resolvedSymbolName,
            badge: link.normalizedAlias.isEmpty ? nil : link.normalizedAlias,
            appIcon: nil,
            kind: .quicklink(link),
            score: score
        )
    }

    private func makeQuicklinkResolutionResult(for resolution: QuicklinkResolution, score: Int) -> SearchResult {
        let link = resolution.quicklink
        let title: String
        if let arg = resolution.argument, !arg.isEmpty {
            title = "\(link.title): \(arg)"
        } else {
            title = link.displayTitle
        }
        return SearchResult(
            id: "quicklink-res-\(resolution.id)",
            title: title,
            subtitle: resolution.displayTarget,
            category: .quicklink,
            symbolName: link.resolvedSymbolName,
            badge: (!link.normalizedAlias.isEmpty && resolution.argument == nil) ? link.normalizedAlias : nil,
            appIcon: nil,
            kind: .quicklinkResolution(resolution),
            score: score
        )
    }

    private func buildSystemResults(query trimmed: String) -> [SearchResult] {
        if isBrowsingSystemProcesses {
            let sorted = SystemCommands.sortProcesses(systemProcesses, by: activeProcessSortOrder)
            if sorted.isEmpty {
                emptyStateMessage = "No running processes found"
                return []
            }

            func makeProcessResult(_ process: SystemProcessItem, score: Int) -> SearchResult {
                let icon = systemProcessIcons[process.pid]
                let badge: String
                switch activeProcessSortOrder {
                case .memory:
                    badge = process.formattedMemory
                case .cpu:
                    badge = process.formattedCPU
                case .name:
                    badge = ""
                }
                return SearchResult(
                    id: "process-\(process.pid)",
                    title: process.name,
                    subtitle: process.subtitle,
                    category: .system,
                    symbolName: icon == nil ? "terminal" : nil,
                    badge: badge,
                    appIcon: icon,
                    kind: .systemProcess(process),
                    score: score
                )
            }

            if trimmed.isEmpty {
                return sorted.enumerated().map { idx, process in
                    makeProcessResult(process, score: 100_000 - idx)
                }
            }

            var scored: [(result: SearchResult, sortIndex: Int)] = []
            for (idx, process) in sorted.enumerated() {
                let keywords = [String(process.pid), process.commandPath]
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: process.name, keywords: keywords) {
                    scored.append((makeProcessResult(process, score: s), idx))
                }
            }
            return scored
                .sorted { lhs, rhs in
                    if lhs.result.score != rhs.result.score {
                        return lhs.result.score > rhs.result.score
                    }
                    return lhs.sortIndex < rhs.sortIndex
                }
                .map(\.result)
        }

        if isBrowsingBluetoothDevices {
            if SystemCommands.currentBluetoothAccessState() == .denied {
                emptyStateMessage = "Bluetooth permission is required to list and connect paired devices."
                emptyStateActionTitle = "Open Bluetooth Settings"
                emptyStateAction = {
                    SystemCommands.openBluetoothPrivacySettings()
                }
                return []
            }

            if !bluetoothPoweredOn {
                return [
                    SearchResult(
                        id: "bluetooth-turn-on",
                        title: "Turn Bluetooth On",
                        subtitle: "Bluetooth is currently turned off",
                        category: .system,
                        symbolName: "antenna.radiowaves.left.and.right",
                        appIcon: nil,
                        kind: .bluetoothTurnOn,
                        score: 10_000
                    )
                ]
            }

            if bluetoothDevices.isEmpty {
                emptyStateMessage = "No paired Bluetooth devices found"
                return []
            }

            func makeBluetoothResult(_ device: BluetoothDeviceInfo, score: Int) -> SearchResult {
                let badge: String
                if bluetoothConnectingAddress == device.address {
                    badge = device.isConnected ? "Disconnecting…" : "Connecting…"
                } else if device.isConnected {
                    badge = "Connected"
                } else {
                    badge = ""
                }
                return SearchResult(
                    id: "bluetooth-\(device.id)",
                    title: device.name,
                    subtitle: device.subtitle,
                    category: .system,
                    symbolName: device.deviceType.symbolName,
                    badge: badge,
                    appIcon: nil,
                    kind: .bluetoothDevice(device),
                    score: score
                )
            }

            if trimmed.isEmpty {
                return bluetoothDevices.enumerated().map { idx, device in
                    makeBluetoothResult(device, score: 10_000 - idx)
                }
            }

            var scored: [SearchResult] = []
            for device in bluetoothDevices {
                let keywords = [
                    device.deviceType.displayName,
                    device.isConnected ? "connected" : "disconnected",
                ]
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: device.name, keywords: keywords) {
                    scored.append(makeBluetoothResult(device, score: s + (device.isConnected ? 10 : 0)))
                }
            }
            return scored.sorted { $0.score > $1.score }
        }

        if isShowingKeepAwake {
            var results: [SearchResult] = []

            if keepAwakeManager.isActive && trimmed.isEmpty {
                results.append(
                    SearchResult(
                        id: "keep-awake-active",
                        title: keepAwakeManager.displayTitle,
                        subtitle: keepAwakeManager.displaySubtitle,
                        category: .system,
                        symbolName: "cup.and.saucer.fill",
                        badge: "Active",
                        appIcon: nil,
                        kind: .activeKeepAwake,
                        score: 11_000
                    )
                )
            }

            if !trimmed.isEmpty, let draft = TimerDraft.parse(trimmed) {
                let formatted = TimerDraft.formatDuration(draft.duration)
                results.append(
                    SearchResult(
                        id: "keep-awake-custom-\(Int(draft.duration))",
                        title: "Keep Awake for \(formatted)",
                        subtitle: settings.keepAwakeAllowsDisplaySleep
                            ? "Prevent system sleep (display may sleep)"
                            : "Prevent display and system sleep",
                        category: .system,
                        symbolName: "cup.and.saucer",
                        badge: "",
                        appIcon: nil,
                        kind: .startKeepAwake(draft.duration),
                        score: 10_500
                    )
                )
            }

            let policySubtitle = settings.keepAwakeAllowsDisplaySleep
                ? "Prevent system sleep (display may sleep)"
                : "Prevent display and system sleep"

            if trimmed.isEmpty {
                for (idx, preset) in KeepAwakePreset.defaults.enumerated() {
                    let title = preset.duration == nil
                        ? "Keep Awake Indefinitely"
                        : "Keep Awake for \(preset.title)"
                    results.append(
                        SearchResult(
                            id: "keep-awake-preset-\(preset.id)",
                            title: title,
                            subtitle: policySubtitle,
                            category: .system,
                            symbolName: "cup.and.saucer",
                            badge: "",
                            appIcon: nil,
                            kind: .startKeepAwake(preset.duration),
                            score: 10_000 - idx
                        )
                    )
                }
                return results
            }

            for preset in KeepAwakePreset.defaults {
                let title = preset.duration == nil
                    ? "Keep Awake Indefinitely"
                    : "Keep Awake for \(preset.title)"
                let keywords = preset.duration == nil
                    ? ["indefinitely", "forever", "unlimited", "infinity"]
                    : [preset.id, preset.title]
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: title, keywords: keywords) {
                    results.append(
                        SearchResult(
                            id: "keep-awake-preset-\(preset.id)",
                            title: title,
                            subtitle: policySubtitle,
                            category: .system,
                            symbolName: "cup.and.saucer",
                            badge: "",
                            appIcon: nil,
                            kind: .startKeepAwake(preset.duration),
                            score: s
                        )
                    )
                }
            }
            return results.sorted { $0.score > $1.score }
        }

        if isBrowsingSystemSettings {
            if systemSettingsPanes.isEmpty {
                emptyStateMessage = "No System Settings panes found"
                return []
            }

            if trimmed.isEmpty {
                return systemSettingsPanes.enumerated().map { idx, pane in
                    SearchResult(
                        id: pane.id,
                        title: pane.title,
                        subtitle: pane.subtitle,
                        category: .system,
                        symbolName: pane.symbolName ?? "gearshape",
                        appIcon: SystemCommands.icon(for: pane),
                        kind: .systemSettingsPane(pane),
                        score: 10_000 - idx
                    )
                }
            }

            var scored: [SearchResult] = []
            for pane in systemSettingsPanes {
                if let s = FuzzyMatcher.bestScore(query: trimmed, primary: pane.title, keywords: pane.keywords) {
                    scored.append(
                        SearchResult(
                            id: pane.id,
                            title: pane.title,
                            subtitle: pane.subtitle,
                            category: .system,
                            symbolName: pane.symbolName ?? "gearshape",
                            appIcon: SystemCommands.icon(for: pane),
                            kind: .systemSettingsPane(pane),
                            score: s
                        )
                    )
                }
            }
            return scored.sorted { $0.score > $1.score }
        }

        if isSettingSystemVolume {
            let targetPercent: Int
            if let parsed = Int(trimmed) {
                targetPercent = min(100, max(0, parsed))
            } else {
                targetPercent = currentSystemVolumePercent
            }
            let symbol: String
            switch targetPercent {
            case 0: symbol = "speaker.slash"
            case 1..<45: symbol = "speaker.wave.1"
            case 45..<80: symbol = "speaker.wave.2"
            default: symbol = "speaker.wave.3"
            }
            return [
                SearchResult(
                    id: "system-set-volume-\(targetPercent)",
                    title: "Set Volume to \(targetPercent)%",
                    subtitle: "Current volume: \(currentSystemVolumePercent)%",
                    category: .system,
                    symbolName: symbol,
                    appIcon: nil,
                    kind: .setVolume(targetPercent),
                    score: 10_000
                )
            ]
        }

        if let direction = activeSystemAudioDirection {
            if audioDevices.isEmpty {
                emptyStateMessage = direction == .output
                    ? "No audio output devices found"
                    : "No audio input devices found"
                return []
            }

            if trimmed.isEmpty {
                return audioDevices.enumerated().map { idx, device in
                    SearchResult(
                        id: "audio-\(direction)-\(device.id)",
                        title: device.name,
                        subtitle: device.isDefault ? "Current default" : (direction == .output ? "Audio output" : "Audio input"),
                        category: .system,
                        symbolName: direction == .output ? "speaker.wave.2" : "mic",
                        badge: device.isDefault ? "Active" : "",
                        appIcon: nil,
                        kind: .audioDevice(device, direction),
                        score: 10_000 - idx
                    )
                }
            }

            var scored: [SearchResult] = []
            for device in audioDevices {
                if let s = FuzzyMatcher.score(query: trimmed, candidate: device.name) {
                    scored.append(
                        SearchResult(
                            id: "audio-\(direction)-\(device.id)",
                            title: device.name,
                            subtitle: device.isDefault ? "Current default" : (direction == .output ? "Audio output" : "Audio input"),
                            category: .system,
                            symbolName: direction == .output ? "speaker.wave.2" : "mic",
                            badge: device.isDefault ? "Active" : "",
                            appIcon: nil,
                            kind: .audioDevice(device, direction),
                            score: s + (device.isDefault ? 10 : 0)
                        )
                    )
                }
            }
            return scored.sorted { $0.score > $1.score }
        }

        if trimmed.isEmpty {
            return SystemSubcommand.allCases.enumerated().map { idx, sub in
                SearchResult(
                    id: "system-sub-\(sub.id)",
                    title: sub.shortTitle,
                    subtitle: sub.subtitle,
                    category: .system,
                    symbolName: sub.systemImage,
                    appIcon: nil,
                    kind: .systemSubcommand(sub),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for sub in SystemSubcommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.shortTitle, keywords: sub.keywords) {
                scored.append(
                    SearchResult(
                        id: "system-sub-\(sub.id)",
                        title: sub.shortTitle,
                        subtitle: sub.subtitle,
                        category: .system,
                        symbolName: sub.systemImage,
                        appIcon: nil,
                        kind: .systemSubcommand(sub),
                        score: s
                    )
                )
            }
        }
        return scored.sorted { $0.score > $1.score }
    }

    private func buildSafariResults(query trimmed: String) -> [SearchResult] {
        if let activeSafariSubcommand {
            switch activeSafariSubcommand {
            case .tabs:
                return buildSafariTabResults(query: trimmed)
            case .bookmarks:
                return buildSafariBookmarkResults(query: trimmed)
            case .readingList:
                return buildSafariReadingListResults(query: trimmed)
            case .history:
                return buildSafariHistoryResults(query: trimmed)
            }
        }

        if trimmed.isEmpty {
            return SafariSubcommand.allCases.enumerated().map { idx, sub in
                SearchResult(
                    id: "safari-sub-\(sub.id)",
                    title: sub.title,
                    subtitle: sub.subtitle,
                    category: .safari,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .safariSubcommand(sub),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for sub in SafariSubcommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                scored.append(
                    SearchResult(
                        id: "safari-sub-\(sub.id)",
                        title: sub.title,
                        subtitle: sub.subtitle,
                        category: .safari,
                        symbolName: sub.symbolName,
                        appIcon: nil,
                        kind: .safariSubcommand(sub),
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

    private func buildSafariTabResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return safariTabs.enumerated().map { idx, tab in
                SearchResult(
                    id: tab.id,
                    title: tab.title,
                    subtitle: tab.url.isEmpty ? "Window \(tab.windowIndex)" : tab.url,
                    category: .safari,
                    symbolName: "globe",
                    appIcon: nil,
                    kind: .safariTab(tab),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for tab in safariTabs {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: tab.title, keywords: [tab.url]) {
                scored.append(
                    SearchResult(
                        id: tab.id,
                        title: tab.title,
                        subtitle: tab.url.isEmpty ? "Window \(tab.windowIndex)" : tab.url,
                        category: .safari,
                        symbolName: "globe",
                        appIcon: nil,
                        kind: .safariTab(tab),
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

    private func buildSafariBookmarkResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return safariBookmarks.enumerated().map { idx, bookmark in
                let subtitle = bookmark.folderPath.map { "\($0) · \(bookmark.url)" } ?? bookmark.url
                return SearchResult(
                    id: bookmark.id,
                    title: bookmark.title,
                    subtitle: subtitle,
                    category: .safari,
                    symbolName: "bookmark",
                    appIcon: nil,
                    kind: .safariBookmark(bookmark),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for bookmark in safariBookmarks {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: bookmark.title,
                keywords: [bookmark.url, bookmark.folderPath ?? ""]
            ) {
                let subtitle = bookmark.folderPath.map { "\($0) · \(bookmark.url)" } ?? bookmark.url
                scored.append(
                    SearchResult(
                        id: bookmark.id,
                        title: bookmark.title,
                        subtitle: subtitle,
                        category: .safari,
                        symbolName: "bookmark",
                        appIcon: nil,
                        kind: .safariBookmark(bookmark),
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

    private func buildSafariReadingListResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return safariReadingList.enumerated().map { idx, item in
                SearchResult(
                    id: item.id,
                    title: item.title,
                    subtitle: item.url,
                    category: .safari,
                    symbolName: "eyeglasses",
                    appIcon: nil,
                    kind: .safariReadingListItem(item),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for item in safariReadingList {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: item.title,
                keywords: [item.url, item.previewText ?? ""]
            ) {
                scored.append(
                    SearchResult(
                        id: item.id,
                        title: item.title,
                        subtitle: item.url,
                        category: .safari,
                        symbolName: "eyeglasses",
                        appIcon: nil,
                        kind: .safariReadingListItem(item),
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

    private func buildSafariHistoryResults(query trimmed: String) -> [SearchResult] {
        let now = Date()
        if trimmed.isEmpty {
            return safariHistory.enumerated().map { idx, item in
                let relative = Safari.relativeTimestamp(for: item.lastVisitedAt, relativeTo: now)
                return SearchResult(
                    id: item.id,
                    title: item.title,
                    subtitle: "\(relative) · \(item.url)",
                    category: .safari,
                    symbolName: "clock",
                    appIcon: nil,
                    kind: .safariHistoryItem(item),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [(result: SearchResult, lastVisitedAt: Date)] = []
        for item in safariHistory {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: item.title,
                keywords: [item.url, "\(item.title) \(item.url)"]
            ) {
                let relative = Safari.relativeTimestamp(for: item.lastVisitedAt, relativeTo: now)
                scored.append(
                    (
                        result: SearchResult(
                            id: item.id,
                            title: item.title,
                            subtitle: "\(relative) · \(item.url)",
                            category: .safari,
                            symbolName: "clock",
                            appIcon: nil,
                            kind: .safariHistoryItem(item),
                            score: s
                        ),
                        lastVisitedAt: item.lastVisitedAt
                    )
                )
            }
        }
        scored.sort { lhs, rhs in
            if lhs.result.score != rhs.result.score { return lhs.result.score > rhs.result.score }
            if lhs.lastVisitedAt != rhs.lastVisitedAt { return lhs.lastVisitedAt > rhs.lastVisitedAt }
            return lhs.result.title.localizedCaseInsensitiveCompare(rhs.result.title) == .orderedAscending
        }
        return scored.map(\.result)
    }

    private func scheduleFilesSearch(query trimmed: String) {
        fileSearchTask?.cancel()
        fileSearchGeneration &+= 1
        let generation = fileSearchGeneration
        let snapshot = files.indexData
        let count = files.entryCount

        // Fast path for empty query or tiny indexes (e.g. unit tests): synchronous & instant
        if trimmed.isEmpty || count <= 2_000 {
            let matches = Files.search(indexData: snapshot, query: trimmed, limit: 50)
            results = mapFileMatches(matches)
            if selectedIndex >= results.count {
                selectedIndex = 0
            }
            return
        }

        fileSearchTask = Task.detached(priority: .userInitiated) {
            let matches = Files.search(indexData: snapshot, query: trimmed, limit: 50)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self,
                      self.activeRootCommand == .files,
                      self.fileSearchGeneration == generation
                else { return }
                self.results = self.mapFileMatches(matches)
                if self.selectedIndex >= self.results.count {
                    self.selectedIndex = 0
                }
            }
        }
    }

    private func mapFileMatches(_ matches: [(entry: FileEntry, score: Int)]) -> [SearchResult] {
        matches.map { item in
            SearchResult(
                id: "file-\(item.entry.id)",
                title: item.entry.name,
                subtitle: item.entry.displayPath,
                category: .file,
                symbolName: nil,
                appIcon: files.icon(for: item.entry),
                kind: .file(item.entry),
                score: item.score
            )
        }
    }

    private func buildFilesResults(query trimmed: String) -> [SearchResult] {
        mapFileMatches(Files.search(indexData: files.indexData, query: trimmed, limit: 50))
    }

    private func buildMusicResults(query trimmed: String) -> [SearchResult] {
        emptyStateActionTitle = nil
        emptyStateAction = nil

        if musicManager.isLoading && !musicManager.hasLoaded {
            emptyStateMessage = "Loading music library…"
            return []
        }

        switch musicManager.accessStatus {
        case .permissionDenied:
            emptyStateMessage = "Media & Apple Music access is required to browse your music library."
            emptyStateActionTitle = "Open Media & Apple Music Settings"
            emptyStateAction = {
                MusicManager.openMediaPrivacySettings()
            }
            return []
        case .error(let message):
            emptyStateMessage = message
            return []
        case .available, .empty:
            break
        }

        if let playlist = activeMusicPlaylist {
            return buildMusicTrackResults(
                playlist.tracks,
                query: trimmed,
                useCompactSubtitle: false,
                emptyMessage: trimmed.isEmpty ? "No songs in this playlist" : "No matching songs"
            )
        }

        if let album = activeMusicAlbum {
            return buildMusicTrackResults(
                album.tracks,
                query: trimmed,
                useCompactSubtitle: true,
                emptyMessage: trimmed.isEmpty ? "No songs in this album" : "No matching songs"
            )
        }

        if let artist = activeMusicArtist {
            return buildMusicTrackResults(
                artist.tracks,
                query: trimmed,
                useCompactSubtitle: false,
                emptyMessage: trimmed.isEmpty ? "No songs for this artist" : "No matching songs"
            )
        }

        switch activeMusicFilter {
        case .playlists:
            let playlists = musicManager.playlists
            if playlists.isEmpty {
                emptyStateMessage = "No playlists found"
                return []
            }
            if trimmed.isEmpty {
                return playlists.enumerated().map { idx, playlist in
                    SearchResult(
                        id: "music-playlist-\(playlist.id)",
                        title: playlist.name,
                        subtitle: playlist.subtitle,
                        category: .music,
                        symbolName: playlist.isSmart ? "gearshape.2" : "music.note.list",
                        appIcon: nil,
                        kind: .musicPlaylist(playlist),
                        score: 10_000 - idx
                    )
                }
            }
            var scored: [SearchResult] = []
            for playlist in playlists {
                if let s = FuzzyMatcher.score(query: trimmed, candidate: playlist.name) {
                    scored.append(
                        SearchResult(
                            id: "music-playlist-\(playlist.id)",
                            title: playlist.name,
                            subtitle: playlist.subtitle,
                            category: .music,
                            symbolName: playlist.isSmart ? "gearshape.2" : "music.note.list",
                            appIcon: nil,
                            kind: .musicPlaylist(playlist),
                            score: s
                        )
                    )
                }
            }
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            if scored.isEmpty { emptyStateMessage = "No matching playlists" }
            return scored

        case .songs:
            return buildMusicTrackResults(
                musicManager.tracks,
                query: trimmed,
                useCompactSubtitle: false,
                emptyMessage: trimmed.isEmpty ? "No songs in library" : "No matching songs"
            )

        case .albums:
            let albums = musicManager.albums
            if albums.isEmpty {
                emptyStateMessage = "No albums found"
                return []
            }
            if trimmed.isEmpty {
                return albums.prefix(200).enumerated().map { idx, album in
                    SearchResult(
                        id: "music-album-\(album.id)",
                        title: album.title,
                        subtitle: album.subtitle,
                        category: .music,
                        symbolName: "square.stack",
                        appIcon: nil,
                        kind: .musicAlbum(album),
                        score: 10_000 - idx
                    )
                }
            }
            var scored: [SearchResult] = []
            for album in albums {
                let titleScore = FuzzyMatcher.score(query: trimmed, candidate: album.title)
                let artistScore = FuzzyMatcher.score(query: trimmed, candidate: album.artist).map { $0 - 60 }
                if let best = [titleScore, artistScore].compactMap({ $0 }).max() {
                    scored.append(
                        SearchResult(
                            id: "music-album-\(album.id)",
                            title: album.title,
                            subtitle: album.subtitle,
                            category: .music,
                            symbolName: "square.stack",
                            appIcon: nil,
                            kind: .musicAlbum(album),
                            score: best
                        )
                    )
                }
            }
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            if scored.isEmpty { emptyStateMessage = "No matching albums" }
            return Array(scored.prefix(200))

        case .artists:
            let artists = musicManager.artists
            if artists.isEmpty {
                emptyStateMessage = "No artists found"
                return []
            }
            if trimmed.isEmpty {
                return artists.prefix(200).enumerated().map { idx, artist in
                    SearchResult(
                        id: "music-artist-\(artist.id)",
                        title: artist.name,
                        subtitle: artist.subtitle,
                        category: .music,
                        symbolName: "music.mic",
                        appIcon: nil,
                        kind: .musicArtist(artist),
                        score: 10_000 - idx
                    )
                }
            }
            var scored: [SearchResult] = []
            for artist in artists {
                if let s = FuzzyMatcher.score(query: trimmed, candidate: artist.name) {
                    scored.append(
                        SearchResult(
                            id: "music-artist-\(artist.id)",
                            title: artist.name,
                            subtitle: artist.subtitle,
                            category: .music,
                            symbolName: "music.mic",
                            appIcon: nil,
                            kind: .musicArtist(artist),
                            score: s
                        )
                    )
                }
            }
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            if scored.isEmpty { emptyStateMessage = "No matching artists" }
            return Array(scored.prefix(200))
        }
    }

    private func buildMusicTrackResults(
        _ tracks: [MusicTrack],
        query trimmed: String,
        useCompactSubtitle: Bool,
        emptyMessage: String
    ) -> [SearchResult] {
        if tracks.isEmpty {
            emptyStateMessage = emptyMessage
            return []
        }

        if trimmed.isEmpty {
            return tracks.prefix(200).enumerated().map { idx, track in
                SearchResult(
                    id: "music-track-\(track.id)-\(idx)",
                    title: track.title,
                    subtitle: useCompactSubtitle ? track.compactSubtitle : track.subtitle,
                    category: .music,
                    symbolName: "music.note",
                    appIcon: nil,
                    kind: .musicTrack(track),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for (idx, track) in tracks.enumerated() {
            let titleScore = FuzzyMatcher.score(query: trimmed, candidate: track.title)
            let artistScore = FuzzyMatcher.score(query: trimmed, candidate: track.artist).map { $0 - 60 }
            let albumScore = FuzzyMatcher.score(query: trimmed, candidate: track.album).map { $0 - 90 }
            if let best = [titleScore, artistScore, albumScore].compactMap({ $0 }).max() {
                scored.append(
                    SearchResult(
                        id: "music-track-\(track.id)-\(idx)",
                        title: track.title,
                        subtitle: useCompactSubtitle ? track.compactSubtitle : track.subtitle,
                        category: .music,
                        symbolName: "music.note",
                        appIcon: nil,
                        kind: .musicTrack(track),
                        score: best
                    )
                )
            }
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        if scored.isEmpty { emptyStateMessage = emptyMessage }
        return Array(scored.prefix(200))
    }

    private func buildPodcastsResults(query trimmed: String) -> [SearchResult] {
        emptyStateActionTitle = nil
        emptyStateAction = nil

        switch podcastsManager.accessStatus {
        case .permissionDenied:
            emptyStateMessage = "Full Disk Access is required to browse Apple Podcasts."
            emptyStateActionTitle = "Open Full Disk Access Settings"
            emptyStateAction = {
                Safari.openFullDiskAccessSettings()
            }
            return []
        case .databaseNotFound:
            emptyStateMessage = "Apple Podcasts library not found"
            return []
        case .error(let message):
            emptyStateMessage = message
            return []
        case .available:
            break
        }

        if let show = activePodcastShow {
            let episodes = podcastsManager.showEpisodes
            if episodes.isEmpty {
                emptyStateMessage = podcastsManager.isLoading
                    ? "Loading episodes…"
                    : (trimmed.isEmpty ? "No episodes for \(show.title)" : "No matching episodes")
                return []
            }
            return episodes.enumerated().map { idx, episode in
                SearchResult(
                    id: "podcast-episode-\(episode.id)",
                    title: episode.title,
                    subtitle: episode.showScopedSubtitle,
                    category: .podcasts,
                    symbolName: "waveform",
                    appIcon: nil,
                    kind: .podcastEpisode(episode),
                    score: 10_000 - idx
                )
            }
        }

        switch activePodcastsFilter {
        case .shows:
            let shows = podcastsManager.shows
            if shows.isEmpty {
                emptyStateMessage = podcastsManager.isLoading ? "Loading shows…" : "No followed shows found"
                return []
            }
            if trimmed.isEmpty {
                return shows.enumerated().map { idx, show in
                    SearchResult(
                        id: "podcast-show-\(show.id)",
                        title: show.title,
                        subtitle: show.subtitle,
                        category: .podcasts,
                        symbolName: "antenna.radiowaves.left.and.right",
                        appIcon: nil,
                        kind: .podcastShow(show),
                        score: 10_000 - idx
                    )
                }
            }
            var scored: [SearchResult] = []
            for show in shows {
                let titleScore = FuzzyMatcher.score(query: trimmed, candidate: show.title)
                let authorScore = FuzzyMatcher.score(query: trimmed, candidate: show.author).map { $0 - 60 }
                if let best = [titleScore, authorScore].compactMap({ $0 }).max() {
                    scored.append(
                        SearchResult(
                            id: "podcast-show-\(show.id)",
                            title: show.title,
                            subtitle: show.subtitle,
                            category: .podcasts,
                            symbolName: "antenna.radiowaves.left.and.right",
                            appIcon: nil,
                            kind: .podcastShow(show),
                            score: best
                        )
                    )
                }
            }
            scored.sort { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            if scored.isEmpty { emptyStateMessage = "No matching shows" }
            return scored

        case .episodes:
            let episodes = podcastsManager.episodes
            if episodes.isEmpty {
                emptyStateMessage = podcastsManager.isLoading
                    ? "Loading episodes…"
                    : (trimmed.isEmpty ? "No episodes found" : "No matching episodes")
                return []
            }
            return episodes.enumerated().map { idx, episode in
                SearchResult(
                    id: "podcast-episode-\(episode.id)",
                    title: episode.title,
                    subtitle: episode.subtitle,
                    category: .podcasts,
                    symbolName: "waveform",
                    appIcon: nil,
                    kind: .podcastEpisode(episode),
                    score: 10_000 - idx
                )
            }
        }
    }

    // MARK: - Maps

    func enterMaps() {
        mapsPlacesSearchTask?.cancel()
        mapsPlacesSearchTask = nil
        mapsDirectionsTask?.cancel()
        mapsDirectionsTask = nil
        mapsManager.clearPlaces()
        mapsManager.clearDirections()
        mapsManager.clearAutocomplete()
        mapsDirectionsFromPlaces = false
        mapsSelectedRouteIndex = 0
        lastMapsDirectionsKey = nil
        activeMapsViewMode = settings.mapsDefaultView
        mapsTransportMode = settings.mapsDefaultTransport
        mapsOriginText = ""
        mapsDestinationText = ""
        mapsActiveDirectionsField = MapsManager.currentLocationAccessState() == .authorized ? .destination : .origin
        if MapsManager.currentLocationAccessState() == .authorized {
            Task { [weak self] in
                guard let self else { return }
                _ = await self.mapsManager.fetchCurrentLocation()
                if self.isShowingMapsPlaces && self.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.selectedIndex = 0
                    self.rebuildResults()
                }
            }
        }
    }

    func cycleMapsViewMode(by delta: Int) {
        guard activeRootCommand == .maps else { return }
        let modes = MapsViewMode.allCases
        guard let currentIndex = modes.firstIndex(of: activeMapsViewMode) else { return }
        let nextIndex = (currentIndex + delta + modes.count) % modes.count
        activeMapsViewMode = modes[nextIndex]
    }

    func scheduleMapsPlacesSearch(query rawQuery: String) {
        mapsPlacesSearchTask?.cancel()
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            mapsManager.clearPlaces()
            return
        }
        mapsPlacesSearchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self, self.isShowingMapsPlaces else { return }
            await self.mapsManager.searchPlacesForUI(query: trimmed)
        }
    }

    func openDirectionsToSelectedPlace() {
        guard let place = selectedMapPlace else { return }
        mapsDirectionsFromPlaces = true
        mapsOriginText = ""
        mapsDestinationText = place.isCurrentLocation ? "" : place.copyAddressText
        mapsSelectedRouteIndex = 0
        lastMapsDirectionsKey = nil
        mapsManager.clearDirections()
        mapsManager.clearAutocomplete()
        activeMapsViewMode = .directions
        if place.isCurrentLocation {
            mapsActiveDirectionsField = .destination
        } else if MapsManager.currentLocationAccessState() == .authorized {
            mapsActiveDirectionsField = .destination
            triggerMapsDirectionsCalculation()
        } else {
            mapsActiveDirectionsField = .origin
        }
    }

    func updateMapsDirectionsField(_ field: MapsDirectionsField, text: String) {
        let previous = (field == .origin) ? mapsOriginText : mapsDestinationText
        guard text != previous else { return }
        mapsActiveDirectionsField = field
        mapsSelectedSuggestionIndex = 0
        switch field {
        case .origin:
            mapsOriginText = text
        case .destination:
            mapsDestinationText = text
        }
        mapsManager.updateAutocomplete(query: text)
    }

    func selectMapsSuggestion(_ suggestion: MapPlaceSuggestion) {
        mapsSelectedSuggestionIndex = 0
        switch mapsActiveDirectionsField {
        case .origin:
            mapsOriginText = suggestion.fullQuery
            if mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                mapsActiveDirectionsField = .destination
            }
        case .destination:
            mapsDestinationText = suggestion.fullQuery
        }
        mapsManager.clearAutocomplete()
        if !mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           !mapsOriginText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || MapsManager.currentLocationAccessState() == .authorized {
            triggerMapsDirectionsCalculation()
        }
    }

    func dismissMapsSuggestions() {
        mapsSelectedSuggestionIndex = 0
        mapsManager.clearAutocomplete()
    }

    func moveMapsSuggestionSelection(delta: Int) {
        let count = mapsSuggestions.count
        if count > 0 {
            let clamped = min(max(0, mapsSelectedSuggestionIndex), count - 1)
            mapsSelectedSuggestionIndex = (clamped + delta + count) % count
        } else {
            mapsActiveDirectionsField = (mapsActiveDirectionsField == .origin) ? .destination : .origin
        }
    }

    func toggleMapsDirectionsFocus() {
        mapsSelectedSuggestionIndex = 0
        mapsManager.clearAutocomplete()
        mapsActiveDirectionsField = (mapsActiveDirectionsField == .origin) ? .destination : .origin
    }

    func swapMapsDirectionsEndpoints() {
        mapsManager.clearAutocomplete()
        let oldOrigin = mapsOriginText
        mapsOriginText = mapsDestinationText
        mapsDestinationText = oldOrigin
        lastMapsDirectionsKey = nil
        if !mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            triggerMapsDirectionsCalculation()
        }
    }

    func setMapsTransportMode(_ mode: MapsTransportMode) {
        guard mapsTransportMode != mode else { return }
        mapsTransportMode = mode
        lastMapsDirectionsKey = nil
        if !mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            triggerMapsDirectionsCalculation()
        }
    }

    func selectMapsRoute(index: Int) {
        guard let routes = mapsDirectionsResult?.routes, routes.indices.contains(index) else { return }
        mapsSelectedRouteIndex = index
    }

    func mapsDirectionsInputKey() -> String {
        let o = mapsOriginText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let d = mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "\(o)|\(d)|\(mapsTransportMode.rawValue)"
    }

    func triggerMapsDirectionsCalculation() {
        mapsManager.clearAutocomplete()
        mapsDirectionsTask?.cancel()
        let dest = mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !dest.isEmpty else {
            mapsManager.clearDirections()
            lastMapsDirectionsKey = nil
            return
        }
        let origin = mapsOriginText.trimmingCharacters(in: .whitespacesAndNewlines)
        let mode = mapsTransportMode
        let requestKey = mapsDirectionsInputKey()
        mapsSelectedRouteIndex = 0
        mapsDirectionsTask = Task { [weak self] in
            guard let self else { return }
            await self.mapsManager.calculateDirectionsForUI(
                originQuery: origin.isEmpty ? nil : origin,
                destinationQuery: dest,
                transportMode: mode
            )
            guard !Task.isCancelled, self.isShowingMapsDirections else { return }
            if self.mapsManager.directionsResult != nil {
                self.lastMapsDirectionsKey = requestKey
            }
        }
    }

    func handleMapsDirectionsReturn() {
        if !mapsSuggestions.isEmpty {
            let idx = min(max(0, mapsSelectedSuggestionIndex), mapsSuggestions.count - 1)
            selectMapsSuggestion(mapsSuggestions[idx])
            return
        }
        if mapsActiveDirectionsField == .origin
            && mapsDestinationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            mapsActiveDirectionsField = .destination
            return
        }
        let currentKey = mapsDirectionsInputKey()
        if mapsDirectionsResult != nil && lastMapsDirectionsKey == currentKey {
            openMapsDirections()
        } else {
            triggerMapsDirectionsCalculation()
        }
    }

    func openMapsDirections() {
        guard let result = mapsDirectionsResult else { return }
        onDismiss?()
        mapsManager.openDirectionsInMaps(result)
    }

    func copyMapsDirectionsSummary() {
        guard let result = mapsDirectionsResult, let route = selectedMapsRoute else { return }
        let summary = route.copySummary(
            originName: result.origin.name,
            destinationName: result.destination.name
        )
        clipboardMonitor.copyToPasteboard(summary, trackInHistory: true)
        statusMessage = "Copied route summary"
    }

    private func buildMapsResults(query trimmed: String) -> [SearchResult] {
        guard activeMapsViewMode == .places else {
            emptyStateMessage = nil
            return []
        }

        if trimmed.isEmpty {
            if MapsManager.currentLocationAccessState() == .authorized {
                if let current = mapsManager.cachedLocation {
                    let place = current.asMapPlace()
                    emptyStateMessage = nil
                    return [
                        SearchResult(
                            id: "map-place-\(place.id)",
                            title: place.name,
                            subtitle: place.formattedAddress,
                            category: .maps,
                            symbolName: place.symbolName,
                            badge: nil,
                            appIcon: nil,
                            kind: .mapPlace(place),
                            score: 1000
                        )
                    ]
                }
                if mapsManager.isFetchingLocation {
                    emptyStateMessage = "Locating…"
                    return []
                }
            }
            emptyStateMessage = "Type a place, address, or point of interest to search"
            return []
        }

        if mapsManager.isSearchingPlaces && mapsManager.places.isEmpty {
            emptyStateMessage = "Searching places…"
            return []
        }

        if let error = mapsManager.placesError {
            emptyStateMessage = error
            return []
        }

        if mapsManager.places.isEmpty {
            emptyStateMessage = "No matching places found"
            return []
        }

        emptyStateMessage = nil
        return mapsManager.places.enumerated().map { index, place in
            SearchResult(
                id: "map-place-\(place.id)",
                title: place.name,
                subtitle: place.subtitleText,
                category: .maps,
                symbolName: place.symbolName,
                badge: place.category,
                appIcon: nil,
                kind: .mapPlace(place),
                score: 1000 - index
            )
        }
    }

    private func buildMailResults(query trimmed: String) -> [SearchResult] {
        if emptyStateActionTitle != nil {
            return []
        }

        if mailMessages.isEmpty {
            if isLoadingMail {
                emptyStateMessage = "Loading messages…"
            } else if !trimmed.isEmpty {
                emptyStateMessage = "No matching messages"
            } else {
                switch activeMailFilter {
                case .inbox: emptyStateMessage = "No messages in Inbox"
                case .unread: emptyStateMessage = "No unread messages"
                case .flagged: emptyStateMessage = "No flagged messages"
                case .sent: emptyStateMessage = "No sent messages"
                case .all: emptyStateMessage = "No messages found"
                }
            }
            return []
        }

        let now = Date()
        return mailMessages.enumerated().map { idx, message in
            let symbolName: String
            let symbolColor: ScriptIconColor?
            if message.isFlagged {
                symbolName = "flag.fill"
                symbolColor = .orange
            } else if !message.isRead {
                symbolName = "envelope.badge"
                symbolColor = .blue
            } else {
                symbolName = "envelope.open"
                symbolColor = nil
            }
            return SearchResult(
                id: "mail-\(message.id)",
                title: message.subject,
                subtitle: message.formattedSubtitle(relativeTo: now),
                category: .mail,
                symbolName: symbolName,
                symbolColor: symbolColor,
                badge: message.folderName,
                appIcon: nil,
                kind: .mailMessage(message),
                score: 10_000 - idx
            )
        }
    }

    private func buildNotesResults(query trimmed: String) -> [SearchResult] {
        if emptyStateActionTitle != nil {
            return []
        }

        let filtered = activeNotesFolderName.map { folder in
            notes.filter { $0.folderName == folder }
        } ?? notes

        if filtered.isEmpty {
            if let folder = activeNotesFolderName {
                emptyStateMessage = "No notes in \"\(folder)\""
            } else {
                emptyStateMessage = "No notes found"
            }
            return []
        }

        let now = Date()
        if trimmed.isEmpty {
            return filtered.enumerated().map { idx, note in
                SearchResult(
                    id: "note-\(note.id)",
                    title: note.title,
                    subtitle: note.formattedSubtitle(relativeTo: now),
                    category: .notes,
                    symbolName: note.isLocked ? "lock" : (note.isPinned ? "pin" : "note.text"),
                    badge: note.folderName,
                    appIcon: nil,
                    kind: .note(note),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for note in filtered {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: note.title,
                keywords: note.searchKeywords
            ) {
                scored.append(
                    SearchResult(
                        id: "note-\(note.id)",
                        title: note.title,
                        subtitle: note.formattedSubtitle(relativeTo: now),
                        category: .notes,
                        symbolName: note.isLocked ? "lock" : (note.isPinned ? "pin" : "note.text"),
                        badge: note.folderName,
                        appIcon: nil,
                        kind: .note(note),
                        score: s
                    )
                )
            }
        }
        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private func buildRemindersResults(query trimmed: String) -> [SearchResult] {
        guard remindersManager.accessState == .authorized else {
            return []
        }

        if isLoadingReminders && reminders.isEmpty {
            emptyStateMessage = "Loading reminders…"
            return []
        }

        let now = Date()
        if reminders.isEmpty {
            emptyStateMessage = "No reminders in \(activeRemindersFilter.title.lowercased())"
            return []
        }

        if trimmed.isEmpty {
            return reminders.enumerated().map { idx, item in
                SearchResult(
                    id: "rem-\(item.id)",
                    title: item.title,
                    subtitle: item.formattedSubtitle(relativeTo: now),
                    category: .reminders,
                    symbolName: item.isCompleted ? "checkmark.circle.fill" : "circle",
                    badge: item.listTitle,
                    appIcon: nil,
                    kind: .reminder(item),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for item in reminders {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: item.title,
                keywords: item.searchKeywords(relativeTo: now)
            ) {
                scored.append(
                    SearchResult(
                        id: "rem-\(item.id)",
                        title: item.title,
                        subtitle: item.formattedSubtitle(relativeTo: now),
                        category: .reminders,
                        symbolName: item.isCompleted ? "checkmark.circle.fill" : "circle",
                        badge: item.listTitle,
                        appIcon: nil,
                        kind: .reminder(item),
                        score: s
                    )
                )
            }
        }
        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private func buildContactsResults(query trimmed: String) -> [SearchResult] {
        guard contactsManager.accessState == .authorized else {
            return []
        }

        if let contact = activeContact {
            let fields = contact.fieldItems()
            if trimmed.isEmpty {
                return fields.enumerated().map { idx, field in
                    SearchResult(
                        id: "contact-field-\(field.id)",
                        title: field.value,
                        subtitle: field.kind == .openInContacts ? "Open in Apple Contacts" : field.label,
                        category: .contacts,
                        symbolName: field.kind.symbolName,
                        badge: field.kind == .openInContacts ? "" : field.label,
                        appIcon: nil,
                        kind: .contactField(field),
                        score: 10_000 - idx
                    )
                }
            }

            var scored: [SearchResult] = []
            for field in fields {
                if let s = FuzzyMatcher.bestScore(
                    query: trimmed,
                    primary: field.value,
                    keywords: [field.label, field.kind.rawValue]
                ) {
                    scored.append(
                        SearchResult(
                            id: "contact-field-\(field.id)",
                            title: field.value,
                            subtitle: field.kind == .openInContacts ? "Open in Apple Contacts" : field.label,
                            category: .contacts,
                            symbolName: field.kind.symbolName,
                            badge: field.kind == .openInContacts ? "" : field.label,
                            appIcon: nil,
                            kind: .contactField(field),
                            score: s
                        )
                    )
                }
            }
            if scored.isEmpty {
                emptyStateMessage = "No matching fields"
            }
            return scored.sorted { $0.score > $1.score }
        }

        let matched = contactsManager.search(query: trimmed)
        if matched.isEmpty {
            if contactsManager.isLoading && !contactsManager.hasLoadedOnce {
                emptyStateMessage = "Loading contacts…"
            } else if trimmed.isEmpty {
                emptyStateMessage = "No contacts found"
            } else {
                emptyStateMessage = "No matching contacts"
            }
            return []
        }

        return matched.enumerated().map { idx, contact in
            SearchResult(
                id: "contact-\(contact.id)",
                title: contact.displayName,
                subtitle: contact.subtitle,
                category: .contacts,
                symbolName: "person.crop.circle",
                badge: "",
                appIcon: nil,
                kind: .contact(contact),
                score: 10_000 - idx
            )
        }
    }

    private func buildCalendarResults(query trimmed: String) -> [SearchResult] {
        guard calendarManager.accessState == .authorized else {
            return []
        }

        let now = Date()
        if calendarEvents.isEmpty {
            emptyStateMessage = "No events for \(activeCalendarRange.title.lowercased())"
            return []
        }

        if trimmed.isEmpty {
            return calendarEvents.enumerated().map { idx, event in
                SearchResult(
                    id: "cal-\(event.id)",
                    title: event.title,
                    subtitle: event.formattedSubtitle(relativeTo: now, includeDay: false),
                    category: .calendar,
                    symbolName: event.meetingURL != nil ? "video" : "calendar",
                    badge: event.calendarTitle,
                    appIcon: nil,
                    kind: .calendarEvent(event),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for event in calendarEvents {
            if let s = FuzzyMatcher.bestScore(
                query: trimmed,
                primary: event.title,
                keywords: event.searchKeywords(relativeTo: now)
            ) {
                scored.append(
                    SearchResult(
                        id: "cal-\(event.id)",
                        title: event.title,
                        subtitle: event.formattedSubtitle(relativeTo: now),
                        category: .calendar,
                        symbolName: event.meetingURL != nil ? "video" : "calendar",
                        badge: event.calendarTitle,
                        appIcon: nil,
                        kind: .calendarEvent(event),
                        score: s
                    )
                )
            }
        }
        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    private func buildAppsResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            return apps.apps.enumerated().map { idx, app in
                SearchResult(
                    id: "app-\(app.id)",
                    title: app.name,
                    subtitle: app.url.path,
                    category: .app,
                    symbolName: nil,
                    appIcon: apps.icon(for: app),
                    kind: .app(app),
                    score: 10_000 - idx
                )
            }
        }

        var scored: [SearchResult] = []
        for app in apps.apps {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: app.name, keywords: [app.bundleIdentifier ?? ""]) {
                scored.append(
                    SearchResult(
                        id: "app-\(app.id)",
                        title: app.name,
                        subtitle: app.url.path,
                        category: .app,
                        symbolName: nil,
                        appIcon: apps.icon(for: app),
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

    private func buildDeveloperToolsSubcommandResults(query trimmed: String) -> [SearchResult] {
        if trimmed.isEmpty {
            var all: [SearchResult] = GeneratorSubcommand.allCases.map { sub in
                SearchResult(
                    id: "gen-sub-\(sub.id)",
                    title: sub.title,
                    subtitle: subcommandSubtitle(sub),
                    category: .developerTools,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .generatorSubcommand(sub),
                    score: 10_000
                )
            }
            all.append(contentsOf: TransformSubcommand.allCases.map { sub in
                SearchResult(
                    id: "transform-sub-\(sub.id)",
                    title: sub.title,
                    subtitle: sub.subtitle,
                    category: .developerTools,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .transformSubcommand(sub),
                    score: 10_000
                )
            })
            all.append(
                SearchResult(
                    id: "dev-sub-timestamp",
                    title: TimestampConverter.title,
                    subtitle: TimestampConverter.subtitle,
                    category: .developerTools,
                    symbolName: TimestampConverter.symbolName,
                    appIcon: nil,
                    kind: .timestampConverterSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-cron",
                    title: CronParser.title,
                    subtitle: CronParser.subtitle,
                    category: .developerTools,
                    symbolName: CronParser.symbolName,
                    appIcon: nil,
                    kind: .cronParserSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-regex",
                    title: RegexTester.title,
                    subtitle: RegexTester.subtitle,
                    category: .developerTools,
                    symbolName: RegexTester.symbolName,
                    appIcon: nil,
                    kind: .regexTesterSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-color",
                    title: ColorConverter.title,
                    subtitle: ColorConverter.subtitle,
                    category: .developerTools,
                    symbolName: ColorConverter.symbolName,
                    appIcon: nil,
                    kind: .colorConverterSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-case",
                    title: CaseConverter.title,
                    subtitle: CaseConverter.subtitle,
                    category: .developerTools,
                    symbolName: CaseConverter.symbolName,
                    appIcon: nil,
                    kind: .caseConverterSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-hash",
                    title: HashGenerator.title,
                    subtitle: HashGenerator.subtitle,
                    category: .developerTools,
                    symbolName: HashGenerator.symbolName,
                    appIcon: nil,
                    kind: .hashGeneratorSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-qrcode",
                    title: QRCodeGenerator.title,
                    subtitle: QRCodeGenerator.subtitle,
                    category: .developerTools,
                    symbolName: QRCodeGenerator.symbolName,
                    appIcon: nil,
                    kind: .qrCodeGeneratorSubcommand,
                    score: 10_000
                )
            )
            all.append(
                SearchResult(
                    id: "dev-sub-string-inspector",
                    title: StringInspector.title,
                    subtitle: StringInspector.subtitle,
                    category: .developerTools,
                    symbolName: StringInspector.symbolName,
                    appIcon: nil,
                    kind: .stringInspectorSubcommand,
                    score: 10_000
                )
            )
            all.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return all
        }

        var scored: [SearchResult] = []
        for sub in GeneratorSubcommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                scored.append(
                    SearchResult(
                        id: "gen-sub-\(sub.id)",
                        title: sub.title,
                        subtitle: subcommandSubtitle(sub),
                        category: .developerTools,
                        symbolName: sub.symbolName,
                        appIcon: nil,
                        kind: .generatorSubcommand(sub),
                        score: s
                    )
                )
            }
        }
        for sub in TransformSubcommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.title, keywords: sub.keywords) {
                scored.append(
                    SearchResult(
                        id: "transform-sub-\(sub.id)",
                        title: sub.title,
                        subtitle: sub.subtitle,
                        category: .developerTools,
                        symbolName: sub.symbolName,
                        appIcon: nil,
                        kind: .transformSubcommand(sub),
                        score: s
                    )
                )
            }
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: TimestampConverter.title,
            keywords: TimestampConverter.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-timestamp",
                    title: TimestampConverter.title,
                    subtitle: TimestampConverter.subtitle,
                    category: .developerTools,
                    symbolName: TimestampConverter.symbolName,
                    appIcon: nil,
                    kind: .timestampConverterSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: CronParser.title,
            keywords: CronParser.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-cron",
                    title: CronParser.title,
                    subtitle: CronParser.subtitle,
                    category: .developerTools,
                    symbolName: CronParser.symbolName,
                    appIcon: nil,
                    kind: .cronParserSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: RegexTester.title,
            keywords: RegexTester.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-regex",
                    title: RegexTester.title,
                    subtitle: RegexTester.subtitle,
                    category: .developerTools,
                    symbolName: RegexTester.symbolName,
                    appIcon: nil,
                    kind: .regexTesterSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: ColorConverter.title,
            keywords: ColorConverter.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-color",
                    title: ColorConverter.title,
                    subtitle: ColorConverter.subtitle,
                    category: .developerTools,
                    symbolName: ColorConverter.symbolName,
                    appIcon: nil,
                    kind: .colorConverterSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: CaseConverter.title,
            keywords: CaseConverter.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-case",
                    title: CaseConverter.title,
                    subtitle: CaseConverter.subtitle,
                    category: .developerTools,
                    symbolName: CaseConverter.symbolName,
                    appIcon: nil,
                    kind: .caseConverterSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: HashGenerator.title,
            keywords: HashGenerator.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-hash",
                    title: HashGenerator.title,
                    subtitle: HashGenerator.subtitle,
                    category: .developerTools,
                    symbolName: HashGenerator.symbolName,
                    appIcon: nil,
                    kind: .hashGeneratorSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: QRCodeGenerator.title,
            keywords: QRCodeGenerator.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-qrcode",
                    title: QRCodeGenerator.title,
                    subtitle: QRCodeGenerator.subtitle,
                    category: .developerTools,
                    symbolName: QRCodeGenerator.symbolName,
                    appIcon: nil,
                    kind: .qrCodeGeneratorSubcommand,
                    score: s
                )
            )
        }
        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: StringInspector.title,
            keywords: StringInspector.keywords
        ) {
            scored.append(
                SearchResult(
                    id: "dev-sub-string-inspector",
                    title: StringInspector.title,
                    subtitle: StringInspector.subtitle,
                    category: .developerTools,
                    symbolName: StringInspector.symbolName,
                    appIcon: nil,
                    kind: .stringInspectorSubcommand,
                    score: s
                )
            )
        }
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        return scored
    }

    private func subcommandSubtitle(_ sub: GeneratorSubcommand) -> String {
        let opts = settings.generatorOptions
        switch sub {
        case .string:
            return "Default length: \(opts.stringLength)"
        case .pin:
            return "Default length: \(opts.pinLength)"
        case .uuid:
            return "UUID v4 / v7"
        case .hex:
            return "Default length: \(opts.hexLength)"
        case .lorem:
            return "Default words: \(opts.loremWords)"
        }
    }

    private func buildActiveGeneratorPreview(for sub: GeneratorSubcommand, lengthInput: String) -> GeneratorPreview {
        let opts = (sub == .string) ? activeStringOptions : settings.generatorOptions
        let requestedLength: Int?
        if sub.acceptsLength, let parsed = Int(lengthInput), parsed > 0 {
            requestedLength = min(max(parsed, Generator.minLength), sub.maxLength)
        } else {
            requestedLength = nil
        }

        let effectiveLength = requestedLength ?? sub.defaultLength(from: opts)
        let value = sub.generate(
            lengthOverride: requestedLength,
            uuidVersion: activeUUIDVersion,
            options: opts
        )
        let label: String
        switch sub {
        case .uuid:
            label = activeUUIDVersion.title
        case .lorem:
            label = "\(sub.title) (\(effectiveLength) \(effectiveLength == 1 ? "word" : "words"))"
        default:
            label = "\(sub.title) (\(effectiveLength))"
        }

        let previewID = sub == .uuid
            ? "gen-\(sub.id)-\(activeUUIDVersion.rawValue)"
            : "gen-\(sub.id)-\(effectiveLength)"

        return GeneratorPreview(
            id: previewID,
            value: value,
            label: label
        )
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

    private func buildWindowsResults(query trimmed: String) -> [SearchResult] {
        var items: [SearchResult] = []

        if windowSwitcherOnly {
            if trimmed.isEmpty {
                return openWindows.enumerated().map { idx, win in
                    SearchResult(
                        id: win.id,
                        title: win.title,
                        subtitle: win.appName,
                        category: .openWindow,
                        symbolName: "macwindow",
                        appIcon: win.appIcon,
                        kind: .openWindow(win),
                        score: 10_000 - idx
                    )
                }
            }

            for win in openWindows {
                if let s = FuzzyMatcher.bestScore(
                    query: trimmed,
                    primary: win.title,
                    keywords: [win.appName]
                ) {
                    items.append(
                        SearchResult(
                            id: win.id,
                            title: win.title,
                            subtitle: win.appName,
                            category: .openWindow,
                            symbolName: "macwindow",
                            appIcon: win.appIcon,
                            kind: .openWindow(win),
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

        if trimmed.isEmpty {
            items.append(
                SearchResult(
                    id: "window-switch",
                    title: "Window: Switch",
                    subtitle: "Search and focus an open window",
                    category: .openWindow,
                    symbolName: "macwindow",
                    appIcon: nil,
                    kind: .windowSwitcher,
                    score: 10_000
                )
            )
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

        if let s = FuzzyMatcher.bestScore(
            query: trimmed,
            primary: "Window: Switch",
            keywords: ["window", "switch", "switcher", "focus"]
        ) {
            items.append(
                SearchResult(
                    id: "window-switch",
                    title: "Window: Switch",
                    subtitle: "Search and focus an open window",
                    category: .openWindow,
                    symbolName: "macwindow",
                    appIcon: nil,
                    kind: .windowSwitcher,
                    score: s + 200
                )
            )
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

    // MARK: - Translator

    var translatorSourceLabel: String {
        if let source = translatorSourceLanguage {
            return source.displayName
        }
        if let detected = translatorDetectedLanguage {
            return "Auto (\(detected.displayName))"
        }
        return "Auto-Detect"
    }

    var translatorDisplayedTargetLanguage: TranslatorLanguage {
        translatorEffectiveTarget ?? translatorTargetLanguage
    }

    private func enterTranslator() {
        translationTask?.cancel()
        translationTask = nil

        let defaultTarget = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        let fallbackTarget = TranslatorLanguage(identifier: settings.translatorFallbackTargetLanguage)

        suppressTranslationSchedule = true
        translatorSourceLanguage = nil
        translatorTargetLanguage = defaultTarget
        translatorDetectedLanguage = nil
        translatorEffectiveTarget = nil
        translatorOutputText = ""
        translatorErrorMessage = nil
        translatorMissingPackPair = nil
        isTranslating = false

        if settings.translatorAutoFillSelectedText,
           let selected = TranslatorManager.readSelectedText(from: previousApp)
        {
            translatorInputText = selected
        } else {
            translatorInputText = ""
        }
        suppressTranslationSchedule = false

        translatorLanguageRefreshTask?.cancel()
        translatorLanguageRefreshTask = Task { [weak self] in
            guard let self else { return }
            await self.translatorManager.refreshLanguages(
                referenceTarget: defaultTarget,
                fallbackTarget: fallbackTarget
            )
        }

        if !translatorInputText.isEmpty {
            scheduleTranslation(debounce: false)
        }
    }

    private func clearTranslatorState() {
        translationTask?.cancel()
        translationTask = nil
        suppressTranslationSchedule = true
        translatorInputText = ""
        translatorSourceLanguage = nil
        translatorDetectedLanguage = nil
        translatorEffectiveTarget = nil
        translatorOutputText = ""
        translatorErrorMessage = nil
        translatorMissingPackPair = nil
        isTranslating = false
        suppressTranslationSchedule = false
    }

    func scheduleTranslation(debounce: Bool) {
        guard !suppressTranslationSchedule, activeRootCommand == .translator else { return }

        translationTask?.cancel()
        let text = translatorInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            translatorOutputText = ""
            translatorDetectedLanguage = nil
            translatorEffectiveTarget = nil
            translatorErrorMessage = nil
            translatorMissingPackPair = nil
            isTranslating = false
            return
        }

        let selectedSource = translatorSourceLanguage
        let selectedTarget = translatorTargetLanguage
        let defaultTarget = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        let fallbackTarget = TranslatorLanguage(identifier: settings.translatorFallbackTargetLanguage)
        let supported = translatorManager.supportedLanguages

        translationTask = Task { [weak self] in
            if debounce {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
            }
            guard let self else { return }

            let detected: TranslatorLanguage? = selectedSource == nil
                ? TranslatorManager.detectLanguage(for: text, among: supported)
                : nil
            self.translatorDetectedLanguage = detected

            let resolved = TranslatorManager.resolveLanguagePair(
                selectedSource: selectedSource,
                selectedTarget: selectedTarget,
                detectedSource: detected,
                defaultTarget: defaultTarget,
                fallbackTarget: fallbackTarget
            )

            switch resolved {
            case .undetected:
                self.translatorEffectiveTarget = nil
                self.translatorOutputText = ""
                self.translatorMissingPackPair = nil
                self.translatorErrorMessage = nil
                self.isTranslating = false
                return

            case .sameLanguage(let lang):
                self.translatorEffectiveTarget = lang
                self.translatorOutputText = text
                self.translatorMissingPackPair = nil
                self.translatorErrorMessage = nil
                self.isTranslating = false
                return

            case .ready(let source, let target, _):
                self.translatorEffectiveTarget = target
                self.translatorMissingPackPair = nil
                self.translatorErrorMessage = nil
                self.isTranslating = true

                do {
                    let translated = try await self.translatorManager.translate(
                        text: text,
                        from: source,
                        to: target
                    )
                    guard !Task.isCancelled else { return }
                    self.translatorOutputText = translated
                    self.isTranslating = false
                } catch let error as TranslatorError {
                    guard !Task.isCancelled else { return }
                    self.translatorOutputText = ""
                    self.isTranslating = false
                    if case .notInstalled(let src, let tgt) = error {
                        self.translatorMissingPackPair = (src, tgt)
                    }
                    self.translatorErrorMessage = error.localizedDescription
                } catch {
                    guard !Task.isCancelled else { return }
                    self.translatorOutputText = ""
                    self.isTranslating = false
                    self.translatorErrorMessage = error.localizedDescription
                }
            }
        }
    }

    func cycleTranslatorTargetLanguage(by delta: Int) {
        let defaultTarget = TranslatorLanguage(identifier: settings.translatorDefaultTargetLanguage)
        let fallbackTarget = TranslatorLanguage(identifier: settings.translatorFallbackTargetLanguage)
        let quickSwitch = settings.translatorQuickSwitchLanguages.map { TranslatorLanguage(identifier: $0) }
        var options = TranslatorManager.cycleTargets(
            quickSwitch: quickSwitch,
            defaultTarget: defaultTarget,
            fallbackTarget: fallbackTarget
        )
        // Skip the active/detected source language so Tab never gets stuck on a smart-flip back to defaultTarget.
        if let activeSource = translatorSourceLanguage ?? translatorDetectedLanguage {
            let filtered = options.filter { !TranslatorLanguage.isSameLanguage($0, activeSource) }
            if !filtered.isEmpty {
                options = filtered
            }
        }
        guard !options.isEmpty else { return }

        let current = translatorDisplayedTargetLanguage
        let currentIndex = options.firstIndex { $0.identifier == current.identifier }
            ?? options.firstIndex { TranslatorLanguage.isSameLanguage($0, current) }
            ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        translatorTargetLanguage = options[nextIndex]
    }

    func swapTranslatorLanguages() {
        let effectiveSource = translatorSourceLanguage ?? translatorDetectedLanguage
        let effectiveTarget = translatorEffectiveTarget ?? translatorTargetLanguage
        guard let source = effectiveSource, !TranslatorLanguage.isSameLanguage(source, effectiveTarget) else {
            return
        }

        let currentOutput = translatorOutputText
        suppressTranslationSchedule = true
        translatorSourceLanguage = effectiveTarget
        translatorTargetLanguage = source
        translatorDetectedLanguage = nil
        translatorEffectiveTarget = source
        if !currentOutput.isEmpty {
            translatorInputText = currentOutput
            translatorOutputText = ""
        }
        suppressTranslationSchedule = false
        scheduleTranslation(debounce: false)
    }

    func copyTranslation(copyOnly: Bool) {
        let output = translatorOutputText
        guard !output.isEmpty else { return }

        clipboardMonitor.copyToPasteboard(
            output,
            trackInHistory: settings.isCommandEnabled(.clipboard)
        )
        let shouldPaste = !copyOnly && settings.autoPasteOnSelect
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: shouldPaste)
    }

    // MARK: - Dictation

    var dictationQuickSwitchOptions: [DictationLanguage] {
        var result: [DictationLanguage] = []
        let candidates = settings.dictationQuickSwitchLanguages + [settings.dictationDefaultLanguage]
        for id in candidates where !id.isEmpty {
            let lang = DictationLanguage(identifier: id)
            if !result.contains(where: { DictationLanguage.isSameLanguage($0, lang) }) {
                result.append(lang)
            }
        }
        return result
    }

    private func enterDictation() {
        isFinishingDictation = false
        dictationActiveLanguage = DictationLanguage(identifier: settings.dictationDefaultLanguage)
        dictationManager.onMaxDurationReached = { [weak self] in
            self?.finishDictation(copyOnly: false)
        }
        dictationLanguageRefreshTask?.cancel()
        dictationLanguageRefreshTask = Task { [weak self] in
            await self?.dictationManager.refreshLanguages()
        }
        startDictationSession()
    }

    func startDictationSession() {
        dictationTask?.cancel()
        let localeID = dictationActiveLanguage.identifier
        let micUID = settings.dictationMicrophoneUID.isEmpty ? nil : settings.dictationMicrophoneUID
        let muteOutput = settings.dictationMuteAudioWhileRecording
        dictationTask = Task { [weak self] in
            await self?.dictationManager.start(
                localeIdentifier: localeID,
                microphoneUID: micUID,
                muteOutput: muteOutput
            )
        }
    }

    func restartDictation() {
        guard (activeRootCommand == .dictation || isAIChatDictating), !isFinishingDictation else { return }
        if isAIChatDictating {
            query = aiChatDictationBasePrompt
        }
        startDictationSession()
    }

    func selectDictationLanguage(_ language: DictationLanguage) {
        guard !DictationLanguage.isSameLanguage(dictationActiveLanguage, language) else { return }
        dictationActiveLanguage = language
        if (activeRootCommand == .dictation || isAIChatDictating), !isFinishingDictation {
            if isAIChatDictating {
                query = aiChatDictationBasePrompt
            }
            startDictationSession()
        }
    }

    func cycleDictationLanguage(by delta: Int) {
        let options = dictationQuickSwitchOptions
        guard options.count > 1 else { return }
        let currentIndex = options.firstIndex { DictationLanguage.isSameLanguage($0, dictationActiveLanguage) } ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        selectDictationLanguage(options[nextIndex])
    }

    func finishDictation(copyOnly: Bool) {
        guard activeRootCommand == .dictation, !isFinishingDictation else { return }
        isFinishingDictation = true
        let target = previousApp
        let autoPaste = settings.autoPasteOnSelect

        dictationTask?.cancel()
        dictationTask = Task { [weak self] in
            guard let self else { return }
            let transcript = await self.dictationManager.stopAndFinalize()
            self.isFinishingDictation = false

            self.onDismiss?()

            guard !transcript.isEmpty else {
                target?.activate(options: [])
                return
            }

            if copyOnly {
                self.clipboardMonitor.copyToPasteboard(transcript, trackInHistory: false)
                target?.activate(options: [])
            } else {
                self.clipboardMonitor.pasteTextRestoringClipboard(
                    transcript,
                    previousApp: target,
                    autoPaste: autoPaste
                )
            }
        }
    }

    // MARK: - AI Chat Inline Dictation

    nonisolated static func mergeDictatedPrompt(base: String, transcript: String) -> String {
        let trimmedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTranscript.isEmpty else { return base }
        guard !base.isEmpty else { return trimmedTranscript }
        if base.last?.isWhitespace == true || base.last?.isNewline == true {
            return base + trimmedTranscript
        }
        return base + " " + trimmedTranscript
    }

    func toggleAIChatDictation() {
        if isAIChatDictating {
            stopAIChatDictation(send: false)
        } else {
            startAIChatDictation()
        }
    }

    func startAIChatDictation() {
        guard canUseAIChatDictation, !isAIChatDictating, !isFinishingDictation else { return }
        stopAISpeech()
        isFinishingDictation = false
        isAIChatDictating = true
        aiChatDictationBasePrompt = query
        dictationActiveLanguage = DictationLanguage(identifier: settings.dictationDefaultLanguage)
        dictationManager.onMaxDurationReached = { [weak self] in
            self?.stopAIChatDictation(send: false)
        }
        dictationLanguageRefreshTask?.cancel()
        dictationLanguageRefreshTask = Task { [weak self] in
            await self?.dictationManager.refreshLanguages()
        }
        startDictationSession()
    }

    func syncAIChatDictationTranscript() {
        guard isAIChatDictating, !isFinishingDictation else { return }
        query = Self.mergeDictatedPrompt(
            base: aiChatDictationBasePrompt,
            transcript: dictationManager.combinedTranscript
        )
    }

    func stopAIChatDictation(send: Bool) {
        guard isAIChatDictating, !isFinishingDictation else { return }
        isFinishingDictation = true
        let basePrompt = aiChatDictationBasePrompt

        dictationTask?.cancel()
        dictationTask = Task { [weak self] in
            guard let self else { return }
            let transcript = await self.dictationManager.stopAndFinalize()
            self.isFinishingDictation = false
            guard self.isAIChatDictating else { return }

            self.isAIChatDictating = false
            self.aiChatDictationBasePrompt = ""
            self.dictationManager.onMaxDurationReached = nil
            self.query = Self.mergeDictatedPrompt(base: basePrompt, transcript: transcript)

            if send {
                self.sendAIChatMessage(fromDictation: true)
            }
        }
    }

    func cancelAIChatDictation() {
        guard isAIChatDictating else { return }
        let restoredPrompt = aiChatDictationBasePrompt
        clearDictationState()
        query = restoredPrompt
    }

    func cancelDictation() {
        clearDictationState()
    }

    private func clearDictationState() {
        isFinishingDictation = false
        isAIChatDictating = false
        aiChatDictationBasePrompt = ""
        dictationTask?.cancel()
        dictationTask = nil
        dictationManager.onMaxDurationReached = nil
        dictationManager.cancel()
    }

    // MARK: - Stocks

    private func clearStocksState() {
        stockWatchlistTask?.cancel()
        stockWatchlistTask = nil
        stockSearchTask?.cancel()
        stockSearchTask = nil
        stockDetailTask?.cancel()
        stockDetailTask = nil
        stockDetailSymbol = nil
        stockDetailFallbackName = nil
        stockDetailRange = .oneDay
        stockDetailChart = nil
        isLoadingStockDetail = false
        stockDetailError = nil
        stockSearchMatches = []
        isSearchingStocks = false
        stockSearchError = nil
        lastStockSearchQuery = ""
    }

    func loadStocksWatchlist(force: Bool = false) {
        stockWatchlistTask?.cancel()
        let symbols = settings.stockWatchlist.map(\.symbol)
        guard !symbols.isEmpty else { return }
        stockWatchlistTask = Task { [weak self] in
            guard let self else { return }
            await self.stocksService.refreshWatchlist(symbols: symbols, force: force)
            guard !Task.isCancelled, self.activeRootCommand == .stocks else { return }
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
    }

    private func scheduleStockSearch(for trimmed: String) {
        if trimmed.isEmpty {
            stockSearchTask?.cancel()
            stockSearchTask = nil
            lastStockSearchQuery = ""
            stockSearchMatches = []
            isSearchingStocks = false
            stockSearchError = nil
            return
        }

        guard trimmed != lastStockSearchQuery else { return }
        lastStockSearchQuery = trimmed
        stockSearchTask?.cancel()
        isSearchingStocks = true
        stockSearchError = nil

        stockSearchTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            guard let self, !Task.isCancelled, self.activeRootCommand == .stocks else { return }
            do {
                let matches = try await self.stocksService.searchSymbols(query: trimmed)
                guard !Task.isCancelled, self.lastStockSearchQuery == trimmed else { return }
                self.stockSearchMatches = matches
                self.isSearchingStocks = false
                self.stockSearchError = nil
                let prevIndex = self.selectedIndex
                self.rebuildResults()
                if !self.results.isEmpty {
                    self.selectedIndex = min(prevIndex, self.results.count - 1)
                }
            } catch {
                guard !Task.isCancelled, self.lastStockSearchQuery == trimmed else { return }
                self.stockSearchMatches = []
                self.isSearchingStocks = false
                self.stockSearchError = error.localizedDescription
                self.rebuildResults()
            }
        }
    }

    private func buildStocksResults(query trimmed: String) -> [SearchResult] {
        scheduleStockSearch(for: trimmed)

        let watchlist = settings.stockWatchlist
        var output: [SearchResult] = []
        var includedSymbols = Set<String>()

        if trimmed.isEmpty {
            for (index, item) in watchlist.enumerated() {
                let symbol = item.symbol.uppercased()
                includedSymbols.insert(symbol)
                let quote = stocksService.cachedQuote(for: symbol)
                output.append(makeWatchlistStockResult(item: item, quote: quote, score: 1000 - index))
            }
            if output.isEmpty {
                emptyStateMessage = "Your watchlist is empty. Add stocks in Settings → Stocks, or type to search any ticker."
            } else {
                emptyStateMessage = nil
            }
            return output
        }

        // Filter watchlist locally first
        var matchedWatchlist: [(item: StockWatchlistItem, quote: StockQuote?, score: Int)] = []
        for item in watchlist {
            let symbol = item.symbol.uppercased()
            let quote = stocksService.cachedQuote(for: symbol)
            let displayName = quote?.displayName ?? item.name ?? symbol
            let symScore = FuzzyMatcher.score(query: trimmed, candidate: symbol) ?? 0
            let nameScore = FuzzyMatcher.score(query: trimmed, candidate: displayName) ?? 0
            let best = max(symScore + 40, nameScore)
            if symScore > 0 || nameScore > 0 {
                matchedWatchlist.append((item, quote, best))
            }
        }
        matchedWatchlist.sort { $0.score > $1.score }

        for entry in matchedWatchlist {
            let symbol = entry.item.symbol.uppercased()
            includedSymbols.insert(symbol)
            output.append(makeWatchlistStockResult(item: entry.item, quote: entry.quote, score: entry.score + 500))
        }

        // Append Yahoo search results not already in matched watchlist
        for (index, match) in stockSearchMatches.enumerated() {
            let symbol = match.symbol.uppercased()
            guard !includedSymbols.contains(symbol) else { continue }
            includedSymbols.insert(symbol)
            output.append(
                SearchResult(
                    id: "stock-search-\(symbol)",
                    title: symbol,
                    subtitle: match.subtitle,
                    category: .stock,
                    symbolName: "chart.line.uptrend.xyaxis",
                    symbolColor: nil,
                    badge: nil,
                    appIcon: nil,
                    kind: .stockSearchMatch(match),
                    score: 300 - index
                )
            )
        }

        if output.isEmpty {
            if isSearchingStocks {
                emptyStateMessage = "Searching Yahoo Finance…"
            } else if let err = stockSearchError {
                emptyStateMessage = err
            } else {
                emptyStateMessage = "No matching stocks for \"\(trimmed)\""
            }
        } else {
            emptyStateMessage = nil
        }

        return output
    }

    private func makeWatchlistStockResult(
        item: StockWatchlistItem,
        quote: StockQuote?,
        score: Int
    ) -> SearchResult {
        let symbol = item.symbol.uppercased()
        let subtitle: String
        let color: ScriptIconColor?
        let badge: String?
        if let quote {
            var parts = [quote.displayName]
            if let exchange = quote.exchangeName, !exchange.isEmpty {
                parts.append(exchange)
            }
            subtitle = parts.joined(separator: " · ")
            color = quote.isPositive ? .green : .red
            badge = quote.formattedBadge
        } else {
            subtitle = item.name ?? (stocksService.isRefreshingWatchlist ? "Loading…" : symbol)
            color = nil
            badge = stocksService.isRefreshingWatchlist ? "…" : nil
        }

        return SearchResult(
            id: "stock-watchlist-\(symbol)",
            title: symbol,
            subtitle: subtitle,
            category: .stock,
            symbolName: "chart.line.uptrend.xyaxis",
            symbolColor: color,
            badge: badge,
            appIcon: nil,
            kind: .stockWatchlist(symbol: symbol, name: item.name, quote: quote),
            score: score
        )
    }

    func openStockDetail(symbol: String, fallbackName: String?) {
        let normalized = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        stockDetailSymbol = normalized
        stockDetailFallbackName = fallbackName
        stockDetailRange = .oneDay
        stockDetailChart = stocksService.cachedChart(for: normalized, range: .oneDay)
        stockDetailError = nil
        statusMessage = nil
        loadStockDetailChart(force: false)
    }

    func selectStockChartRange(_ range: StockChartRange) {
        guard isShowingStockDetail, stockDetailRange != range else { return }
        stockDetailRange = range
        if let symbol = stockDetailSymbol {
            stockDetailChart = stocksService.cachedChart(for: symbol, range: range) ?? stockDetailChart
        }
        loadStockDetailChart(force: false)
    }

    func cycleStockChartRange(by delta: Int) {
        selectStockChartRange(stockDetailRange.cycled(by: delta))
    }

    func refreshStockDetail() {
        guard isShowingStockDetail else { return }
        loadStockDetailChart(force: true)
    }

    private func loadStockDetailChart(force: Bool) {
        guard let symbol = stockDetailSymbol else { return }
        let range = stockDetailRange
        let isWatchlistSymbol = settings.stockWatchlist.contains {
            $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame
        }
        stockDetailTask?.cancel()
        isLoadingStockDetail = true
        stockDetailError = nil

        stockDetailTask = Task { [weak self] in
            guard let self else { return }
            do {
                let data = try await self.stocksService.fetchChart(
                    symbol: symbol,
                    range: range,
                    force: force,
                    persistQuote: isWatchlistSymbol
                )
                guard !Task.isCancelled, self.stockDetailSymbol == symbol, self.stockDetailRange == range else { return }
                self.stockDetailChart = data
                self.isLoadingStockDetail = false
                self.stockDetailError = nil
            } catch {
                guard !Task.isCancelled, self.stockDetailSymbol == symbol, self.stockDetailRange == range else { return }
                self.isLoadingStockDetail = false
                self.stockDetailError = error.localizedDescription
            }
        }
    }

    func openStockDetailInYahooFinance() {
        guard let symbol = stockDetailSymbol,
              let url = StocksLinks.yahooFinanceURL(for: symbol) else { return }
        onDismiss?()
        NSWorkspace.shared.open(url)
    }

    func openStockDetailInAppleStocks() {
        guard isAppleStocksInstalled,
              let symbol = stockDetailSymbol,
              let url = StocksLinks.appleStocksURL(for: symbol) else { return }
        onDismiss?()
        NSWorkspace.shared.open(url)
    }

    func isStockInWatchlist(_ symbol: String) -> Bool {
        let normalized = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return false }
        return settings.stockWatchlist.contains {
            $0.symbol.caseInsensitiveCompare(normalized) == .orderedSame
        }
    }

    var isStockDetailInWatchlist: Bool {
        guard let symbol = stockDetailSymbol else { return false }
        return isStockInWatchlist(symbol)
    }

    func toggleStockWatchlist(symbol: String, name: String?) {
        let normalized = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }

        if isStockInWatchlist(normalized) {
            settings.stockWatchlist.removeAll {
                $0.symbol.caseInsensitiveCompare(normalized) == .orderedSame
            }
            stocksService.removeCachedSymbol(normalized)
            statusMessage = "Removed \(normalized) from watchlist"
        } else {
            let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines)
            let itemName = (trimmedName?.isEmpty == false) ? trimmedName : nil
            settings.stockWatchlist.append(StockWatchlistItem(symbol: normalized, name: itemName))
            statusMessage = "Added \(normalized) to watchlist"
            loadStocksWatchlist(force: false)
        }

        if activeRootCommand == .stocks {
            let prevIndex = selectedIndex
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
        }
    }

    func toggleSelectedStockWatchlist() {
        guard activeRootCommand == .stocks, !isShowingStockDetail,
              let selected = selectedResult else { return }
        switch selected.kind {
        case .stockWatchlist(let symbol, let name, let quote):
            toggleStockWatchlist(symbol: symbol, name: quote?.displayName ?? name)
        case .stockSearchMatch(let match):
            toggleStockWatchlist(symbol: match.symbol, name: match.name)
        default:
            break
        }
    }

    func toggleStockDetailWatchlist() {
        guard let symbol = stockDetailSymbol else { return }
        let name = stockDetailChart?.quote.displayName ?? stockDetailFallbackName
        toggleStockWatchlist(symbol: symbol, name: name)
    }

    // MARK: - Weather

    private func clearWeatherState() {
        weatherListTask?.cancel()
        weatherListTask = nil
        weatherSearchTask?.cancel()
        weatherSearchTask = nil
        weatherDetailTask?.cancel()
        weatherDetailTask = nil
        weatherCurrentLocation = nil
        isLoadingWeatherList = false
        weatherDetailLocation = nil
        weatherDetailIsCurrentLocation = false
        weatherDetailForecast = nil
        isLoadingWeatherDetail = false
        weatherDetailError = nil
        weatherSearchMatches = []
        isSearchingWeather = false
        weatherSearchError = nil
        lastWeatherSearchQuery = ""
    }

    func loadWeatherLocations(force: Bool = false) {
        weatherListTask?.cancel()
        isLoadingWeatherList = true

        // Seed Current Location immediately from the persisted/cached snapshot if available
        if mapsManager.locationAccessState != .denied,
           let cachedSnapshot = mapsManager.cachedLocation {
            weatherCurrentLocation = WeatherSavedLocation.currentLocation(from: cachedSnapshot)
        }

        weatherListTask = Task { [weak self] in
            guard let self else { return }
            var locationsToFetch: [WeatherSavedLocation] = []

            if self.mapsManager.locationAccessState != .denied {
                if let snapshot = await self.mapsManager.fetchCurrentLocation(forceRefresh: force) {
                    guard !Task.isCancelled, self.activeRootCommand == .weather else { return }
                    let currentLoc = WeatherSavedLocation.currentLocation(from: snapshot)
                    self.weatherCurrentLocation = currentLoc
                    locationsToFetch.append(currentLoc)
                }
            } else {
                self.weatherCurrentLocation = nil
            }

            locationsToFetch.append(contentsOf: self.settings.weatherLocations)

            guard !Task.isCancelled, self.activeRootCommand == .weather else { return }
            if !locationsToFetch.isEmpty {
                // Rebuild immediately with cached forecasts if available
                self.rebuildResults()
                _ = await self.weatherService.fetchForecasts(for: locationsToFetch, forceRefresh: force)
            }
            guard !Task.isCancelled, self.activeRootCommand == .weather else { return }
            self.isLoadingWeatherList = false
            let prevIndex = self.selectedIndex
            self.rebuildResults()
            if !self.results.isEmpty {
                self.selectedIndex = min(prevIndex, self.results.count - 1)
            }
        }
    }

    private func scheduleWeatherSearch(for trimmed: String) {
        if trimmed.isEmpty {
            weatherSearchTask?.cancel()
            weatherSearchTask = nil
            lastWeatherSearchQuery = ""
            weatherSearchMatches = []
            isSearchingWeather = false
            weatherSearchError = nil
            return
        }

        guard trimmed != lastWeatherSearchQuery else { return }
        lastWeatherSearchQuery = trimmed
        weatherSearchTask?.cancel()
        isSearchingWeather = true
        weatherSearchError = nil

        weatherSearchTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(300))
            } catch {
                return
            }
            guard let self, !Task.isCancelled, self.activeRootCommand == .weather else { return }
            do {
                let matches = try await self.weatherService.searchLocations(query: trimmed)
                guard !Task.isCancelled, self.lastWeatherSearchQuery == trimmed else { return }
                self.weatherSearchMatches = matches
                self.isSearchingWeather = false
                self.weatherSearchError = nil
                let prevIndex = self.selectedIndex
                self.rebuildResults()
                if !self.results.isEmpty {
                    self.selectedIndex = min(prevIndex, self.results.count - 1)
                }
            } catch {
                guard !Task.isCancelled, self.lastWeatherSearchQuery == trimmed else { return }
                self.weatherSearchMatches = []
                self.isSearchingWeather = false
                self.weatherSearchError = error.localizedDescription
                self.rebuildResults()
            }
        }
    }

    private func buildWeatherResults(query trimmed: String) -> [SearchResult] {
        scheduleWeatherSearch(for: trimmed)

        var output: [SearchResult] = []
        var includedKeys = Set<String>()
        let units = settings.weatherUnits

        if trimmed.isEmpty {
            if let currentLoc = weatherCurrentLocation {
                includedKeys.insert(currentLoc.cacheKey)
                let forecast = weatherService.cachedForecast(for: currentLoc)
                output.append(makeWeatherLocationResult(
                    location: currentLoc,
                    isCurrentLocation: true,
                    forecast: forecast,
                    units: units,
                    score: 1100
                ))
            }

            for (index, item) in settings.weatherLocations.enumerated() {
                includedKeys.insert(item.cacheKey)
                let forecast = weatherService.cachedForecast(for: item)
                output.append(makeWeatherLocationResult(
                    location: item,
                    isCurrentLocation: false,
                    forecast: forecast,
                    units: units,
                    score: 1000 - index
                ))
            }

            if output.isEmpty {
                if isLoadingWeatherList {
                    emptyStateMessage = "Loading weather…"
                    emptyStateActionTitle = nil
                    emptyStateAction = nil
                } else if MapsManager.currentLocationAccessState() != .authorized {
                    emptyStateMessage = "Search for any city, or enable Location Services for Current Location."
                    emptyStateActionTitle = "Open Location Settings"
                    emptyStateAction = {
                        MapsManager.openLocationPrivacySettings()
                    }
                } else {
                    emptyStateMessage = "No saved locations. Type a city name to search."
                    emptyStateActionTitle = nil
                    emptyStateAction = nil
                }
            } else {
                emptyStateMessage = nil
                emptyStateActionTitle = nil
                emptyStateAction = nil
            }
            return output
        }

        // Local matches across Current Location + Saved Locations
        var localMatches: [(location: WeatherSavedLocation, isCurrent: Bool, forecast: WeatherForecast?, score: Int)] = []
        if let currentLoc = weatherCurrentLocation,
           let score = FuzzyMatcher.score(query: trimmed, candidate: "\(currentLoc.name) current location") {
            localMatches.append((currentLoc, true, weatherService.cachedForecast(for: currentLoc), score))
        }
        for item in settings.weatherLocations {
            if let score = FuzzyMatcher.score(query: trimmed, candidate: item.displayTitle) {
                localMatches.append((item, false, weatherService.cachedForecast(for: item), score))
            }
        }
        localMatches.sort { $0.score > $1.score }
        for match in localMatches {
            includedKeys.insert(match.location.cacheKey)
            output.append(makeWeatherLocationResult(
                location: match.location,
                isCurrentLocation: match.isCurrent,
                forecast: match.forecast,
                units: units,
                score: match.score + 500
            ))
        }

        // Remote Open-Meteo geocoding matches
        for (index, match) in weatherSearchMatches.enumerated() {
            if includedKeys.contains(match.cacheKey) { continue }
            includedKeys.insert(match.cacheKey)
            output.append(SearchResult(
                id: "weather-search-\(match.id)",
                title: match.name,
                subtitle: match.subtitle.isEmpty ? "Weather location" : match.subtitle,
                category: .weather,
                symbolName: "mappin.and.ellipse",
                badge: nil,
                appIcon: nil,
                kind: .weatherSearchMatch(match),
                score: 300 - index
            ))
        }

        if output.isEmpty {
            if isSearchingWeather {
                emptyStateMessage = "Searching cities…"
            } else if let error = weatherSearchError {
                emptyStateMessage = error
            } else {
                emptyStateMessage = "No cities found for \"\(trimmed)\""
            }
            emptyStateActionTitle = nil
            emptyStateAction = nil
        } else {
            emptyStateMessage = nil
            emptyStateActionTitle = nil
            emptyStateAction = nil
        }

        return output
    }

    private func makeWeatherLocationResult(
        location: WeatherSavedLocation,
        isCurrentLocation: Bool,
        forecast: WeatherForecast?,
        units: WeatherUnits,
        score: Int
    ) -> SearchResult {
        let title = isCurrentLocation ? "\(location.name) (Current)" : location.name
        let symbolName = forecast?.current.condition.symbolName ?? (isCurrentLocation ? "location" : "cloud.sun")
        let subtitle: String
        let badge: String?
        if let forecast {
            subtitle = forecast.subtitleText(units: units)
            badge = units.formatTemperature(forecast.current.temperatureC, includeUnit: true)
        } else {
            subtitle = location.subtitle.isEmpty
                ? (isLoadingWeatherList ? "Loading…" : "Weather location")
                : location.subtitle
            badge = isLoadingWeatherList ? "…" : nil
        }
        return SearchResult(
            id: "weather-loc-\(isCurrentLocation ? "current" : location.id)",
            title: title,
            subtitle: subtitle,
            category: .weather,
            symbolName: symbolName,
            badge: badge,
            appIcon: nil,
            kind: .weatherLocation(location: location, isCurrentLocation: isCurrentLocation, forecast: forecast),
            score: score
        )
    }

    func openWeatherDetail(location: WeatherSavedLocation, isCurrentLocation: Bool) {
        weatherDetailLocation = location
        weatherDetailIsCurrentLocation = isCurrentLocation
        weatherDetailError = nil
        weatherDetailForecast = weatherService.cachedForecast(for: location)
        loadWeatherDetail(force: false)
    }

    func refreshWeatherDetail() {
        loadWeatherDetail(force: true)
    }

    private func loadWeatherDetail(force: Bool) {
        guard let location = weatherDetailLocation else { return }
        weatherDetailTask?.cancel()
        isLoadingWeatherDetail = true
        weatherDetailError = nil

        weatherDetailTask = Task { [weak self] in
            guard let self else { return }
            do {
                let forecast = try await self.weatherService.fetchForecast(for: location, forceRefresh: force)
                guard !Task.isCancelled, self.weatherDetailLocation?.cacheKey == location.cacheKey else { return }
                self.weatherDetailForecast = forecast
                self.isLoadingWeatherDetail = false
                self.weatherDetailError = nil
            } catch {
                guard !Task.isCancelled, self.weatherDetailLocation?.cacheKey == location.cacheKey else { return }
                self.isLoadingWeatherDetail = false
                if self.weatherDetailForecast == nil {
                    self.weatherDetailError = error.localizedDescription
                }
            }
        }
    }

    func openWeatherDetailInAppleWeather() {
        guard let url = weatherDetailForecast?.appleWeatherURL ?? weatherDetailLocation?.appleWeatherURL else {
            return
        }
        onDismiss?()
        NSWorkspace.shared.open(url)
    }

    func copyWeatherDetailSummary() {
        guard let location = weatherDetailLocation,
              let forecast = weatherDetailForecast else { return }
        copyWeatherSummary(location: location, forecast: forecast)
    }

    private func copyWeatherSummary(location: WeatherSavedLocation, forecast: WeatherForecast) {
        let text = forecast.summaryText(locationName: location.name, units: settings.weatherUnits)
        clipboardMonitor.copyToPasteboard(text, trackInHistory: true)
        let target = previousApp
        onDismiss?()
        clipboardMonitor.pasteIntoPreviousApp(previousApp: target, autoPaste: false)
    }

    func isWeatherLocationSaved(_ location: WeatherSavedLocation) -> Bool {
        settings.weatherLocations.contains { $0.cacheKey == location.cacheKey || $0.id == location.id }
    }

    var isWeatherDetailSaved: Bool {
        guard let location = weatherDetailLocation, !weatherDetailIsCurrentLocation else { return false }
        return isWeatherLocationSaved(location)
    }

    func toggleWeatherSaved(_ location: WeatherSavedLocation) {
        if isWeatherLocationSaved(location) {
            settings.weatherLocations.removeAll { $0.cacheKey == location.cacheKey || $0.id == location.id }
            statusMessage = "Removed \(location.name) from Weather"
        } else {
            settings.weatherLocations.append(location)
            statusMessage = "Saved \(location.name) to Weather"
            loadWeatherLocations(force: false)
        }
        if !isShowingWeatherDetail {
            let prevIndex = selectedIndex
            rebuildResults()
            if !results.isEmpty {
                selectedIndex = min(prevIndex, results.count - 1)
            }
        }
    }

    func toggleSelectedWeatherSaved() {
        guard activeRootCommand == .weather, !isShowingWeatherDetail,
              let selected = selectedResult else { return }
        switch selected.kind {
        case .weatherLocation(let location, let isCurrent, _):
            guard !isCurrent else { return }
            toggleWeatherSaved(location)
        case .weatherSearchMatch(let location):
            toggleWeatherSaved(location)
        default:
            break
        }
    }

    func toggleWeatherDetailSaved() {
        guard let location = weatherDetailLocation, !weatherDetailIsCurrentLocation else { return }
        toggleWeatherSaved(location)
    }

    // MARK: - AI Navigation & Actions

    func enterAISubcommand(_ subcommand: AISubcommand, fromRootSearch: Bool = false) {
        activeRootCommand = .ai
        activeAIQuickAction = nil
        enteredAISubviewFromRootSearch = fromRootSearch
        enteredAIChatFromHistory = false
        activeAISubcommand = subcommand
        query = ""
        selectedIndex = 0

        switch subcommand {
        case .newChat:
            aiManager.startNewChat()
        case .history:
            refreshAIHistory()
        }
        rebuildResults()
    }

    func enterAIChatWithPrompt(_ prompt: String) {
        activeRootCommand = .ai
        activeAIQuickAction = nil
        enteredAISubviewFromRootSearch = true
        enteredAIChatFromHistory = false
        activeAISubcommand = .newChat
        query = ""
        selectedIndex = 0
        aiManager.startNewChat()
        rebuildResults()
        aiManager.sendMessage(prompt)
    }

    func openAIHistoryConversation(_ summary: AIConversationSummary) {
        activeRootCommand = .ai
        activeAIQuickAction = nil
        enteredAIChatFromHistory = true
        activeAISubcommand = .newChat
        query = ""
        selectedIndex = 0
        aiManager.openConversation(summary)
        rebuildResults()
    }

    func enterAIQuickAction(_ action: AIQuickAction, fromRootSearch: Bool, preCapturedText: String?) {
        activeRootCommand = .ai
        activeAISubcommand = nil
        activeAIQuickAction = action
        enteredAISubviewFromRootSearch = fromRootSearch
        query = ""
        selectedIndex = 0
        rebuildResults()

        if let preCapturedText {
            aiManager.prepareQuickAction(action, inputText: preCapturedText)
            return
        }

        let targetApp = previousApp
        Task { @MainActor [weak self] in
            guard let self else { return }
            let captured = await self.clipboardMonitor.captureSelectedText(from: targetApp)
            guard self.activeAIQuickAction?.id == action.id else { return }
            self.aiManager.prepareQuickAction(action, inputText: captured)
        }
    }

    func sendAIChatMessage(fromDictation: Bool = false) {
        let prompt = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty || !aiManager.stagedAttachments.isEmpty else { return }
        guard !aiManager.hasUnsupportedStagedAttachmentsForSelectedModel else { return }
        stopAISpeech()
        nextAIReplyFromDictation = fromDictation
        query = ""
        aiManager.sendMessage(prompt)
    }

    var isAISpeaking: Bool {
        aiSpeechService.isSpeaking
    }

    var speakingAIMessageID: UUID? {
        aiSpeechService.speakingMessageID
    }

    func toggleAISpeech() {
        guard isShowingAIChat, !aiManager.isStreaming, !isAIChatDictating else { return }
        if aiSpeechService.isSpeaking {
            stopAISpeech()
            return
        }
        guard let message = aiManager.lastAssistantMessage else { return }
        speakAIMessage(id: message.id, text: message.content)
    }

    func speakAIMessage(id: UUID, text: String) {
        aiSpeechService.speak(
            text,
            messageID: id,
            voiceIdentifier: settings.aiSpeechVoiceIdentifier,
            rate: settings.aiSpeechRate
        )
    }

    func stopAISpeech() {
        aiSpeechService.stop()
    }

    private func handleCompletedAssistantReply(messageID: UUID, content: String) {
        let wasDictated = nextAIReplyFromDictation
        nextAIReplyFromDictation = false
        guard isShowingAIChat, !isAIChatDictating else { return }
        switch settings.aiAutoSpeak {
        case .off:
            return
        case .afterDictation:
            guard wasDictated else { return }
            speakAIMessage(id: messageID, text: content)
        case .always:
            speakAIMessage(id: messageID, text: content)
        }
    }

    func pickAIChatAttachments() {
        guard isShowingAIChat else { return }
        onPickAIChatAttachments?()
    }

    func stageAIChatFiles(urls: [URL]) {
        guard isShowingAIChat else { return }
        aiManager.stageFiles(urls: urls)
    }

    func stageAIChatImage(_ image: NSImage, filename: String = "Dropped Image.png") {
        guard isShowingAIChat else { return }
        aiManager.stageImage(image, filename: filename)
    }

    @discardableResult
    func pasteAIChatAttachments(_ pasteboard: NSPasteboard = .general) -> Bool {
        guard isShowingAIChat else { return false }
        return aiManager.stagePasteboardAttachments(pasteboard)
    }

    func removeStagedAIAttachment(id: UUID) {
        aiManager.removeStagedAttachment(id: id)
    }

    func stopAIChatStreaming() {
        aiManager.stopChatStreaming()
    }

    func cycleAIChatModel(by delta: Int) {
        aiManager.cycleChatModel(by: delta)
    }

    func pasteLastAIChatReply(copyOnly: Bool) {
        guard let reply = aiManager.lastAssistantReply else { return }
        let targetApp = previousApp
        let autoPaste = !copyOnly && settings.autoPasteOnSelect
        onDismiss?()
        clipboardMonitor.pasteTextRestoringClipboard(
            reply,
            previousApp: targetApp,
            autoPaste: autoPaste
        )
    }

    func submitAIQuickActionInput() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        query = ""
        aiManager.submitQuickActionInput(text)
    }

    func applyAIQuickActionResult(copyOnly: Bool) {
        let result = aiManager.quickActionResultText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { return }
        let targetApp = previousApp
        let autoPaste = !copyOnly && settings.autoPasteOnSelect
        onDismiss?()
        clipboardMonitor.pasteTextRestoringClipboard(
            result,
            previousApp: targetApp,
            autoPaste: autoPaste
        )
    }

    func cancelAIQuickAction() {
        aiManager.cancelQuickAction()
    }

    func scrollAIView(by delta: CGFloat) {
        aiScrollRequest = AIScrollRequest(delta: delta)
    }

    func refreshAIHistory() {
        aiHistoryItems = aiManager.listHistory(query: query)
    }

    private func buildAIResults(query trimmed: String) -> [SearchResult] {
        if isShowingAIChat || isShowingAIQuickAction {
            return []
        }

        if let sub = activeAISubcommand {
            switch sub {
            case .newChat:
                return []

            case .history:
                let items = aiManager.listHistory(query: trimmed)
                aiHistoryItems = items
                let formatter = RelativeDateTimeFormatter()
                formatter.unitsStyle = .abbreviated
                let now = Date()
                return items.enumerated().map { idx, item in
                    let rel = formatter.localizedString(for: item.updatedAt, relativeTo: now)
                    return SearchResult(
                        id: "ai-hist-\(item.id.uuidString)",
                        title: item.title,
                        subtitle: "\(item.modelLabel) · \(rel)",
                        category: .ai,
                        symbolName: "bubble.left.and.bubble.right",
                        badge: "\(item.messageCount)",
                        appIcon: nil,
                        kind: .aiHistoryItem(item),
                        score: 1000 - idx
                    )
                }
            }
        }

        // Top-level AI menu: AI: New Chat, AI: History, then all Quick Actions directly
        let actions = settings.aiQuickActions
        if trimmed.isEmpty {
            var list: [SearchResult] = AISubcommand.allCases.enumerated().map { idx, sub in
                SearchResult(
                    id: "ai-menu-\(sub.id)",
                    title: sub.rootTitle,
                    subtitle: sub.subtitle,
                    category: .ai,
                    symbolName: sub.symbolName,
                    appIcon: nil,
                    kind: .aiSubcommand(sub),
                    score: 1000 - idx
                )
            }
            for (idx, action) in actions.enumerated() {
                list.append(
                    SearchResult(
                        id: "ai-qa-\(action.id.uuidString)",
                        title: "AI: \(action.name)",
                        subtitle: action.prompt,
                        category: .ai,
                        symbolName: action.symbolName,
                        appIcon: nil,
                        kind: .aiQuickAction(action),
                        score: 500 - idx
                    )
                )
            }
            return list
        }

        var scored: [SearchResult] = []
        for sub in AISubcommand.allCases {
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: sub.rootTitle, keywords: sub.keywords) {
                scored.append(
                    SearchResult(
                        id: "ai-menu-\(sub.id)",
                        title: sub.rootTitle,
                        subtitle: sub.subtitle,
                        category: .ai,
                        symbolName: sub.symbolName,
                        appIcon: nil,
                        kind: .aiSubcommand(sub),
                        score: s + 10
                    )
                )
            }
        }
        for action in actions {
            let displayTitle = "AI: \(action.name)"
            let keywords = (action.builtInKind?.keywords ?? []) + [action.prompt]
            if let s = FuzzyMatcher.bestScore(query: trimmed, primary: displayTitle, keywords: keywords) {
                scored.append(
                    SearchResult(
                        id: "ai-qa-\(action.id.uuidString)",
                        title: displayTitle,
                        subtitle: action.prompt,
                        category: .ai,
                        symbolName: action.symbolName,
                        appIcon: nil,
                        kind: .aiQuickAction(action),
                        score: s
                    )
                )
            }
        }
        return scored.sorted { $0.score > $1.score }
    }
}
