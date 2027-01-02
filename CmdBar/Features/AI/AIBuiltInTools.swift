import Foundation
import UniformTypeIdentifiers

// MARK: - Built-in Tool Feature Catalog

nonisolated enum AIBuiltInToolFeature: String, CaseIterable, Identifiable, Codable, Equatable, Hashable, Sendable {
    case calendar
    case clipboard
    case contacts
    case files
    case mail
    case maps
    case notes
    case reminders
    case safari
    case scripts
    case stocks
    case timer
    case weather

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calendar: return "Calendar"
        case .clipboard: return "Clipboard"
        case .contacts: return "Contacts"
        case .files: return "Files"
        case .mail: return "Mail"
        case .maps: return "Maps"
        case .notes: return "Notes"
        case .reminders: return "Reminders"
        case .safari: return "Safari"
        case .scripts: return "Scripts"
        case .stocks: return "Stocks"
        case .timer: return "Timer"
        case .weather: return "Weather"
        }
    }

    var rootCommand: RootCommand {
        switch self {
        case .calendar: return .calendar
        case .clipboard: return .clipboard
        case .contacts: return .contacts
        case .files: return .files
        case .mail: return .mail
        case .maps: return .maps
        case .notes: return .notes
        case .reminders: return .reminders
        case .safari: return .safari
        case .scripts: return .scripts
        case .stocks: return .stocks
        case .timer: return .timer
        case .weather: return .weather
        }
    }

    var hasWriteTools: Bool {
        switch self {
        case .calendar, .mail, .notes, .reminders, .timer:
            return true
        case .clipboard, .contacts, .files, .maps, .safari, .scripts, .stocks, .weather:
            return false
        }
    }

    var wireSlug: String {
        "cmdbar_\(rawValue)"
    }

    var serverID: UUID {
        switch self {
        case .calendar: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000001")!
        case .clipboard: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000002")!
        case .files: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000003")!
        case .notes: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000004")!
        case .reminders: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000005")!
        case .safari: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000006")!
        case .stocks: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000007")!
        case .timer: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000008")!
        case .scripts: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000009")!
        case .mail: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000010")!
        case .maps: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000011")!
        case .weather: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000012")!
        case .contacts: return UUID(uuidString: "A1B2C3D4-0001-4000-8000-000000000013")!
        }
    }
}

// MARK: - Tool Specification

nonisolated struct AIBuiltInToolSpec: Equatable, Sendable {
    let feature: AIBuiltInToolFeature
    let name: String
    let isWrite: Bool
    let description: String
    let inputSchema: [String: JSONValue]

    var wireName: String {
        MCPToolName.makeWireName(serverSlug: feature.wireSlug, toolName: name)
    }

    func toToolDefinition(wireName overrideWireName: String? = nil) -> MCPToolDefinition {
        MCPToolDefinition(
            serverID: feature.serverID,
            serverName: feature.title,
            wireName: overrideWireName ?? wireName,
            originalName: name,
            description: description,
            inputSchema: inputSchema
        )
    }
}

// MARK: - System Prompt & Date Parsing Helpers

nonisolated enum AIBuiltInToolHelpers {
    static func runtimeContextPrompt(now: Date = Date(), timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEEE, yyyy-MM-dd HH:mm:ssXXX"
        let formatted = formatter.string(from: now)
        return "Current local date and time: \(formatted) (\(timeZone.identifier))."
    }

    static func composeSystemPrompt(
        base: String?,
        includeRuntimeContext: Bool,
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) -> String? {
        let trimmedBase = base?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard includeRuntimeContext else {
            return trimmedBase.isEmpty ? nil : trimmedBase
        }
        let context = runtimeContextPrompt(now: now, timeZone: timeZone)
        if trimmedBase.isEmpty {
            return context
        }
        return "\(trimmedBase)\n\n\(context)"
    }

    /// Parses flexible ISO 8601 date/datetime inputs from tool arguments.
    /// Returns `(date, hasTime)`. For date-only strings (`YYYY-MM-DD`), returns
    /// start of day by default, or the start of the next day when `defaultEndOfDay` is `true`.
    static func parseFlexibleDate(
        _ raw: String,
        defaultEndOfDay: Bool = false,
        timeZone: TimeZone = .current
    ) -> (date: Date, hasTime: Bool)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Date-only: YYYY-MM-DD
        if trimmed.count == 10, trimmed.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = timeZone
            df.dateFormat = "yyyy-MM-dd"
            guard let startOfDay = df.date(from: trimmed) else { return nil }
            if defaultEndOfDay {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = timeZone
                let end = cal.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay.addingTimeInterval(86_400)
                return (end, false)
            }
            return (startOfDay, false)
        }

        // 2. Full ISO 8601 with timezone (with or without fractional seconds)
        let isoWithFractional = ISO8601DateFormatter()
        isoWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoWithFractional.date(from: trimmed) {
            return (date, true)
        }

        let isoStandard = ISO8601DateFormatter()
        isoStandard.formatOptions = [.withInternetDateTime]
        if let date = isoStandard.date(from: trimmed) {
            return (date, true)
        }

        // 3. Local ISO-like datetimes without explicit timezone
        let localFormats = [
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm",
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
        ]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timeZone
        for format in localFormats {
            df.dateFormat = format
            if let date = df.date(from: trimmed) {
                return (date, true)
            }
        }

        return nil
    }

    static func formatISO(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    static func formatDateOnly(_ date: Date, timeZone: TimeZone = .current) -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = timeZone
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    static func encodeJSON(_ object: Any) -> String {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]),
              let string = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return MCPOutputTruncator.truncate(string)
    }
}

// MARK: - Built-in Tool Registry & Executor

final class AIBuiltInToolRegistry {
    private let settings: SettingsStore
    private let calendarManager: CalendarManager
    private let contactsManager: ContactsManager
    private let mailManager: MailManager
    private let mapsManager: MapsManager
    private let remindersManager: RemindersManager
    private let notesManager: NotesManager
    private let timerManager: TimerManager
    private let clipboardStore: ClipboardStore
    private let files: Files
    private let scripts: Scripts
    private let stocksService: StocksService
    private let weatherService: WeatherService

    init(
        settings: SettingsStore,
        calendarManager: CalendarManager,
        contactsManager: ContactsManager = ContactsManager(),
        mailManager: MailManager = MailManager(),
        mapsManager: MapsManager? = nil,
        remindersManager: RemindersManager,
        notesManager: NotesManager,
        timerManager: TimerManager,
        clipboardStore: ClipboardStore,
        files: Files,
        scripts: Scripts = Scripts(directoryPath: Scripts.defaultDirectoryPath, scanOnInit: false),
        stocksService: StocksService,
        weatherService: WeatherService = WeatherService()
    ) {
        self.settings = settings
        self.calendarManager = calendarManager
        self.contactsManager = contactsManager
        self.mailManager = mailManager
        self.mapsManager = mapsManager ?? MapsManager()
        self.remindersManager = remindersManager
        self.notesManager = notesManager
        self.timerManager = timerManager
        self.clipboardStore = clipboardStore
        self.files = files
        self.scripts = scripts
        self.stocksService = stocksService
        self.weatherService = weatherService
    }

    // MARK: - Tool Discovery

    func activeSpecs() -> [AIBuiltInToolSpec] {
        guard settings.isCommandEnabled(.ai) else { return [] }
        let allowWrites = settings.aiAllowBuiltInToolWrites

        var specs: [AIBuiltInToolSpec] = []
        for feature in AIBuiltInToolFeature.allCases {
            guard settings.isCommandEnabled(feature.rootCommand),
                  settings.isBuiltInAIToolEnabled(feature)
            else {
                continue
            }
            let featureSpecs: [AIBuiltInToolSpec]
            if feature == .scripts {
                featureSpecs = Self.scriptSpecs(sources: scripts.sources)
            } else {
                featureSpecs = Self.specs(for: feature)
            }
            for spec in featureSpecs {
                if spec.isWrite && !allowWrites {
                    continue
                }
                specs.append(spec)
            }
        }
        return specs
    }

    /// Returns built-in tool definitions merged with `existingWireNames` to avoid any collision
    /// with configured MCP servers, along with a lookup map from wire name to spec.
    func prepareToolsForChat(
        existingWireNames: Set<String> = []
    ) -> (tools: [MCPToolDefinition], dispatchMap: [String: AIBuiltInToolSpec]) {
        let specs = activeSpecs()
        guard !specs.isEmpty else { return ([], [:]) }

        var used = existingWireNames
        var definitions: [MCPToolDefinition] = []
        var dispatchMap: [String: AIBuiltInToolSpec] = [:]

        for spec in specs {
            let wireName = MCPToolName.uniqueWireName(
                serverSlug: spec.feature.wireSlug,
                toolName: spec.name,
                used: &used
            )
            definitions.append(spec.toToolDefinition(wireName: wireName))
            dispatchMap[wireName] = spec
        }

        return (definitions, dispatchMap)
    }

    // MARK: - Tool Execution

