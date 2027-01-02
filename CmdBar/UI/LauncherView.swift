import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct LauncherView: View {
    @Bindable var viewModel: LauncherViewModel
    @FocusState private var isSearchFocused: Bool
    @FocusState private var isNewEventTitleFocused: Bool
    @FocusState private var isNewMailToFocused: Bool
    @FocusState private var isNewNoteTitleFocused: Bool
    @FocusState private var isNewReminderTitleFocused: Bool
    @FocusState private var focusedScriptFormFieldID: String?
    @FocusState private var isTranslatorInputFocused: Bool
    @FocusState private var isTransformInputFocused: Bool
    @FocusState private var isStringInspectorInputFocused: Bool
    @FocusState private var isRegexTestInputFocused: Bool
    @State private var aiChatScrollPosition = ScrollPosition(edge: .bottom)
    @State private var aiChatScrollOffsetY: CGFloat = 0
    @State private var aiChatMaxScrollY: CGFloat = 0
    @State private var aiQuickActionScrollPosition = ScrollPosition(edge: .top)
    @State private var aiQuickActionScrollOffsetY: CGFloat = 0
    @State private var aiQuickActionMaxScrollY: CGFloat = 0
    @State private var isAIChatDropTargeted: Bool = false
    @State private var isShowingStringOptionsPopover: Bool = false
    @State private var isShowingRegexFlagsPopover: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            searchBar

            Divider()
                .opacity(0.35)

            if let app = viewModel.uninstallingApp {
                appUninstallView(app: app)
            } else if viewModel.isCreatingCalendarEvent {
                calendarCreateEventView
            } else if viewModel.isCreatingMailDraft {
                mailComposeView
            } else if viewModel.isCreatingNote {
                noteCreateView
            } else if viewModel.isCreatingReminder {
                reminderCreateView
            } else if viewModel.isShowingScriptForm, let form = viewModel.scriptForm {
                scriptFormView(form: form)
            } else if viewModel.activeRootCommand == .translator {
                translatorView
            } else if viewModel.activeTransformSubcommand != nil {
                transformView
            } else if viewModel.isShowingStringInspector {
                stringInspectorView
            } else if viewModel.isShowingExtractText {
                extractTextView
            } else if viewModel.isShowingQRCodeGenerator {
                qrCodeView
            } else if viewModel.isShowingCronParser {
                cronParserView
            } else if viewModel.isShowingRegexTester {
                regexTesterView
            } else if viewModel.activeRootCommand == .dictation {
                dictationView
            } else if viewModel.isShowingAIChat {
                aiChatView
            } else if viewModel.isShowingAIQuickAction {
                aiQuickActionView
            } else if viewModel.isShowingStockDetail {
                stockDetailView
            } else if viewModel.isShowingWeatherDetail {
                WeatherDetailView(viewModel: viewModel)
            } else if viewModel.isShowingMapsDirections {
                MapsDirectionsView(viewModel: viewModel)
            } else if let preview = viewModel.activeGeneratorPreview {
                generatorPreviewView(preview: preview)
            } else if viewModel.isShowingColorConverter, let output = viewModel.colorOutput {
                VStack(spacing: 0) {
                    colorSwatchBanner(output)
                    Divider()
                        .opacity(0.35)
                    resultsList
                }
            } else if viewModel.isShowingHashGenerator {
                VStack(spacing: 0) {
                    hashControlsBanner
                    Divider()
                        .opacity(0.35)
                    if viewModel.results.isEmpty {
                        emptyState
                    } else {
                        resultsList
                    }
                }
            } else if viewModel.results.isEmpty {
                emptyState
            } else if viewModel.isEmojiGridActive {
                emojiGrid
            } else if viewModel.isShowingMapsPlaces, let selectedPlace = viewModel.selectedMapPlace {
                HStack(spacing: 0) {
                    resultsList
                        .frame(width: 280)

                    Divider()
                        .opacity(0.35)

                    MapsPlacePreviewPane(place: selectedPlace)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else if viewModel.isShowingSplitPreview, let selected = viewModel.selectedResult {
                HStack(spacing: 0) {
                    resultsList
                        .frame(width: 280)

                    Divider()
                        .opacity(0.35)

                    ResultPreviewPane(
                        result: selected,
                        filePreview: viewModel.activeFilePreview,
                        isLoadingFilePreview: viewModel.isLoadingFilePreview
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                resultsList
            }

            Divider()
                .opacity(0.35)

            footerBar
        }
        .frame(width: 680, height: 460)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    ((viewModel.isShowingAIChat || viewModel.isShowingHashGenerator || viewModel.isShowingExtractText) && isAIChatDropTargeted)
                        ? Color.accentColor.opacity(0.75)
                        : Color.primary.opacity(0.14),
                    lineWidth: ((viewModel.isShowingAIChat || viewModel.isShowingHashGenerator || viewModel.isShowingExtractText) && isAIChatDropTargeted) ? 2 : 1
                )
        )
        .onDrop(of: [.fileURL, .image], isTargeted: $isAIChatDropTargeted) { providers in
            if viewModel.isShowingAIChat {
                return handleAIChatDrop(providers: providers)
            }
            if viewModel.isShowingHashGenerator {
                return handleHashFileDrop(providers: providers)
            }
            if viewModel.isShowingExtractText {
                return handleExtractTextDrop(providers: providers)
            }
            return false
        }
        .onAppear {
            isSearchFocused = true
        }
        .onChange(of: viewModel.isSearchInputDisabled) { _, isDisabled in
            if !isDisabled {
                DispatchQueue.main.async {
                    isSearchFocused = true
                }
            }
        }
        .onChange(of: viewModel.isShowingAIChat) { _, _ in
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onChange(of: viewModel.isShowingAIQuickAction) { _, _ in
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onChange(of: viewModel.aiManager.quickActionNeedsInput) { _, needsInput in
            if needsInput {
                DispatchQueue.main.async {
                    isSearchFocused = true
                }
            }
        }
        .onChange(of: viewModel.dictationManager.combinedTranscript) { _, _ in
            viewModel.syncAIChatDictationTranscript()
        }
        .onChange(of: viewModel.regexFocusToggleToken) { _, _ in
            guard viewModel.isShowingRegexTester else { return }
            if isRegexTestInputFocused {
                isRegexTestInputFocused = false
                isSearchFocused = true
            } else {
                isSearchFocused = false
                isRegexTestInputFocused = true
            }
        }
        .onChange(of: viewModel.isShowingRegexTester) { _, isShowing in
            if !isShowing {
                isShowingRegexFlagsPopover = false
                isRegexTestInputFocused = false
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            if let breadcrumb = viewModel.breadcrumbTitle {
                Button {
                    viewModel.navigateBack()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text(breadcrumb)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .help("Back (⎋)")
            } else {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if viewModel.activeRootCommand == .translator {
                Spacer(minLength: 8)
                translatorHeaderControls
            } else if viewModel.activeRootCommand == .dictation {
                Spacer(minLength: 8)
                dictationHeaderControls
            } else if viewModel.isShowingAIChat || (viewModel.isShowingAIQuickAction && viewModel.aiManager.quickActionNeedsInput) {
                TextField(
                    viewModel.searchPlaceholder,
                    text: $viewModel.query,
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .regular))
                .lineLimit(1...3)
                .disabled(viewModel.isAIChatDictating)
                .focused($isSearchFocused)
            } else if viewModel.isShowingAIQuickAction {
                Spacer(minLength: 8)
                if let action = viewModel.activeAIQuickAction {
                    let selection = viewModel.aiManager.resolvedSelection(action.modelOverride ?? viewModel.settings.aiQuickActionsModel)
                    Text(viewModel.aiManager.shortLabel(for: selection))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
            } else {
                TextField(
                    viewModel.searchPlaceholder,
                    text: $viewModel.query
                )
                .textFieldStyle(.plain)
                .font(.system(size: 18, weight: .regular))
                .disabled(viewModel.isSearchInputDisabled)
                .focused($isSearchFocused)
                .onSubmit {
                    viewModel.executeSelected()
                }
            }

            if viewModel.isShowingAIChat {
                if viewModel.isAIChatDictating {
                    dictationHeaderControls
                } else {
                    let options = viewModel.aiManager.availableModelOptions()
                    Menu {
                        ForEach(options) { option in
                            Button {
                                viewModel.aiManager.selectChatModel(option.selection)
                            } label: {
                                if viewModel.aiManager.selectedModel == option.selection {
                                    Label(option.fullDisplayName, systemImage: "checkmark")
                                } else {
                                    Text(option.fullDisplayName)
                                }
                            }
                        }
                    } label: {
                        Text(viewModel.aiManager.shortLabel(for: viewModel.aiManager.selectedModel))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                    .fixedSize()
                }
            } else if viewModel.isBrowsingSystemProcesses {
                Menu {
                    ForEach(ProcessSortOrder.allCases) { order in
                        Button {
                            viewModel.activeProcessSortOrder = order
                        } label: {
                            if viewModel.activeProcessSortOrder == order {
                                Label(order.title, systemImage: "checkmark")
                            } else {
                                Text(order.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeProcessSortOrder.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .calendar && !viewModel.isCreatingCalendarEvent {
                Menu {
                    ForEach(CalendarRange.allCases) { range in
                        Button {
                            viewModel.activeCalendarRange = range
                        } label: {
                            if viewModel.activeCalendarRange == range {
                                Label(range.title, systemImage: "checkmark")
                            } else {
                                Text(range.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeCalendarRange.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .safari && viewModel.activeSafariSubcommand == .history {
                Menu {
                    ForEach(SafariHistoryRange.allCases) { range in
                        Button {
                            viewModel.activeSafariHistoryRange = range
                        } label: {
                            if viewModel.activeSafariHistoryRange == range {
                                Label(range.title, systemImage: "checkmark")
                            } else {
                                Text(range.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeSafariHistoryRange.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .mail && !viewModel.isCreatingMailDraft {
                Menu {
                    ForEach(MailFilter.allCases) { filter in
                        Button {
                            viewModel.activeMailFilter = filter
                        } label: {
                            if viewModel.activeMailFilter == filter {
                                Label(filter.title, systemImage: "checkmark")
                            } else {
                                Text(filter.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeMailFilter.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .maps {
                Menu {
                    ForEach(MapsViewMode.allCases) { mode in
                        Button {
                            viewModel.activeMapsViewMode = mode
                        } label: {
                            if viewModel.activeMapsViewMode == mode {
                                Label(mode.title, systemImage: "checkmark")
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeMapsViewMode.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .music && !viewModel.isMusicDrilledIn {
                Menu {
                    ForEach(MusicFilter.allCases) { filter in
                        Button {
                            viewModel.activeMusicFilter = filter
                        } label: {
                            if viewModel.activeMusicFilter == filter {
                                Label(filter.title, systemImage: "checkmark")
                            } else {
                                Text(filter.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeMusicFilter.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .podcasts && viewModel.activePodcastShow == nil {
                Menu {
                    ForEach(PodcastsFilter.allCases) { filter in
                        Button {
                            viewModel.activePodcastsFilter = filter
                        } label: {
                            if viewModel.activePodcastsFilter == filter {
                                Label(filter.title, systemImage: "checkmark")
                            } else {
                                Text(filter.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activePodcastsFilter.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .notes && !viewModel.isCreatingNote && !viewModel.noteFolders.isEmpty {
                Menu {
                    Button {
                        viewModel.activeNotesFolderName = nil
                    } label: {
                        if viewModel.activeNotesFolderName == nil {
                            Label("All Folders", systemImage: "checkmark")
                        } else {
                            Text("All Folders")
                        }
                    }

                    Divider()

                    ForEach(viewModel.noteFolders) { folder in
                        Button {
                            viewModel.activeNotesFolderName = folder.name
                        } label: {
                            if viewModel.activeNotesFolderName == folder.name {
                                Label(folder.name, systemImage: "checkmark")
                            } else {
                                Text(folder.name)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeNotesFolderName ?? "All Folders")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeRootCommand == .reminders && !viewModel.isCreatingReminder {
                Menu {
                    ForEach(ReminderFilter.allCases) { filter in
                        Button {
                            viewModel.activeRemindersFilter = filter
                        } label: {
                            if viewModel.activeRemindersFilter == filter {
                                Label(filter.title, systemImage: "checkmark")
                            } else {
                                Text(filter.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeRemindersFilter.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if let transformSub = viewModel.activeTransformSubcommand,
                      transformSub.supportsDirection {
                Menu {
                    ForEach(TransformDirection.allCases) { direction in
                        Button {
                            viewModel.activeTransformDirection = direction
                        } label: {
                            if viewModel.activeTransformDirection == direction {
                                Label(direction.title, systemImage: "checkmark")
                            } else {
                                Text(direction.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeTransformDirection.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.isShowingQRCodeGenerator {
                Menu {
                    ForEach(QRCorrectionLevel.allCases) { level in
                        Button {
                            viewModel.activeQRCorrectionLevel = level
                        } label: {
                            if viewModel.activeQRCorrectionLevel == level {
                                Label(level.menuTitle, systemImage: "checkmark")
                            } else {
                                Text(level.menuTitle)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeQRCorrectionLevel.badgeTitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.isShowingRegexTester {
                Button {
                    isShowingRegexFlagsPopover.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text(viewModel.regexFlags.badgeTitle)
                            .font(.system(
                                size: 12,
                                weight: .medium,
                                design: viewModel.regexFlags.shortCode.isEmpty ? .default : .monospaced
                            ))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .popover(isPresented: $isShowingRegexFlagsPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("i — Case insensitive", isOn: $viewModel.regexFlags.caseInsensitive)
                        Toggle("m — Multiline (^ and $)", isOn: $viewModel.regexFlags.multiline)
                        Toggle("s — Dot matches newline", isOn: $viewModel.regexFlags.dotMatchesNewline)
                        Toggle("x — Ignore whitespace & comments", isOn: $viewModel.regexFlags.ignoreWhitespace)
                    }
                    .toggleStyle(.checkbox)
                    .font(.system(size: 13))
                    .padding(12)
                    .fixedSize()
                }
            } else if viewModel.isShowingCronParser {
                Menu {
                    ForEach(CronTimeZoneMode.allCases) { mode in
                        Button {
                            viewModel.activeCronTimeZoneMode = mode
                        } label: {
                            if viewModel.activeCronTimeZoneMode == mode {
                                Label(mode.title, systemImage: "checkmark")
                            } else {
                                Text(mode.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeCronTimeZoneMode.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeGeneratorSubcommand == .uuid {
                Menu {
                    ForEach(UUIDVersion.allCases) { version in
                        Button {
                            viewModel.activeUUIDVersion = version
                        } label: {
                            if viewModel.activeUUIDVersion == version {
                                Label(version.title, systemImage: "checkmark")
                            } else {
                                Text(version.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeUUIDVersion.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            } else if viewModel.activeGeneratorSubcommand == .string {
                Button {
                    isShowingStringOptionsPopover.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Text("Options")
                            .font(.system(size: 12, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .popover(isPresented: $isShowingStringOptionsPopover, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Lowercase (a–z)", isOn: $viewModel.activeStringOptions.includeLowercase)
                        Toggle("Uppercase (A–Z)", isOn: $viewModel.activeStringOptions.includeUppercase)
                        Toggle("Digits (0–9)", isOn: $viewModel.activeStringOptions.includeDigits)
                        Toggle("Symbols (!@#$…)", isOn: $viewModel.activeStringOptions.includeSymbols)
                        Divider()
                        Toggle("Exclude ambiguous characters", isOn: $viewModel.activeStringOptions.excludeAmbiguous)
                        Toggle("Exclude shell-unsafe symbols", isOn: $viewModel.activeStringOptions.excludeShellUnsafeSymbols)
                    }
                    .toggleStyle(.checkbox)
                    .font(.system(size: 13))
                    .padding(12)
                    .fixedSize()
                }
                .onChange(of: viewModel.activeGeneratorSubcommand) { _, newValue in
                    if newValue != .string {
                        isShowingStringOptionsPopover = false
                    }
                }
            } else if viewModel.activeScriptSource != nil
                && !viewModel.isShowingScriptForm
                && !viewModel.scriptFilters.isEmpty {
                Menu {
                    ForEach(viewModel.scriptFilters) { filter in
                        Button {
                            viewModel.activeScriptFilterID = filter.id
                        } label: {
                            if viewModel.activeScriptFilter?.id == filter.id {
                                Label(filter.title, systemImage: "checkmark")
                            } else {
                                Text(filter.title)
                            }
                        }
                    }
                } label: {
                    Text(viewModel.activeScriptFilter?.title ?? "")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.08), in: Capsule())
                .fixedSize()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var calendarCreateEventView: some View {
        VStack(alignment: .leading, spacing: 12) {
            calendarFormRow("Title") {
                TextField("Event title", text: $viewModel.newEventTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNewEventTitleFocused)
            }

            calendarFormRow("Calendar") {
                if !viewModel.calendarOptions.isEmpty {
                    Picker("", selection: $viewModel.newEventCalendarID) {
                        ForEach(viewModel.calendarOptions) { option in
                            HStack(spacing: 6) {
                                if let dot = calendarColorDotImage(option.color) {
                                    Image(nsImage: dot)
                                }
                                Text(option.title)
                            }
                            .tag(option.id)
                        }
                    }
                    .labelsHidden()
                    .focusable()
                    .onKeyPress(.upArrow) {
                        stepCalendarSelection(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        stepCalendarSelection(by: 1)
                        return .handled
                    }
                    .frame(maxWidth: 240, alignment: .leading)
                }
                Spacer()
            }

            calendarFormRow("Date") {
                HStack(spacing: 12) {
                    DatePicker(
                        "",
                        selection: $viewModel.newEventStartDate,
                        displayedComponents: viewModel.newEventIsAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                    .labelsHidden()
                    .onChange(of: viewModel.newEventStartDate) { _, newStart in
                        if viewModel.newEventEndDate <= newStart {
                            viewModel.newEventEndDate = newStart.addingTimeInterval(3600)
                        }
                    }

                    if !viewModel.newEventIsAllDay {
                        Text("–")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        DatePicker(
                            "",
                            selection: $viewModel.newEventEndDate,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .labelsHidden()
                    }

                    Toggle("All-day", isOn: $viewModel.newEventIsAllDay)
                        .toggleStyle(.checkbox)
                        .focusable()
                        .onKeyPress(.space) {
                            viewModel.newEventIsAllDay.toggle()
                            return .handled
                        }

                    Spacer()
                }
            }

            calendarFormRow("Location") {
                TextField("Add location (optional)", text: $viewModel.newEventLocation)
                    .textFieldStyle(.roundedBorder)
            }

            calendarFormRow("Notes", alignTop: true) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $viewModel.newEventNotes)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)

                    if viewModel.newEventNotes.isEmpty {
                        Text("Add notes (optional)")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                )
            }

            if let error = viewModel.newEventErrorMessage {
                calendarFormRow("") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            DispatchQueue.main.async {
                isNewEventTitleFocused = true
            }
        }
    }

    private func calendarColorDotImage(_ rgb: CalendarRGBColor?) -> NSImage? {
        guard let rgb else { return nil }
        let size = NSSize(width: 10, height: 10)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: 1, y: 1, width: 8, height: 8)).fill()
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private func stepNoteFolderSelection(by delta: Int) {
        let folders = viewModel.noteFolders
        guard !folders.isEmpty else { return }
        let currentIndex = folders.firstIndex(where: { $0.name == viewModel.newNoteFolderName }) ?? 0
        let nextIndex = (currentIndex + delta + folders.count) % folders.count
        viewModel.newNoteFolderName = folders[nextIndex].name
    }

    private func stepMailAccountSelection(by delta: Int) {
        let choices: [String] = [""] + viewModel.mailAccounts.map(\.email)
        guard choices.count > 1 else { return }
        let currentIndex = choices.firstIndex(of: viewModel.newMailFrom) ?? 0
        let nextIndex = (currentIndex + delta + choices.count) % choices.count
        viewModel.newMailFrom = choices[nextIndex]
    }

    private var mailComposeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !viewModel.mailAccounts.isEmpty {
                calendarFormRow("From") {
                    Picker("", selection: $viewModel.newMailFrom) {
                        Text("Default").tag("")
                        ForEach(viewModel.mailAccounts) { account in
                            Text(account.displayLabel).tag(account.email)
                        }
                    }
                    .labelsHidden()
                    .focusable()
                    .onKeyPress(.upArrow) {
                        stepMailAccountSelection(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        stepMailAccountSelection(by: 1)
                        return .handled
                    }
                    .frame(maxWidth: 320, alignment: .leading)
                    Spacer()
                }
            }

            calendarFormRow("To") {
                TextField("recipient@example.com", text: $viewModel.newMailTo)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNewMailToFocused)
            }

            calendarFormRow("Subject") {
                TextField("Email subject", text: $viewModel.newMailSubject)
                    .textFieldStyle(.roundedBorder)
            }

            calendarFormRow("Body", alignTop: true) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $viewModel.newMailBody)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)

                    if viewModel.newMailBody.isEmpty {
                        Text("Write your message (optional)")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                )
            }

            if let error = viewModel.newMailErrorMessage {
                calendarFormRow("") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            DispatchQueue.main.async {
                isNewMailToFocused = true
            }
        }
    }

    private var noteCreateView: some View {
        VStack(alignment: .leading, spacing: 12) {
            calendarFormRow("Title") {
                TextField("Note title", text: $viewModel.newNoteTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNewNoteTitleFocused)
            }

            if !viewModel.noteFolders.isEmpty {
                calendarFormRow("Folder") {
                    Picker("", selection: $viewModel.newNoteFolderName) {
                        ForEach(viewModel.noteFolders) { folder in
                            Text(folder.name).tag(folder.name)
                        }
                    }
                    .labelsHidden()
                    .focusable()
                    .onKeyPress(.upArrow) {
                        stepNoteFolderSelection(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        stepNoteFolderSelection(by: 1)
                        return .handled
                    }
                    .frame(maxWidth: 240, alignment: .leading)
                    Spacer()
                }
            }

            calendarFormRow("Body", alignTop: true) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $viewModel.newNoteBody)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)

                    if viewModel.newNoteBody.isEmpty {
                        Text("Add note content (optional)")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                )
            }

            if let error = viewModel.newNoteErrorMessage {
                calendarFormRow("") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            DispatchQueue.main.async {
                isNewNoteTitleFocused = true
            }
        }
    }

    private func stepScriptSelectField(_ field: ScriptFormField, by delta: Int) {
        let options = field.options
        guard !options.isEmpty else { return }
        let current = viewModel.scriptFormStringValues[field.id] ?? options[0].id
        let currentIndex = options.firstIndex(where: { $0.id == current }) ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        viewModel.scriptFormStringValues[field.id] = options[nextIndex].id
    }

    private func scriptFormView(form: ScriptForm) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(form.fields) { field in
                    scriptFormFieldRow(field)
                }

                if let error = viewModel.scriptFormErrorMessage {
                    calendarFormRow("") {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .disabled(viewModel.isSubmittingScriptForm)
        .onAppear {
            DispatchQueue.main.async {
                focusedScriptFormFieldID = form.fields.first(where: {
                    $0.type == .text || $0.type == .textarea
                })?.id
            }
        }
    }

    @ViewBuilder
    private func scriptFormFieldRow(_ field: ScriptFormField) -> some View {
        switch field.type {
        case .text:
            calendarFormRow(field.label) {
                TextField(
                    field.placeholder ?? "",
                    text: Binding(
                        get: { viewModel.scriptFormStringValues[field.id] ?? "" },
                        set: { viewModel.scriptFormStringValues[field.id] = $0 }
                    )
                )
                .textFieldStyle(.roundedBorder)
                .focused($focusedScriptFormFieldID, equals: field.id)
            }

        case .textarea:
            calendarFormRow(field.label, alignTop: true) {
                let textBinding = Binding<String>(
                    get: { viewModel.scriptFormStringValues[field.id] ?? "" },
                    set: { viewModel.scriptFormStringValues[field.id] = $0 }
                )
                ZStack(alignment: .topLeading) {
                    TextEditor(text: textBinding)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .focused($focusedScriptFormFieldID, equals: field.id)

                    if let placeholder = field.placeholder, textBinding.wrappedValue.isEmpty {
                        Text(placeholder)
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 96, maxHeight: 160)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                )
            }

        case .select:
            calendarFormRow(field.label) {
                Picker(
                    "",
                    selection: Binding(
                        get: { viewModel.scriptFormStringValues[field.id] ?? field.options.first?.id ?? "" },
                        set: { viewModel.scriptFormStringValues[field.id] = $0 }
                    )
                ) {
                    ForEach(field.options) { option in
                        Text(option.title).tag(option.id)
                    }
                }
                .labelsHidden()
                .focusable()
                .onKeyPress(.upArrow) {
                    stepScriptSelectField(field, by: -1)
                    return .handled
                }
                .onKeyPress(.downArrow) {
                    stepScriptSelectField(field, by: 1)
                    return .handled
                }
                .frame(maxWidth: 280, alignment: .leading)
                Spacer()
            }

        case .toggle:
            calendarFormRow(field.label) {
                Toggle(
                    field.placeholder ?? "",
                    isOn: Binding(
                        get: { viewModel.scriptFormBoolValues[field.id] ?? false },
                        set: { viewModel.scriptFormBoolValues[field.id] = $0 }
                    )
                )
                .toggleStyle(.checkbox)
                .focusable()
                .onKeyPress(.space) {
                    let current = viewModel.scriptFormBoolValues[field.id] ?? false
                    viewModel.scriptFormBoolValues[field.id] = !current
                    return .handled
                }
                Spacer()
            }

        case .datetime:
            calendarFormRow(field.label) {
                DatePicker(
                    "",
                    selection: Binding(
                        get: { viewModel.scriptFormDateValues[field.id] ?? Date() },
                        set: { viewModel.scriptFormDateValues[field.id] = $0 }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .labelsHidden()
                Spacer()
            }
        }
    }

    private func stepReminderListSelection(by delta: Int) {
        let options = viewModel.reminderListOptions
        guard !options.isEmpty else { return }
        let currentIndex = options.firstIndex(where: { $0.id == viewModel.newReminderListID }) ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        viewModel.newReminderListID = options[nextIndex].id
    }

    private func stepReminderPriority(by delta: Int) {
        let all = ReminderPriority.allCases
        let currentIndex = all.firstIndex(of: viewModel.newReminderPriority) ?? 0
        let nextIndex = (currentIndex + delta + all.count) % all.count
        viewModel.newReminderPriority = all[nextIndex]
    }

    private var reminderCreateView: some View {
        VStack(alignment: .leading, spacing: 12) {
            calendarFormRow("Title") {
                TextField("Reminder title", text: $viewModel.newReminderTitle)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNewReminderTitleFocused)
            }

            calendarFormRow("List") {
                if !viewModel.reminderListOptions.isEmpty {
                    Picker("", selection: $viewModel.newReminderListID) {
                        ForEach(viewModel.reminderListOptions) { option in
                            HStack(spacing: 6) {
                                if let dot = calendarColorDotImage(option.color) {
                                    Image(nsImage: dot)
                                }
                                Text(option.title)
                            }
                            .tag(option.id)
                        }
                    }
                    .labelsHidden()
                    .focusable()
                    .onKeyPress(.upArrow) {
                        stepReminderListSelection(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        stepReminderListSelection(by: 1)
                        return .handled
                    }
                    .frame(maxWidth: 240, alignment: .leading)
                }
                Spacer()
            }

            calendarFormRow("Priority") {
                Picker("", selection: $viewModel.newReminderPriority) {
                    ForEach(ReminderPriority.allCases) { priority in
                        Text(priority.title).tag(priority)
                    }
                }
                .labelsHidden()
                .focusable()
                .onKeyPress(.upArrow) {
                    stepReminderPriority(by: -1)
                    return .handled
                }
                .onKeyPress(.downArrow) {
                    stepReminderPriority(by: 1)
                    return .handled
                }
                .frame(maxWidth: 160, alignment: .leading)
                Spacer()
            }

            calendarFormRow("Due") {
                HStack(spacing: 12) {
                    Toggle("Date", isOn: $viewModel.newReminderHasDueDate)
                        .toggleStyle(.checkbox)
                        .focusable()
                        .onKeyPress(.space) {
                            viewModel.newReminderHasDueDate.toggle()
                            return .handled
                        }

                    if viewModel.newReminderHasDueDate {
                        Toggle("Time", isOn: $viewModel.newReminderHasDueTime)
                            .toggleStyle(.checkbox)
                            .focusable()
                            .onKeyPress(.space) {
                                viewModel.newReminderHasDueTime.toggle()
                                return .handled
                            }

                        DatePicker(
                            "",
                            selection: $viewModel.newReminderDueDate,
                            displayedComponents: viewModel.newReminderHasDueTime ? [.date, .hourAndMinute] : [.date]
                        )
                        .labelsHidden()
                    }

                    Spacer()
                }
            }

            calendarFormRow("Notes", alignTop: true) {
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $viewModel.newReminderNotes)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(6)

                    if viewModel.newReminderNotes.isEmpty {
                        Text("Add notes (optional)")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                )
            }

            if let error = viewModel.newReminderErrorMessage {
                calendarFormRow("") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            DispatchQueue.main.async {
                isNewReminderTitleFocused = true
            }
        }
    }

    private func stepCalendarSelection(by delta: Int) {
        let options = viewModel.calendarOptions
        guard !options.isEmpty else { return }
        let currentIndex = options.firstIndex(where: { $0.id == viewModel.newEventCalendarID }) ?? 0
        let nextIndex = (currentIndex + delta + options.count) % options.count
        viewModel.newEventCalendarID = options[nextIndex].id
    }

    private func calendarFormRow<Content: View>(
        _ label: String,
        alignTop: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: alignTop ? .top : .center, spacing: 12) {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(width: 68, alignment: .trailing)
                .padding(.top, alignTop ? 6 : 0)

            content()
        }
    }

    private func calendarDayHeader(at index: Int) -> String? {
        guard viewModel.activeRootCommand == .calendar,
              viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              viewModel.results.indices.contains(index),
              case .calendarEvent(let event) = viewModel.results[index].kind
        else {
            return nil
        }
        let currentDay = event.daySectionTitle()
        if index > 0,
           viewModel.results.indices.contains(index - 1),
           case .calendarEvent(let previousEvent) = viewModel.results[index - 1].kind {
            if previousEvent.daySectionTitle() == currentDay {
                return nil
            }
        }
        return currentDay
    }

    private func stockSectionHeader(at index: Int) -> String? {
        guard viewModel.activeRootCommand == .stocks,
              !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              viewModel.results.indices.contains(index)
        else {
            return nil
        }
        let isSearchMatch: Bool
        switch viewModel.results[index].kind {
        case .stockWatchlist:
            isSearchMatch = false
        case .stockSearchMatch:
            isSearchMatch = true
        default:
            return nil
        }
        if index == 0 {
            return isSearchMatch ? "Search Results" : "Watchlist"
        }
        guard viewModel.results.indices.contains(index - 1) else {
            return nil
        }
        let prevIsSearchMatch: Bool
        switch viewModel.results[index - 1].kind {
        case .stockSearchMatch:
            prevIsSearchMatch = true
        default:
            prevIsSearchMatch = false
        }
        if isSearchMatch != prevIsSearchMatch {
            return isSearchMatch ? "Search Results" : "Watchlist"
        }
        return nil
    }

    private func weatherSectionHeader(at index: Int) -> String? {
        guard viewModel.activeRootCommand == .weather,
              !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              viewModel.results.indices.contains(index)
        else {
            return nil
        }
        let isSearchMatch: Bool
        switch viewModel.results[index].kind {
        case .weatherLocation:
            isSearchMatch = false
        case .weatherSearchMatch:
            isSearchMatch = true
        default:
            return nil
        }
        if index == 0 {
            return isSearchMatch ? "Search Results" : "Locations"
        }
        guard viewModel.results.indices.contains(index - 1) else {
            return nil
        }
        let prevIsSearchMatch: Bool
        switch viewModel.results[index - 1].kind {
        case .weatherSearchMatch:
            prevIsSearchMatch = true
        default:
            prevIsSearchMatch = false
        }
        if isSearchMatch != prevIsSearchMatch {
            return isSearchMatch ? "Search Results" : "Locations"
        }
        return nil
    }

    private func rootOverviewSectionTitle(for result: SearchResult) -> String? {
        if case .updateAvailable = result.kind {
            return "Update"
        }
        if case .activeTimer = result.kind {
            return "Timers"
        }
        if case .activeKeepAwake = result.kind {
            return "Keep Awake"
        }
        if result.favoriteCommandID != nil {
            return "Favorites"
        }
        if result.recentCommandID != nil {
            return viewModel.settings.topCommandsMode.sectionHeader
        }
        if case .rootCommand = result.kind {
            return "Commands"
        }
        return nil
    }

    private func rootOverviewSectionHeader(at index: Int) -> String? {
        guard !viewModel.isInSubView,
              viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              viewModel.results.indices.contains(index)
        else {
            return nil
        }

        let hasTopSection = viewModel.results.contains { result in
            guard let title = rootOverviewSectionTitle(for: result) else { return false }
            return title != "Commands"
        }
        guard hasTopSection,
              let currentTitle = rootOverviewSectionTitle(for: viewModel.results[index])
        else {
            return nil
        }

        if index == 0 || rootOverviewSectionTitle(for: viewModel.results[index - 1]) != currentTitle {
            return currentTitle
        }
        return nil
    }

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, result in
                        VStack(alignment: .leading, spacing: 2) {
                            if let header = calendarDayHeader(at: index)
                                ?? stockSectionHeader(at: index)
                                ?? weatherSectionHeader(at: index)
                                ?? rootOverviewSectionHeader(at: index) {
                                HStack(spacing: 8) {
                                    Text(header)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    Rectangle()
                                        .fill(Color.primary.opacity(0.10))
                                        .frame(height: 1)
                                }
                                .padding(.horizontal, 10)
                                .padding(.top, index == 0 ? 2 : 8)
                                .padding(.bottom, 2)
                            }

                            ResultRowView(
                                result: result,
                                isSelected: index == viewModel.selectedIndex,
                                onSelect: {
                                    viewModel.selectedIndex = index
                                    viewModel.execute(result)
                                }
                            )
                        }
                        .id(result.id)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .id(viewModel.breadcrumbTitle ?? "root")
            .onChange(of: viewModel.query) { _, _ in
                if let first = viewModel.results.first {
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if viewModel.results.indices.contains(newIndex) {
                    withAnimation(.easeOut(duration: 0.08)) {
                        proxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private func appUninstallView(app: AppItem) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: viewModel.apps.icon(for: app))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Text(app.bundleIdentifier ?? app.url.path)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                if !viewModel.isScanningUninstall {
                    let selectedCount = viewModel.uninstallSelectedCount
                    let totalCount = viewModel.uninstallItems.count
                    let sizeText = ByteCountFormatter.string(
                        fromByteCount: viewModel.uninstallSelectedBytes,
                        countStyle: .file
                    )
                    Text("\(selectedCount) of \(totalCount) · \(sizeText)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()
                .opacity(0.35)

            if viewModel.isScanningUninstall {
                VStack(spacing: 10) {
                    Spacer()
                    ProgressView()
                        .controlSize(.regular)
                    Text("Scanning related files…")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(viewModel.uninstallItems.enumerated()), id: \.element.id) { index, item in
                                UninstallItemRowView(
                                    item: item,
                                    isHighlighted: index == viewModel.uninstallSelectedIndex
                                ) {
                                    viewModel.uninstallSelectedIndex = index
                                    viewModel.toggleUninstallItem(id: item.id)
                                }
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }
                    .onChange(of: viewModel.uninstallSelectedIndex) { _, newIndex in
                        if viewModel.uninstallItems.indices.contains(newIndex) {
                            withAnimation(.easeOut(duration: 0.1)) {
                                proxy.scrollTo(viewModel.uninstallItems[newIndex].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dictationHeaderControls: some View {
        let quickSwitch = viewModel.dictationQuickSwitchOptions
        let quickSwitchIDs = Set(quickSwitch.map { $0.identifier.lowercased() })
        let otherLanguages = viewModel.dictationManager.supportedLanguages.filter {
            !quickSwitchIDs.contains($0.identifier.lowercased())
        }

        return HStack(spacing: 8) {
            Menu {
                if !quickSwitch.isEmpty {
                    ForEach(quickSwitch) { lang in
                        Button {
                            viewModel.selectDictationLanguage(lang)
                        } label: {
                            if DictationLanguage.isSameLanguage(viewModel.dictationActiveLanguage, lang) {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }

                    if !otherLanguages.isEmpty {
                        Divider()
                    }
                }

                ForEach(otherLanguages) { lang in
                    Button {
                        viewModel.selectDictationLanguage(lang)
                    } label: {
                        if DictationLanguage.isSameLanguage(viewModel.dictationActiveLanguage, lang) {
                            Label(lang.displayName, systemImage: "checkmark")
                        } else {
                            Text(lang.displayName)
                        }
                    }
                }
            } label: {
                Text(viewModel.dictationActiveLanguage.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }
            .menuStyle(.borderlessButton)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.08), in: Capsule())
            .fixedSize()
        }
    }

    private var dictationView: some View {
        let manager = viewModel.dictationManager

        return VStack(spacing: 0) {
            switch manager.state {
            case .downloadingModel(let language, let progress):
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("Downloading \(language.displayName) speech model…")
                        .font(.headline)
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .frame(width: 260)
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)

            case .error(let message):
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "microphone.slash")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 440)
                    HStack(spacing: 10) {
                        Button("Try Again") {
                            viewModel.restartDictation()
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Open Dictation Settings") {
                            viewModel.onDismiss?()
                            viewModel.onOpenDictationSettings?()
                        }
                        .buttonStyle(.bordered)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)

            case .idle, .preparing, .recording, .finalizing:
                VStack(spacing: 0) {
                    dictationWaveformBar

                    Divider()
                        .opacity(0.3)

                    // Live transcript preview
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                if manager.combinedTranscript.isEmpty {
                                    Text("Speak into your microphone…")
                                        .font(.system(size: 16))
                                        .foregroundStyle(.tertiary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    let separator = (!manager.finalizedTranscript.isEmpty && !manager.volatileTranscript.isEmpty) ? " " : ""
                                    Text("\(Text(manager.finalizedTranscript).foregroundStyle(.primary))\(separator)\(Text(manager.volatileTranscript).foregroundStyle(.secondary))")
                                        .font(.system(size: 16, weight: .regular))
                                        .lineSpacing(4)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                Color.clear
                                    .frame(height: 1)
                                    .id("dictationTranscriptBottom")
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 14)
                        }
                        .onChange(of: manager.combinedTranscript) { _, _ in
                            proxy.scrollTo("dictationTranscriptBottom", anchor: .bottom)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dictationWaveformBar: some View {
        let manager = viewModel.dictationManager

        return HStack(spacing: 12) {
            Image(systemName: manager.state == .recording ? "microphone.fill" : "microphone")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(manager.state == .recording ? Color.red : Color.secondary)
                .frame(width: 20)

            HStack(alignment: .center, spacing: 0) {
                ForEach(Array(manager.audioLevels.enumerated()), id: \.offset) { _, level in
                    let barHeight = max(4, CGFloat(level) * 26)
                    Capsule()
                        .fill(manager.state == .recording ? Color.accentColor : Color.secondary.opacity(0.35))
                        .frame(width: 3, height: barHeight)
                        .frame(maxWidth: .infinity)
                        .animation(.easeOut(duration: 0.08), value: level)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)

            if manager.state == .preparing {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Starting…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            } else if manager.state == .finalizing {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Finalizing…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            } else {
                Text(Self.formatElapsed(manager.elapsedSeconds))
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private static func formatElapsed(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%d:%02d", mins, secs)
    }

    private var translatorHeaderControls: some View {
        let quickSwitch = viewModel.settings.translatorQuickSwitchLanguages.map {
            TranslatorLanguage(identifier: $0)
        }
        let quickSwitchIDs = Set(quickSwitch.map(\.identifier))
        let otherLanguages = viewModel.translatorManager.supportedLanguages.filter {
            !quickSwitchIDs.contains($0.identifier)
        }

        return HStack(spacing: 6) {
            Menu {
                Button {
                    viewModel.translatorSourceLanguage = nil
                } label: {
                    if viewModel.translatorSourceLanguage == nil {
                        Label("Auto-Detect", systemImage: "checkmark")
                    } else {
                        Text("Auto-Detect")
                    }
                }

                Divider()

                if !quickSwitch.isEmpty {
                    ForEach(quickSwitch) { lang in
                        Button {
                            viewModel.translatorSourceLanguage = lang
                        } label: {
                            if viewModel.translatorSourceLanguage == lang {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }

                    if !otherLanguages.isEmpty {
                        Divider()
                    }
                }

                ForEach(otherLanguages) { lang in
                    Button {
                        viewModel.translatorSourceLanguage = lang
                    } label: {
                        if viewModel.translatorSourceLanguage == lang {
                            Label(lang.displayName, systemImage: "checkmark")
                        } else {
                            Text(lang.displayName)
                        }
                    }
                }
            } label: {
                Text(viewModel.translatorSourceLabel)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }
            .menuStyle(.borderlessButton)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.08), in: Capsule())
            .fixedSize()

            Button {
                viewModel.swapTranslatorLanguages()
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            .help("Swap languages (⌘S)")

            Menu {
                if !quickSwitch.isEmpty {
                    ForEach(quickSwitch) { lang in
                        Button {
                            viewModel.translatorTargetLanguage = lang
                        } label: {
                            if viewModel.translatorDisplayedTargetLanguage.identifier == lang.identifier {
                                Label(lang.displayName, systemImage: "checkmark")
                            } else {
                                Text(lang.displayName)
                            }
                        }
                    }

                    if !otherLanguages.isEmpty {
                        Divider()
                    }
                }

                ForEach(otherLanguages) { lang in
                    Button {
                        viewModel.translatorTargetLanguage = lang
                    } label: {
                        if viewModel.translatorDisplayedTargetLanguage.identifier == lang.identifier {
                            Label(lang.displayName, systemImage: "checkmark")
                        } else {
                            Text(lang.displayName)
                        }
                    }
                }
            } label: {
                Text(viewModel.translatorDisplayedTargetLanguage.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }
            .menuStyle(.borderlessButton)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.primary.opacity(0.08), in: Capsule())
            .fixedSize()
        }
    }

    private var translatorView: some View {
        HStack(spacing: 12) {
            // Source input pane
            TextEditor(text: $viewModel.translatorInputText)
                .font(.system(size: 15))
                .scrollContentBackground(.hidden)
                .focused($isTranslatorInputFocused)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.primary.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
                )

            // Translated output pane
            ZStack(alignment: .topLeading) {
                if viewModel.isTranslating && viewModel.translatorOutputText.isEmpty {
                    VStack {
                        Spacer()
                        ProgressView()
                            .controlSize(.small)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let missing = viewModel.translatorMissingPackPair {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "arrow.down.circle")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                        Text("Language pack not installed")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("\(missing.source.displayName) → \(missing.target.displayName)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Button("Open Translator Settings") {
                            viewModel.onOpenTranslatorSettings?()
                        }
                        .controlSize(.regular)
                        .padding(.top, 2)
                        Spacer()
                    }
                    .multilineTextAlignment(.center)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = viewModel.translatorErrorMessage {
                    VStack(spacing: 8) {
                        Spacer()
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !viewModel.translatorOutputText.isEmpty {
                    ScrollView {
                        Text(viewModel.translatorOutputText)
                            .font(.system(size: 15))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .bottomTrailing) {
                        if viewModel.isTranslating {
                            ProgressView()
                                .controlSize(.small)
                                .padding(10)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(12)
        .onAppear {
            DispatchQueue.main.async {
                isTranslatorInputFocused = true
            }
        }
    }

    private var cronParserView: some View {
        let trimmed = viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = viewModel.cronResult

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if trimmed.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Common Schedules")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8),
                            ],
                            spacing: 8
                        ) {
                            ForEach(CronParser.presets) { preset in
                                Button {
                                    viewModel.selectCronPreset(preset)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(preset.expression)
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(preset.label)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Field Reference")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 6) {
                            ForEach(
                                [
                                    ("Minute", "0–59"),
                                    ("Hour", "0–23"),
                                    ("Day (Mo)", "1–31"),
                                    ("Month", "1–12"),
                                    ("Day (Wk)", "0–6"),
                                ],
                                id: \.0
                            ) { name, range in
                                VStack(spacing: 2) {
                                    Text(name)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.primary)
                                    Text(range)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                            }
                        }

                        Text("Operators")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.top, 4)

                        HStack(spacing: 6) {
                            ForEach(
                                [
                                    ("*", "Any"),
                                    (",", "List"),
                                    ("-", "Range"),
                                    ("/", "Step"),
                                    ("@", "Macros"),
                                ],
                                id: \.0
                            ) { symbol, label in
                                VStack(spacing: 2) {
                                    Text(symbol)
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(.primary)
                                    Text(label)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                            }
                        }
                    }
                } else {
                    // Description or error banner
                    VStack(alignment: .leading, spacing: 4) {
                        if let description = result.description {
                            Text("“\(description)”")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        } else if let error = result.errorMessage {
                            Label(error, systemImage: "exclamationmark.triangle")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.red)
                        }

                        if let expanded = result.expandedExpression {
                            Text("\(result.expression) → \(expanded)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(
                        (result.errorMessage != nil ? Color.red.opacity(0.08) : Color.primary.opacity(0.06)),
                        in: RoundedRectangle(cornerRadius: 8)
                    )

                    // 5-field breakdown
                    if !result.fields.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(result.fields) { field in
                                let hasError = field.errorMessage != nil
                                VStack(spacing: 3) {
                                    Text(field.name)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(hasError ? .red : .secondary)
                                        .lineLimit(1)
                                    Text(field.rawToken)
                                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(hasError ? .red : .primary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Text(field.summary)
                                        .font(.system(size: 10))
                                        .foregroundStyle(hasError ? .red : .secondary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 7)
                                .background(
                                    hasError ? Color.red.opacity(0.10) : Color.primary.opacity(0.05),
                                    in: RoundedRectangle(cornerRadius: 7)
                                )
                            }
                        }
                    }

                    // Next 5 runs
                    if result.isValid {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Next Runs (\(viewModel.activeCronTimeZoneMode.title))")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)

                            if result.nextRuns.isEmpty {
                                Text("No upcoming runs found within the next 10 years")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            } else {
                                VStack(spacing: 4) {
                                    ForEach(result.nextRuns) { run in
                                        HStack {
                                            Text(run.formatted)
                                                .font(.system(size: 12, design: .monospaced))
                                                .foregroundStyle(.primary)
                                                .textSelection(.enabled)
                                            Spacer()
                                            Text(run.relative)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func colorSwatchBanner(_ output: ColorConversionOutput) -> some View {
        let c = output.color
        let swatchColor = Color(red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
        let onWhite = c.contrastOnWhite
        let onBlack = c.contrastOnBlack

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(swatchColor)
                .frame(width: 34, height: 34)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(c.hexString)
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.primary)
                    if let name = output.cssName {
                        Text(name)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                Text("Contrast vs. White / Black (WCAG 2.1)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 6) {
                contrastChip(
                    label: "W",
                    ratio: onWhite,
                    bg: .white,
                    fg: .black
                )
                contrastChip(
                    label: "B",
                    ratio: onBlack,
                    bg: .black,
                    fg: .white
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func contrastChip(label: String, ratio: Double, bg: Color, fg: Color) -> some View {
        let badge = ParsedColor.wcagBadge(for: ratio)
        return HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(fg)
                .frame(width: 16, height: 16)
                .background(bg, in: Circle())
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.2), lineWidth: 0.5))
            Text(String(format: "%.1f:1 %@", ratio, badge))
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private var regexTesterView: some View {
        let pattern = viewModel.query
        let testText = viewModel.regexTestText
        let result = viewModel.regexResult

        return HStack(spacing: 12) {
            // Left pane: Test String editor
            VStack(alignment: .leading, spacing: 6) {
                Text("Test String")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextEditor(text: $viewModel.regexTestText)
                    .font(.system(size: 13, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .focused($isRegexTestInputFocused)
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.primary.opacity(0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Right pane: Match Result & Groups (or Quick Reference when pattern is empty)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(pattern.isEmpty ? "Quick Reference" : "Match Result")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !pattern.isEmpty && result.errorMessage == nil {
                        let count = result.matches.count
                        let label = count == 0
                            ? "No matches"
                            : "\(count)\(result.truncated ? "+" : "") \(count == 1 ? "match" : "matches")"
                        Text(label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(count > 0 ? Color.accentColor : Color.secondary)
                    }
                }

                Group {
                    if pattern.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(RegexTester.quickReferenceSections) { section in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(section.title)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 2)

                                        VStack(spacing: 3) {
                                            ForEach(section.items) { item in
                                                HStack(spacing: 8) {
                                                    Text(item.token)
                                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                                        .foregroundStyle(.primary)
                                                        .fixedSize(horizontal: true, vertical: false)
                                                    Spacer(minLength: 8)
                                                    Text(item.description)
                                                        .font(.system(size: 11.5))
                                                        .foregroundStyle(.secondary)
                                                        .multilineTextAlignment(.trailing)
                                                }
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 5)
                                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(10)
                        }
                    } else if let error = result.errorMessage {
                        VStack(spacing: 8) {
                            Spacer()
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 20))
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.system(size: 12))
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if testText.isEmpty {
                        VStack {
                            Spacer()
                            Text("Enter a test string on the left")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(highlightedRegexAttributedString(text: testText, matches: result.matches))
                                    .font(.system(size: 13, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                if result.hasCaptureGroups {
                                    Divider()
                                        .opacity(0.35)

                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("Match Groups")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.secondary)

                                        ForEach(result.matches) { match in
                                            if !match.groups.isEmpty {
                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text("Match \(match.id + 1)")
                                                        .font(.system(size: 11, weight: .semibold))
                                                        .foregroundStyle(.secondary)
                                                    ForEach(match.groups) { group in
                                                        HStack(alignment: .top, spacing: 6) {
                                                            Text(group.displayLabel)
                                                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                                                .foregroundStyle(.secondary)
                                                                .frame(minWidth: 28, alignment: .leading)
                                                            Text(group.value ?? "—")
                                                                .font(.system(size: 12, design: .monospaced))
                                                                .foregroundStyle(group.value != nil ? .primary : .tertiary)
                                                                .textSelection(.enabled)
                                                        }
                                                    }
                                                }
                                                .padding(8)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(10)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.primary.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func highlightedRegexAttributedString(
        text: String,
        matches: [RegexMatchItem]
    ) -> AttributedString {
        var attributed = AttributedString(text)
        for match in matches where match.range.length > 0 {
            guard let swiftRange = Range(match.range, in: text),
                  let start = AttributedString.Index(swiftRange.lowerBound, within: attributed),
                  let end = AttributedString.Index(swiftRange.upperBound, within: attributed)
            else {
                continue
            }
            attributed[start..<end].backgroundColor = Color.accentColor.opacity(0.28)
        }
        return attributed
    }

    private var transformView: some View {
        HStack(spacing: 12) {
            // Source input pane
            TextEditor(text: $viewModel.transformInputText)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .focused($isTransformInputFocused)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.primary.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
                )

            // Transformed output pane
            ZStack(alignment: .topLeading) {
                if let error = viewModel.transformResult.errorMessage {
                    VStack(spacing: 8) {
                        Spacer()
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !viewModel.transformResult.output.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ScrollView {
                            Text(viewModel.transformResult.output)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if let metadata = viewModel.transformResult.metadataLine {
                            Divider()
                                .opacity(0.35)
                            Text(metadata)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(12)
        .onAppear {
            DispatchQueue.main.async {
                isTransformInputFocused = true
            }
        }
    }

    private var hashControlsBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let fileURL = viewModel.hashFileURL {
                HStack(spacing: 8) {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    Text(fileURL.lastPathComponent)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if let bytes = viewModel.hashFileSizeBytes {
                        Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    if viewModel.isComputingFileHash {
                        ProgressView()
                            .controlSize(.mini)
                    }

                    Spacer(minLength: 0)

                    Button {
                        viewModel.clearHashFile()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear file")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }

            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "key")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    TextField("HMAC key (optional)…", text: $viewModel.hashHMACKey)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    TextField("Compare hash…", text: $viewModel.hashCompareText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))

                    switch viewModel.hashResult.compareStatus {
                    case .none:
                        EmptyView()
                    case .matched(let algo):
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                            Text(algo.displayLabel(isHMAC: viewModel.hashResult.isHMAC))
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(.green)
                        .fixedSize()
                    case .mismatch:
                        HStack(spacing: 3) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                            Text("No match")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(.red)
                        .fixedSize()
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var qrCodeView: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)

            if let previewImage = viewModel.qrCodePreviewImage,
               let output = viewModel.qrCodeOutput {
                Image(nsImage: previewImage)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 236, height: 236)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.10), radius: 8, y: 2)

                Text("\(output.pixelSize)×\(output.pixelSize) px · \(output.byteCount) \(output.byteCount == 1 ? "byte" : "bytes") · \(output.correctionLevel.badgeTitle)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            } else if let error = viewModel.qrCodeErrorMessage {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 26))
                    .foregroundStyle(.secondary)
                Text(error)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            } else {
                Image(systemName: "qrcode")
                    .font(.system(size: 32))
                    .foregroundStyle(.secondary.opacity(0.7))
                Text("Type or paste text or a URL to generate a QR code")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(16)
    }

    private var stringInspectorView: some View {
        HStack(spacing: 12) {
            TextEditor(text: $viewModel.stringInspectorInputText)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .focused($isStringInspectorInputFocused)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(.primary.opacity(0.04))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(.primary.opacity(0.10), lineWidth: 1)
                )

            ZStack(alignment: .topLeading) {
                if let result = viewModel.stringInspectionResult {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(result.metrics.enumerated()), id: \.element.id) { index, metric in
                                Button {
                                    viewModel.copyStringInspectionMetric(metric)
                                } label: {
                                    HStack(alignment: .center, spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(metric.label)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(.primary)
                                            if let detail = metric.detail {
                                                Text(detail)
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        Text(metric.value)
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if index < result.metrics.count - 1 {
                                    Divider()
                                        .opacity(0.30)
                                        .padding(.horizontal, 12)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 8) {
                        Spacer()
                        Text("Type or paste text to inspect")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(12)
        .onAppear {
            DispatchQueue.main.async {
                isStringInspectorInputFocused = true
            }
        }
    }

    private func generatorPreviewView(preview: GeneratorPreview) -> some View {
        ScrollView {
            VStack {
                Spacer(minLength: 0)
                Text(preview.value)
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .lineSpacing(6)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 332)
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
        )
        .padding(12)
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.executeSelected()
        }
    }

    private var emojiGrid: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 6),
            count: LauncherViewModel.emojiGridColumns
        )

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, result in
                        EmojiTileView(
                            result: result,
                            isSelected: index == viewModel.selectedIndex,
                            onSelect: {
                                viewModel.selectedIndex = index
                                viewModel.execute(result)
                            }
                        )
                        .id(result.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if viewModel.results.indices.contains(newIndex) {
                    withAnimation(.easeOut(duration: 0.08)) {
                        proxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            if viewModel.isLoadingScript {
                ProgressView()
                    .controlSize(.regular)
            } else {
                Image(systemName: viewModel.emptyStateActionTitle != nil ? "exclamationmark.triangle" : "magnifyingglass")
                    .font(.system(size: 28))
                    .foregroundStyle(.tertiary)
            }
            Text(viewModel.emptyStateMessage ?? "No matching results")
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            if let actionTitle = viewModel.emptyStateActionTitle {
                Button(actionTitle) {
                    viewModel.triggerEmptyStateAction()
                }
                .buttonStyle(.bordered)
            } else if viewModel.emptyStateMessage == nil {
                Text("Try typing an app name, command, or window layout.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var stockDetailView: some View {
        let symbol = viewModel.stockDetailSymbol ?? ""
        let chart = viewModel.stockDetailChart
        let quote = chart?.quote ?? viewModel.stocksService.cachedQuote(for: symbol)
        let isPositive = chart?.isPositive ?? quote?.isPositive ?? true
        let accentColor: Color = isPositive ? .green : .red

        return VStack(alignment: .leading, spacing: 10) {
            // Header: price + change + metadata
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(quote?.formattedPrice ?? "—")
                        .font(.system(size: 26, weight: .bold).monospacedDigit())
                        .foregroundStyle(.primary)

                    if let change = chart?.rangeChange ?? quote?.change,
                       let pct = chart?.rangeChangePercent ?? quote?.changePercent {
                        HStack(spacing: 4) {
                            Text(StocksFormatter.formatSignedDelta(change))
                            Text("(\(StocksFormatter.formatPercent(pct)))")
                        }
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(accentColor.opacity(0.14), in: Capsule())
                    }

                    if viewModel.isLoadingStockDetail {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    }

                    Spacer()
                }

                let metaParts = [
                    quote?.displayName ?? viewModel.stockDetailFallbackName,
                    quote?.exchangeName,
                    quote?.currency
                ].compactMap { $0 }.filter { !$0.isEmpty }
                if !metaParts.isEmpty {
                    Text(metaParts.joined(separator: " · "))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            // Range selector bar (matching Apple Stocks ranges)
            HStack(spacing: 2) {
                ForEach(StockChartRange.allCases) { range in
                    let isActive = viewModel.stockDetailRange == range
                    Button {
                        viewModel.selectStockChartRange(range)
                    } label: {
                        Text(range.title)
                            .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? .primary : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(
                                isActive ? Color.accentColor.opacity(0.22) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Chart area
            Group {
                if let chart, chart.points.count >= 2 {
                    StockChartView(
                        points: chart.points,
                        referencePrice: chart.effectiveReferencePrice,
                        currency: chart.quote.currency,
                        lineColor: accentColor
                    )
                } else if viewModel.isLoadingStockDetail {
                    VStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.regular)
                        Text("Loading chart…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = viewModel.stockDetailError {
                    VStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 18))
                            .foregroundStyle(.secondary)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text("No chart data available for this range")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 144)
            .padding(10)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )

            // Stats grid (3 columns x 2 rows)
            let currency = quote?.currency
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                alignment: .leading,
                spacing: 10
            ) {
                stockStatCell(
                    label: "Prev Close",
                    value: quote?.previousClose.map { StocksFormatter.formatPrice($0, currency: currency) } ?? "—"
                )
                stockStatCell(
                    label: "Day Range",
                    value: {
                        if let lo = quote?.dayLow, let hi = quote?.dayHigh {
                            return "\(StocksFormatter.formatPrice(lo, currency: currency)) – \(StocksFormatter.formatPrice(hi, currency: currency))"
                        }
                        return "—"
                    }()
                )
                stockStatCell(
                    label: "52W Range",
                    value: {
                        if let lo = quote?.fiftyTwoWeekLow, let hi = quote?.fiftyTwoWeekHigh {
                            return "\(StocksFormatter.formatPrice(lo, currency: currency)) – \(StocksFormatter.formatPrice(hi, currency: currency))"
                        }
                        return "—"
                    }()
                )
                stockStatCell(
                    label: "Volume",
                    value: quote?.volume.map(StocksFormatter.formatVolume) ?? "—"
                )
                stockStatCell(
                    label: "Exchange",
                    value: quote?.exchangeName ?? "—"
                )
                stockStatCell(
                    label: "Type",
                    value: quote?.instrumentType ?? "—"
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func stockStatCell(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            if let status = viewModel.statusMessage {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else if let preview = viewModel.activeGeneratorPreview {
                Text(preview.label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else if viewModel.isEmojiGridActive, let selected = viewModel.selectedResult {
                HStack(spacing: 6) {
                    if let glyph = selected.emojiGlyph {
                        Text(glyph)
                            .font(.system(size: 14))
                    }
                    Text(selected.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let badge = selected.badge {
                        Text("· \(badge)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } else if !Windows.isAccessibilityTrusted() {
                Button {
                    Windows.openAccessibilitySettings()
                } label: {
                    Label("Enable Accessibility for Windows & Auto-Paste", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .buttonStyle(.plain)
            } else {
                Text("CmdBar")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            HStack(spacing: 10) {
                ForEach(viewModel.footerHints) { hint in
                    shortcutHint(hint.key, hint.label)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func shortcutHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.caption2.monospaced().weight(.semibold))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

private struct UninstallItemRowView: View {
    let item: AppUninstallItem
    let isHighlighted: Bool
    let onToggle: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(
                    isHighlighted ? Color.white : (item.isSelected ? Color.accentColor : .secondary)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayPath)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(
                        isHighlighted ? Color.white : (item.isSelected ? .primary : .secondary)
                    )
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(item.kind)
                    .font(.system(size: 11))
                    .foregroundStyle(isHighlighted ? Color.white.opacity(0.8) : .secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(item.formattedSize)
                .font(.caption.monospacedDigit())
                .foregroundStyle(isHighlighted ? Color.white.opacity(0.85) : .secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    isHighlighted
                        ? Color.accentColor
                        : (isHovered ? Color.primary.opacity(0.06) : .clear)
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct EmojiTileView: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        Text(result.emojiGlyph ?? "")
            .font(.system(size: 32))
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.22) : (isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.03)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor.opacity(0.55) : .clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .help(result.title)
            .onTapGesture(perform: onSelect)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

private struct ResultRowView: View {
    let result: SearchResult
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            iconView

            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(result.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? Color.primary.opacity(0.75) : Color.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            trailingView
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.18) : (isHovered ? Color.primary.opacity(0.05) : .clear))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var iconView: some View {
        if case .contact(let contact) = result.kind {
            ContactAvatarView(contact: contact, size: 26)
        } else if let appIcon = result.appIcon {
            Image(nsImage: appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 26, height: 26)
        } else if let emojiGlyph = result.emojiGlyph {
            Text(emojiGlyph)
                .font(.system(size: 19))
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        } else {
            Image(systemName: result.symbolName ?? "sparkles")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(symbolForegroundColor)
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    private var symbolForegroundColor: Color {
        if case .calendarEvent(let event) = result.kind, let rgb = event.calendarColor {
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        if case .reminder(let item) = result.kind, let rgb = item.listColor {
            return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        if let color = result.symbolColor {
            switch color {
            case .red: return .red
            case .orange: return .orange
            case .yellow: return .yellow
            case .green: return .green
            case .blue: return .blue
            case .purple: return .purple
            case .gray: return .secondary
            }
        }
        return isSelected ? Color.accentColor : .secondary
    }

    @ViewBuilder
    private var trailingView: some View {
        if case .stockWatchlist(_, _, let quote) = result.kind, let quote {
            HStack(spacing: 8) {
                Text(quote.formattedPrice)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)

                if let pct = quote.formattedChangePercent {
                    let color: Color = quote.isPositive ? .green : .red
                    Text(pct)
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(color.opacity(0.14), in: Capsule())
                }
            }
        } else {
            let badgeText = result.badge ?? result.category.rawValue
            if !badgeText.isEmpty {
                Text(badgeText)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        (isSelected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.07)),
                        in: Capsule()
                    )
            }
        }
    }
}

private struct StockChartView: View {
    let points: [StockChartPoint]
    let referencePrice: Double?
    let currency: String?
    let lineColor: Color

    var body: some View {
        let prices = points.map(\.close)
        let rawMin = min(prices.min() ?? 0, referencePrice ?? .infinity)
        let rawMax = max(prices.max() ?? 0, referencePrice ?? -.infinity)
        let span = max(rawMax - rawMin, max(abs(rawMax) * 0.001, 0.0001))
        let paddedMin = rawMin - span * 0.06
        let paddedMax = rawMax + span * 0.06
        let paddedSpan = paddedMax - paddedMin

        HStack(spacing: 8) {
            Canvas { context, size in
                guard points.count >= 2, size.width > 0, size.height > 0 else { return }

                func yFor(_ price: Double) -> CGFloat {
                    let normalized = (price - paddedMin) / paddedSpan
                    return size.height * (1.0 - CGFloat(normalized))
                }

                // Dashed horizontal reference line
                if let ref = referencePrice {
                    let refY = yFor(ref)
                    var refPath = Path()
                    refPath.move(to: CGPoint(x: 0, y: refY))
                    refPath.addLine(to: CGPoint(x: size.width, y: refY))
                    context.stroke(
                        refPath,
                        with: .color(.secondary.opacity(0.35)),
                        style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                    )
                }

                var linePath = Path()
                let stepX = size.width / CGFloat(points.count - 1)
                for (index, point) in points.enumerated() {
                    let pt = CGPoint(x: CGFloat(index) * stepX, y: yFor(point.close))
                    if index == 0 {
                        linePath.move(to: pt)
                    } else {
                        linePath.addLine(to: pt)
                    }
                }

                // Gradient fill under the curve
                var fillPath = linePath
                fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
                fillPath.addLine(to: CGPoint(x: 0, y: size.height))
                fillPath.closeSubpath()

                context.fill(
                    fillPath,
                    with: .linearGradient(
                        Gradient(colors: [lineColor.opacity(0.22), lineColor.opacity(0.01)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                context.stroke(
                    linePath,
                    with: .color(lineColor),
                    style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
                )
            }

            VStack(alignment: .trailing) {
                Text(StocksFormatter.formatPrice(rawMax, currency: currency))
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                if let ref = referencePrice {
                    Text(StocksFormatter.formatPrice(ref, currency: currency))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                Text(StocksFormatter.formatPrice(rawMin, currency: currency))
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(minWidth: 56, alignment: .trailing)
        }
    }
}

// MARK: - AI Chat & Quick Action Views

private extension LauncherView {
    var aiChatView: some View {
        VStack(spacing: 0) {
            if viewModel.isAIChatDictating {
                aiDictationBar
                Divider()
                    .opacity(0.35)
            }

            if !viewModel.aiManager.stagedAttachments.isEmpty || viewModel.aiManager.effectiveAttachmentNotice != nil {
                aiStagedAttachmentsBar
                Divider()
                    .opacity(0.35)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    if viewModel.aiManager.messages.isEmpty {
                        VStack(spacing: 10) {
                            Spacer(minLength: 80)
                            Image(systemName: "sparkles")
                                .font(.system(size: 28, weight: .light))
                                .foregroundStyle(.secondary)
                            Text("Ask anything")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.primary)
                            Text(viewModel.aiManager.label(for: viewModel.aiManager.selectedModel))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    } else {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(viewModel.aiManager.messages) { message in
                                aiMessageRow(message)
                                    .id(message.id)
                            }
                            Color.clear
                                .frame(height: 1)
                                .id("ai-chat-bottom")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                }
                .scrollPosition($aiChatScrollPosition)
                .onScrollGeometryChange(for: AIScrollMetrics.self) { geo in
                    AIScrollMetrics(
                        offsetY: geo.contentOffset.y,
                        maxY: max(0, geo.contentSize.height - geo.containerSize.height)
                    )
                } action: { _, metrics in
                    aiChatScrollOffsetY = metrics.offsetY
                    aiChatMaxScrollY = metrics.maxY
                }
                .onChange(of: viewModel.aiScrollRequest) { _, request in
                    guard let request, viewModel.isShowingAIChat else { return }
                    let targetY = min(max(0, aiChatScrollOffsetY + request.delta), aiChatMaxScrollY)
                    withAnimation(.easeOut(duration: 0.12)) {
                        aiChatScrollPosition.scrollTo(y: targetY)
                    }
                }
                .onAppear {
                    DispatchQueue.main.async {
                        proxy.scrollTo("ai-chat-bottom", anchor: .bottom)
                    }
                }
                .onChange(of: viewModel.aiManager.activeConversationID) { _, _ in
                    DispatchQueue.main.async {
                        proxy.scrollTo("ai-chat-bottom", anchor: .bottom)
                    }
                }
                .onChange(of: viewModel.aiManager.messages.count) { _, _ in
                    proxy.scrollTo("ai-chat-bottom", anchor: .bottom)
                }
                .onChange(of: viewModel.aiManager.messages.last?.content) { _, _ in
                    proxy.scrollTo("ai-chat-bottom", anchor: .bottom)
                }
                .onChange(of: viewModel.aiManager.messages.last?.toolUses) { _, _ in
                    proxy.scrollTo("ai-chat-bottom", anchor: .bottom)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var aiDictationBar: some View {
        let manager = viewModel.dictationManager

        return Group {
            switch manager.state {
            case .downloadingModel(let language, let progress):
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 20)
                    Text("Downloading \(language.displayName) speech model…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .frame(maxWidth: .infinity)
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

            case .error(let message):
                HStack(spacing: 10) {
                    Image(systemName: "microphone.slash")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.orange)
                        .frame(width: 20)
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button("Try Again") {
                        viewModel.restartDictation()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    Button("Open Dictation Settings") {
                        viewModel.onDismiss?()
                        viewModel.onOpenDictationSettings?()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

            case .idle, .preparing, .recording, .finalizing:
                dictationWaveformBar
            }
        }
    }

    private var aiStagedAttachmentsBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !viewModel.aiManager.stagedAttachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(viewModel.aiManager.stagedAttachments) { attachment in
                            aiAttachmentChip(attachment, removable: true) {
                                viewModel.removeStagedAIAttachment(id: attachment.id)
                            }
                        }
                    }
                }
            }

            if let notice = viewModel.aiManager.effectiveAttachmentNotice {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.orange)
                    Text(notice)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    if !viewModel.aiManager.hasUnsupportedStagedAttachmentsForSelectedModel {
                        Button {
                            viewModel.aiManager.attachmentNotice = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.03))
    }

    @ViewBuilder
    private func aiAttachmentChip(
        _ attachment: AIChatAttachment,
        removable: Bool,
        onRemove: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: 6) {
            if attachment.kind == .image,
               let data = attachment.imageData,
               let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 18, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            } else {
                Image(systemName: attachment.symbolName)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Text(attachment.filename)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 160, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)

            if attachment.wasTruncated {
                Text("Truncated")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.orange)
            }

            if removable, let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private var extractTextView: some View {
        VStack(spacing: 0) {
            if let sourceLabel = viewModel.extractTextSourceLabel {
                HStack(spacing: 8) {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(sourceLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    let trimmed = viewModel.extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        let lineCount = trimmed.split(whereSeparator: \.isNewline).count
                        Text("\(trimmed.count) chars · \(lineCount) \(lineCount == 1 ? "line" : "lines")")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                Divider()
                    .opacity(0.35)
            }

            if viewModel.isExtractingText {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.regular)
                    Text("Extracting text…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.extractedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(viewModel.extractTextErrorMessage ?? "Capture a screen region, open an image, or drop an image here")
                        .font(.system(size: 13))
                        .foregroundStyle(viewModel.extractTextErrorMessage != nil ? .orange : .secondary)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 10) {
                        Button("Capture Screen") {
                            viewModel.captureScreenForExtractText()
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Open Image…") {
                            viewModel.pickImageForExtractText()
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextEditor(text: $viewModel.extractedText)
                    .font(.system(size: 13, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func handleExtractTextDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let url: URL?
                    if let data = item as? Data {
                        url = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let direct = item as? URL {
                        url = direct
                    } else if let nsurl = item as? NSURL {
                        url = nsurl as URL
                    } else {
                        url = nil
                    }
                    guard let url else { return }
                    DispatchQueue.main.async {
                        viewModel.extractText(fromImageURL: url)
                    }
                }
                return true
            }
            if provider.canLoadObject(ofClass: NSImage.self) {
                _ = provider.loadObject(ofClass: NSImage.self) { object, _ in
                    guard let image = object as? NSImage else { return }
                    DispatchQueue.main.async {
                        viewModel.extractText(fromNSImage: image, sourceLabel: "Dropped Image")
                    }
                }
                return true
            }
        }
        return false
    }

    private func handleHashFileDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let url: URL?
                    if let data = item as? Data {
                        url = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let direct = item as? URL {
                        url = direct
                    } else if let nsurl = item as? NSURL {
                        url = nsurl as URL
                    } else {
                        url = nil
                    }
                    guard let url else { return }
                    DispatchQueue.main.async {
                        viewModel.setHashFile(url: url)
                    }
                }
                return true
            }
        }
        return false
    }

    private func handleAIChatDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                accepted = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let url: URL?
                    if let data = item as? Data {
                        url = URL(dataRepresentation: data, relativeTo: nil)
                    } else if let direct = item as? URL {
                        url = direct
                    } else if let nsurl = item as? NSURL {
                        url = nsurl as URL
                    } else {
                        url = nil
                    }
                    guard let url else { return }
                    DispatchQueue.main.async {
                        viewModel.stageAIChatFiles(urls: [url])
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                accepted = true
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    guard let data, let image = NSImage(data: data) else { return }
                    DispatchQueue.main.async {
                        viewModel.stageAIChatImage(image, filename: "Dropped Image.png")
                    }
                }
            }
        }
        return accepted
    }

    @ViewBuilder
    func aiMessageRow(_ message: AIChatMessage) -> some View {
        if message.role == .user {
            HStack {
                Spacer(minLength: 60)
                VStack(alignment: .trailing, spacing: 4) {
                    if !message.attachments.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(message.attachments) { attachment in
                                aiAttachmentChip(attachment, removable: false)
                            }
                        }
                    }
                    if !message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(message.content)
                            .font(.system(size: 13.5))
                            .textSelection(.enabled)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .foregroundStyle(.primary)
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: message.isError ? "exclamationmark.triangle" : "sparkles")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(message.isError ? .red : .secondary)
                    Text(message.isError ? "Error" : "Assistant")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(message.isError ? .red : .secondary)
                    if viewModel.speakingAIMessageID == message.id {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    }
                    if viewModel.aiManager.isStreaming && message.id == viewModel.aiManager.messages.last?.id {
                        ProgressView()
                            .controlSize(.mini)
                    }
                    Spacer()
                }

                if !message.toolUses.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(message.toolUses) { toolUse in
                            HStack(spacing: 6) {
                                switch toolUse.status {
                                case .running:
                                    ProgressView()
                                        .controlSize(.mini)
                                        .scaleEffect(0.75)
                                        .frame(width: 12, height: 12)
                                case .succeeded:
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 12, height: 12)
                                case .failed:
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.orange)
                                        .frame(width: 12, height: 12)
                                }

                                if !toolUse.serverName.isEmpty {
                                    Text(toolUse.serverName)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    Text("·")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.tertiary)
                                }

                                Text(toolUse.toolName)
                                    .font(.system(size: 11.5, weight: toolUse.serverName.isEmpty ? .medium : .regular))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)

                                if !toolUse.summary.isEmpty {
                                    Text("·")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.tertiary)
                                    Text(toolUse.summary)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }

                                Spacer(minLength: 0)
                            }
                        }
                    }
                }

                if message.content.isEmpty && viewModel.aiManager.isStreaming {
                    if message.toolUses.isEmpty {
                        Text("Thinking…")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    }
                } else if message.isError {
                    Text(message.content)
                        .font(.system(size: 13))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                } else if !message.content.isEmpty {
                    aiMarkdownText(message.content)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                message.isError ? Color.red.opacity(0.18) : Color.primary.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
    }

    @ViewBuilder
    func aiMarkdownText(_ source: String) -> some View {
        AIMarkdownView(source: source)
    }

    var aiQuickActionView: some View {
        VStack(alignment: .leading, spacing: 0) {
            if viewModel.aiManager.quickActionNeedsInput {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: viewModel.activeAIQuickAction?.symbolName ?? "wand.and.sparkles")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No text selected")
                        .font(.system(size: 15, weight: .medium))
                    Text("Type or paste text in the bar above and press ↩ to run \(viewModel.activeAIQuickAction?.name ?? "this action").")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let error = viewModel.aiManager.quickActionError {
                            Label(error, systemImage: "exclamationmark.triangle")
                                .font(.system(size: 13))
                                .foregroundStyle(.red)
                                .textSelection(.enabled)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        } else if viewModel.aiManager.quickActionResultText.isEmpty && viewModel.aiManager.isQuickActionStreaming {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("Running \(viewModel.activeAIQuickAction?.name ?? "Quick Action")…")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.top, 12)
                        } else {
                            aiMarkdownText(viewModel.aiManager.quickActionResultText)
                                .font(.system(size: 13.5))
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(16)
                }
                .scrollPosition($aiQuickActionScrollPosition)
                .onScrollGeometryChange(for: AIScrollMetrics.self) { geo in
                    AIScrollMetrics(
                        offsetY: geo.contentOffset.y,
                        maxY: max(0, geo.contentSize.height - geo.containerSize.height)
                    )
                } action: { _, metrics in
                    aiQuickActionScrollOffsetY = metrics.offsetY
                    aiQuickActionMaxScrollY = metrics.maxY
                }
                .onChange(of: viewModel.aiScrollRequest) { _, request in
                    guard let request, viewModel.isShowingAIQuickAction else { return }
                    let targetY = min(max(0, aiQuickActionScrollOffsetY + request.delta), aiQuickActionMaxScrollY)
                    withAnimation(.easeOut(duration: 0.12)) {
                        aiQuickActionScrollPosition.scrollTo(y: targetY)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct AIScrollMetrics: Equatable {
    let offsetY: CGFloat
    let maxY: CGFloat
}

nonisolated enum AIMarkdownBlock: Identifiable, Equatable {
    case heading(id: Int, level: Int, text: String)
    case bulletItem(id: Int, indent: Int, text: String)
    case orderedItem(id: Int, indent: Int, marker: String, text: String)
    case blockquote(id: Int, text: String)
    case codeBlock(id: Int, language: String?, code: String)
    case horizontalRule(id: Int)
    case table(id: Int, headers: [String], alignments: [HorizontalAlignment], rows: [[String]])
    case paragraph(id: Int, text: String)

    var id: Int {
        switch self {
        case .heading(let id, _, _),
             .bulletItem(let id, _, _),
             .orderedItem(let id, _, _, _),
             .blockquote(let id, _),
             .codeBlock(let id, _, _),
             .horizontalRule(let id),
             .table(let id, _, _, _),
             .paragraph(let id, _):
            return id
        }
    }
}

struct AIMarkdownView: View {
    let source: String

    private var blocks: [AIMarkdownBlock] {
        Self.parse(source)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    inlineText(text)
                        .font(.system(size: level == 1 ? 16 : (level == 2 ? 15 : 14), weight: .semibold))
                        .padding(.top, 2)

                case .bulletItem(_, let indent, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text("•")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        inlineText(text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.leading, CGFloat(indent) * 14 + 4)

                case .orderedItem(_, let indent, let marker, let text):
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(marker)
                            .font(.system(size: 13, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                        inlineText(text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.leading, CGFloat(indent) * 14 + 4)

                case .blockquote(_, let text):
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color.secondary.opacity(0.45))
                            .frame(width: 3)
                        inlineText(text)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 2)

                case .codeBlock(_, let language, let code):
                    VStack(alignment: .leading, spacing: 4) {
                        if let language, !language.isEmpty {
                            Text(language)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(code)
                                .font(.system(size: 12, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                case .horizontalRule:
                    Divider()
                        .opacity(0.5)
                        .padding(.vertical, 4)

                case .table(_, let headers, let alignments, let rows):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                            GridRow {
                                ForEach(Array(headers.enumerated()), id: \.offset) { col, header in
                                    let align = col < alignments.count ? alignments[col] : .leading
                                    inlineText(header)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: align, vertical: .center))
                                }
                            }
                            .background(Color.primary.opacity(0.07))

                            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                                Divider().opacity(0.35)
                                GridRow {
                                    ForEach(0..<headers.count, id: \.self) { col in
                                        let cell = col < row.count ? row[col] : ""
                                        let align = col < alignments.count ? alignments[col] : .leading
                                        inlineText(cell)
                                            .font(.system(size: 12.5))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: align, vertical: .center))
                                    }
                                }
                            }
                        }
                    }
                    .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    )

                case .paragraph(_, let text):
                    inlineText(text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func inlineText(_ text: String) -> some View {
        if let attributed = try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        ) {
            Text(attributed)
                .lineSpacing(3)
        } else {
            Text(text)
                .lineSpacing(3)
        }
    }

    nonisolated static func stripHTMLComments(_ input: String) -> String {
        guard input.contains("<!--") else { return input }

        var output = ""
        output.reserveCapacity(input.count)

        var index = input.startIndex
        let end = input.endIndex
        var atLineStart = true
        var fenceChar: Character?
        var fenceLength = 0

        while index < end {
            if atLineStart {
                let lineEnd = input[index...].firstIndex(where: \.isNewline) ?? end
                let line = input[index..<lineEnd]
                let trimmedLeading = line.drop(while: { $0 == " " || $0 == "\t" })

                if let activeFence = fenceChar {
                    let runCount = trimmedLeading.prefix(while: { $0 == activeFence }).count
                    let afterRun = trimmedLeading.dropFirst(runCount)
                    let isClosingFence = runCount >= fenceLength && afterRun.allSatisfy({ $0 == " " || $0 == "\t" })

                    output.append(contentsOf: line)
                    if lineEnd < end {
                        output.append(input[lineEnd])
                        index = input.index(after: lineEnd)
                    } else {
                        index = end
                    }
                    if isClosingFence {
                        fenceChar = nil
                        fenceLength = 0
                    }
                    atLineStart = true
                    continue
                } else if let first = trimmedLeading.first, first == "`" || first == "~" {
                    let runCount = trimmedLeading.prefix(while: { $0 == first }).count
                    if runCount >= 3 {
                        let infoString = trimmedLeading.dropFirst(runCount)
                        if first == "~" || !infoString.contains("`") {
                            fenceChar = first
                            fenceLength = runCount
                            output.append(contentsOf: line)
                            if lineEnd < end {
                                output.append(input[lineEnd])
                                index = input.index(after: lineEnd)
                            } else {
                                index = end
                            }
                            atLineStart = true
                            continue
                        }
                    }
                }
            }

            let ch = input[index]

            if ch.isNewline {
                output.append(ch)
                index = input.index(after: index)
                atLineStart = true
                continue
            }

            // Preserve inline code spans verbatim (do not cross blank lines)
            if ch == "`" {
                var tickEnd = index
                var tickCount = 0
                while tickEnd < end, input[tickEnd] == "`" {
                    tickCount += 1
                    tickEnd = input.index(after: tickEnd)
                }

                var scan = tickEnd
                var closingEnd: String.Index?
                while scan < end {
                    let scanChar = input[scan]
                    if scanChar.isNewline {
                        var next = input.index(after: scan)
                        while next < end, input[next] == " " || input[next] == "\t" {
                            next = input.index(after: next)
                        }
                        if next < end, input[next].isNewline {
                            break
                        }
                        scan = next
                    } else if scanChar == "`" {
                        var runEnd = scan
                        var runLen = 0
                        while runEnd < end, input[runEnd] == "`" {
                            runLen += 1
                            runEnd = input.index(after: runEnd)
                        }
                        if runLen == tickCount {
                            closingEnd = runEnd
                            break
                        }
                        scan = runEnd
                    } else {
                        scan = input.index(after: scan)
                    }
                }

                if let closingEnd {
                    output.append(contentsOf: input[index..<closingEnd])
                    index = closingEnd
                } else {
                    output.append(contentsOf: input[index..<tickEnd])
                    index = tickEnd
                }
                atLineStart = false
                continue
            }

            // Strip HTML comments: <!-- ... -->
            if ch == "<", input[index...].hasPrefix("<!--") {
                let afterOpen = input.index(index, offsetBy: 4)
                if let closeRange = input[afterOpen...].range(of: "-->") {
                    index = closeRange.upperBound
                    atLineStart = false
                    continue
                }
            }

            output.append(ch)
            index = input.index(after: index)
            atLineStart = false
        }

        return output
    }

    nonisolated static func parse(_ input: String) -> [AIMarkdownBlock] {
        let lines = stripHTMLComments(input).components(separatedBy: .newlines)
        var result: [AIMarkdownBlock] = []
        var nextID = 0
        var i = 0

        func appendParagraph(_ buffer: inout [String]) {
            guard !buffer.isEmpty else { return }
            result.append(.paragraph(id: nextID, text: buffer.joined(separator: "\n")))
            nextID += 1
            buffer.removeAll()
        }

        var paragraphLines: [String] = []

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Fenced code block
            if trimmed.hasPrefix("```") {
                appendParagraph(&paragraphLines)
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    let codeLine = lines[i]
                    if codeLine.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        i += 1
                        break
                    }
                    codeLines.append(codeLine)
                    i += 1
                }
                result.append(.codeBlock(id: nextID, language: lang.isEmpty ? nil : lang, code: codeLines.joined(separator: "\n")))
                nextID += 1
                continue
            }

            // Blank line separates paragraphs
            if trimmed.isEmpty {
                appendParagraph(&paragraphLines)
                i += 1
                continue
            }

            // Horizontal rule (---, ***, ___)
            if isHorizontalRule(trimmed) {
                appendParagraph(&paragraphLines)
                result.append(.horizontalRule(id: nextID))
                nextID += 1
                i += 1
                continue
            }

            // Markdown table (header row + separator row)
            if i + 1 < lines.count,
               trimmed.contains("|"),
               let alignments = parseTableSeparator(lines[i + 1]) {
                let headers = parseTableRow(trimmed)
                if !headers.isEmpty && headers.count == alignments.count {
                    appendParagraph(&paragraphLines)
                    var tableRows: [[String]] = []
                    i += 2
                    while i < lines.count {
                        let rowTrimmed = lines[i].trimmingCharacters(in: .whitespaces)
                        guard !rowTrimmed.isEmpty && rowTrimmed.contains("|") else { break }
                        tableRows.append(parseTableRow(rowTrimmed))
                        i += 1
                    }
                    result.append(.table(id: nextID, headers: headers, alignments: alignments, rows: tableRows))
                    nextID += 1
                    continue
                }
            }

            // Heading (# .. ###)
            if trimmed.hasPrefix("#") {
                let hashes = trimmed.prefix(while: { $0 == "#" })
                if (1...4).contains(hashes.count) {
                    let rest = trimmed.dropFirst(hashes.count)
                    if rest.first == " " {
                        appendParagraph(&paragraphLines)
                        result.append(.heading(id: nextID, level: hashes.count, text: String(rest.dropFirst()).trimmingCharacters(in: .whitespaces)))
                        nextID += 1
                        i += 1
                        continue
                    }
                }
            }

            // Blockquote
            if trimmed.hasPrefix(">") {
                appendParagraph(&paragraphLines)
                var quoteLines: [String] = []
                while i < lines.count {
                    let qTrimmed = lines[i].trimmingCharacters(in: .whitespaces)
                    guard qTrimmed.hasPrefix(">") else { break }
                    let content = String(qTrimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                    quoteLines.append(content)
                    i += 1
                }
                result.append(.blockquote(id: nextID, text: quoteLines.joined(separator: "\n")))
                nextID += 1
                continue
            }

            // Bullet list item (*, -, +)
            let leadingSpaces = line.prefix(while: { $0 == " " || $0 == "\t" }).count
            let indentLevel = min(leadingSpaces / 2, 3)
            if let first = trimmed.first, (first == "*" || first == "-" || first == "+"),
               trimmed.count >= 2, trimmed[trimmed.index(after: trimmed.startIndex)] == " " {
                appendParagraph(&paragraphLines)
                let content = String(trimmed.dropFirst(2))
                result.append(.bulletItem(id: nextID, indent: indentLevel, text: content))
                nextID += 1
                i += 1
                continue
            }

            // Ordered list item (e.g. "1. ")
            let digits = trimmed.prefix(while: { $0.isNumber })
            if !digits.isEmpty && digits.count <= 3 {
                let afterDigits = trimmed.dropFirst(digits.count)
                if afterDigits.hasPrefix(". ") {
                    appendParagraph(&paragraphLines)
                    let content = String(afterDigits.dropFirst(2))
                    result.append(.orderedItem(id: nextID, indent: indentLevel, marker: "\(digits).", text: content))
                    nextID += 1
                    i += 1
                    continue
                }
            }

            paragraphLines.append(line)
            i += 1
        }

        appendParagraph(&paragraphLines)
        return result
    }

    private nonisolated static func isHorizontalRule(_ trimmed: String) -> Bool {
        let compact = trimmed.filter { !$0.isWhitespace }
        guard compact.count >= 3, let first = compact.first, first == "-" || first == "*" || first == "_" else {
            return false
        }
        return compact.allSatisfy { $0 == first }
    }

    private nonisolated static func parseTableRow(_ line: String) -> [String] {
        var working = line.trimmingCharacters(in: .whitespaces)
        if working.hasPrefix("|") { working.removeFirst() }
        if working.hasSuffix("|") { working.removeLast() }
        return working.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private nonisolated static func parseTableSeparator(_ line: String) -> [HorizontalAlignment]? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("|") else { return nil }
        let cells = parseTableRow(trimmed)
        guard !cells.isEmpty else { return nil }
        var alignments: [HorizontalAlignment] = []
        for cell in cells {
            guard !cell.isEmpty else { return nil }
            let startsColon = cell.hasPrefix(":")
            let endsColon = cell.hasSuffix(":")
            var core = cell
            if startsColon { core.removeFirst() }
            if endsColon && !core.isEmpty { core.removeLast() }
            guard core.count >= 3 && core.allSatisfy({ $0 == "-" }) else { return nil }
            if startsColon && endsColon {
                alignments.append(.center)
            } else if endsColon {
                alignments.append(.trailing)
            } else {
                alignments.append(.leading)
            }
        }
        return alignments
    }
}

private struct ResultPreviewPane: View {
    let result: SearchResult
    let filePreview: FilePreviewData?
    let isLoadingFilePreview: Bool

    var body: some View {
        switch result.kind {
        case .clipboard(let entry):
            clipboardPreview(entry)
        case .file(let entry):
            filePreviewView(fallbackTitle: entry.name, fallbackPath: entry.displayPath)
        case .calendarEvent(let event):
            calendarEventPreview(event)
        case .contact(let contact):
            ContactPreviewPane(contact: contact)
        case .reminder(let item):
            reminderPreview(item)
        case .scriptItem(let item):
            scriptItemPreview(item)
        default:
            EmptyView()
        }
    }

    // MARK: - Clipboard Preview

    @ViewBuilder
    private func clipboardPreview(_ entry: ClipboardEntry) -> some View {
        switch entry.kind {
        case .text:
            VStack(spacing: 0) {
                ScrollView {
                    Text(entry.content)
                        .font(.system(size: 11.5, design: .monospaced))
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .id(entry.id)

                Divider()
                    .opacity(0.35)

                clipboardMetadataBar(entry)
            }

        case .files:
            if entry.filePaths.count == 1, let path = entry.filePaths.first {
                filePreviewView(
                    fallbackTitle: URL(fileURLWithPath: path).lastPathComponent,
                    fallbackPath: path
                )
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(entry.filePaths.count) Copied Files")
                                .font(.system(size: 13, weight: .semibold))
                                .padding(.bottom, 2)

                            ForEach(entry.filePaths, id: \.self) { path in
                                let url = URL(fileURLWithPath: path)
                                HStack(spacing: 8) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 18, height: 18)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(url.lastPathComponent)
                                            .font(.system(size: 12, weight: .medium))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Text(url.deletingLastPathComponent().path)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.head)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                    }
                    .id(entry.id)

                    Divider()
                        .opacity(0.35)

                    clipboardMetadataBar(entry)
                }
            }
        }
    }

    private func clipboardMetadataBar(_ entry: ClipboardEntry) -> some View {
        let lineCount = entry.kind == .text
            ? entry.content.components(separatedBy: .newlines).count
            : entry.filePaths.count
        let sizeText: String = {
            if entry.kind == .files {
                return "\(entry.filePaths.count) file\(entry.filePaths.count == 1 ? "" : "s")"
            }
            return "\(entry.content.count) char\(entry.content.count == 1 ? "" : "s") · \(lineCount) line\(lineCount == 1 ? "" : "s")"
        }()

        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let sourceApp = entry.sourceApp, !sourceApp.isEmpty {
                    Text(sourceApp)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("·")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                Text(sizeText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(Self.formattedTimestamp(entry.updatedAt))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - File Preview

    private func filePreviewView(fallbackTitle: String, fallbackPath: String) -> some View {
        VStack(spacing: 0) {
            Group {
                if isLoadingFilePreview && filePreview == nil {
                    VStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Loading preview…")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let preview = filePreview {
                    switch preview.content {
                    case .image(let nsImage):
                        GeometryReader { geo in
                            Image(nsImage: nsImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(
                                    maxWidth: max(geo.size.width - 24, 40),
                                    maxHeight: max(geo.size.height - 24, 40)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .frame(width: geo.size.width, height: geo.size.height)
                        }

                    case .text(let content, let isTruncated):
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                if content.isEmpty {
                                    Text("Empty file")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text(content)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .lineSpacing(2)
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                if isTruncated {
                                    Text("Showing first 64 KB")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                        }
                        .id(preview.url)

                    case .directory(let items, let totalCount):
                        ScrollView {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("\(totalCount) item\(totalCount == 1 ? "" : "s")")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.bottom, 2)

                                if items.isEmpty {
                                    Text("Empty folder")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                } else {
                                    ForEach(items) { item in
                                        HStack(spacing: 7) {
                                            Image(nsImage: NSWorkspace.shared.icon(forFile: item.path))
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                                .frame(width: 15, height: 15)
                                            Text(item.name)
                                                .font(.system(size: 12))
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                    }
                                    if totalCount > items.count {
                                        Text("… and \(totalCount - items.count) more")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.tertiary)
                                            .padding(.top, 2)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                        }
                        .id(preview.url)

                    case .unavailable(let reason):
                        VStack(spacing: 8) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: preview.url.path))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 48, height: 48)
                            Text(reason)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    VStack(spacing: 6) {
                        Text(fallbackTitle)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(2)
                        Text(fallbackPath)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            Divider()
                .opacity(0.35)

            fileMetadataBar(fallbackTitle: fallbackTitle, fallbackPath: fallbackPath)
        }
    }

    private func fileMetadataBar(fallbackTitle: String, fallbackPath: String) -> some View {
        let name = filePreview?.fileName ?? fallbackTitle
        let path = filePreview?.displayPath ?? fallbackPath
        var metaParts: [String] = []
        if let kind = filePreview?.typeDescription, !kind.isEmpty {
            metaParts.append(kind)
        }
        if let size = filePreview?.fileSize {
            metaParts.append(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
        }
        if let mod = filePreview?.modifiedDate {
            metaParts.append(Self.formattedTimestamp(mod))
        }

        return VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.system(size: 11.5, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)
            if !metaParts.isEmpty {
                Text(metaParts.joined(separator: " · "))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(path)
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Calendar Preview

    private func calendarEventPreview(_ event: CalendarEventItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if let rgb = event.calendarColor {
                        Circle()
                            .fill(Color(red: rgb.red, green: rgb.green, blue: rgb.blue))
                            .frame(width: 8, height: 8)
                    }
                    Text(event.calendarTitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Text(event.title)
                    .font(.system(size: 15, weight: .semibold))
                    .textSelection(.enabled)

                VStack(alignment: .leading, spacing: 6) {
                    previewMetadataRow(icon: "clock", text: Self.formattedEventDateRange(event))

                    if let location = event.location?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !location.isEmpty {
                        previewMetadataRow(icon: "mappin.and.ellipse", text: location)
                    }

                    if let meetingURL = event.meetingURL {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "video")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .frame(width: 15, alignment: .center)
                                .padding(.top, 1)
                            Link(meetingURL.absoluteString, destination: meetingURL)
                                .font(.system(size: 12))
                                .lineLimit(2)
                                .truncationMode(.middle)
                        }
                    }

                    if !event.attendees.isEmpty {
                        previewMetadataRow(
                            icon: "person.2",
                            text: event.attendees.joined(separator: ", ")
                        )
                    }
                }

                if let notes = event.notes, !notes.isEmpty {
                    Divider()
                        .opacity(0.35)
                        .padding(.vertical, 2)

                    Text("Notes")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Text(notes)
                        .font(.system(size: 12))
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .id(event.id)
    }

    // MARK: - Reminder Preview

    private func reminderPreview(_ item: ReminderItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if let rgb = item.listColor {
                        Circle()
                            .fill(Color(red: rgb.red, green: rgb.green, blue: rgb.blue))
                            .frame(width: 8, height: 8)
                    }
                    Text(item.listTitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 14))
                        .foregroundStyle(item.isCompleted ? .green : .secondary)
                    Text(item.title)
                        .font(.system(size: 15, weight: .semibold))
                        .strikethrough(item.isCompleted)
                        .textSelection(.enabled)
                }

                VStack(alignment: .leading, spacing: 6) {
                    if let dueDate = item.dueDate {
                        let isOverdue = item.isOverdue()
                        let dueText = Self.formattedReminderDueDate(dueDate, hasTime: item.hasDueTime)
                        previewMetadataRow(
                            icon: "calendar",
                            text: isOverdue ? "Overdue · \(dueText)" : dueText,
                            tint: isOverdue ? .red : .primary
                        )
                    }

                    if item.priority != .none {
                        previewMetadataRow(icon: "exclamationmark.circle", text: "Priority: \(item.priority.title)")
                    }

                    if item.isCompleted, let completedAt = item.completionDate {
                        previewMetadataRow(
                            icon: "checkmark.circle",
                            text: "Completed \(Self.formattedTimestamp(completedAt))"
                        )
                    }
                }

                if let notes = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                    Divider()
                        .opacity(0.35)
                        .padding(.vertical, 2)

                    Text("Notes")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    Text(notes)
                        .font(.system(size: 12))
                        .lineSpacing(2)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .id(item.id)
    }

    // MARK: - Script Preview (Markdown)

    private func scriptItemPreview(_ item: ScriptItem) -> some View {
        ScrollView {
            if let preview = item.preview {
                AIMarkdownView(source: preview)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
        }
        .id(item.id)
    }

    // MARK: - Helpers

    private func previewMetadataRow(icon: String, text: String, tint: Color = .primary) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .frame(width: 15, alignment: .center)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(tint)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private static func formattedTimestamp(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df.string(from: date)
    }

    private static func formattedEventDateRange(_ event: CalendarEventItem) -> String {
        let cal = Calendar.current
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .full
        dateFormatter.timeStyle = .none

        if event.isAllDay {
            let (firstDay, lastDay) = event.occupiedDayBounds(calendar: cal)
            if firstDay == lastDay {
                let startDay = dateFormatter.string(from: firstDay)
                return "\(startDay) · All-day"
            }
            let mediumFormatter = DateFormatter()
            mediumFormatter.dateStyle = .medium
            mediumFormatter.timeStyle = .none
            return "\(mediumFormatter.string(from: firstDay)) – \(mediumFormatter.string(from: lastDay)) · All-day"
        }

        let timeFormatter = DateFormatter()
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short

        if cal.isDate(event.startDate, inSameDayAs: event.endDate) {
            return "\(dateFormatter.string(from: event.startDate))\n\(timeFormatter.string(from: event.startDate)) – \(timeFormatter.string(from: event.endDate))"
        } else {
            let fullFormatter = DateFormatter()
            fullFormatter.dateStyle = .medium
            fullFormatter.timeStyle = .short
            return "\(fullFormatter.string(from: event.startDate)) – \(fullFormatter.string(from: event.endDate))"
        }
    }

    private static func formattedReminderDueDate(_ date: Date, hasTime: Bool) -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = hasTime ? .short : .none
        return df.string(from: date)
    }
}
