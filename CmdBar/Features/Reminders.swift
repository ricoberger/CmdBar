import AppKit
import EventKit
import Foundation
import Observation

nonisolated enum ReminderFilter: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case all
    case today
    case scheduled
    case completed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All"
        case .today: return "Today"
        case .scheduled: return "Scheduled"
        case .completed: return "Completed"
        }
    }
}

nonisolated enum ReminderPriority: Int, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case none = 0
    case low = 9
    case medium = 5
    case high = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .none: return "None"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    init(eventKitPriority: Int) {
        switch eventKitPriority {
        case 1...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
}

nonisolated struct ReminderItem: Identifiable, Hashable, Sendable {
    let id: String
    let calendarItemIdentifier: String
    let title: String
    let notes: String?
    let dueDate: Date?
    let hasDueTime: Bool
    let isCompleted: Bool
    let completionDate: Date?
    let priority: ReminderPriority
    let listTitle: String
    let listColor: CalendarRGBColor?

    init(
        id: String,
        calendarItemIdentifier: String,
        title: String,
        notes: String? = nil,
        dueDate: Date? = nil,
        hasDueTime: Bool = false,
        isCompleted: Bool = false,
        completionDate: Date? = nil,
        priority: ReminderPriority = .none,
        listTitle: String,
        listColor: CalendarRGBColor? = nil
    ) {
        self.id = id
        self.calendarItemIdentifier = calendarItemIdentifier
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.hasDueTime = hasDueTime
        self.isCompleted = isCompleted
        self.completionDate = completionDate
        self.priority = priority
        self.listTitle = listTitle
        self.listColor = listColor
    }

    func isOverdue(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard !isCompleted, let dueDate else { return false }
        if hasDueTime {
            return dueDate < now
        }
        return dueDate < calendar.startOfDay(for: now)
    }

    func formattedSubtitle(relativeTo now: Date = Date(), calendar: Calendar = .current) -> String {
        var parts: [String] = []

        if isCompleted {
            if let completionDate {
                let df = DateFormatter()
                df.calendar = calendar
                df.dateStyle = .medium
                df.timeStyle = .none
                parts.append("Completed · \(df.string(from: completionDate))")
            } else {
                parts.append("Completed")
            }
        } else if let dueDate {
            let dayLabel: String
            if calendar.isDate(dueDate, inSameDayAs: now) {
                dayLabel = "Today"
            } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                      calendar.isDate(dueDate, inSameDayAs: tomorrow) {
                dayLabel = "Tomorrow"
            } else {
                let df = DateFormatter()
                df.calendar = calendar
                df.setLocalizedDateFormatFromTemplate("EEE, MMM d")
                dayLabel = df.string(from: dueDate)
            }

            let overduePrefix = isOverdue(relativeTo: now, calendar: calendar) ? "Overdue · " : ""
            if hasDueTime {
                let tf = DateFormatter()
                tf.calendar = calendar
                tf.timeStyle = .short
                tf.dateStyle = .none
                parts.append("\(overduePrefix)\(dayLabel) · \(tf.string(from: dueDate))")
            } else {
                parts.append("\(overduePrefix)\(dayLabel)")
            }
        }

        if priority != .none {
            parts.append("\(priority.title) priority")
        }

        if let notes = notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
            let firstLine = notes.components(separatedBy: .newlines).first ?? notes
            parts.append(firstLine)
        }

        return parts.isEmpty ? listTitle : parts.joined(separator: " · ")
    }

    func searchKeywords(relativeTo now: Date = Date(), calendar: Calendar = .current) -> [String] {
        var terms: [String] = [listTitle]
        if let notes, !notes.isEmpty {
            terms.append(notes)
        }
        if priority != .none {
            terms.append(priority.title)
        }
        if isCompleted {
            terms.append("completed")
        } else if let dueDate {
            if isOverdue(relativeTo: now, calendar: calendar) {
                terms.append("overdue")
            }
            if calendar.isDate(dueDate, inSameDayAs: now) {
                terms.append("today")
            } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                      calendar.isDate(dueDate, inSameDayAs: tomorrow) {
                terms.append("tomorrow")
            }
        }
        return terms
    }
}

nonisolated struct ReminderListOption: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let isDefault: Bool
    let color: CalendarRGBColor?
}

enum RemindersError: LocalizedError {
    case accessDenied
    case emptyTitle
    case listNotFound
    case reminderNotFound

    var errorDescription: String? {
        switch self {
        case .accessDenied: return "Reminders access is not granted."
        case .emptyTitle: return "Please enter a reminder title."
        case .listNotFound: return "No writable Reminders list is available."
        case .reminderNotFound: return "Reminder could not be found."
        }
    }
}

@Observable
final class RemindersManager {
    @ObservationIgnored private lazy var eventStore = EKEventStore()
    private static var grantedInSession: Bool = false

    var accessState: CalendarAccessState {
        Self.currentAccessState()
    }

    static func currentAccessState() -> CalendarAccessState {
        switch EKEventStore.authorizationStatus(for: .reminder) {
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
            let granted = try await eventStore.requestFullAccessToReminders()
            if granted {
                Self.grantedInSession = true
                eventStore = EKEventStore()
            }
            return granted
        } catch {
            return false
        }
    }

    func fetchReminders(filter: ReminderFilter, now: Date = Date()) async -> [ReminderItem] {
        guard accessState == .authorized else { return [] }

        let predicate: NSPredicate
        switch filter {
        case .all, .today, .scheduled:
            predicate = eventStore.predicateForIncompleteReminders(
                withDueDateStarting: nil,
                ending: nil,
                calendars: nil
            )
        case .completed:
            predicate = eventStore.predicateForCompletedReminders(
                withCompletionDateStarting: nil,
                ending: nil,
                calendars: nil
            )
        }

        let rawReminders: [EKReminder] = await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }

