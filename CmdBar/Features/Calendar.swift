import AppKit
import EventKit
import Foundation
import Observation

nonisolated enum CalendarRange: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case today
    case tomorrow
    case next7Days
    case next14Days
    case next30Days

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .tomorrow: return "Tomorrow"
        case .next7Days: return "Next 7 Days"
        case .next14Days: return "Next 14 Days"
        case .next30Days: return "Next 30 Days"
        }
    }

    func dateInterval(relativeTo now: Date = Date(), calendar: Calendar = .current) -> DateInterval {
        let startOfToday = calendar.startOfDay(for: now)
        switch self {
        case .today:
            let end = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday.addingTimeInterval(86_400)
            return DateInterval(start: startOfToday, end: end)
        case .tomorrow:
            let start = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday.addingTimeInterval(86_400)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
            return DateInterval(start: start, end: end)
        case .next7Days:
            let end = calendar.date(byAdding: .day, value: 7, to: startOfToday) ?? startOfToday.addingTimeInterval(7 * 86_400)
            return DateInterval(start: startOfToday, end: end)
        case .next14Days:
            let end = calendar.date(byAdding: .day, value: 14, to: startOfToday) ?? startOfToday.addingTimeInterval(14 * 86_400)
            return DateInterval(start: startOfToday, end: end)
        case .next30Days:
            let end = calendar.date(byAdding: .day, value: 30, to: startOfToday) ?? startOfToday.addingTimeInterval(30 * 86_400)
            return DateInterval(start: startOfToday, end: end)
        }
    }
}

nonisolated struct CalendarRGBColor: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
}

