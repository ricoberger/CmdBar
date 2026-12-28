import Foundation

nonisolated enum CronTimeZoneMode: String, CaseIterable, Identifiable, Sendable {
    case local
    case utc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .local: return "Local"
        case .utc: return "UTC"
        }
    }

    var timeZone: TimeZone {
        switch self {
        case .local: return .current
        case .utc: return TimeZone(secondsFromGMT: 0)!
        }
    }
}

nonisolated struct CronFieldBreakdown: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let allowedRange: String
    let rawToken: String
    let summary: String
    let errorMessage: String?
}

nonisolated struct CronNextRun: Identifiable, Equatable, Sendable {
    let id: Int
    let date: Date
    let formatted: String
    let relative: String
}

nonisolated struct CronPreset: Identifiable, Equatable, Sendable {
    let id: String
    let expression: String
    let label: String
}

nonisolated struct CronParseResult: Equatable, Sendable {
    let expression: String
    let expandedExpression: String?
    let description: String?
    let fields: [CronFieldBreakdown]
    let nextRuns: [CronNextRun]
    let errorMessage: String?

    var isValid: Bool {
        errorMessage == nil && description != nil
    }
}

nonisolated enum CronParser {
    static let title = "Cron Parser"
    static let subtitle = "Explain cron schedules and preview upcoming run times"
    static let symbolName = "calendar.badge.clock"
    static let searchPlaceholder = "Cron expression (e.g. */5 * * * *)…"
    static let keywords = [
        "cron", "crontab", "schedule", "guru", "timer", "job", "cronjob", "parser", "expression",
    ]

    static let presets: [CronPreset] = [
        CronPreset(id: "every-5m", expression: "*/5 * * * *", label: "Every 5 minutes"),
        CronPreset(id: "hourly", expression: "0 * * * *", label: "Every hour"),
        CronPreset(id: "daily", expression: "0 0 * * *", label: "Every day at midnight"),
        CronPreset(id: "weekdays-9", expression: "0 9 * * 1-5", label: "Weekdays at 09:00"),
        CronPreset(id: "sunday", expression: "0 0 * * 0", label: "Every Sunday at midnight"),
        CronPreset(id: "monthly", expression: "0 0 1 * *", label: "First of every month"),
        CronPreset(id: "macro-daily", expression: "@daily", label: "Macro: once a day"),
        CronPreset(id: "macro-weekly", expression: "@weekly", label: "Macro: once a week"),
    ]

    private static let macros: [String: String] = [
        "@yearly": "0 0 1 1 *",
        "@annually": "0 0 1 1 *",
        "@monthly": "0 0 1 * *",
        "@weekly": "0 0 * * 0",
        "@daily": "0 0 * * *",
        "@midnight": "0 0 * * *",
        "@hourly": "0 * * * *",
    ]

    private static let monthNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ]
    private static let monthAliases: [String: Int] = [
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
    ]
    private static let weekdayNames = [
        "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
    ]
    private static let weekdayAliases: [String: Int] = [
        "sun": 0, "mon": 1, "tue": 2, "wed": 3, "thu": 4, "fri": 5, "sat": 6,
    ]

    private struct FieldSpec {
        let index: Int
        let name: String
        let allowedRange: String
        let min: Int
        let max: Int
        let allowSevenAsZero: Bool
        let aliases: [String: Int]
    }

    private static let fieldSpecs: [FieldSpec] = [
        FieldSpec(index: 0, name: "Minute", allowedRange: "0–59", min: 0, max: 59, allowSevenAsZero: false, aliases: [:]),
        FieldSpec(index: 1, name: "Hour", allowedRange: "0–23", min: 0, max: 23, allowSevenAsZero: false, aliases: [:]),
        FieldSpec(index: 2, name: "Day (Month)", allowedRange: "1–31", min: 1, max: 31, allowSevenAsZero: false, aliases: [:]),
        FieldSpec(index: 3, name: "Month", allowedRange: "1–12", min: 1, max: 12, allowSevenAsZero: false, aliases: monthAliases),
        FieldSpec(index: 4, name: "Day (Week)", allowedRange: "0–6", min: 0, max: 6, allowSevenAsZero: true, aliases: weekdayAliases),
    ]

    private struct ParsedField {
        let rawToken: String
        let values: Set<Int>
        let isWildcard: Bool
        let summary: String
    }

    static func isValidExpression(_ input: String) -> Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return parse(trimmed, nextRunCount: 0).isValid
    }

    static func parse(
        _ input: String,
        now: Date = Date(),
        timeZone: TimeZone = .current,
        nextRunCount: Int = 5
    ) -> CronParseResult {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return CronParseResult(
                expression: "",
                expandedExpression: nil,
                description: nil,
                fields: [],
                nextRuns: [],
                errorMessage: nil
            )
        }

        let lower = trimmed.lowercased()
        let expanded: String?
        let effectiveExpression: String
        if trimmed.hasPrefix("@") {
            guard let mapped = macros[lower] else {
                return CronParseResult(
                    expression: trimmed,
                    expandedExpression: nil,
                    description: nil,
                    fields: [],
                    nextRuns: [],
                    errorMessage: "Unknown cron macro \"\(trimmed)\". Supported: @hourly, @daily, @midnight, @weekly, @monthly, @yearly, @annually."
                )
            }
            expanded = mapped
            effectiveExpression = mapped
        } else {
            expanded = nil
            effectiveExpression = trimmed
        }

        let tokens = effectiveExpression.split(whereSeparator: \.isWhitespace).map(String.init)
        guard tokens.count == 5 else {
            let partialFields = fieldSpecs.map { spec in
                let raw = spec.index < tokens.count ? tokens[spec.index] : "—"
                return CronFieldBreakdown(
                    id: spec.index,
                    name: spec.name,
                    allowedRange: spec.allowedRange,
                    rawToken: raw,
                    summary: spec.index < tokens.count ? "" : "Missing",
                    errorMessage: spec.index < tokens.count ? nil : "Missing"
                )
            }
            return CronParseResult(
                expression: trimmed,
                expandedExpression: expanded,
                description: nil,
                fields: partialFields,
                nextRuns: [],
                errorMessage: "Expected 5 fields (minute hour day-of-month month day-of-week), got \(tokens.count)."
            )
        }

        var parsedFields: [ParsedField] = []
        var breakdowns: [CronFieldBreakdown] = []
        var firstError: String?

        for (index, spec) in fieldSpecs.enumerated() {
            let token = tokens[index]
            switch parseField(token, spec: spec) {
            case .success(let parsed):
                parsedFields.append(parsed)
                breakdowns.append(
                    CronFieldBreakdown(
                        id: spec.index,
                        name: spec.name,
                        allowedRange: spec.allowedRange,
                        rawToken: token,
                        summary: parsed.summary,
                        errorMessage: nil
                    )
                )
            case .failure(let error):
                if firstError == nil {
                    firstError = "\(spec.name): \(error.message)"
                }
                breakdowns.append(
                    CronFieldBreakdown(
                        id: spec.index,
                        name: spec.name,
                        allowedRange: spec.allowedRange,
                        rawToken: token,
                        summary: error.message,
                        errorMessage: error.message
                    )
                )
            }
        }

        if let firstError {
            return CronParseResult(
                expression: trimmed,
                expandedExpression: expanded,
                description: nil,
                fields: breakdowns,
                nextRuns: [],
                errorMessage: firstError
            )
        }

        let minuteField = parsedFields[0]
        let hourField = parsedFields[1]
        let domField = parsedFields[2]
        let monthField = parsedFields[3]
        let dowField = parsedFields[4]

        let description = buildDescription(
            minute: minuteField,
            hour: hourField,
            dom: domField,
            month: monthField,
            dow: dowField
        )

        let dates = nextRunCount > 0
            ? computeNextRuns(
                minutes: minuteField.values,
                hours: hourField.values,
                doms: domField.values,
                domWildcard: domField.isWildcard,
                months: monthField.values,
                dows: dowField.values,
                dowWildcard: dowField.isWildcard,
                after: now,
                timeZone: timeZone,
                count: nextRunCount
            )
            : []

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEE, yyyy-MM-dd HH:mm zzz"

        let nextRuns = dates.enumerated().map { idx, date in
            CronNextRun(
                id: idx,
                date: date,
                formatted: formatter.string(from: date),
                relative: EpochConverter.formatRelativeTime(from: date, relativeTo: now)
            )
        }

        return CronParseResult(
            expression: trimmed,
            expandedExpression: expanded,
            description: description,
            fields: breakdowns,
            nextRuns: nextRuns,
            errorMessage: nil
        )
    }

    // MARK: - Field Parsing

    private struct FieldParseError: Error {
        let message: String
    }

    private static func parseField(_ token: String, spec: FieldSpec) -> Result<ParsedField, FieldParseError> {
        let segments = token.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        guard !segments.isEmpty, segments.allSatisfy({ !$0.isEmpty }) else {
            return .failure(FieldParseError(message: "Invalid list syntax"))
        }

        var values = Set<Int>()
        for segment in segments {
            let stepParts = segment.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard stepParts.count == 1 || stepParts.count == 2 else {
                return .failure(FieldParseError(message: "Invalid step syntax \"\(segment)\""))
            }

            let step: Int
            if stepParts.count == 2 {
                guard let parsedStep = Int(stepParts[1]), parsedStep >= 1 else {
                    return .failure(FieldParseError(message: "Invalid step \"\(stepParts[1])\""))
                }
                step = parsedStep
            } else {
                step = 1
            }

            let basePart = stepParts[0]
            let upperMax = spec.allowSevenAsZero ? 7 : spec.max

            let rangeStart: Int
            let rangeEnd: Int

            if basePart == "*" {
                rangeStart = spec.min
                rangeEnd = spec.max
            } else if basePart.contains("-") {
                let bounds = basePart.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
                guard bounds.count == 2,
                      let startVal = parseAtom(bounds[0], spec: spec, upperMax: upperMax),
                      let endVal = parseAtom(bounds[1], spec: spec, upperMax: upperMax)
                else {
                    return .failure(FieldParseError(message: "Invalid range \"\(basePart)\""))
                }
                guard startVal <= endVal else {
                    return .failure(FieldParseError(message: "Range start exceeds end in \"\(basePart)\""))
                }
                rangeStart = startVal
                rangeEnd = endVal
            } else {
                guard let single = parseAtom(basePart, spec: spec, upperMax: upperMax) else {
                    return .failure(FieldParseError(message: "Invalid value \"\(basePart)\" (expected \(spec.allowedRange))"))
                }
                rangeStart = single
                rangeEnd = stepParts.count == 2 ? spec.max : single
            }

            var v = rangeStart
            while v <= rangeEnd {
                let normalized = (spec.allowSevenAsZero && v == 7) ? 0 : v
                values.insert(normalized)
                v += step
            }
        }

        guard !values.isEmpty else {
            return .failure(FieldParseError(message: "Matches no values"))
        }

        let summary = summarizeField(token: token, values: values, spec: spec)
        return .success(ParsedField(rawToken: token, values: values, isWildcard: token == "*", summary: summary))
    }

    private static func parseAtom(_ raw: String, spec: FieldSpec, upperMax: Int) -> Int? {
        if let intVal = Int(raw), raw.allSatisfy({ $0.isASCII && $0.isNumber }) {
            guard intVal >= spec.min && intVal <= upperMax else { return nil }
            return intVal
        }
        return spec.aliases[raw.lowercased()]
    }

    // MARK: - Field Summary & Human Description

    private static func summarizeField(token: String, values: Set<Int>, spec: FieldSpec) -> String {
        if token == "*" {
            switch spec.index {
            case 0: return "every minute"
            case 1: return "every hour"
            case 2: return "every day"
            case 3: return "every month"
            default: return "every weekday"
            }
        }
        if token.hasPrefix("*/"), let step = Int(token.dropFirst(2)), step > 1 {
            switch spec.index {
            case 0: return "every \(step) min"
            case 1: return "every \(step)h"
            case 2: return "every \(step) days"
            case 3: return "every \(step) mo"
            default: return "every \(step) days"
            }
        }
        let sorted = values.sorted()
        if sorted.count == 1 {
            return formatValue(sorted[0], specIndex: spec.index, short: true)
        }
        if isContiguous(sorted) {
            return "\(formatValue(sorted.first!, specIndex: spec.index, short: true))–\(formatValue(sorted.last!, specIndex: spec.index, short: true))"
        }
        let formatted = sorted.prefix(4).map { formatValue($0, specIndex: spec.index, short: true) }
        return sorted.count > 4 ? formatted.joined(separator: ", ") + "…" : formatted.joined(separator: ", ")
    }

    private static func buildDescription(
        minute: ParsedField,
        hour: ParsedField,
        dom: ParsedField,
        month: ParsedField,
        dow: ParsedField
    ) -> String {
        var parts: [String] = []

        // Time clause
        let minStep = wildcardStep(minute.rawToken)
        let hourStep = wildcardStep(hour.rawToken)
        let minSorted = minute.values.sorted()
        let hourSorted = hour.values.sorted()

        if minute.isWildcard && hour.isWildcard {
            parts.append("Every minute")
        } else if let step = minStep, hour.isWildcard {
            parts.append(step == 1 ? "Every minute" : "Every \(step) minutes")
        } else if minSorted.count == 1 && hourSorted.count == 1 && !minute.isWildcard && !hour.isWildcard {
            parts.append(String(format: "At %02d:%02d", hourSorted[0], minSorted[0]))
        } else if minSorted == [0], let step = hourStep {
            parts.append(step == 1 ? "Every hour" : "Every \(step) hours")
        } else if minute.isWildcard {
            parts.append("Every minute past \(describeHourClause(hour))")
        } else if hour.isWildcard {
            parts.append("At \(describeMinuteClause(minute))")
        } else {
            parts.append("At \(describeMinuteClause(minute)) past \(describeHourClause(hour))")
        }

        // Day clause
        if !dom.isWildcard && !dow.isWildcard {
            parts.append("on \(describeDayOfMonthClause(dom)) and on \(describeDayOfWeekClause(dow))")
        } else if !dom.isWildcard {
            parts.append("on \(describeDayOfMonthClause(dom))")
        } else if !dow.isWildcard {
            parts.append("on \(describeDayOfWeekClause(dow))")
        }

        // Month clause
        if !month.isWildcard {
            parts.append("in \(describeMonthClause(month))")
        }

        return parts.joined(separator: " ") + "."
    }

    private static func describeMinuteClause(_ field: ParsedField) -> String {
        if let step = wildcardStep(field.rawToken) {
            return step == 1 ? "every minute" : "every \(ordinal(step)) minute"
        }
        let sorted = field.values.sorted()
        if sorted.count == 1 {
            return "minute \(sorted[0])"
        }
        if isContiguous(sorted) {
            return "every minute from \(sorted.first!) through \(sorted.last!)"
        }
        return "minute \(joinEnglish(sorted.map(String.init)))"
    }

    private static func describeHourClause(_ field: ParsedField) -> String {
        if let step = wildcardStep(field.rawToken) {
            return step == 1 ? "every hour" : "every \(ordinal(step)) hour"
        }
        let sorted = field.values.sorted()
        if sorted.count == 1 {
            return "hour \(sorted[0])"
        }
        if isContiguous(sorted) {
            return "every hour from \(sorted.first!) through \(sorted.last!)"
        }
        return "hour \(joinEnglish(sorted.map(String.init)))"
    }

    private static func describeDayOfMonthClause(_ field: ParsedField) -> String {
        if let step = wildcardStep(field.rawToken) {
            return step == 1 ? "every day-of-month" : "every \(ordinal(step)) day-of-month"
        }
        let sorted = field.values.sorted()
        if sorted.count == 1 {
            return "day-of-month \(sorted[0])"
        }
        if isContiguous(sorted) {
            return "every day-of-month from \(sorted.first!) through \(sorted.last!)"
        }
        return "day-of-month \(joinEnglish(sorted.map(String.init)))"
    }

    private static func describeMonthClause(_ field: ParsedField) -> String {
        if let step = wildcardStep(field.rawToken) {
            return step == 1 ? "every month" : "every \(ordinal(step)) month"
        }
        let sorted = field.values.sorted()
        if sorted.count == 1 {
            return formatValue(sorted[0], specIndex: 3, short: false)
        }
        if isContiguous(sorted) {
            let start = formatValue(sorted.first!, specIndex: 3, short: false)
            let end = formatValue(sorted.last!, specIndex: 3, short: false)
            return "every month from \(start) through \(end)"
        }
        return joinEnglish(sorted.map { formatValue($0, specIndex: 3, short: false) })
    }

    private static func describeDayOfWeekClause(_ field: ParsedField) -> String {
        if let step = wildcardStep(field.rawToken) {
            return step == 1 ? "every day-of-week" : "every \(ordinal(step)) day-of-week"
        }
        let sorted = field.values.sorted()
        if sorted.count == 1 {
            return formatValue(sorted[0], specIndex: 4, short: false)
        }
        if isContiguous(sorted) {
            let start = formatValue(sorted.first!, specIndex: 4, short: false)
            let end = formatValue(sorted.last!, specIndex: 4, short: false)
            return "every day-of-week from \(start) through \(end)"
        }
        return joinEnglish(sorted.map { formatValue($0, specIndex: 4, short: false) })
    }

    private static func wildcardStep(_ token: String) -> Int? {
        guard token.hasPrefix("*/") else { return nil }
        return Int(token.dropFirst(2))
    }

    private static func isContiguous(_ sorted: [Int]) -> Bool {
        guard sorted.count >= 2 else { return false }
        for i in 1..<sorted.count where sorted[i] != sorted[i - 1] + 1 {
            return false
        }
        return true
    }

    private static func formatValue(_ value: Int, specIndex: Int, short: Bool) -> String {
        switch specIndex {
        case 3 where (1...12).contains(value):
            let name = monthNames[value - 1]
            return short ? String(name.prefix(3)) : name
        case 4 where (0...6).contains(value):
            let name = weekdayNames[value]
            return short ? String(name.prefix(3)) : name
        default:
            return String(value)
        }
    }

    private static func ordinal(_ n: Int) -> String {
        let mod100 = n % 100
        if (11...13).contains(mod100) { return "\(n)th" }
        switch n % 10 {
        case 1: return "\(n)st"
        case 2: return "\(n)nd"
        case 3: return "\(n)rd"
        default: return "\(n)th"
        }
    }

    private static func joinEnglish(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) and \(items[1])"
        default: return items.dropLast().joined(separator: ", ") + ", and " + items.last!
        }
    }

    // MARK: - Next Run Computation

    private static func computeNextRuns(
        minutes: Set<Int>,
        hours: Set<Int>,
        doms: Set<Int>,
        domWildcard: Bool,
        months: Set<Int>,
        dows: Set<Int>,
        dowWildcard: Bool,
        after now: Date,
        timeZone: TimeZone,
        count: Int
    ) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let sortedMinutes = minutes.sorted()
        let sortedHours = hours.sorted()
        let sortedMonths = months.sorted()

        guard !sortedMinutes.isEmpty, !sortedHours.isEmpty, !sortedMonths.isEmpty else {
            return []
        }

        // Start at the next whole minute strictly after `now`
        let truncatedSeconds = floor(now.timeIntervalSince1970 / 60.0) * 60.0
        var candidate = Date(timeIntervalSince1970: truncatedSeconds + 60.0)
        let maxYear = calendar.component(.year, from: now) + 10

        var results: [Date] = []
        var iterations = 0
        let maxIterations = 2_000

        while results.count < count && iterations < maxIterations {
            iterations += 1
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: candidate)
            guard let year = comps.year,
                  let month = comps.month,
                  let day = comps.day,
                  let hour = comps.hour,
                  let minute = comps.minute,
                  let swiftWeekday = comps.weekday,
                  year <= maxYear
            else {
                break
            }

            // 1. Month check
            if !months.contains(month) {
                if let nextMonth = sortedMonths.first(where: { $0 > month }),
                   let jumped = calendar.date(from: DateComponents(year: year, month: nextMonth, day: 1, hour: 0, minute: 0))
                {
                    candidate = jumped
                } else if let jumped = calendar.date(from: DateComponents(year: year + 1, month: sortedMonths[0], day: 1, hour: 0, minute: 0)) {
                    candidate = jumped
                } else {
                    break
                }
                continue
            }

            // 2. Day check (Vixie OR semantics when both dom and dow are restricted)
            let cronDow = swiftWeekday - 1 // Calendar weekday: 1 = Sunday -> 0 = Sunday
            let dayMatches: Bool
            if domWildcard && dowWildcard {
                dayMatches = true
            } else if domWildcard {
                dayMatches = dows.contains(cronDow)
            } else if dowWildcard {
                dayMatches = doms.contains(day)
            } else {
                dayMatches = doms.contains(day) || dows.contains(cronDow)
            }

            if !dayMatches {
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: candidate)) else {
                    break
                }
                candidate = nextDay
                continue
            }

            // 3. Hour check
            if !hours.contains(hour) {
                if let nextHour = sortedHours.first(where: { $0 > hour }),
                   let jumped = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: nextHour, minute: 0))
                {
                    candidate = jumped
                } else if let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: candidate)) {
                    candidate = nextDay
                } else {
                    break
                }
                continue
            }

            // 4. Minute check
            if !minutes.contains(minute) {
                if let nextMinute = sortedMinutes.first(where: { $0 > minute }),
                   let jumped = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: nextMinute))
                {
                    candidate = jumped
                } else if let nextHour = calendar.date(byAdding: .hour, value: 1, to: candidate) {
                    let hComps = calendar.dateComponents([.year, .month, .day, .hour], from: nextHour)
                    candidate = calendar.date(from: DateComponents(year: hComps.year, month: hComps.month, day: hComps.day, hour: hComps.hour, minute: 0)) ?? nextHour
                } else {
                    break
                }
                continue
            }

            // All fields match
            results.append(candidate)
            candidate = candidate.addingTimeInterval(60.0)
        }

        return results
    }
}