        let cal = Calendar.current
        let endOfToday = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))
            ?? now.addingTimeInterval(86_400)

        let mapped: [ReminderItem] = rawReminders.compactMap { reminder in
            let dueDateComponents = reminder.dueDateComponents
            let dueDate = dueDateComponents.flatMap { cal.date(from: $0) }
            let hasDueTime = dueDateComponents?.hour != nil

            switch filter {
            case .all:
                break
            case .today:
                guard let dueDate, dueDate < endOfToday else { return nil }
            case .scheduled:
                guard dueDate != nil else { return nil }
            case .completed:
                guard reminder.isCompleted else { return nil }
            }

            let listRGB: CalendarRGBColor? = reminder.calendar?.color?
                .usingColorSpace(.sRGB)
                .map { CalendarRGBColor(red: $0.redComponent, green: $0.greenComponent, blue: $0.blueComponent) }

            let title = (reminder.title?.trimmingCharacters(in: .whitespacesAndNewlines))
                .flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled Reminder"

            return ReminderItem(
                id: reminder.calendarItemIdentifier,
                calendarItemIdentifier: reminder.calendarItemIdentifier,
                title: title,
                notes: reminder.notes,
                dueDate: dueDate,
                hasDueTime: hasDueTime,
                isCompleted: reminder.isCompleted,
                completionDate: reminder.completionDate,
                priority: ReminderPriority(eventKitPriority: reminder.priority),
                listTitle: reminder.calendar?.title ?? "Reminders",
                listColor: listRGB
            )
        }

        return Self.sortReminders(mapped, filter: filter)
    }

    nonisolated static func sortReminders(
        _ items: [ReminderItem],
        filter: ReminderFilter
    ) -> [ReminderItem] {
        switch filter {
        case .completed:
            return items.sorted { lhs, rhs in
                let lDate = lhs.completionDate ?? .distantPast
                let rDate = rhs.completionDate ?? .distantPast
                if lDate != rDate { return lDate > rDate }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        case .all, .today, .scheduled:
            return items.sorted { lhs, rhs in
                switch (lhs.dueDate, rhs.dueDate) {
                case (let l?, let r?) where l != r:
                    return l < r
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                default:
                    if lhs.priority != rhs.priority {
                        let lOrder = lhs.priority == .none ? 10 : lhs.priority.rawValue
                        let rOrder = rhs.priority == .none ? 10 : rhs.priority.rawValue
                        if lOrder != rOrder { return lOrder < rOrder }
                    }
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                }
            }
        }
    }

    func writableLists() -> [ReminderListOption] {
        guard accessState == .authorized else { return [] }
        let defaultID = eventStore.defaultCalendarForNewReminders()?.calendarIdentifier
        return eventStore.calendars(for: .reminder)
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
                return ReminderListOption(
                    id: cal.calendarIdentifier,
                    title: cal.title,
                    isDefault: cal.calendarIdentifier == defaultID,
                    color: rgb
                )
            }
    }

    @discardableResult
    func toggleComplete(identifier: String) throws -> Bool {
        guard accessState == .authorized else {
            throw RemindersError.accessDenied
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: identifier) as? EKReminder else {
            throw RemindersError.reminderNotFound
        }
        reminder.isCompleted.toggle()
        reminder.completionDate = reminder.isCompleted ? Date() : nil
        try eventStore.save(reminder, commit: true)
        return reminder.isCompleted
    }

    func deleteReminder(identifier: String) throws {
        guard accessState == .authorized else {
            throw RemindersError.accessDenied
        }
        guard let reminder = eventStore.calendarItem(withIdentifier: identifier) as? EKReminder else {
            throw RemindersError.reminderNotFound
        }
        try eventStore.remove(reminder, commit: true)
    }

    func createReminder(
        title: String,
        hasDueDate: Bool,
        dueDate: Date,
        hasDueTime: Bool,
        priority: ReminderPriority,
        listID: String?,
        notes: String?
    ) throws {
        guard accessState == .authorized else {
            throw RemindersError.accessDenied
        }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw RemindersError.emptyTitle
        }

        let targetList: EKCalendar?
        if let listID, let specific = eventStore.calendar(withIdentifier: listID) {
            targetList = specific
        } else {
            targetList = eventStore.defaultCalendarForNewReminders()
                ?? eventStore.calendars(for: .reminder).first(where: \.allowsContentModifications)
        }
        guard let targetList else {
            throw RemindersError.listNotFound
        }

        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = trimmedTitle
        reminder.calendar = targetList
        reminder.priority = priority.rawValue

        if hasDueDate {
            let components: Set<Calendar.Component> = hasDueTime
                ? [.year, .month, .day, .hour, .minute]
                : [.year, .month, .day]
            reminder.dueDateComponents = Calendar.current.dateComponents(components, from: dueDate)
        }

        if let noteText = notes?.trimmingCharacters(in: .whitespacesAndNewlines), !noteText.isEmpty {
            reminder.notes = noteText
        }

        try eventStore.save(reminder, commit: true)
    }

    nonisolated static func reminderURL(identifier: String) -> URL? {
        guard let encodedID = identifier.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "x-apple-reminderkit://REMCDReminder/\(encodedID)")
    }

    static func openInReminders(item: ReminderItem) {
        if let url = reminderURL(identifier: item.calendarItemIdentifier),
           NSWorkspace.shared.open(url) {
            return
        }
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.reminders") {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: config)
        }
    }

    static func openRemindersPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
            NSWorkspace.shared.open(url)
        }
    }
}