nonisolated struct CalendarEventItem: Identifiable, Hashable, Sendable {
    let id: String
    let eventIdentifier: String
    let calendarItemIdentifier: String
    let title: String
    let startDate: Date
    let endDate: Date
    let displayDate: Date
    let isAllDay: Bool
    let calendarTitle: String
    let calendarColor: CalendarRGBColor?
    let location: String?
    let meetingURL: URL?
    let notes: String?
    let attendees: [String]

    init(
        id: String,
        eventIdentifier: String,
        calendarItemIdentifier: String,
        title: String,
        startDate: Date,
        endDate: Date,
        displayDate: Date? = nil,
        isAllDay: Bool,
        calendarTitle: String,
        calendarColor: CalendarRGBColor? = nil,
        location: String?,
        meetingURL: URL?,
        notes: String? = nil,
        attendees: [String] = []
    ) {
        self.id = id
        self.eventIdentifier = eventIdentifier
        self.calendarItemIdentifier = calendarItemIdentifier
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.displayDate = displayDate ?? startDate
        self.isAllDay = isAllDay
        self.calendarTitle = calendarTitle
        self.calendarColor = calendarColor
        self.location = location
        self.meetingURL = meetingURL
        self.notes = notes
        self.attendees = attendees
    }

    func occupiedDayBounds(calendar: Calendar = .current) -> (firstDay: Date, lastDay: Date) {
        let firstDay = calendar.startOfDay(for: startDate)
        guard endDate > startDate else {
            return (firstDay, firstDay)
        }
        let endDayStart = calendar.startOfDay(for: endDate)
        let lastDay: Date
        if endDate == endDayStart {
            let previousDay = calendar.date(byAdding: .day, value: -1, to: endDayStart) ?? firstDay
            lastDay = max(firstDay, previousDay)
        } else {
            lastDay = max(firstDay, endDayStart)
        }
        return (firstDay, lastDay)
    }

    func isAllDayOnDisplayDate(calendar: Calendar = .current) -> Bool {
        if isAllDay { return true }
        let (firstDay, lastDay) = occupiedDayBounds(calendar: calendar)
        guard firstDay < lastDay else { return false }
        let displayDay = calendar.startOfDay(for: displayDate)
        return displayDay > firstDay && displayDay < lastDay
    }

    func daySectionTitle(relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(displayDate, inSameDayAs: now) {
            return "Today"
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                  calendar.isDate(displayDate, inSameDayAs: tomorrow) {
            return "Tomorrow"
        } else {
            let df = DateFormatter()
            df.calendar = calendar
            df.setLocalizedDateFormatFromTemplate("EEE, MMM d")
            return df.string(from: displayDate)
        }
    }

    func formattedSubtitle(
        relativeTo now: Date = Date(),
        calendar: Calendar = .current,
        includeDay: Bool = true
    ) -> String {
        let timeLabel: String
        if isAllDay {
            timeLabel = "All-day"
        } else {
            let tf = DateFormatter()
            tf.calendar = calendar
            tf.timeStyle = .short
            tf.dateStyle = .none
            let (firstDay, lastDay) = occupiedDayBounds(calendar: calendar)
            let displayDay = calendar.startOfDay(for: displayDate)
            if firstDay == lastDay {
                timeLabel = "\(tf.string(from: startDate)) – \(tf.string(from: endDate))"
            } else if displayDay == firstDay {
                timeLabel = "Starts \(tf.string(from: startDate))"
            } else if displayDay == lastDay {
                timeLabel = "Ends \(tf.string(from: endDate))"
            } else {
                timeLabel = "All-day"
            }
        }

        var parts: [String] = []
        if includeDay {
            parts.append(daySectionTitle(relativeTo: now, calendar: calendar))
        }
        parts.append(timeLabel)
        if let location = location?.trimmingCharacters(in: .whitespacesAndNewlines), !location.isEmpty {
            parts.append(location)
        }
        return parts.joined(separator: " · ")
    }

    func searchKeywords(relativeTo now: Date = Date(), calendar: Calendar = .current) -> [String] {
        var terms: [String] = [calendarTitle]
        if let location, !location.isEmpty {
            terms.append(location)
        }
        if calendar.isDate(displayDate, inSameDayAs: now) {
            terms.append("today")
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                  calendar.isDate(displayDate, inSameDayAs: tomorrow) {
            terms.append("tomorrow")
        }
        let weekdayFormatter = DateFormatter()
        weekdayFormatter.calendar = calendar
        weekdayFormatter.dateFormat = "EEEE"
        terms.append(weekdayFormatter.string(from: displayDate))
        if meetingURL != nil {
            terms.append("meeting")
        }
        return terms
    }
}

nonisolated struct CalendarOption: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let isDefault: Bool
    let color: CalendarRGBColor?
}

nonisolated enum CalendarAccessState: Equatable, Sendable {
    case authorized
    case notDetermined
    case denied
}

enum CalendarError: LocalizedError {
    case accessDenied
    case emptyTitle
    case invalidDateRange
    case calendarNotFound

    var errorDescription: String? {
        switch self {
        case .accessDenied: return "Calendar access is not granted."
        case .emptyTitle: return "Please enter an event title."
        case .invalidDateRange: return "End time must be after start time."
        case .calendarNotFound: return "No writable calendar is available."
        }
    }
}

@Observable
final class CalendarManager {
    @ObservationIgnored private lazy var eventStore = EKEventStore()
    private static var grantedInSession: Bool = false

    var accessState: CalendarAccessState {
        Self.currentAccessState()
    }

    static func currentAccessState() -> CalendarAccessState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess, .authorized:
            return .authorized
        case .denied, .restricted:
            return .denied
        case .notDetermined:
            return grantedInSession ? .authorized : .notDetermined
        @unknown default:
            return grantedInSession ? .authorized : .denied
        }
    }

    func requestAccess() async -> Bool {
        if accessState == .authorized {
            return true
        }
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            if granted {
                Self.grantedInSession = true
                eventStore = EKEventStore()
            }
            return granted
        } catch {
            return false
        }
    }

    func fetchEvents(range: CalendarRange, now: Date = Date()) -> [CalendarEventItem] {
        let interval = range.dateInterval(relativeTo: now)
        return fetchEvents(from: interval.start, to: interval.end, now: now)
    }

    func fetchEvents(from startDate: Date, to endDate: Date, now: Date = Date()) -> [CalendarEventItem] {
        guard accessState == .authorized, endDate > startDate else { return [] }
        let interval = DateInterval(start: startDate, end: endDate)
        let predicate = eventStore.predicateForEvents(
            withStart: interval.start,
            end: interval.end,
            calendars: nil
        )
        let rawEvents = eventStore.events(matching: predicate)

        var seenIDs: Set<String> = []
        let mappedEvents: [CalendarEventItem] = rawEvents
            .filter { event in
                // Hide events the current user declined, matching Apple Calendar's default
                if let attendees = event.attendees,
                   attendees.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) {
                    return false
                }
                return true
            }
            .compactMap { event in
                let calendarID = event.calendar?.calendarIdentifier ?? ""
                let eventID = event.eventIdentifier ?? UUID().uuidString
                let start = event.startDate ?? now
                let end = event.endDate ?? start
                let uniqueID = "\(calendarID)-\(eventID)-\(Int(start.timeIntervalSince1970))"
                guard seenIDs.insert(uniqueID).inserted else { return nil }
                let calendarRGB: CalendarRGBColor? = event.calendar?.color?
                    .usingColorSpace(.sRGB)
                    .map { CalendarRGBColor(red: $0.redComponent, green: $0.greenComponent, blue: $0.blueComponent) }
                let trimmedNotes = event.notes?.trimmingCharacters(in: .whitespacesAndNewlines)
                let attendeeNames: [String] = (event.attendees ?? []).compactMap { participant in
                    if let name = participant.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                        return name
                    }
                    let urlString = participant.url.absoluteString
                    if urlString.lowercased().hasPrefix("mailto:") {
                        let email = String(urlString.dropFirst("mailto:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                        return email.isEmpty ? nil : email
                    }
                    return nil
                }
                return CalendarEventItem(
                    id: uniqueID,
                    eventIdentifier: eventID,
                    calendarItemIdentifier: event.calendarItemIdentifier,
                    title: (event.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled Event",
                    startDate: start,
                    endDate: end,
                    isAllDay: event.isAllDay,
                    calendarTitle: event.calendar?.title ?? "Calendar",
                    calendarColor: calendarRGB,
                    location: event.location,
                    meetingURL: Self.extractMeetingURL(
                        eventURL: event.url,
                        location: event.location,
                        notes: event.notes
                    ),
                    notes: trimmedNotes?.isEmpty == false ? trimmedNotes : nil,
                    attendees: attendeeNames
                )
            }

        return Self.expandEventsByDay(mappedEvents, within: interval, calendar: .current)
    }

    nonisolated static func expandEventsByDay(
        _ events: [CalendarEventItem],
        within interval: DateInterval,
        calendar: Calendar = .current
    ) -> [CalendarEventItem] {
        let rangeFirstDay = calendar.startOfDay(for: interval.start)
        let rangeEndStart = calendar.startOfDay(for: interval.end)
        let rangeLastDay: Date
        if interval.end <= interval.start {
            rangeLastDay = rangeFirstDay
        } else if interval.end == rangeEndStart {
            let previousDay = calendar.date(byAdding: .day, value: -1, to: rangeEndStart) ?? rangeFirstDay
            rangeLastDay = max(rangeFirstDay, previousDay)
        } else {
            rangeLastDay = max(rangeFirstDay, rangeEndStart)
        }

        var expanded: [CalendarEventItem] = []
        expanded.reserveCapacity(events.count)

        for event in events {
            let (eventFirstDay, eventLastDay) = event.occupiedDayBounds(calendar: calendar)
            let startDay = max(eventFirstDay, rangeFirstDay)
            let endDay = min(eventLastDay, rangeLastDay)
            guard startDay <= endDay else { continue }

            let isMultiDay = eventFirstDay < eventLastDay
            var day = startDay
            while day <= endDay {
                let itemID = isMultiDay ? "\(event.id)-\(Int(day.timeIntervalSince1970))" : event.id
                expanded.append(
                    CalendarEventItem(
                        id: itemID,
                        eventIdentifier: event.eventIdentifier,
                        calendarItemIdentifier: event.calendarItemIdentifier,
                        title: event.title,
                        startDate: event.startDate,
                        endDate: event.endDate,
                        displayDate: day,
                        isAllDay: event.isAllDay,
                        calendarTitle: event.calendarTitle,
                        calendarColor: event.calendarColor,
                        location: event.location,
                        meetingURL: event.meetingURL,
                        notes: event.notes,
                        attendees: event.attendees
                    )
                )
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day), nextDay > day else {
                    break
                }
                day = nextDay
            }
        }

        return expanded.sorted { lhs, rhs in
            let lhsDay = calendar.startOfDay(for: lhs.displayDate)
            let rhsDay = calendar.startOfDay(for: rhs.displayDate)
            if lhsDay != rhsDay {
                return lhsDay < rhsDay
            }
            let lhsAllDay = lhs.isAllDayOnDisplayDate(calendar: calendar)
            let rhsAllDay = rhs.isAllDayOnDisplayDate(calendar: calendar)
            if lhsAllDay != rhsAllDay {
                return lhsAllDay
            }
            if !lhsAllDay && lhs.startDate != rhs.startDate {
                return lhs.startDate < rhs.startDate
            }
            let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleOrder != .orderedSame {
                return titleOrder == .orderedAscending
            }
            if lhs.startDate != rhs.startDate {
                return lhs.startDate < rhs.startDate
            }
            return lhs.id < rhs.id
        }
    }

    func writableCalendars() -> [CalendarOption] {
        guard accessState == .authorized else { return [] }
        let defaultID = eventStore.defaultCalendarForNewEvents?.calendarIdentifier
        return eventStore.calendars(for: .event)
            .filter { $0.allowsContentModifications }
            .sorted { lhs, rhs in
                let lhsDefault = lhs.calendarIdentifier == defaultID
                let rhsDefault = rhs.calendarIdentifier == defaultID
                if lhsDefault != rhsDefault { return lhsDefault }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            .map { cal in
                let rgb: CalendarRGBColor? = cal.color?
                    .usingColorSpace(.sRGB)
                    .map { CalendarRGBColor(red: $0.redComponent, green: $0.greenComponent, blue: $0.blueComponent) }
                return CalendarOption(
                    id: cal.calendarIdentifier,
                    title: cal.title,
                    isDefault: cal.calendarIdentifier == defaultID,
                    color: rgb
                )
            }
    }

    func createEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarID: String?,
        location: String?,
        notes: String?
    ) throws {
        guard accessState == .authorized else {
            throw CalendarError.accessDenied
        }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw CalendarError.emptyTitle
        }
        if !isAllDay && endDate <= startDate {
            throw CalendarError.invalidDateRange
        }

        let targetCalendar: EKCalendar?
        if let calendarID, let specific = eventStore.calendar(withIdentifier: calendarID) {
            targetCalendar = specific
        } else {
            targetCalendar = eventStore.defaultCalendarForNewEvents
                ?? eventStore.calendars(for: .event).first(where: \.allowsContentModifications)
        }
        guard let targetCalendar else {
            throw CalendarError.calendarNotFound
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = trimmedTitle
        event.isAllDay = isAllDay
        if isAllDay {
            let startOfDay = Calendar.current.startOfDay(for: startDate)
            event.startDate = startOfDay
            event.endDate = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay.addingTimeInterval(86_400)
        } else {
            event.startDate = startDate
            event.endDate = endDate
        }
        event.calendar = targetCalendar
        if let loc = location?.trimmingCharacters(in: .whitespacesAndNewlines), !loc.isEmpty {
            event.location = loc
        }
        if let noteText = notes?.trimmingCharacters(in: .whitespacesAndNewlines), !noteText.isEmpty {
            event.notes = noteText
        }

        try eventStore.save(event, span: .thisEvent, commit: true)
    }

    nonisolated static func menuBarEvent(
        from todayEvents: [CalendarEventItem],
        now: Date = Date()
    ) -> CalendarEventItem? {
        let timedRemaining = todayEvents.filter { !$0.isAllDay && $0.endDate > now }
        // Prefer currently running event, otherwise the earliest upcoming timed event
        if let running = timedRemaining.first(where: { $0.startDate <= now }) {
            return running
        }
        return timedRemaining.first
    }

    nonisolated static func calendarEventURL(event: CalendarEventItem) -> URL? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let dateStamp = formatter.string(from: event.startDate)
        guard let encodedID = event.calendarItemIdentifier.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "ical://ekevent/\(dateStamp)/\(encodedID)?method=show&options=more")
    }

    static func openInCalendar(event: CalendarEventItem) {
        if let url = calendarEventURL(event: event), NSWorkspace.shared.open(url) {
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        }
    }

    static func joinMeeting(event: CalendarEventItem) {
        guard let url = event.meetingURL else { return }
        NSWorkspace.shared.open(url)
    }

    static func openCalendarPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    private nonisolated static let meetingHostSuffixes: [String] = [
        "zoom.us",
        "meet.google.com",
        "teams.microsoft.com",
        "teams.live.com",
        "webex.com",
        "facetime.apple.com",
        "whereby.com",
        "meet.jit.si",
        "around.co",
        "discord.gg",
    ]

    nonisolated static func extractMeetingURL(
        eventURL: URL?,
        location: String?,
        notes: String?
    ) -> URL? {
        let candidates = [location, notes].compactMap { $0 }.flatMap(extractHTTPURLs(from:))
        if let preferred = candidates.first(where: isMeetingHost) {
            return preferred
        }
        if let eventURL, isHTTPScheme(eventURL) {
            return eventURL
        }
        return nil
    }

    private nonisolated static func isHTTPScheme(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    private nonisolated static func isMeetingHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return meetingHostSuffixes.contains { suffix in
            host == suffix || host.hasSuffix("." + suffix)
        }
    }

    private nonisolated static func extractHTTPURLs(from text: String) -> [URL] {
        guard !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return detector.matches(in: text, options: [], range: range)
            .compactMap(\.url)
            .filter(isHTTPScheme)
    }
}
