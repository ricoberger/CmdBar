import AppKit
import SwiftUI

struct LauncherView: View {
    @Bindable var viewModel: LauncherViewModel
    @FocusState private var isSearchFocused: Bool
    @FocusState private var isNewEventTitleFocused: Bool
    @FocusState private var isNewNoteTitleFocused: Bool
    @FocusState private var isNewReminderTitleFocused: Bool
    @FocusState private var focusedScriptFormFieldID: String?
    @FocusState private var isTranslatorInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar

            Divider()
                .opacity(0.35)

            if let app = viewModel.uninstallingApp {
                appUninstallView(app: app)
            } else if viewModel.isCreatingCalendarEvent {
                calendarCreateEventView
            } else if viewModel.isCreatingNote {
                noteCreateView
            } else if viewModel.isCreatingReminder {
                reminderCreateView
            } else if viewModel.isShowingScriptForm, let form = viewModel.scriptForm {
                scriptFormView(form: form)
            } else if viewModel.activeRootCommand == .translator {
                translatorView
            } else if viewModel.activeRootCommand == .dictation {
                dictationView
            } else if viewModel.isShowingStockDetail {
                stockDetailView
            } else if let preview = viewModel.activeGeneratorPreview {
                generatorPreviewView(preview: preview)
            } else if viewModel.results.isEmpty {
                emptyState
            } else if viewModel.isEmojiGridActive {
                emojiGrid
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
                .strokeBorder(.primary.opacity(0.14), lineWidth: 1)
        )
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

                if !viewModel.query.isEmpty {
                    Button {
                        viewModel.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if viewModel.activeRootCommand == .calendar && !viewModel.isCreatingCalendarEvent {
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
                        Text("Write note content (optional)")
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
              case .calendarEvent(let event) = viewModel.results[index].kind
        else {
            return nil
        }
        let currentDay = event.daySectionTitle()
        if index > 0, case .calendarEvent(let previousEvent) = viewModel.results[index - 1].kind {
            if previousEvent.daySectionTitle() == currentDay {
                return nil
            }
        }
        return currentDay
    }

    private func stockSectionHeader(at index: Int) -> String? {
        guard viewModel.activeRootCommand == .stocks,
              !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, result in
                        VStack(alignment: .leading, spacing: 2) {
                            if let header = calendarDayHeader(at: index) ?? stockSectionHeader(at: index) {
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
                HStack(spacing: 4) {
                    Image(systemName: "globe")
                        .font(.system(size: 11, weight: .medium))
                    Text(viewModel.dictationActiveLanguage.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .menuStyle(.borderlessButton)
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
                        Button("Dictation Settings…") {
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
                    // Live waveform bar
                    HStack(spacing: 12) {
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
            .help("Swap Languages (⌘S)")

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
                    Text("No chart data available for this range.")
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
                    Label("Enable Accessibility for Window & Auto-Paste", systemImage: "exclamationmark.triangle.fill")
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
        if let appIcon = result.appIcon {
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
