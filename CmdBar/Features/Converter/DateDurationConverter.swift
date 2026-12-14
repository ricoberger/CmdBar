import Foundation

nonisolated struct DateDurationConverter {
    private enum Direction {
        case until
        case since
    }

    private enum OutputUnit {
        case natural
        case days
        case weeks
        case months
        case hours
        case minutes
    }

    private struct ParsedTarget {
        let date: Date
        let hasExplicitTime: Bool
    }

    static func convert(
        _ input: String,
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) -> [UnitConversionResult] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let (direction, unit, rawTarget) = parsePrefix(trimmed),
              let parsed = parseTargetDate(rawTarget, direction: direction, now: now, timeZone: timeZone)
        else {
            return []
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let result = buildResult(
            query: trimmed,
            direction: direction,
            unit: unit,
            target: parsed,
            now: now,
            calendar: calendar
        )
        return [result]
    }

    // MARK: - Prefix Parsing

    private static func parsePrefix(_ input: String) -> (Direction, OutputUnit, String)? {
        let lower = input.lowercased()
        let patterns: [(String, Direction, OutputUnit)] = [
            ("how many days until ", .until, .days),
            ("how many weeks until ", .until, .weeks),
            ("how many months until ", .until, .months),
            ("how many hours until ", .until, .hours),
            ("how many minutes until ", .until, .minutes),
            ("how long until ", .until, .natural),
            ("countdown until ", .until, .natural),
            ("countdown to ", .until, .natural),
            ("time until ", .until, .natural),
            ("days until ", .until, .days),
            ("weeks until ", .until, .weeks),
            ("months until ", .until, .months),
            ("hours until ", .until, .hours),
            ("minutes until ", .until, .minutes),

            ("how many days since ", .since, .days),
            ("how many weeks since ", .since, .weeks),
            ("how many months since ", .since, .months),
            ("how many hours since ", .since, .hours),
            ("how many minutes since ", .since, .minutes),
            ("how long since ", .since, .natural),
            ("time since ", .since, .natural),
            ("days since ", .since, .days),
            ("weeks since ", .since, .weeks),
            ("months since ", .since, .months),
            ("hours since ", .since, .hours),
            ("minutes since ", .since, .minutes),
        ]

        for (prefix, direction, unit) in patterns {
            if lower.hasPrefix(prefix) {
                let target = String(input.dropFirst(prefix.count))
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "?")))
                guard !target.isEmpty else { return nil }
                return (direction, unit, target)
            }
        }

        return nil
    }

    // MARK: - Target Date Parsing

    private static func parseTargetDate(
        _ raw: String,
        direction: Direction,
        now: Date,
        timeZone: TimeZone
    ) -> ParsedTarget? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        // 1. Relative & holiday keywords
        if let keyword = parseKeywordDate(lower, direction: direction, now: now, calendar: calendar) {
            return keyword
        }

        // 2. Weekday (`friday`, `next monday`, `last tuesday`)
        if let weekday = parseWeekdayDate(lower, direction: direction, now: now, calendar: calendar) {
            return weekday
        }

        // 3. Time-of-day only (`17:00`, `5pm`, `5:30 pm`)
        if let (hour, minute) = parseTimeOfDay(trimmed) {
            let todayStart = calendar.startOfDay(for: now)
            var comps = calendar.dateComponents([.year, .month, .day], from: todayStart)
            comps.hour = hour
            comps.minute = minute
            comps.second = 0
            if let candidate = calendar.date(from: comps) {
                let resolved: Date
                if direction == .until {
                    resolved = candidate > now ? candidate : (calendar.date(byAdding: .day, value: 1, to: candidate) ?? candidate)
                } else {
                    resolved = candidate < now ? candidate : (calendar.date(byAdding: .day, value: -1, to: candidate) ?? candidate)
                }
                return ParsedTarget(date: resolved, hasExplicitTime: true)
            }
        }

        // 4. ISO date/datetime (`YYYY-MM-DD`, `YYYY-MM-DD HH:mm(:ss)`)
        if let iso = parseISODate(trimmed, calendar: calendar, timeZone: timeZone) {
            return iso
        }

        // 5. Dot-separated numeric DMY (`25.12.2026`, `25.12.`, `25.12`)
        if let dotted = parseDotDate(trimmed, direction: direction, now: now, calendar: calendar) {
            return dotted
        }

        // 6. Slash-separated numeric MDY with >12 fallback (`12/25/2026`, `12/25`, `25/12/2026`)
        if let slashed = parseSlashDate(trimmed, direction: direction, now: now, calendar: calendar) {
            return slashed
        }

        // 7. Month name dates (`Dec 25`, `December 25, 2026`, `25 Dec`, `25th December 2026`)
        if let named = parseMonthNameDate(trimmed, direction: direction, now: now, calendar: calendar) {
            return named
        }

        return nil
    }

    private static func parseKeywordDate(
        _ lower: String,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> ParsedTarget? {
        let todayStart = calendar.startOfDay(for: now)
        let nowYear = calendar.component(.year, from: now)

        switch lower {
        case "today":
            return ParsedTarget(date: todayStart, hasExplicitTime: false)
        case "tomorrow":
            guard let d = calendar.date(byAdding: .day, value: 1, to: todayStart) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        case "yesterday":
            guard let d = calendar.date(byAdding: .day, value: -1, to: todayStart) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        case "end of month", "eom":
            guard let range = calendar.range(of: .day, in: .month, for: now) else { return nil }
            var comps = calendar.dateComponents([.year, .month], from: now)
            comps.day = range.upperBound - 1
            comps.hour = 0
            comps.minute = 0
            comps.second = 0
            guard let d = calendar.date(from: comps) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        case "end of year", "eoy":
            guard let d = makeStrictDate(year: nowYear, month: 12, day: 31, calendar: calendar) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        case "new year", "new years", "new year's", "new years day", "new year's day":
            let d = resolveRollingAnnualDate(month: 1, day: 1, direction: direction, now: now, calendar: calendar)
            return d.map { ParsedTarget(date: $0, hasExplicitTime: false) }
        case "christmas", "christmas day", "xmas":
            let d = resolveRollingAnnualDate(month: 12, day: 25, direction: direction, now: now, calendar: calendar)
            return d.map { ParsedTarget(date: $0, hasExplicitTime: false) }
        case "halloween":
            let d = resolveRollingAnnualDate(month: 10, day: 31, direction: direction, now: now, calendar: calendar)
            return d.map { ParsedTarget(date: $0, hasExplicitTime: false) }
        case "valentines", "valentine's", "valentines day", "valentine's day":
            let d = resolveRollingAnnualDate(month: 2, day: 14, direction: direction, now: now, calendar: calendar)
            return d.map { ParsedTarget(date: $0, hasExplicitTime: false) }
        default:
            return nil
        }
    }

    private static func parseWeekdayDate(
        _ lower: String,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> ParsedTarget? {
        var working = lower
        var forcedDirection = direction

        if working.hasPrefix("next ") {
            forcedDirection = .until
            working = String(working.dropFirst(5)).trimmingCharacters(in: .whitespaces)
        } else if working.hasPrefix("last ") {
            forcedDirection = .since
            working = String(working.dropFirst(5)).trimmingCharacters(in: .whitespaces)
        }

        let weekdays: [String: Int] = [
            "sunday": 1, "sun": 1,
            "monday": 2, "mon": 2,
            "tuesday": 3, "tue": 3, "tues": 3,
            "wednesday": 4, "wed": 4,
            "thursday": 5, "thu": 5, "thur": 5, "thurs": 5,
            "friday": 6, "fri": 6,
            "saturday": 7, "sat": 7,
        ]

        guard let targetWeekday = weekdays[working] else { return nil }
        let todayStart = calendar.startOfDay(for: now)
        let currentWeekday = calendar.component(.weekday, from: todayStart)

        let offset: Int
        if forcedDirection == .until {
            let diff = (targetWeekday - currentWeekday + 7) % 7
            offset = diff == 0 ? 7 : diff
        } else {
            let diff = (currentWeekday - targetWeekday + 7) % 7
            offset = -(diff == 0 ? 7 : diff)
        }

        guard let date = calendar.date(byAdding: .day, value: offset, to: todayStart) else { return nil }
        return ParsedTarget(date: date, hasExplicitTime: false)
    }

    private static func parseISODate(
        _ raw: String,
        calendar: Calendar,
        timeZone: TimeZone
    ) -> ParsedTarget? {
        let pattern = #"^(\d{4})-(\d{2})-(\d{2})(?:[Tt ](\d{2}):(\d{2})(?::(\d{2}))?)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw))
        else {
            return nil
        }

        func group(_ idx: Int) -> String? {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: raw) else { return nil }
            return String(raw[range])
        }

        guard let year = group(1).flatMap(Int.init),
              let month = group(2).flatMap(Int.init),
              let day = group(3).flatMap(Int.init)
        else { return nil }

        let hasTime = group(4) != nil
        let hour = group(4).flatMap(Int.init) ?? 0
        let minute = group(5).flatMap(Int.init) ?? 0
        let second = group(6).flatMap(Int.init) ?? 0

        guard let date = makeStrictDate(
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: second,
            calendar: calendar
        ) else { return nil }

        return ParsedTarget(date: date, hasExplicitTime: hasTime)
    }

    /// Dot-separated European DMY: `25.12.2026`, `25.12.`, `25.12`
    private static func parseDotDate(
        _ raw: String,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> ParsedTarget? {
        let pattern = #"^(\d{1,2})\.(\d{1,2})(?:\.(\d{4})|\.)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw))
        else {
            return nil
        }

        func group(_ idx: Int) -> String? {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: raw) else { return nil }
            return String(raw[range])
        }

        guard let day = group(1).flatMap(Int.init),
              let month = group(2).flatMap(Int.init)
        else { return nil }

        if let year = group(3).flatMap(Int.init) {
            guard let d = makeStrictDate(year: year, month: month, day: day, calendar: calendar) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        }

        guard let d = resolveRollingAnnualDate(month: month, day: day, direction: direction, now: now, calendar: calendar) else {
            return nil
        }
        return ParsedTarget(date: d, hasExplicitTime: false)
    }

    /// Slash-separated numeric: MDY by default (`12/25/2026`, `12/25`), falling back to DMY if first > 12 (`25/12/2026`).
    private static func parseSlashDate(
        _ raw: String,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> ParsedTarget? {
        let pattern = #"^(\d{1,2})/(\d{1,2})(?:/(\d{4}))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw))
        else {
            return nil
        }

        func group(_ idx: Int) -> String? {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: raw) else { return nil }
            return String(raw[range])
        }

        guard let first = group(1).flatMap(Int.init),
              let second = group(2).flatMap(Int.init)
        else { return nil }

        let month: Int
        let day: Int
        if first > 12 && second <= 12 {
            day = first
            month = second
        } else {
            month = first
            day = second
        }

        if let year = group(3).flatMap(Int.init) {
            guard let d = makeStrictDate(year: year, month: month, day: day, calendar: calendar) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        }

        guard let d = resolveRollingAnnualDate(month: month, day: day, direction: direction, now: now, calendar: calendar) else {
            return nil
        }
        return ParsedTarget(date: d, hasExplicitTime: false)
    }

    /// Month name dates: `Dec 25`, `December 25, 2026`, `25 Dec`, `25th December 2026`.
    private static func parseMonthNameDate(
        _ raw: String,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> ParsedTarget? {
        let tokens = raw
            .replacingOccurrences(of: ",", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        guard tokens.count == 2 || tokens.count == 3 else { return nil }

        let monthMap: [String: Int] = [
            "jan": 1, "january": 1,
            "feb": 2, "february": 2,
            "mar": 3, "march": 3,
            "apr": 4, "april": 4,
            "may": 5,
            "jun": 6, "june": 6,
            "jul": 7, "july": 7,
            "aug": 8, "august": 8,
            "sep": 9, "sept": 9, "september": 9,
            "oct": 10, "october": 10,
            "nov": 11, "november": 11,
            "dec": 12, "december": 12,
        ]

        func parseDayToken(_ token: String) -> Int? {
            let lower = token.lowercased()
            let stripped: String
            for suffix in ["st", "nd", "rd", "th"] {
                if lower.hasSuffix(suffix) {
                    let candidate = String(lower.dropLast(suffix.count))
                    if candidate.allSatisfy(\.isNumber), !candidate.isEmpty {
                        return Int(candidate)
                    }
                }
            }
            stripped = lower
            guard !stripped.isEmpty, stripped.allSatisfy(\.isNumber) else { return nil }
            return Int(stripped)
        }

        let month: Int
        let day: Int
        let year: Int?

        if let m = monthMap[tokens[0].lowercased()], let d = parseDayToken(tokens[1]) {
            month = m
            day = d
            if tokens.count == 3 {
                guard tokens[2].count == 4, let y = Int(tokens[2]) else { return nil }
                year = y
            } else {
                year = nil
            }
        } else if let d = parseDayToken(tokens[0]), let m = monthMap[tokens[1].lowercased()] {
            month = m
            day = d
            if tokens.count == 3 {
                guard tokens[2].count == 4, let y = Int(tokens[2]) else { return nil }
                year = y
            } else {
                year = nil
            }
        } else {
            return nil
        }

        if let year {
            guard let d = makeStrictDate(year: year, month: month, day: day, calendar: calendar) else { return nil }
            return ParsedTarget(date: d, hasExplicitTime: false)
        }

        guard let d = resolveRollingAnnualDate(month: month, day: day, direction: direction, now: now, calendar: calendar) else {
            return nil
        }
        return ParsedTarget(date: d, hasExplicitTime: false)
    }

    private static func parseTimeOfDay(_ raw: String) -> (Int, Int)? {
        let pattern = #"^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw))
        else {
            return nil
        }

        func group(_ idx: Int) -> String? {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: raw) else { return nil }
            return String(raw[range])
        }

        guard let hourRaw = group(1).flatMap(Int.init) else { return nil }
        let minuteStr = group(2)
        let meridiem = group(3)?.lowercased()
        guard minuteStr != nil || meridiem != nil else { return nil }
        let minute = minuteStr.flatMap(Int.init) ?? 0
        guard (0...59).contains(minute) else { return nil }

        if let meridiem {
            guard (1...12).contains(hourRaw) else { return nil }
            let hour24 = meridiem == "am" ? (hourRaw == 12 ? 0 : hourRaw) : (hourRaw == 12 ? 12 : hourRaw + 12)
            return (hour24, minute)
        } else {
            guard (0...23).contains(hourRaw) else { return nil }
            return (hourRaw, minute)
        }
    }

    private static func resolveRollingAnnualDate(
        month: Int,
        day: Int,
        direction: Direction,
        now: Date,
        calendar: Calendar
    ) -> Date? {
        let todayStart = calendar.startOfDay(for: now)
        let currentYear = calendar.component(.year, from: todayStart)

        if direction == .until {
            for offset in 0...4 {
                if let candidate = makeStrictDate(year: currentYear + offset, month: month, day: day, calendar: calendar),
                   candidate > todayStart {
                    return candidate
                }
            }
        } else {
            for offset in 0...4 {
                if let candidate = makeStrictDate(year: currentYear - offset, month: month, day: day, calendar: calendar),
                   candidate < todayStart {
                    return candidate
                }
            }
        }
        return nil
    }

    private static func makeStrictDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 0,
        minute: Int = 0,
        second: Int = 0,
        calendar: Calendar
    ) -> Date? {
        guard (1...12).contains(month),
              (1...31).contains(day),
              (0...23).contains(hour),
              (0...59).contains(minute),
              (0...59).contains(second)
        else { return nil }

        var comps = DateComponents()
        comps.calendar = calendar
        comps.timeZone = calendar.timeZone
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = second

        guard let date = calendar.date(from: comps) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        guard check.year == year,
              check.month == month,
              check.day == day,
              check.hour == hour,
              check.minute == minute,
              check.second == second
        else { return nil }

        return date
    }

    // MARK: - Result Formatting

    private static func buildResult(
        query: String,
        direction: Direction,
        unit: OutputUnit,
        target: ParsedTarget,
        now: Date,
        calendar: Calendar
    ) -> UnitConversionResult {
        // For date-only targets with day/week/month/natural units, compare day boundaries so
        // `days until tomorrow` is always `1 day` regardless of time of day.
        let useDayBoundary = !target.hasExplicitTime && (unit == .natural || unit == .days || unit == .weeks || unit == .months)
        let reference = useDayBoundary ? calendar.startOfDay(for: now) : now
        let delta = target.date.timeIntervalSince(reference)
        let isPast = delta < 0
        let (earlier, later) = isPast ? (target.date, reference) : (reference, target.date)

        let rawOutput: String
        switch unit {
        case .natural:
            rawOutput = formatNaturalDuration(
                from: earlier,
                to: later,
                hasExplicitTime: target.hasExplicitTime,
                calendar: calendar
            )
        case .days:
            let days = calendar.dateComponents([.day], from: earlier, to: later).day ?? Int((abs(delta) / 86_400).rounded())
            rawOutput = plural(days, "day", "days")
        case .weeks:
            let days = calendar.dateComponents([.day], from: earlier, to: later).day ?? Int((abs(delta) / 86_400).rounded())
            let weeks = days / 7
            let remDays = days % 7
            if remDays == 0 {
                rawOutput = plural(weeks, "week", "weeks")
            } else {
                rawOutput = "\(plural(weeks, "week", "weeks")), \(plural(remDays, "day", "days"))"
            }
        case .months:
            let comps = calendar.dateComponents([.month, .day], from: earlier, to: later)
            let months = comps.month ?? 0
            let remDays = comps.day ?? 0
            if remDays == 0 || months == 0 {
                rawOutput = months > 0 ? plural(months, "month", "months") : plural(remDays, "day", "days")
            } else {
                rawOutput = "\(plural(months, "month", "months")), \(plural(remDays, "day", "days"))"
            }
        case .hours:
            let exactDelta = abs(target.date.timeIntervalSince(now))
            let hours = Int((exactDelta / 3_600).rounded())
            rawOutput = plural(hours, "hour", "hours")
        case .minutes:
            let exactDelta = abs(target.date.timeIntervalSince(now))
            let minutes = Int((exactDelta / 60).rounded())
            rawOutput = plural(minutes, "minute", "minutes")
        }

        let formattedOutput: String
        if abs(delta) < 1 {
            formattedOutput = target.hasExplicitTime ? "now" : "today"
        } else if direction == .until && isPast {
            formattedOutput = "\(rawOutput) ago"
        } else if direction == .since && !isPast {
            formattedOutput = "in \(rawOutput)"
        } else {
            formattedOutput = rawOutput
        }

        let targetLabel = formatTargetDate(target.date, includeTime: target.hasExplicitTime, timeZone: calendar.timeZone)
        let dirWord = isPast ? "since" : "until"
        let totalDays = calendar.dateComponents([.day], from: earlier, to: later).day ?? 0

        let subtitle: String
        if totalDays >= 7 && unit == .natural {
            let weeks = totalDays / 7
            let rem = totalDays % 7
            let weekPart = rem == 0 ? "\(weeks)w" : "\(weeks)w \(rem)d"
            subtitle = "= \(dirWord) \(targetLabel) · \(plural(totalDays, "day", "days")) · \(weekPart)"
        } else if totalDays > 0 && unit != .days && !target.hasExplicitTime {
            subtitle = "= \(dirWord) \(targetLabel) · \(plural(totalDays, "day", "days"))"
        } else {
            subtitle = "= \(dirWord) \(targetLabel)"
        }

        return UnitConversionResult(
            query: query,
            inputValue: now.timeIntervalSince1970,
            inputUnitSymbol: "now",
            outputValue: target.date.timeIntervalSince1970,
            outputUnitSymbol: "duration",
            formattedInput: targetLabel,
            formattedOutput: formattedOutput,
            subtitle: subtitle
        )
    }

    private static func formatNaturalDuration(
        from earlier: Date,
        to later: Date,
        hasExplicitTime: Bool,
        calendar: Calendar
    ) -> String {
        let absSeconds = later.timeIntervalSince(earlier)
        if absSeconds < 1 {
            return hasExplicitTime ? "now" : "today"
        }
        if hasExplicitTime && absSeconds < 60 {
            return "less than a minute"
        }

        if hasExplicitTime && absSeconds < 48 * 3_600 {
            let comps = calendar.dateComponents([.day, .hour, .minute], from: earlier, to: later)
            var parts: [String] = []
            if let d = comps.day, d > 0 { parts.append(plural(d, "day", "days")) }
            if let h = comps.hour, h > 0 { parts.append(plural(h, "hour", "hours")) }
            if let m = comps.minute, m > 0, parts.count < 2 { parts.append(plural(m, "minute", "minutes")) }
            return parts.isEmpty ? "less than a minute" : parts.joined(separator: ", ")
        }

        let comps = calendar.dateComponents([.year, .month, .day], from: earlier, to: later)
        var parts: [String] = []
        if let y = comps.year, y > 0 { parts.append(plural(y, "year", "years")) }
        if let m = comps.month, m > 0 { parts.append(plural(m, "month", "months")) }
        if let d = comps.day, d > 0 { parts.append(plural(d, "day", "days")) }
        return parts.isEmpty ? "today" : parts.joined(separator: ", ")
    }

    private static func formatTargetDate(_ date: Date, includeTime: Bool, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = includeTime ? "EEE, MMM d, yyyy HH:mm" : "EEE, MMM d, yyyy"
        return formatter.string(from: date)
    }

    private static func plural(_ count: Int, _ singular: String, _ plural: String) -> String {
        "\(count) \(count == 1 ? singular : plural)"
    }
}