    func execute(
        spec: AIBuiltInToolSpec,
        argumentsJSON: String,
        now: Date = Date()
    ) async -> (output: String, isError: Bool) {
        // Re-verify feature & write gates at execution time
        guard settings.isCommandEnabled(.ai),
              settings.isCommandEnabled(spec.feature.rootCommand),
              settings.isBuiltInAIToolEnabled(spec.feature)
        else {
            return ("Built-in tool '\(spec.name)' is currently disabled.", true)
        }
        if spec.isWrite && !settings.aiAllowBuiltInToolWrites {
            return ("Write actions for built-in tools are disabled in CmdBar Settings → AI.", true)
        }

        let args: [String: Any]
        let trimmed = argumentsJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            args = [:]
        } else if let data = trimmed.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            args = parsed
        } else {
            return ("Invalid JSON arguments for tool '\(spec.name)'.", true)
        }

        switch (spec.feature, spec.name) {
        // Calendar
        case (.calendar, "list_events"):
            return executeCalendarListEvents(args: args, now: now)
        case (.calendar, "list_calendars"):
            return executeCalendarListCalendars()
        case (.calendar, "create_event"):
            return executeCalendarCreateEvent(args: args)

        // Reminders
        case (.reminders, "list_reminders"):
            return await executeRemindersList(args: args, now: now)
        case (.reminders, "list_reminder_lists"):
            return executeRemindersListLists()
        case (.reminders, "create_reminder"):
            return executeRemindersCreate(args: args)
        case (.reminders, "complete_reminder"):
            return executeRemindersComplete(args: args)

        // Mail
        case (.mail, "list_messages"):
            return executeMailList(args: args)
        case (.mail, "get_message"):
            return executeMailGet(args: args)
        case (.mail, "create_draft"):
            return executeMailCreateDraft(args: args)
        case (.mail, "set_read_status"):
            return executeMailSetReadStatus(args: args)

        // Maps
        case (.maps, "search_places"):
            return await executeMapsSearchPlaces(args: args)
        case (.maps, "get_directions"):
            return await executeMapsGetDirections(args: args)
        case (.maps, "get_current_location"):
            return await executeMapsGetCurrentLocation()

        // Notes
        case (.notes, "search_notes"):
            return executeNotesSearch(args: args)
        case (.notes, "get_note"):
            return executeNotesGet(args: args)
        case (.notes, "create_note"):
            return executeNotesCreate(args: args)

        // Timer
        case (.timer, "list_timers"):
            return executeTimerList()
        case (.timer, "start_timer"):
            return executeTimerStart(args: args)
        case (.timer, "toggle_pause_timer"):
            return executeTimerTogglePause(args: args)
        case (.timer, "cancel_timer"):
            return executeTimerCancel(args: args)

        // Safari
        case (.safari, "list_open_tabs"):
            return executeSafariListTabs()
        case (.safari, "search_bookmarks"):
            return executeSafariSearchBookmarks(args: args)
        case (.safari, "search_reading_list"):
            return executeSafariSearchReadingList(args: args)
        case (.safari, "search_history"):
            return executeSafariSearchHistory(args: args)

        // Clipboard
        case (.clipboard, "list_clipboard_history"):
            return executeClipboardList(args: args)

        // Files
        case (.files, "search_files"):
            return executeFilesSearch(args: args)
        case (.files, "read_file"):
            return executeFilesRead(args: args)

        // Scripts
        case (.scripts, "list_scripts"):
            return executeScriptsList()
        case (.scripts, "run_script"):
            return await executeScriptsRun(args: args)

        // Stocks
        case (.stocks, "get_watchlist_quotes"):
            return await executeStocksWatchlist(args: args)
        case (.stocks, "search_stocks"):
            return await executeStocksSearch(args: args)

        // Weather
        case (.weather, "get_weather"):
            return await executeWeatherGet(args: args)
        case (.weather, "list_saved_locations"):
            return executeWeatherListSavedLocations()

        // Contacts
        case (.contacts, "search_contacts"):
            return await executeContactsSearch(args: args)
        case (.contacts, "get_contact"):
            return await executeContactsGet(args: args)

        default:
            return ("Unknown built-in tool '\(spec.name)'.", true)
        }
    }

    // MARK: - Contacts Handlers

    private func loadContactsForTool() async -> [ContactItem]? {
        let state = contactsManager.refreshAccessState()
        guard state == .authorized else { return nil }
        if contactsManager.hasLoadedOnce && !contactsManager.contacts.isEmpty {
            return contactsManager.contacts
        }
        return await Task.detached(priority: .userInitiated) {
            ContactsManager.fetchContactsSnapshot()
        }.value
    }

    private func serializeContact(_ contact: ContactItem, includeFullDetails: Bool) -> [String: Any] {
        var dict: [String: Any] = [
            "id": contact.id,
            "name": contact.displayName
        ]
        if !contact.nickname.isEmpty { dict["nickname"] = contact.nickname }
        if !contact.organizationName.isEmpty { dict["organization"] = contact.organizationName }
        if !contact.jobTitle.isEmpty { dict["job_title"] = contact.jobTitle }
        if !contact.departmentName.isEmpty { dict["department"] = contact.departmentName }

        if !contact.emails.isEmpty {
            dict["emails"] = contact.emails.map { ["label": $0.label, "value": $0.value] }
        }
        if !contact.phoneNumbers.isEmpty {
            dict["phones"] = contact.phoneNumbers.map { ["label": $0.label, "value": $0.value] }
        }
        if includeFullDetails {
            if !contact.postalAddresses.isEmpty {
                dict["addresses"] = contact.postalAddresses.map { ["label": $0.label, "value": $0.value] }
            }
            if !contact.urls.isEmpty {
                dict["urls"] = contact.urls.map { ["label": $0.label, "value": $0.value] }
            }
            if let birthday = contact.birthdayText {
                dict["birthday"] = birthday
            }
            if let note = contact.note, !note.isEmpty {
                dict["note"] = note
            }
        }
        return dict
    }

    private func executeContactsSearch(args: [String: Any]) async -> (String, Bool) {
        guard let allContacts = await loadContactsForTool() else {
            return ("Contacts access is not granted. Please enable Contacts permission in CmdBar Settings → General → Permissions.", true)
        }
        let query = stringArg(args, "query") ?? ""
        let limit = clampedIntArg(args, "limit", defaultValue: 15, min: 1, max: 50)
        let matches = Array(ContactsManager.search(contacts: allContacts, query: query).prefix(limit))
        let payload: [String: Any] = [
            "count": matches.count,
            "contacts": matches.map { serializeContact($0, includeFullDetails: false) }
        ]
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    private func executeContactsGet(args: [String: Any]) async -> (String, Bool) {
        guard let allContacts = await loadContactsForTool() else {
            return ("Contacts access is not granted. Please enable Contacts permission in CmdBar Settings → General → Permissions.", true)
        }
        guard let identifier = stringArg(args, "id")?.trimmingCharacters(in: .whitespacesAndNewlines),
              !identifier.isEmpty else {
            return ("Missing required 'id' parameter.", true)
        }
        guard let contact = allContacts.first(where: { $0.id == identifier }) else {
            return ("No contact found with id '\(identifier)'.", true)
        }
        return (AIBuiltInToolHelpers.encodeJSON(serializeContact(contact, includeFullDetails: true)), false)
    }

    // MARK: - Calendar Handlers

    private func executeCalendarListEvents(args: [String: Any], now: Date) -> (String, Bool) {
        guard calendarManager.accessState == .authorized else {
            return ("Calendar access is not granted. Please enable Calendar permission in CmdBar Settings → General → Permissions.", true)
        }

        let calendar = Calendar.current
        let startDate: Date
        if let rawStart = stringArg(args, "start_date") {
            guard let parsed = AIBuiltInToolHelpers.parseFlexibleDate(rawStart) else {
                return ("Invalid start_date '\(rawStart)'. Use ISO 8601 format such as YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS.", true)
            }
            startDate = parsed.date
        } else {
            startDate = calendar.startOfDay(for: now)
        }

        let endDate: Date
        if let rawEnd = stringArg(args, "end_date") {
            guard let parsed = AIBuiltInToolHelpers.parseFlexibleDate(rawEnd, defaultEndOfDay: true) else {
                return ("Invalid end_date '\(rawEnd)'. Use ISO 8601 format such as YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS.", true)
            }
            endDate = parsed.date
        } else {
            let startOfStartDay = calendar.startOfDay(for: startDate)
            endDate = calendar.date(byAdding: .day, value: 1, to: startOfStartDay) ?? startOfStartDay.addingTimeInterval(86_400)
        }

        guard endDate > startDate else {
            return ("end_date must be after start_date.", true)
        }

        let query = stringArg(args, "query")?.lowercased()
        let limit = clampedIntArg(args, "limit", defaultValue: 50, min: 1, max: 100)

        var events = calendarManager.fetchEvents(from: startDate, to: endDate, now: now)
        if let query, !query.isEmpty {
            events = events.filter { event in
                event.title.lowercased().contains(query)
                    || (event.location?.lowercased().contains(query) ?? false)
                    || (event.notes?.lowercased().contains(query) ?? false)
                    || event.calendarTitle.lowercased().contains(query)
                    || event.attendees.contains { $0.lowercased().contains(query) }
            }
        }

        let items: [[String: Any]] = events.prefix(limit).map { event in
            var dict: [String: Any] = [
                "title": event.title,
                "start": event.isAllDay
                    ? AIBuiltInToolHelpers.formatDateOnly(event.displayDate)
                    : AIBuiltInToolHelpers.formatISO(event.startDate),
                "end": event.isAllDay
                    ? AIBuiltInToolHelpers.formatDateOnly(event.endDate)
                    : AIBuiltInToolHelpers.formatISO(event.endDate),
                "is_all_day": event.isAllDay,
                "calendar": event.calendarTitle,
            ]
            if let location = event.location?.trimmingCharacters(in: .whitespacesAndNewlines), !location.isEmpty {
                dict["location"] = location
            }
            if let meetingURL = event.meetingURL?.absoluteString {
                dict["meeting_url"] = meetingURL
            }
            if !event.attendees.isEmpty {
                dict["attendees"] = Array(event.attendees.prefix(20))
            }
            if let notes = event.notes, !notes.isEmpty {
                dict["notes"] = String(notes.prefix(500))
            }
            return dict
        }

        let payload: [String: Any] = [
            "start": AIBuiltInToolHelpers.formatISO(startDate),
            "end": AIBuiltInToolHelpers.formatISO(endDate),
            "total_count": events.count,
            "events": items,
        ]
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    private func executeCalendarListCalendars() -> (String, Bool) {
        guard calendarManager.accessState == .authorized else {
            return ("Calendar access is not granted. Please enable Calendar permission in CmdBar Settings → General → Permissions.", true)
        }
        let calendars: [[String: Any]] = calendarManager.writableCalendars().map { cal in
            [
                "id": cal.id,
                "title": cal.title,
                "is_default": cal.isDefault,
            ]
        }
        return (AIBuiltInToolHelpers.encodeJSON(["calendars": calendars]), false)
    }

    private func executeCalendarCreateEvent(args: [String: Any]) -> (String, Bool) {
        guard calendarManager.accessState == .authorized else {
            return ("Calendar access is not granted. Please enable Calendar permission in CmdBar Settings → General → Permissions.", true)
        }
        guard let title = stringArg(args, "title"), !title.isEmpty else {
            return ("Event title is required.", true)
        }
        guard let rawStart = stringArg(args, "start_date"),
              let parsedStart = AIBuiltInToolHelpers.parseFlexibleDate(rawStart)
        else {
            return ("Valid start_date is required (ISO 8601 format).", true)
        }

        let isAllDay = boolArg(args, "is_all_day") ?? !parsedStart.hasTime
        let endDate: Date
        if let rawEnd = stringArg(args, "end_date") {
            guard let parsedEnd = AIBuiltInToolHelpers.parseFlexibleDate(rawEnd, defaultEndOfDay: isAllDay) else {
                return ("Invalid end_date '\(rawEnd)'. Use ISO 8601 format.", true)
            }
            endDate = parsedEnd.date
        } else if isAllDay {
            endDate = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: parsedStart.date))
                ?? parsedStart.date.addingTimeInterval(86_400)
        } else {
            endDate = parsedStart.date.addingTimeInterval(3600)
        }

        do {
            try calendarManager.createEvent(
                title: title,
                startDate: parsedStart.date,
                endDate: endDate,
                isAllDay: isAllDay,
                calendarID: stringArg(args, "calendar_id"),
                location: stringArg(args, "location"),
                notes: stringArg(args, "notes")
            )
            let result: [String: Any] = [
                "created": true,
                "title": title,
                "start": isAllDay ? AIBuiltInToolHelpers.formatDateOnly(parsedStart.date) : AIBuiltInToolHelpers.formatISO(parsedStart.date),
                "end": isAllDay ? AIBuiltInToolHelpers.formatDateOnly(endDate) : AIBuiltInToolHelpers.formatISO(endDate),
                "is_all_day": isAllDay,
            ]
            return (AIBuiltInToolHelpers.encodeJSON(result), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    // MARK: - Reminders Handlers

    private func executeRemindersList(args: [String: Any], now: Date) async -> (String, Bool) {
        guard remindersManager.accessState == .authorized else {
            return ("Reminders access is not granted. Please enable Reminders permission in CmdBar Settings → General → Permissions.", true)
        }

        let filterRaw = (stringArg(args, "filter") ?? "all").lowercased()
        let filter: ReminderFilter
        let overdueOnly: Bool
        switch filterRaw {
        case "today":
            filter = .today
            overdueOnly = false
        case "upcoming", "scheduled":
            filter = .scheduled
            overdueOnly = false
        case "overdue":
            filter = .all
            overdueOnly = true
        case "completed":
            filter = .completed
            overdueOnly = false
        default:
            filter = .all
            overdueOnly = false
        }

        let query = stringArg(args, "query")?.lowercased()
        let limit = clampedIntArg(args, "limit", defaultValue: 50, min: 1, max: 100)

        var reminders = await remindersManager.fetchReminders(filter: filter, now: now)
        if overdueOnly {
            reminders = reminders.filter { $0.isOverdue(relativeTo: now) }
        }
        if let query, !query.isEmpty {
            reminders = reminders.filter { item in
                item.title.lowercased().contains(query)
                    || (item.notes?.lowercased().contains(query) ?? false)
                    || item.listTitle.lowercased().contains(query)
            }
        }

        let items: [[String: Any]] = reminders.prefix(limit).map { item in
            var dict: [String: Any] = [
                "id": item.calendarItemIdentifier,
                "title": item.title,
                "is_completed": item.isCompleted,
                "priority": item.priority.title.lowercased(),
                "list": item.listTitle,
            ]
            if let dueDate = item.dueDate {
                dict["due_date"] = item.hasDueTime
                    ? AIBuiltInToolHelpers.formatISO(dueDate)
                    : AIBuiltInToolHelpers.formatDateOnly(dueDate)
                dict["is_overdue"] = item.isOverdue(relativeTo: now)
            }
            if let notes = item.notes, !notes.isEmpty {
                dict["notes"] = String(notes.prefix(500))
            }
            return dict
        }

        let payload: [String: Any] = [
            "filter": filterRaw,
            "total_count": reminders.count,
            "reminders": items,
        ]
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    private func executeRemindersListLists() -> (String, Bool) {
        guard remindersManager.accessState == .authorized else {
            return ("Reminders access is not granted. Please enable Reminders permission in CmdBar Settings → General → Permissions.", true)
        }
        let lists: [[String: Any]] = remindersManager.writableLists().map { list in
            [
                "id": list.id,
                "title": list.title,
                "is_default": list.isDefault,
            ]
        }
        return (AIBuiltInToolHelpers.encodeJSON(["lists": lists]), false)
    }

    private func executeRemindersCreate(args: [String: Any]) -> (String, Bool) {
        guard remindersManager.accessState == .authorized else {
            return ("Reminders access is not granted. Please enable Reminders permission in CmdBar Settings → General → Permissions.", true)
        }
        guard let title = stringArg(args, "title"), !title.isEmpty else {
            return ("Reminder title is required.", true)
        }

        var hasDueDate = false
        var dueDate = Date()
        var hasDueTime = false
        if let rawDue = stringArg(args, "due_date"), !rawDue.isEmpty {
            guard let parsed = AIBuiltInToolHelpers.parseFlexibleDate(rawDue) else {
                return ("Invalid due_date '\(rawDue)'. Use ISO 8601 format such as YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS.", true)
            }
            hasDueDate = true
            dueDate = parsed.date
            hasDueTime = parsed.hasTime
        }

        let priority: ReminderPriority
        switch (stringArg(args, "priority") ?? "none").lowercased() {
        case "low": priority = .low
        case "medium": priority = .medium
        case "high": priority = .high
        default: priority = .none
        }

        do {
            try remindersManager.createReminder(
                title: title,
                hasDueDate: hasDueDate,
                dueDate: dueDate,
                hasDueTime: hasDueTime,
                priority: priority,
                listID: stringArg(args, "list_id"),
                notes: stringArg(args, "notes")
            )
            var result: [String: Any] = [
                "created": true,
                "title": title,
                "priority": priority.title.lowercased(),
            ]
            if hasDueDate {
                result["due_date"] = hasDueTime
                    ? AIBuiltInToolHelpers.formatISO(dueDate)
                    : AIBuiltInToolHelpers.formatDateOnly(dueDate)
            }
            return (AIBuiltInToolHelpers.encodeJSON(result), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    private func executeRemindersComplete(args: [String: Any]) -> (String, Bool) {
        guard remindersManager.accessState == .authorized else {
            return ("Reminders access is not granted. Please enable Reminders permission in CmdBar Settings → General → Permissions.", true)
        }
        guard let id = stringArg(args, "id"), !id.isEmpty else {
            return ("Reminder id is required.", true)
        }
        do {
            let isCompleted = try remindersManager.toggleComplete(identifier: id)
            return (AIBuiltInToolHelpers.encodeJSON(["id": id, "is_completed": isCompleted]), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    // MARK: - Maps Handlers

    private func executeMapsSearchPlaces(args: [String: Any]) async -> (String, Bool) {
        let query = (args["query"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !query.isEmpty else {
            return ("'query' is required.", true)
        }
        let near = (args["near"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawLimit = (args["limit"] as? Int) ?? (args["limit"] as? Double).map(Int.init) ?? 5
        let limit = max(1, min(rawLimit, 15))

        do {
            let places = try await mapsManager.performPlaceSearch(
                query: query,
                near: (near?.isEmpty == false) ? near : nil,
                limit: limit
            )
            let payload: [[String: Any]] = places.map { place in
                var entry: [String: Any] = [
                    "name": place.name,
                    "address": place.formattedAddress,
                    "latitude": place.latitude,
                    "longitude": place.longitude,
                ]
                if let category = place.category { entry["category"] = category }
                if let phone = place.phoneNumber { entry["phone"] = phone }
                if let url = place.url { entry["url"] = url.absoluteString }
                if let tz = place.timeZoneIdentifier { entry["time_zone"] = tz }
                if let dist = place.distanceMeters {
                    entry["distance_meters"] = Int(dist.rounded())
                    entry["distance"] = MapsFormatting.formatDistance(dist)
                }
                return entry
            }
            return (AIBuiltInToolHelpers.encodeJSON(["places": payload, "count": payload.count]), false)
        } catch {
            return ("Failed to search places: \(error.localizedDescription)", true)
        }
    }

    private func executeMapsGetDirections(args: [String: Any]) async -> (String, Bool) {
        let destination = (args["destination"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !destination.isEmpty else {
            return ("'destination' is required.", true)
        }
        let origin = (args["origin"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let transportRaw = (args["transport_type"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let transportMode: MapsTransportMode
        if let transportRaw, !transportRaw.isEmpty {
            guard let parsed = MapsTransportMode.parse(transportRaw) else {
                return ("Invalid transport_type '\(transportRaw)'. Use 'driving', 'walking', 'transit', or 'cycling'.", true)
            }
            transportMode = parsed
        } else {
            transportMode = .driving
        }

        let departureDate: Date?
        if let depRaw = args["departure_time"] as? String, !depRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let parsed = AIBuiltInToolHelpers.parseFlexibleDate(depRaw) else {
                return ("Invalid departure_time '\(depRaw)'. Use ISO 8601 format.", true)
            }
            departureDate = parsed.date
        } else {
            departureDate = nil
        }

        let arrivalDate: Date?
        if let arrRaw = args["arrival_time"] as? String, !arrRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let parsed = AIBuiltInToolHelpers.parseFlexibleDate(arrRaw) else {
                return ("Invalid arrival_time '\(arrRaw)'. Use ISO 8601 format.", true)
            }
            arrivalDate = parsed.date
        } else {
            arrivalDate = nil
        }

        let includeSteps = (args["include_steps"] as? Bool) ?? false

        do {
            let result = try await mapsManager.calculateDirections(
                originQuery: (origin?.isEmpty == false) ? origin : nil,
                destinationQuery: destination,
                transportMode: transportMode,
                departureDate: departureDate,
                arrivalDate: arrivalDate,
                includeSteps: includeSteps
            )

            let routesPayload: [[String: Any]] = result.routes.map { route in
                var entry: [String: Any] = [
                    "name": route.name,
                    "transport_type": route.transportMode.rawValue,
                    "duration": route.formattedDuration,
                    "duration_seconds": Int(route.expectedTravelTime.rounded()),
                    "distance": route.formattedDistance,
                    "distance_meters": Int(route.distanceMeters.rounded()),
                    "has_tolls": route.hasTolls,
                    "has_highways": route.hasHighways,
                ]
                if let dep = route.expectedDepartureDate {
                    entry["expected_departure"] = AIBuiltInToolHelpers.formatISO(dep)
                }
                if let arr = route.expectedArrivalDate {
                    entry["expected_arrival"] = AIBuiltInToolHelpers.formatISO(arr)
                }
                if !route.advisoryNotices.isEmpty {
                    entry["advisory_notices"] = route.advisoryNotices
                }
                if includeSteps && !route.steps.isEmpty {
                    entry["steps"] = route.steps.map { step -> [String: Any] in
                        var s: [String: Any] = [
                            "instructions": step.instructions,
                            "distance_meters": Int(step.distanceMeters.rounded()),
                        ]
                        if let notice = step.notice, !notice.isEmpty {
                            s["notice"] = notice
                        }
                        return s
                    }
                }
                return entry
            }

            let response: [String: Any] = [
                "origin": [
                    "name": result.origin.name,
                    "address": result.origin.formattedAddress,
                    "latitude": result.origin.latitude,
                    "longitude": result.origin.longitude,
                ],
                "destination": [
                    "name": result.destination.name,
                    "address": result.destination.formattedAddress,
                    "latitude": result.destination.latitude,
                    "longitude": result.destination.longitude,
                ],
                "transport_type": result.transportMode.rawValue,
                "routes": routesPayload,
            ]
            return (AIBuiltInToolHelpers.encodeJSON(response), false)
        } catch {
            return ("Failed to calculate directions: \(error.localizedDescription)", true)
        }
    }

    private func executeMapsGetCurrentLocation() async -> (String, Bool) {
        let state = MapsManager.currentLocationAccessState()
        guard state == .authorized else {
            return ("Location Services access is not granted for CmdBar. Enable it in CmdBar Settings → General → Permissions.", true)
        }
        guard let location = await mapsManager.fetchCurrentLocation() else {
            return ("Unable to determine current location right now.", true)
        }
        var payload: [String: Any] = [
            "latitude": location.latitude,
            "longitude": location.longitude,
            "captured_at": AIBuiltInToolHelpers.formatISO(location.capturedAt),
        ]
        if let address = location.formattedAddress { payload["address"] = address }
        if let locality = location.locality { payload["city"] = locality }
        if let country = location.country { payload["country"] = country }
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    // MARK: - Notes Handlers

    private func executeNotesSearch(args: [String: Any]) -> (String, Bool) {
        let query = stringArg(args, "query") ?? ""
        let folderFilter = stringArg(args, "folder")?.lowercased()
        let limit = clampedIntArg(args, "limit", defaultValue: 20, min: 1, max: 50)

        switch notesManager.loadNotesAndFolders() {
        case .permissionDenied:
            return ("Full Disk Access is required to search Apple Notes. Please enable Full Disk Access in CmdBar Settings → General → Permissions.", true)
        case .failure(let message):
            return (message, true)
        case .success(let notes, _):
            // Never expose locked notes
            var filtered = notes.filter { !$0.isLocked }
            if let folderFilter, !folderFilter.isEmpty {
                filtered = filtered.filter { $0.folderName.lowercased() == folderFilter }
            }
            if !query.isEmpty {
                let lowered = query.lowercased()
                filtered = filtered.filter { note in
                    note.title.lowercased().contains(lowered)
                        || (note.snippet?.lowercased().contains(lowered) ?? false)
                        || note.folderName.lowercased().contains(lowered)
                        || FuzzyMatcher.score(query: query, candidate: note.title) != nil
                }
            }

            let items: [[String: Any]] = filtered.prefix(limit).map { note in
                var dict: [String: Any] = [
                    "title": note.title,
                    "folder": note.folderName,
                    "modified": AIBuiltInToolHelpers.formatISO(note.modificationDate),
                    "is_pinned": note.isPinned,
                ]
                if let snippet = note.snippet, !snippet.isEmpty {
                    dict["snippet"] = snippet
                }
                return dict
            }

            let payload: [String: Any] = [
                "total_count": filtered.count,
                "notes": items,
            ]
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        }
    }

    private func executeNotesGet(args: [String: Any]) -> (String, Bool) {
        guard let title = stringArg(args, "title"), !title.isEmpty else {
            return ("Note title is required.", true)
        }
        let folder = stringArg(args, "folder")
        do {
            let body = try notesManager.fetchPlainTextBody(title: title, folderName: folder)
            let payload: [String: Any] = [
                "title": title,
                "body": MCPOutputTruncator.truncate(body),
            ]
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    private func executeNotesCreate(args: [String: Any]) -> (String, Bool) {
        guard let title = stringArg(args, "title"), !title.isEmpty else {
            return ("Note title is required.", true)
        }
        let body = stringArg(args, "body") ?? ""
        let folder = stringArg(args, "folder")
        do {
            try notesManager.createNote(title: title, body: body, folderName: folder)
            var result: [String: Any] = ["created": true, "title": title]
            if let folder, !folder.isEmpty {
                result["folder"] = folder
            }
            return (AIBuiltInToolHelpers.encodeJSON(result), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    // MARK: - Mail Handlers

    private func executeMailList(args: [String: Any]) -> (String, Bool) {
        let rawFilter = stringArg(args, "filter")?.lowercased() ?? "inbox"
        let filter = MailFilter(rawValue: rawFilter) ?? .inbox
        let query = stringArg(args, "query") ?? ""
        let folder = stringArg(args, "folder")
        let account = stringArg(args, "account")
        let limit = clampedIntArg(args, "limit", defaultValue: 20, min: 1, max: 50)

        switch mailManager.loadMessages(
            filter: filter,
            query: query,
            folderFilter: folder,
            accountFilter: account,
            limit: limit
        ) {
        case .permissionDenied:
            return ("Full Disk Access is required to read Apple Mail messages. Grant Full Disk Access to CmdBar in System Settings.", true)
        case .failure(let message):
            return (message, true)
        case .success(let messages):
            let items: [[String: Any]] = messages.map { msg in
                var dict: [String: Any] = [
                    "row_id": msg.rowID,
                    "subject": msg.subject,
                    "sender_name": msg.displaySender,
                    "sender_address": msg.senderAddress,
                    "folder": msg.folderName,
                    "date_received": AIBuiltInToolHelpers.formatISO(msg.dateReceived),
                    "is_read": msg.isRead,
                    "is_flagged": msg.isFlagged,
                ]
                if let accountName = msg.accountName, !accountName.isEmpty {
                    dict["account"] = accountName
                }
                if let accountAddress = msg.accountAddress, !accountAddress.isEmpty {
                    dict["account_address"] = accountAddress
                }
                if let header = msg.messageIDHeader, !header.isEmpty {
                    dict["message_id"] = header
                }
                if let snippet = msg.snippet, !snippet.isEmpty {
                    dict["snippet"] = snippet
                }
                return dict
            }
            let payload: [String: Any] = [
                "filter": filter.rawValue,
                "count": items.count,
                "messages": items,
            ]
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        }
    }

    private func executeMailGet(args: [String: Any]) -> (String, Bool) {
        let rowID: Int64? = {
            if let i = args["row_id"] as? Int { return Int64(i) }
            if let i64 = args["row_id"] as? Int64 { return i64 }
            if let d = args["row_id"] as? Double { return Int64(d) }
            if let s = args["row_id"] as? String, let parsed = Int64(s) { return parsed }
            return nil
        }()
        let messageID = stringArg(args, "message_id")
        guard rowID != nil || (messageID != nil && !(messageID?.isEmpty ?? true)) else {
            return ("Either row_id or message_id (from list_messages) is required.", true)
        }

        do {
            let body = try mailManager.readMessageBody(rowID: rowID ?? -1, messageIDHeader: messageID)
            var payload: [String: Any] = [
                "body": MCPOutputTruncator.truncate(body),
            ]
            if let rowID { payload["row_id"] = rowID }
            if let messageID, !messageID.isEmpty { payload["message_id"] = messageID }
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    private func executeMailCreateDraft(args: [String: Any]) -> (String, Bool) {
        guard let to = stringArg(args, "to"), !to.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ("At least one recipient ('to') is required.", true)
        }
        let from = stringArg(args, "from")
        let cc = stringArg(args, "cc") ?? ""
        let subject = stringArg(args, "subject") ?? ""
        let body = stringArg(args, "body") ?? ""
        do {
            try mailManager.createDraft(from: from, to: to, cc: cc, subject: subject, body: body)
            var result: [String: Any] = [
                "draft_opened": true,
                "to": to,
                "subject": subject,
            ]
            if let from, !from.isEmpty {
                result["from"] = from
            }
            return (AIBuiltInToolHelpers.encodeJSON(result), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    private func executeMailSetReadStatus(args: [String: Any]) -> (String, Bool) {
        guard let messageID = stringArg(args, "message_id"), !messageID.isEmpty else {
            return ("message_id (from list_messages) is required.", true)
        }
        guard let isRead = boolArg(args, "is_read") else {
            return ("is_read (boolean) is required.", true)
        }
        do {
            try mailManager.setReadStatus(messageIDHeader: messageID, isRead: isRead)
            let result: [String: Any] = [
                "updated": true,
                "message_id": messageID,
                "is_read": isRead,
            ]
            return (AIBuiltInToolHelpers.encodeJSON(result), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    // MARK: - Timer Handlers

    private func executeTimerList() -> (String, Bool) {
        let items: [[String: Any]] = timerManager.timers.map { timer in
            var dict: [String: Any] = [
                "id": timer.id.uuidString,
                "state": timer.isPaused ? "paused" : "running",
                "remaining": timer.formattedRemaining,
                "remaining_seconds": Int(timer.remainingSeconds),
                "total_duration": TimerDraft.formatDuration(timer.totalDuration),
            ]
            if let label = timer.label, !label.isEmpty {
                dict["label"] = label
            }
            return dict
        }
        return (AIBuiltInToolHelpers.encodeJSON(["timers": items]), false)
    }

    private func executeTimerStart(args: [String: Any]) -> (String, Bool) {
        guard let rawDuration = stringArg(args, "duration"), !rawDuration.isEmpty else {
            return ("Timer duration is required (e.g. '5m', '1h 30m', '90s', '1:30').", true)
        }
        guard let draft = TimerDraft.parse(rawDuration) else {
            return ("Could not parse timer duration '\(rawDuration)'. Try formats like '5m', '1h 30m', '90s', or '1:30'.", true)
        }
        let explicitLabel = stringArg(args, "label")
        let label = (explicitLabel?.isEmpty == false) ? explicitLabel : draft.label
        let created = timerManager.startTimer(duration: draft.duration, label: label)
        var result: [String: Any] = [
            "started": true,
            "id": created.id.uuidString,
            "duration": TimerDraft.formatDuration(created.totalDuration),
        ]
        if let label = created.label, !label.isEmpty {
            result["label"] = label
        }
        return (AIBuiltInToolHelpers.encodeJSON(result), false)
    }

    private func executeTimerTogglePause(args: [String: Any]) -> (String, Bool) {
        guard let rawID = stringArg(args, "id"), let uuid = UUID(uuidString: rawID) else {
            return ("Valid timer id (UUID) is required.", true)
        }
        guard timerManager.timers.contains(where: { $0.id == uuid }) else {
            return ("No active timer found with id '\(rawID)'.", true)
        }
        timerManager.togglePause(id: uuid)
        let updated = timerManager.timers.first(where: { $0.id == uuid })
        let result: [String: Any] = [
            "id": rawID,
            "state": (updated?.isPaused ?? false) ? "paused" : "running",
        ]
        return (AIBuiltInToolHelpers.encodeJSON(result), false)
    }

    private func executeTimerCancel(args: [String: Any]) -> (String, Bool) {
        guard let rawID = stringArg(args, "id"), let uuid = UUID(uuidString: rawID) else {
            return ("Valid timer id (UUID) is required.", true)
        }
        guard timerManager.timers.contains(where: { $0.id == uuid }) else {
            return ("No active timer found with id '\(rawID)'.", true)
        }
        timerManager.cancelTimer(id: uuid)
        return (AIBuiltInToolHelpers.encodeJSON(["cancelled": true, "id": rawID]), false)
    }

    // MARK: - Safari Handlers

    private func executeSafariListTabs() -> (String, Bool) {
        switch Safari.listOpenTabs() {
        case .safariNotRunning:
            return (AIBuiltInToolHelpers.encodeJSON(["safari_running": false, "tabs": []]), false)
        case .permissionDenied:
            return ("Automation permission for Safari is not granted. Please enable it in CmdBar Settings → General → Permissions.", true)
        case .failure(let message):
            return (message, true)
        case .success(let tabs):
            let items: [[String: Any]] = tabs.map { tab in
                [
                    "title": tab.title,
                    "url": tab.url,
                    "window_index": tab.windowIndex,
                    "tab_index": tab.tabIndex,
                ]
            }
            return (AIBuiltInToolHelpers.encodeJSON(["total_count": tabs.count, "tabs": items]), false)
        }
    }

    private func executeSafariSearchBookmarks(args: [String: Any]) -> (String, Bool) {
        let query = stringArg(args, "query") ?? ""
        let limit = clampedIntArg(args, "limit", defaultValue: 30, min: 1, max: 100)

        switch Safari.listBookmarks() {
        case .permissionDenied:
            return ("Full Disk Access is required to read Safari bookmarks. Please enable Full Disk Access in CmdBar Settings → General → Permissions.", true)
        case .safariNotRunning:
            return (AIBuiltInToolHelpers.encodeJSON(["bookmarks": []]), false)
        case .failure(let message):
            return (message, true)
        case .success(let bookmarks):
            let filtered: [SafariBookmark]
            if query.isEmpty {
                filtered = bookmarks
            } else {
                let lowered = query.lowercased()
                filtered = bookmarks.filter { bm in
                    bm.title.lowercased().contains(lowered)
                        || bm.url.lowercased().contains(lowered)
                        || (bm.folderPath?.lowercased().contains(lowered) ?? false)
                }
            }
            let items: [[String: Any]] = filtered.prefix(limit).map { bm in
                var dict: [String: Any] = ["title": bm.title, "url": bm.url]
                if let folder = bm.folderPath, !folder.isEmpty {
                    dict["folder"] = folder
                }
                return dict
            }
            return (AIBuiltInToolHelpers.encodeJSON(["total_count": filtered.count, "bookmarks": items]), false)
        }
    }

    private func executeSafariSearchReadingList(args: [String: Any]) -> (String, Bool) {
        let query = stringArg(args, "query") ?? ""
        let limit = clampedIntArg(args, "limit", defaultValue: 30, min: 1, max: 100)

        switch Safari.listReadingList() {
        case .permissionDenied:
            return ("Full Disk Access is required to read Safari Reading List. Please enable Full Disk Access in CmdBar Settings → General → Permissions.", true)
        case .safariNotRunning:
            return (AIBuiltInToolHelpers.encodeJSON(["items": []]), false)
        case .failure(let message):
            return (message, true)
        case .success(let readingList):
            let filtered: [SafariReadingListItem]
            if query.isEmpty {
                filtered = readingList
            } else {
                let lowered = query.lowercased()
                filtered = readingList.filter { item in
                    item.title.lowercased().contains(lowered)
                        || item.url.lowercased().contains(lowered)
                        || (item.previewText?.lowercased().contains(lowered) ?? false)
                }
            }
            let items: [[String: Any]] = filtered.prefix(limit).map { item in
                var dict: [String: Any] = ["title": item.title, "url": item.url]
                if let preview = item.previewText, !preview.isEmpty {
                    dict["preview"] = String(preview.prefix(300))
                }
                if let added = item.dateAdded {
                    dict["date_added"] = AIBuiltInToolHelpers.formatISO(added)
                }
                return dict
            }
            return (AIBuiltInToolHelpers.encodeJSON(["total_count": filtered.count, "items": items]), false)
        }
    }

    private func executeSafariSearchHistory(args: [String: Any]) -> (String, Bool) {
        let query = stringArg(args, "query") ?? ""
        let limit = clampedIntArg(args, "limit", defaultValue: 20, min: 1, max: 50)

        switch Safari.searchHistory(query: query, limit: limit) {
        case .permissionDenied:
            return ("Full Disk Access is required to read Safari history. Please enable Full Disk Access in CmdBar Settings → General → Permissions.", true)
        case .safariNotRunning:
            return (AIBuiltInToolHelpers.encodeJSON(["items": []]), false)
        case .failure(let message):
            return (message, true)
        case .success(let historyItems):
            let items: [[String: Any]] = historyItems.map { item in
                [
                    "title": item.title,
                    "url": item.url,
                    "last_visited": AIBuiltInToolHelpers.formatISO(item.lastVisitedAt),
                    "visit_count": item.visitCount,
                ]
            }
            return (AIBuiltInToolHelpers.encodeJSON(["count": items.count, "items": items]), false)
        }
    }

    // MARK: - Clipboard Handler

    private func executeClipboardList(args: [String: Any]) -> (String, Bool) {
        let query = stringArg(args, "query")?.lowercased()
        let limit = clampedIntArg(args, "limit", defaultValue: 10, min: 1, max: 25)

        var entries = clipboardStore.entries
        if let query, !query.isEmpty {
            entries = entries.filter { entry in
                entry.content.lowercased().contains(query)
                    || entry.filePaths.contains { $0.lowercased().contains(query) }
                    || (entry.sourceApp?.lowercased().contains(query) ?? false)
            }
        }

        let items: [[String: Any]] = entries.prefix(limit).map { entry in
            var dict: [String: Any] = [
                "kind": entry.kind.rawValue,
                "updated_at": AIBuiltInToolHelpers.formatISO(entry.updatedAt),
            ]
            switch entry.kind {
            case .text:
                dict["content"] = String(entry.content.prefix(1_000))
            case .files:
                dict["file_paths"] = entry.filePaths
            }
            if let sourceApp = entry.sourceApp, !sourceApp.isEmpty {
                dict["source_app"] = sourceApp
            }
            return dict
        }

        let payload: [String: Any] = [
            "total_count": entries.count,
            "entries": items,
        ]
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    // MARK: - Files Handlers

    private static let maxReadFileTextBytes = 24 * 1024

    private func executeFilesSearch(args: [String: Any]) -> (String, Bool) {
        guard let query = stringArg(args, "query"), !query.isEmpty else {
            return ("Search query is required.", true)
        }
        let limit = clampedIntArg(args, "limit", defaultValue: 20, min: 1, max: 50)
        let data = files.indexData
        guard !data.isEmpty else {
            return (AIBuiltInToolHelpers.encodeJSON(["files": [], "note": "The file index is currently empty."]), false)
        }

        let matches = Files.search(indexData: data, query: query, limit: limit)
        let items: [[String: Any]] = matches.map { match in
            [
                "name": match.entry.name,
                "path": match.entry.displayPath,
                "is_directory": match.entry.isDirectory,
            ]
        }
        return (AIBuiltInToolHelpers.encodeJSON(["files": items]), false)
    }

    private func executeFilesRead(args: [String: Any]) -> (String, Bool) {
        guard let rawPath = stringArg(args, "path"), !rawPath.isEmpty else {
            return ("File path is required.", true)
        }

        guard let url = resolveAllowedFileURL(for: rawPath) else {
            return (
                "Access denied: path must be inside CmdBar's configured Files search folders and not match any exclusion pattern.",
                true
            )
        }

        let displayPath = abbreviateHomePath(url.path)
        var isDirObj: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirObj) else {
            return ("File or directory not found: \(displayPath)", true)
        }

        let resourceValues = try? url.resourceValues(forKeys: [
            .isDirectoryKey,
            .isPackageKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .localizedTypeDescriptionKey,
            .contentTypeKey,
        ])

        let isPackage = resourceValues?.isPackage ?? false
        let isDirectory = (resourceValues?.isDirectory ?? isDirObj.boolValue) && !isPackage
        let fileSize = resourceValues?.fileSize.map { Int64($0) }
        let modifiedDate = resourceValues?.contentModificationDate
        let typeDescription = resourceValues?.localizedTypeDescription
        let contentType = resourceValues?.contentType

        if isDirectory {
            let normalizedExclusions = files.exclusions
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let (rawEntries, totalCount) = FilePreviewLoader.loadDirectoryEntries(at: url)
            let entries: [[String: Any]] = rawEntries
                .filter { !Files.matchesExclusion(name: $0.name, exclusions: normalizedExclusions) }
                .map { entry in
                    [
                        "name": entry.name,
                        "path": abbreviateHomePath(entry.path),
                        "is_directory": entry.isDirectory,
                    ]
                }

            var payload: [String: Any] = [
                "name": url.lastPathComponent,
                "path": displayPath,
                "is_directory": true,
                "total_entries": totalCount,
                "truncated": totalCount > rawEntries.count,
                "entries": entries,
            ]
            if let modifiedDate {
                payload["modified_date"] = AIBuiltInToolHelpers.formatISO(modifiedDate)
            }
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        }

        if isPackage {
            return ("\"\(url.lastPathComponent)\" is a package bundle and cannot be read as text.", true)
        }

        let ext = url.pathExtension.lowercased()

        if contentType?.conforms(to: .pdf) == true || ext == "pdf"
            || contentType?.conforms(to: .rtf) == true || ext == "rtf"
        {
            do {
                let attachment = try AIAttachmentProcessor.loadAttachment(
                    from: url,
                    maxTextCharacters: Self.maxReadFileTextBytes
                )
                var payload: [String: Any] = [
                    "name": url.lastPathComponent,
                    "path": displayPath,
                    "is_directory": false,
                    "truncated": attachment.wasTruncated,
                    "content": attachment.extractedText ?? "",
                ]
                if let fileSize { payload["file_size"] = fileSize }
                if let modifiedDate { payload["modified_date"] = AIBuiltInToolHelpers.formatISO(modifiedDate) }
                if let typeDescription, !typeDescription.isEmpty { payload["type"] = typeDescription }
                return (AIBuiltInToolHelpers.encodeJSON(payload), false)
            } catch {
                return (error.localizedDescription, true)
            }
        }

        if contentType?.conforms(to: .image) == true && ext != "svg" {
            return ("\"\(url.lastPathComponent)\" is an image file and cannot be read as text.", true)
        }

        if let (text, truncated) = FilePreviewLoader.readUTF8Preview(at: url, maxBytes: Self.maxReadFileTextBytes) {
            var payload: [String: Any] = [
                "name": url.lastPathComponent,
                "path": displayPath,
                "is_directory": false,
                "truncated": truncated,
                "content": text,
            ]
            if let fileSize { payload["file_size"] = fileSize }
            if let modifiedDate { payload["modified_date"] = AIBuiltInToolHelpers.formatISO(modifiedDate) }
            if let typeDescription, !typeDescription.isEmpty { payload["type"] = typeDescription }
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        }

        return ("\"\(url.lastPathComponent)\" is a binary or unsupported file and cannot be read as text.", true)
    }

    private func resolveAllowedFileURL(for rawPath: String) -> URL? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let expandedTarget = (trimmed as NSString).expandingTildeInPath
        let targetURL = URL(fileURLWithPath: expandedTarget)
            .resolvingSymlinksInPath()
            .standardizedFileURL
        let targetPath = targetURL.path

        let normalizedExclusions = files.exclusions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for rawRoot in files.searchPaths {
            let expandedRoot = (rawRoot as NSString).expandingTildeInPath
            let rootURL = URL(fileURLWithPath: expandedRoot, isDirectory: true)
                .resolvingSymlinksInPath()
                .standardizedFileURL
            let rootPath = rootURL.path
            let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"

            guard targetPath == rootPath || targetPath.hasPrefix(rootPrefix) else {
                continue
            }

            if targetPath != rootPath {
                let relative = String(targetPath.dropFirst(rootPrefix.count))
                let components = relative.split(separator: "/").map(String.init)
                if components.contains(where: { Files.matchesExclusion(name: $0, exclusions: normalizedExclusions) }) {
                    return nil
                }
            }

            return targetURL
        }

        return nil
    }

    private func abbreviateHomePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    // MARK: - Scripts Handlers

    private func executeScriptsList() -> (String, Bool) {
        let items: [[String: Any]] = scripts.sources.map { source in
            var dict: [String: Any] = [
                "id": source.id,
                "title": source.title,
            ]
            if !source.subtitle.isEmpty {
                dict["subtitle"] = source.subtitle
            }
            if !source.keywords.isEmpty {
                dict["keywords"] = source.keywords
            }
            if let aiInstructions = source.aiInstructions, !aiInstructions.isEmpty {
                dict["ai_instructions"] = aiInstructions
            }
            return dict
        }
        return (AIBuiltInToolHelpers.encodeJSON(["scripts": items]), false)
    }

    private func executeScriptsRun(args: [String: Any]) async -> (String, Bool) {
        guard let identifier = stringArg(args, "script"), !identifier.isEmpty else {
            return ("Script id or title is required. Call list_scripts first to see available scripts.", true)
        }

        let lowered = identifier.lowercased()
        let sources = scripts.sources
        let matched: ScriptSource? =
            sources.first(where: { $0.id.lowercased() == lowered })
            ?? sources.first(where: { $0.title.lowercased() == lowered })
            ?? sources.first(where: { $0.displayTitle.lowercased() == lowered })
            ?? {
                let partial = sources.filter {
                    $0.title.lowercased().contains(lowered)
                        || $0.id.lowercased().contains(lowered)
                        || $0.keywords.contains(where: { $0.lowercased() == lowered })
                }
                return partial.count == 1 ? partial.first : nil
            }()

        guard let source = matched else {
            let available = sources.map { "\($0.id) (\($0.title))" }.joined(separator: ", ")
            if available.isEmpty {
                return ("No custom scripts are configured in CmdBar.", true)
            }
            return ("No script matched '\(identifier)'. Available scripts: \(available).", true)
        }

        let requestedFilter = stringArg(args, "filter")
        let query = stringArg(args, "query")?.lowercased()
        let refresh = boolArg(args, "refresh") ?? false
        let limit = clampedIntArg(args, "limit", defaultValue: 30, min: 1, max: 100)

        var result = await scripts.run(source, refresh: refresh, filter: requestedFilter)
        // If a script uses server-side filtering and fell back due to filter casing mismatch
        // (e.g. "created" vs "Created"), retry once with the exact canonical filter id.
        if let requestedFilter,
           !requestedFilter.isEmpty,
           case .success(let initialResponse) = result,
           initialResponse.filterMode == .script,
           let matchedFilter = initialResponse.filters.first(where: {
               $0.id.caseInsensitiveCompare(requestedFilter) == .orderedSame
                   || $0.title.caseInsensitiveCompare(requestedFilter) == .orderedSame
           }),
           matchedFilter.id != requestedFilter,
           initialResponse.selectedFilter != matchedFilter.id {
            result = await scripts.run(source, refresh: refresh, filter: matchedFilter.id)
        }

        switch result {
        case .failure(let message):
            return (message, true)
        case .success(let response):
            var items = response.items

            // Apply client-side filter when requested and not marked as the "all" filter
            if let requestedFilter, !requestedFilter.isEmpty, response.filterMode == .client {
                let matchedFilter = response.filters.first {
                    $0.id.caseInsensitiveCompare(requestedFilter) == .orderedSame
                        || $0.title.caseInsensitiveCompare(requestedFilter) == .orderedSame
                }
                let filterID = matchedFilter?.id ?? requestedFilter
                if matchedFilter?.isAll != true {
                    items = items.filter { item in
                        item.filters.contains { $0.caseInsensitiveCompare(filterID) == .orderedSame }
                    }
                }
            }

            if let query, !query.isEmpty {
                items = items.filter { item in
                    item.title.lowercased().contains(query)
                        || item.subtitle.lowercased().contains(query)
                        || (item.badge?.lowercased().contains(query) ?? false)
                        || (item.preview?.lowercased().contains(query) ?? false)
                        || item.keywords.contains { $0.lowercased().contains(query) }
                }
            }

            let serializedItems: [[String: Any]] = items.prefix(limit).map { item in
                var dict: [String: Any] = ["title": item.title]
                if !item.subtitle.isEmpty {
                    dict["subtitle"] = item.subtitle
                }
                if let badge = item.badge, !badge.isEmpty {
                    dict["badge"] = badge
                }
                if !item.filters.isEmpty {
                    dict["filters"] = item.filters
                }
                if let preview = item.preview, !preview.isEmpty {
                    dict["preview"] = String(preview.prefix(2_000))
                }
                let openURL: String? = {
                    if let action = item.action, action.type == .open, let target = action.target, !target.isEmpty {
                        return target
                    }
                    if let secondary = item.secondaryAction, secondary.type == .open, let target = secondary.target, !target.isEmpty {
                        return target
                    }
                    return nil
                }()
                if let openURL {
                    dict["url"] = openURL
                }
                return dict
            }

            var payload: [String: Any] = [
                "script_id": source.id,
                "script_title": source.title,
                "filter_mode": response.filterMode.rawValue,
                "total_count": items.count,
                "items": serializedItems,
            ]
            if let selectedFilter = response.selectedFilter, !selectedFilter.isEmpty {
                payload["selected_filter"] = selectedFilter
            }
            if !response.filters.isEmpty {
                payload["filters"] = response.filters.map { ["id": $0.id, "title": $0.title] }
            }
            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        }
    }

    // MARK: - Stocks Handlers

    private func executeStocksWatchlist(args: [String: Any]) async -> (String, Bool) {
        let symbols = settings.stockWatchlist.map(\.symbol)
        guard !symbols.isEmpty else {
            return (AIBuiltInToolHelpers.encodeJSON(["quotes": [], "note": "Stock watchlist is empty."]), false)
        }

        let forceRefresh = boolArg(args, "refresh") ?? false
        let needsRefresh = forceRefresh || symbols.contains { symbol in
            guard let cached = stocksService.cachedQuote(for: symbol) else { return true }
            return cached.isStale()
        }
        if needsRefresh {
            await stocksService.refreshWatchlist(symbols: symbols, force: forceRefresh)
        }

        let quotes: [[String: Any]] = symbols.compactMap { symbol in
            guard let quote = stocksService.cachedQuote(for: symbol) else { return nil }
            var dict: [String: Any] = [
                "symbol": quote.symbol,
                "name": quote.displayName,
                "price": quote.price,
                "formatted_price": quote.formattedPrice,
            ]
            if let currency = quote.currency { dict["currency"] = currency }
            if let change = quote.change { dict["change"] = change }
            if let pct = quote.changePercent { dict["change_percent"] = pct }
            if let exchange = quote.exchangeName { dict["exchange"] = exchange }
            return dict
        }

        return (AIBuiltInToolHelpers.encodeJSON(["quotes": quotes]), false)
    }

    private func executeStocksSearch(args: [String: Any]) async -> (String, Bool) {
        guard let query = stringArg(args, "query"), !query.isEmpty else {
            return ("Stock search query is required.", true)
        }
        let limit = clampedIntArg(args, "limit", defaultValue: 10, min: 1, max: 20)
        do {
            let matches = try await stocksService.searchSymbols(query: query)
            let items: [[String: Any]] = matches.prefix(limit).map { match in
                var dict: [String: Any] = [
                    "symbol": match.symbol,
                    "name": match.name,
                ]
                if let exchange = match.exchange { dict["exchange"] = exchange }
                if let quoteType = match.quoteType { dict["quote_type"] = quoteType }
                return dict
            }
            return (AIBuiltInToolHelpers.encodeJSON(["results": items]), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    // MARK: - Weather Handlers

    private func executeWeatherListSavedLocations() -> (String, Bool) {
        let items: [[String: Any]] = settings.weatherLocations.map { loc in
            var dict: [String: Any] = [
                "name": loc.name,
                "latitude": loc.latitude,
                "longitude": loc.longitude,
            ]
            if !loc.subtitle.isEmpty {
                dict["region"] = loc.subtitle
            }
            if let tz = loc.timezone, !tz.isEmpty {
                dict["timezone"] = tz
            }
            return dict
        }

        let payload: [String: Any] = [
            "current_location_available": MapsManager.currentLocationAccessState() == .authorized,
            "units": settings.weatherUnits.rawValue,
            "saved_locations": items,
        ]
        return (AIBuiltInToolHelpers.encodeJSON(payload), false)
    }

    private func executeWeatherGet(args: [String: Any]) async -> (String, Bool) {
        let rawLocation = stringArg(args, "location")
        let days = clampedIntArg(args, "days", defaultValue: 3, min: 1, max: 7)
        let includeHourly = boolArg(args, "include_hourly") ?? false
        let units: WeatherUnits = {
            switch stringArg(args, "units")?.lowercased() {
            case "metric", "celsius", "c":
                return .metric
            case "imperial", "fahrenheit", "f":
                return .imperial
            default:
                return settings.weatherUnits
            }
        }()

        let resolvedLocation: WeatherSavedLocation
        if rawLocation == nil || MapsFormatting.isCurrentLocationQuery(rawLocation) {
            if MapsManager.currentLocationAccessState() == .authorized,
               let snapshot = await mapsManager.fetchCurrentLocation() {
                resolvedLocation = WeatherSavedLocation.currentLocation(from: snapshot)
            } else if let firstSaved = settings.weatherLocations.first {
                resolvedLocation = firstSaved
            } else {
                return (
                    "Location Services access is not granted and no saved weather locations are configured. Provide a city name in 'location' or enable Location Services in CmdBar Settings → General → Permissions.",
                    true
                )
            }
        } else if let query = rawLocation {
            if let coords = Self.parseCoordinates(query) {
                resolvedLocation = WeatherSavedLocation(
                    id: "coord:\(WeatherSavedLocation.makeCacheKey(latitude: coords.lat, longitude: coords.lon))",
                    name: String(format: "%.3f, %.3f", coords.lat, coords.lon),
                    admin1: nil,
                    country: nil,
                    countryCode: nil,
                    latitude: coords.lat,
                    longitude: coords.lon,
                    timezone: nil
                )
            } else if let saved = settings.weatherLocations.first(where: {
                $0.name.caseInsensitiveCompare(query) == .orderedSame
                    || $0.displayTitle.caseInsensitiveCompare(query) == .orderedSame
            }) {
                resolvedLocation = saved
            } else {
                do {
                    let matches = try await weatherService.searchLocations(query: query, count: 1)
                    guard let top = matches.first else {
                        return ("Could not find a weather location matching '\(query)'.", true)
                    }
                    resolvedLocation = top
                } catch {
                    return (error.localizedDescription, true)
                }
            }
        } else {
            return ("Missing location.", true)
        }

        do {
            let forecast = try await weatherService.fetchForecast(for: resolvedLocation, forceRefresh: false)
            let tempUnit = units.temperatureUnitSymbol
            let windUnit = units.windSpeedUnitSymbol

            var currentDict: [String: Any] = [
                "temperature": (units.convertTemperature(forecast.current.temperatureC) * 10).rounded() / 10,
                "feels_like": (units.convertTemperature(forecast.current.apparentTemperatureC) * 10).rounded() / 10,
                "condition": forecast.current.condition.description,
                "humidity_percent": forecast.current.humidityPercent,
                "wind_speed": (units.convertWindSpeed(forecast.current.windSpeedKmh) * 10).rounded() / 10,
                "wind_direction": WeatherUnits.compassDirection(fromDegrees: forecast.current.windDirectionDegrees),
                "is_day": forecast.current.isDay,
            ]
            if let localTime = forecast.localTimeText() {
                currentDict["local_time"] = localTime
            }

            let dailyList: [[String: Any]] = forecast.daily.prefix(days).map { day in
                var dict: [String: Any] = [
                    "date": day.date,
                    "condition": day.condition.description,
                    "temperature_max": (units.convertTemperature(day.temperatureMaxC) * 10).rounded() / 10,
                    "temperature_min": (units.convertTemperature(day.temperatureMinC) * 10).rounded() / 10,
                    "precipitation_probability_max": day.precipitationProbabilityMax,
                ]
                if let sunrise = day.sunriseTimeText {
                    dict["sunrise"] = sunrise
                }
                if let sunset = day.sunsetTimeText {
                    dict["sunset"] = sunset
                }
                if let uv = day.uvIndexMax {
                    dict["uv_index_max"] = (uv * 10).rounded() / 10
                }
                return dict
            }

            var payload: [String: Any] = [
                "location": resolvedLocation.displayTitle,
                "latitude": forecast.latitude,
                "longitude": forecast.longitude,
                "timezone": forecast.timezone,
                "temperature_unit": tempUnit,
                "wind_speed_unit": windUnit,
                "summary": forecast.summaryText(locationName: resolvedLocation.name, units: units),
                "current": currentDict,
                "daily": dailyList,
            ]

            if includeHourly {
                payload["hourly"] = forecast.hourly.map { point -> [String: Any] in
                    [
                        "time": point.time,
                        "temperature": (units.convertTemperature(point.temperatureC) * 10).rounded() / 10,
                        "condition": point.condition.description,
                        "precipitation_probability": point.precipitationProbability,
                    ]
                }
            }

            return (AIBuiltInToolHelpers.encodeJSON(payload), false)
        } catch {
            return (error.localizedDescription, true)
        }
    }

    private static func parseCoordinates(_ text: String) -> (lat: Double, lon: Double)? {
        let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon)
        else { return nil }
        return (lat, lon)
    }

    // MARK: - Argument Parsing Helpers

    private func stringArg(_ args: [String: Any], _ key: String) -> String? {
        guard let value = args[key] as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func boolArg(_ args: [String: Any], _ key: String) -> Bool? {
        if let b = args[key] as? Bool { return b }
        if let n = args[key] as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() {
            return n.boolValue
        }
        return nil
    }

    private func clampedIntArg(_ args: [String: Any], _ key: String, defaultValue: Int, min minVal: Int, max maxVal: Int) -> Int {
        let raw: Int?
        if let i = args[key] as? Int {
            raw = i
        } else if let n = args[key] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() {
            raw = n.intValue
        } else {
            raw = nil
        }
        return Swift.max(minVal, Swift.min(maxVal, raw ?? defaultValue))
    }

    // MARK: - Static Tool Specifications

    nonisolated static func specs(for feature: AIBuiltInToolFeature) -> [AIBuiltInToolSpec] {
        switch feature {
        case .calendar:
            return [
                AIBuiltInToolSpec(
                    feature: .calendar,
                    name: "list_events",
                    isWrite: false,
                    description: "List calendar events within a date range (defaults to today). Returns title, start/end times, calendar name, location, meeting link, attendees, and notes.",
                    inputSchema: schema(
                        properties: [
                            "start_date": prop("string", "Start date/time in ISO 8601 format (e.g. '2026-04-21' or '2026-04-21T09:00:00'). Defaults to start of today."),
                            "end_date": prop("string", "End date/time in ISO 8601 format (inclusive for date-only values). Defaults to end of start_date's day."),
                            "query": prop("string", "Optional case-insensitive filter matched against title, location, notes, calendar, or attendees."),
                            "limit": prop("integer", "Maximum number of events to return (default 50, max 100)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .calendar,
                    name: "list_calendars",
                    isWrite: false,
                    description: "List writable macOS calendars and their identifiers.",
                    inputSchema: schema(properties: [:])
                ),
                AIBuiltInToolSpec(
                    feature: .calendar,
                    name: "create_event",
                    isWrite: true,
                    description: "Create a new event in Apple Calendar.",
                    inputSchema: schema(
                        properties: [
                            "title": prop("string", "Title of the calendar event."),
                            "start_date": prop("string", "Start date/time in ISO 8601 format (e.g. '2026-04-21T14:00:00' or '2026-04-21' for all-day)."),
                            "end_date": prop("string", "Optional end date/time in ISO 8601 format. Defaults to 1 hour after start_date."),
                            "is_all_day": prop("boolean", "Whether this is an all-day event."),
                            "calendar_id": prop("string", "Optional calendar identifier from list_calendars. Uses default calendar if omitted."),
                            "location": prop("string", "Optional location or meeting room."),
                            "notes": prop("string", "Optional event notes or agenda."),
                        ],
                        required: ["title", "start_date"]
                    )
                ),
            ]

        case .reminders:
            return [
                AIBuiltInToolSpec(
                    feature: .reminders,
                    name: "list_reminders",
                    isWrite: false,
                    description: "List Apple Reminders filtered by status/timeframe. Returns id, title, due date, priority, list name, and notes.",
                    inputSchema: schema(
                        properties: [
                            "filter": enumProp(["all", "today", "upcoming", "overdue", "completed"], "Filter reminders by timeframe or status (default 'all')."),
                            "query": prop("string", "Optional case-insensitive filter matched against title, notes, or list name."),
                            "limit": prop("integer", "Maximum number of reminders to return (default 50, max 100)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .reminders,
                    name: "list_reminder_lists",
                    isWrite: false,
                    description: "List writable Apple Reminders lists and their identifiers.",
                    inputSchema: schema(properties: [:])
                ),
                AIBuiltInToolSpec(
                    feature: .reminders,
                    name: "create_reminder",
                    isWrite: true,
                    description: "Create a new reminder in Apple Reminders.",
                    inputSchema: schema(
                        properties: [
                            "title": prop("string", "Title of the reminder."),
                            "due_date": prop("string", "Optional due date/time in ISO 8601 format (e.g. '2026-04-22' or '2026-04-22T09:00:00')."),
                            "priority": enumProp(["none", "low", "medium", "high"], "Optional priority level (default 'none')."),
                            "list_id": prop("string", "Optional list identifier from list_reminder_lists. Uses default list if omitted."),
                            "notes": prop("string", "Optional reminder notes."),
                        ],
                        required: ["title"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .reminders,
                    name: "complete_reminder",
                    isWrite: true,
                    description: "Mark a reminder as completed (or toggle its completion status) using its id from list_reminders.",
                    inputSchema: schema(
                        properties: [
                            "id": prop("string", "The reminder identifier returned by list_reminders."),
                        ],
                        required: ["id"]
                    )
                ),
            ]

        case .mail:
            return [
                AIBuiltInToolSpec(
                    feature: .mail,
                    name: "list_messages",
                    isWrite: false,
                    description: "List or search Apple Mail messages (returns row_id, message_id, subject, sender, account, folder, date, read/flagged state, and snippet). Use get_message to read the full plain-text body.",
                    inputSchema: schema(
                        properties: [
                            "filter": prop("string", "Mailbox filter: 'inbox' (default), 'unread', 'flagged', 'sent', or 'all' (includes archived/saved folders, excludes Trash/Junk)."),
                            "account": prop("string", "Optional account email address or account name to restrict results to a specific Mail account (e.g. 'user@example.com' or 'iCloud')."),
                            "query": prop("string", "Optional search query matching subject, sender, recipient, snippet, folder, or account."),
                            "folder": prop("string", "Optional folder/mailbox name filter (e.g. 'Archive', 'Work/Receipts')."),
                            "limit": prop("integer", "Maximum number of messages to return (default 20, max 50)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .mail,
                    name: "get_message",
                    isWrite: false,
                    description: "Read the full plain-text body of a specific Apple Mail message using its row_id or message_id from list_messages.",
                    inputSchema: schema(
                        properties: [
                            "row_id": prop("integer", "The row_id returned by list_messages."),
                            "message_id": prop("string", "Optional message_id header returned by list_messages (used as fallback if the message is not cached locally)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .mail,
                    name: "create_draft",
                    isWrite: true,
                    description: "Open a new pre-filled draft compose window in Apple Mail for the user to review and send. Never sends email automatically.",
                    inputSchema: schema(
                        properties: [
                            "from": prop("string", "Optional sender email address to choose which Mail account sends the draft."),
                            "to": prop("string", "Comma-separated recipient email address(es)."),
                            "cc": prop("string", "Optional comma-separated CC email address(es)."),
                            "subject": prop("string", "Email subject line."),
                            "body": prop("string", "Plain-text email body."),
                        ],
                        required: ["to", "subject", "body"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .mail,
                    name: "set_read_status",
                    isWrite: true,
                    description: "Mark an Apple Mail message as read or unread.",
                    inputSchema: schema(
                        properties: [
                            "message_id": prop("string", "The message_id header returned by list_messages."),
                            "is_read": prop("boolean", "true to mark as read, false to mark as unread."),
                        ],
                        required: ["message_id", "is_read"]
                    )
                ),
            ]

        case .maps:
            return [
                AIBuiltInToolSpec(
                    feature: .maps,
                    name: "search_places",
                    isWrite: false,
                    description: "Search for places, addresses, or points of interest via Apple Maps (returns name, address, category, coordinates, phone, URL, and distance when available).",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Place name, address, or point of interest to search for (e.g. 'coffee shop', 'Brandenburg Gate', 'Munich Airport')."),
                            "near": prop("string", "Optional city, neighborhood, or address to bias results around. Omit to bias near the user's current location if available."),
                            "limit": prop("integer", "Maximum number of results to return (default 5, max 15)."),
                        ],
                        required: ["query"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .maps,
                    name: "get_directions",
                    isWrite: false,
                    description: "Calculate travel time, distance, and route details between an origin and destination using Apple Maps. Supports driving, walking, transit (ETA/schedule), and cycling.",
                    inputSchema: schema(
                        properties: [
                            "destination": prop("string", "Destination place, address, or 'lat, lon' coordinates."),
                            "origin": prop("string", "Optional origin place, address, or 'lat, lon' coordinates. Omit to use the user's current location (requires Location Services)."),
                            "transport_type": prop("string", "Transport mode: 'driving' (default), 'walking', 'transit', or 'cycling'."),
                            "departure_time": prop("string", "Optional ISO 8601 departure datetime (e.g. '2026-05-01T08:30:00+02:00')."),
                            "arrival_time": prop("string", "Optional ISO 8601 desired arrival datetime."),
                            "include_steps": prop("boolean", "Include turn-by-turn route steps when available (default false)."),
                        ],
                        required: ["destination"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .maps,
                    name: "get_current_location",
                    isWrite: false,
                    description: "Return the user's current formatted address, city, and coordinates if macOS Location Services access is granted.",
                    inputSchema: schema(properties: [:])
                ),
            ]

        case .notes:
            return [
                AIBuiltInToolSpec(
                    feature: .notes,
                    name: "search_notes",
                    isWrite: false,
                    description: "Search or list unlocked Apple Notes (returns title, folder, modification date, and short snippet). Use get_note to read a note's full text.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Optional search query. Leave empty to list recently modified notes."),
                            "folder": prop("string", "Optional exact folder name to restrict results."),
                            "limit": prop("integer", "Maximum number of notes to return (default 20, max 50)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .notes,
                    name: "get_note",
                    isWrite: false,
                    description: "Read the full plain-text body of a specific unlocked Apple Note by title.",
                    inputSchema: schema(
                        properties: [
                            "title": prop("string", "Exact title of the note (from search_notes)."),
                            "folder": prop("string", "Optional folder name to disambiguate notes with the same title."),
                        ],
                        required: ["title"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .notes,
                    name: "create_note",
                    isWrite: true,
                    description: "Create a new note in Apple Notes.",
                    inputSchema: schema(
                        properties: [
                            "title": prop("string", "Title of the new note."),
                            "body": prop("string", "Markdown or plain-text body of the note."),
                            "folder": prop("string", "Optional target folder name in Apple Notes."),
                        ],
                        required: ["title", "body"]
                    )
                ),
            ]

        case .timer:
            return [
                AIBuiltInToolSpec(
                    feature: .timer,
                    name: "list_timers",
                    isWrite: false,
                    description: "List active and paused countdown timers in CmdBar.",
                    inputSchema: schema(properties: [:])
                ),
                AIBuiltInToolSpec(
                    feature: .timer,
                    name: "start_timer",
                    isWrite: true,
                    description: "Start a new countdown timer in CmdBar.",
                    inputSchema: schema(
                        properties: [
                            "duration": prop("string", "Duration string such as '5m', '1h 30m', '90s', or '1:30'."),
                            "label": prop("string", "Optional label for the timer."),
                        ],
                        required: ["duration"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .timer,
                    name: "toggle_pause_timer",
                    isWrite: true,
                    description: "Pause or resume an active CmdBar timer by its id from list_timers.",
                    inputSchema: schema(
                        properties: [
                            "id": prop("string", "Timer UUID from list_timers."),
                        ],
                        required: ["id"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .timer,
                    name: "cancel_timer",
                    isWrite: true,
                    description: "Cancel an active CmdBar timer by its id from list_timers.",
                    inputSchema: schema(
                        properties: [
                            "id": prop("string", "Timer UUID from list_timers."),
                        ],
                        required: ["id"]
                    )
                ),
            ]

        case .safari:
            return [
                AIBuiltInToolSpec(
                    feature: .safari,
                    name: "list_open_tabs",
                    isWrite: false,
                    description: "List all currently open tabs in Safari (title and URL).",
                    inputSchema: schema(properties: [:])
                ),
                AIBuiltInToolSpec(
                    feature: .safari,
                    name: "search_bookmarks",
                    isWrite: false,
                    description: "Search or list Safari bookmarks.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Optional search query matched against title, URL, or folder."),
                            "limit": prop("integer", "Maximum number of bookmarks to return (default 30, max 100)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .safari,
                    name: "search_reading_list",
                    isWrite: false,
                    description: "Search or list Safari Reading List items.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Optional search query matched against title, URL, or preview text."),
                            "limit": prop("integer", "Maximum number of items to return (default 30, max 100)."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .safari,
                    name: "search_history",
                    isWrite: false,
                    description: "Search or list recently visited Safari history pages.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Optional search query matched against page title and URL."),
                            "limit": prop("integer", "Maximum number of history items to return (default 20, max 50)."),
                        ]
                    )
                ),
            ]

        case .clipboard:
            return [
                AIBuiltInToolSpec(
                    feature: .clipboard,
                    name: "list_clipboard_history",
                    isWrite: false,
                    description: "List or search recent clipboard history entries stored by CmdBar.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Optional case-insensitive filter matched against text, file paths, or source app."),
                            "limit": prop("integer", "Maximum number of entries to return (default 10, max 25)."),
                        ]
                    )
                ),
            ]

        case .files:
            return [
                AIBuiltInToolSpec(
                    feature: .files,
                    name: "search_files",
                    isWrite: false,
                    description: "Fuzzy-search indexed file and folder paths on this Mac. Use read_file to inspect the contents of a returned file or directory.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Fuzzy search query for file or folder paths."),
                            "limit": prop("integer", "Maximum number of results to return (default 20, max 50)."),
                        ],
                        required: ["query"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .files,
                    name: "read_file",
                    isWrite: false,
                    description: "Read the text content of an indexed file (text, source code, Markdown, JSON, PDF, RTF) or list entries of an indexed directory returned by search_files. Only paths within CmdBar's configured Files search folders (excluding ignored patterns) are allowed.",
                    inputSchema: schema(
                        properties: [
                            "path": prop("string", "File or directory path (such as a path returned by search_files)."),
                        ],
                        required: ["path"]
                    )
                ),
            ]

        case .scripts:
            return scriptSpecs(sources: [])

        case .stocks:
            return [
                AIBuiltInToolSpec(
                    feature: .stocks,
                    name: "get_watchlist_quotes",
                    isWrite: false,
                    description: "Get current stock quotes for the user's configured CmdBar watchlist.",
                    inputSchema: schema(
                        properties: [
                            "refresh": prop("boolean", "Set to true to force fetching fresh quotes instead of using recent cached values."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .stocks,
                    name: "search_stocks",
                    isWrite: false,
                    description: "Search stock ticker symbols and company names.",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Company name or ticker symbol to search for."),
                            "limit": prop("integer", "Maximum number of matches to return (default 10, max 20)."),
                        ],
                        required: ["query"]
                    )
                ),
            ]

        case .weather:
            return [
                AIBuiltInToolSpec(
                    feature: .weather,
                    name: "get_weather",
                    isWrite: false,
                    description: "Get current weather conditions, multi-day forecast, and optional 24-hour hourly forecast for a city, 'lat, lon' coordinates, or the user's current location via Open-Meteo.",
                    inputSchema: schema(
                        properties: [
                            "location": prop("string", "Optional city name (e.g. 'Berlin', 'Tokyo') or 'lat, lon' coordinates. Omit or pass 'current' to use the user's current location (or first saved location)."),
                            "days": prop("integer", "Number of forecast days to return (1–7, default 3)."),
                            "include_hourly": prop("boolean", "Include the next 24 hours of hourly forecast data (default false)."),
                            "units": prop("string", "Optional unit override: 'metric' (°C, km/h) or 'imperial' (°F, mph). Defaults to the user's Weather setting."),
                        ]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .weather,
                    name: "list_saved_locations",
                    isWrite: false,
                    description: "List the user's saved Weather locations in CmdBar and whether Current Location is available.",
                    inputSchema: schema(properties: [:])
                ),
            ]

        case .contacts:
            return [
                AIBuiltInToolSpec(
                    feature: .contacts,
                    name: "search_contacts",
                    isWrite: false,
                    description: "Search the user's macOS Contacts by name, nickname, company, email, phone number, address, or notes. Returns matching contact summaries (id, name, organization, emails, phones).",
                    inputSchema: schema(
                        properties: [
                            "query": prop("string", "Search query (name, email, phone, company, etc.). Pass empty string to list contacts."),
                            "limit": prop("integer", "Maximum number of contacts to return (default 15, max 50)."),
                        ],
                        required: ["query"]
                    )
                ),
                AIBuiltInToolSpec(
                    feature: .contacts,
                    name: "get_contact",
                    isWrite: false,
                    description: "Get full details for a single macOS Contact by id (including postal addresses, websites, birthday, and notes).",
                    inputSchema: schema(
                        properties: [
                            "id": prop("string", "Contact identifier returned by search_contacts."),
                        ],
                        required: ["id"]
                    )
                ),
            ]
        }
    }

    nonisolated static func scriptSpecs(sources: [ScriptSource]) -> [AIBuiltInToolSpec] {
        var runDescription = "Run a custom CmdBar script source (read-only) and return its JSON items (title, subtitle, badge, preview, URL, active selected_filter, filter_mode, and available filters). Scripts with filter_mode='script' fetch different server-side result sets per filter (e.g. Created, Assigned, Review Requested), so when the user asks for a different view or slice in a follow-up question, re-run run_script with the matching filter id instead of assuming the previous output contains all items."
        if !sources.isEmpty {
            let summary = sources.prefix(20).map { source -> String in
                var details: [String] = ["id: \(source.id)"]
                if !source.subtitle.isEmpty {
                    details.append(source.subtitle)
                }
                if let ai = source.aiInstructions, !ai.isEmpty {
                    details.append("instructions: \(ai)")
                }
                return "\(source.title) (\(details.joined(separator: " — ")))"
            }.joined(separator: "; ")
            runDescription += " Available scripts: \(summary)."
        }

        return [
            AIBuiltInToolSpec(
                feature: .scripts,
                name: "list_scripts",
                isWrite: false,
                description: "List custom CmdBar script sources configured by the user (returns id, title, subtitle, and keywords).",
                inputSchema: schema(properties: [:])
            ),
            AIBuiltInToolSpec(
                feature: .scripts,
                name: "run_script",
                isWrite: false,
                description: runDescription,
                inputSchema: schema(
                    properties: [
                        "script": prop("string", "Script id or title (e.g. 'pull-requests' or 'Pull Requests')."),
                        "filter": prop("string", "Optional filter id or title from the script's filters list (use exact filter id when known, e.g. 'Created')."),
                        "query": prop("string", "Optional case-insensitive filter matched against returned items."),
                        "refresh": prop("boolean", "Set to true to pass CMDBAR_REFRESH=1 to bypass any script-side cache."),
                        "limit": prop("integer", "Maximum number of items to return (default 30, max 100)."),
                    ],
                    required: ["script"]
                )
            ),
        ]
    }

    private nonisolated static func schema(
        properties: [String: JSONValue],
        required: [String] = []
    ) -> [String: JSONValue] {
        var dict: [String: JSONValue] = [
            "type": .string("object"),
            "properties": .object(properties),
        ]
        if !required.isEmpty {
            dict["required"] = .array(required.map { .string($0) })
        }
        return dict
    }

    private nonisolated static func prop(_ type: String, _ description: String) -> JSONValue {
        .object([
            "type": .string(type),
            "description": .string(description),
        ])
    }

    private nonisolated static func enumProp(_ values: [String], _ description: String) -> JSONValue {
        .object([
            "type": .string("string"),
            "enum": .array(values.map { .string($0) }),
            "description": .string(description),
        ])
    }
}
