import Foundation

nonisolated struct EpochConverter {
    private enum EpochUnit: String {
        case seconds = "s"
        case milliseconds = "ms"
        case microseconds = "µs"
        case nanoseconds = "ns"

        var divisor: Double {
            switch self {
            case .seconds: return 1.0
            case .milliseconds: return 1_000.0
            case .microseconds: return 1_000_000.0
            case .nanoseconds: return 1_000_000_000.0
            }
        }
    }

    private enum TargetFormat {
        case localAndUTC
        case local
        case utc
        case unixSeconds
        case unixMilliseconds
        case unixMicroseconds
        case unixNanoseconds
    }

    static func convert(
        _ input: String,
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) -> [UnitConversionResult] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let lower = trimmed.lowercased()

        // 1. Bare `epoch` or `unix` -> current Unix seconds & milliseconds
        if lower == "epoch" || lower == "unix" {
            return makeUnixResults(for: now, query: trimmed, inputLabel: "now", target: nil)
        }

        // 2. Explicit connector syntax (`<lhs> to|in|as|-> <target>`)
        if let (lhs, rhs) = splitConnector(trimmed),
           let target = parseTarget(rhs) {
            return convertExplicit(lhs: lhs, target: target, query: trimmed, now: now, timeZone: timeZone)
        }

        // 3. Bare Unix timestamp (10, 13, 16, or 19 digits, optionally signed)
        if let (date, rawValue, unit) = parseBareTimestamp(trimmed) {
            return makeDateResults(
                for: date,
                query: trimmed,
                inputValue: rawValue,
                inputLabel: "\(trimmed) (\(unit.rawValue))",
                inputUnitSymbol: unit.rawValue,
                target: .localAndUTC,
                now: now,
                timeZone: timeZone
            )
        }

        // 4. Bare ISO-style datetime (`YYYY-MM-DD`, `YYYY-MM-DD HH:mm(:ss)`, `YYYY-MM-DDTHH:mm:ss(.sss)(Z|±HH:MM)`)
        if let date = parseISODate(trimmed, defaultTimeZone: timeZone) {
            return makeUnixResults(for: date, query: trimmed, inputLabel: trimmed, target: nil)
        }

        return []
    }

    // MARK: - Explicit Conversion

    private static func convertExplicit(
        lhs: String,
        target: TargetFormat,
        query: String,
        now: Date,
        timeZone: TimeZone
    ) -> [UnitConversionResult] {
        let lhsLower = lhs.lowercased()

        // LHS = `now`
        if lhsLower == "now" {
            switch target {
            case .localAndUTC, .local, .utc:
                return makeDateResults(
                    for: now,
                    query: query,
                    inputValue: now.timeIntervalSince1970,
                    inputLabel: "now",
                    inputUnitSymbol: "now",
                    target: target,
                    now: now,
                    timeZone: timeZone
                )
            case .unixSeconds, .unixMilliseconds, .unixMicroseconds, .unixNanoseconds:
                return makeUnixResults(for: now, query: query, inputLabel: "now", target: target)
            }
        }

        // LHS = ISO-style datetime
        if let date = parseISODate(lhs, defaultTimeZone: timeZone) {
            switch target {
            case .localAndUTC, .local, .utc:
                return makeDateResults(
                    for: date,
                    query: query,
                    inputValue: date.timeIntervalSince1970,
                    inputLabel: lhs,
                    inputUnitSymbol: "date",
                    target: target,
                    now: now,
                    timeZone: timeZone
                )
            case .unixSeconds, .unixMilliseconds, .unixMicroseconds, .unixNanoseconds:
                return makeUnixResults(for: date, query: query, inputLabel: lhs, target: target)
            }
        }

        // LHS = numeric timestamp (allowed only when targeting a date format to avoid matching e.g. `5 to s`)
        switch target {
        case .localAndUTC, .local, .utc:
            if let (date, rawValue, unit) = parseExplicitTimestamp(lhs) {
                let label = lhs.contains(where: { $0.isLetter || $0 == "µ" || $0 == "μ" })
                    ? lhs
                    : "\(lhs) (\(unit.rawValue))"
                return makeDateResults(
                    for: date,
                    query: query,
                    inputValue: rawValue,
                    inputLabel: label,
                    inputUnitSymbol: unit.rawValue,
                    target: target,
                    now: now,
                    timeZone: timeZone
                )
            }
        case .unixSeconds, .unixMilliseconds, .unixMicroseconds, .unixNanoseconds:
            break
        }

        return []
    }

    // MARK: - Connector & Target Parsing

    private static func splitConnector(_ input: String) -> (String, String)? {
        if let range = input.range(of: "->") {
            let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !lhs.isEmpty && !rhs.isEmpty { return (lhs, rhs) }
        }

        for connector in ["to", "as", "in"] {
            let pattern = #"\s+"# + connector + #"\s+"#
            if let range = input.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !lhs.isEmpty && !rhs.isEmpty { return (lhs, rhs) }
            }
        }

        return nil
    }

    private static func parseTarget(_ raw: String) -> TargetFormat? {
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()

        switch normalized {
        case "date", "datetime", "time":
            return .localAndUTC
        case "local", "local time":
            return .local
        case "utc", "gmt", "iso", "iso8601", "iso 8601":
            return .utc
        case "unix", "epoch", "timestamp", "unix s", "epoch s", "s", "sec", "secs", "second", "seconds":
            return .unixSeconds
        case "ms", "unix ms", "epoch ms", "millisecond", "milliseconds":
            return .unixMilliseconds
        case "us", "µs", "μs", "unix us", "epoch us", "microsecond", "microseconds":
            return .unixMicroseconds
        case "ns", "unix ns", "epoch ns", "nanosecond", "nanoseconds":
            return .unixNanoseconds
        default:
            return nil
        }
    }

    // MARK: - Timestamp Parsing

    /// Matches bare 10, 13, 16, or 19-digit signed integers (s / ms / µs / ns).
    private static func parseBareTimestamp(_ raw: String) -> (Date, Double, EpochUnit)? {
        let unsigned: Substring
        if raw.hasPrefix("-") {
            unsigned = raw.dropFirst()
        } else {
            unsigned = raw[...]
        }

        guard !unsigned.isEmpty, unsigned.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            return nil
        }

        let unit: EpochUnit
        switch unsigned.count {
        case 10: unit = .seconds
        case 13: unit = .milliseconds
        case 16: unit = .microseconds
        case 19: unit = .nanoseconds
        default: return nil
        }

        guard let value = Double(raw), value.isFinite else { return nil }
        let seconds = value / unit.divisor
        guard isReasonableEpochSeconds(seconds) else { return nil }
        return (Date(timeIntervalSince1970: seconds), value, unit)
    }

    /// Parses an explicit timestamp LHS such as `0`, `-86400`, `946684800`, `1700000000.5`, or `1700000000000 ms`.
    static func parseExplicitTimestampDate(_ raw: String) -> Date? {
        parseExplicitTimestamp(raw)?.0
    }

    private static func parseExplicitTimestamp(_ raw: String) -> (Date, Double, EpochUnit)? {
        let chars = Array(raw)
        var i = 0
        if i < chars.count && (chars[i] == "+" || chars[i] == "-" || chars[i] == "−") {
            i += 1
        }

        var dotCount = 0
        var hasDigit = false
        while i < chars.count && ((chars[i].isASCII && chars[i].isNumber) || chars[i] == ".") {
            if chars[i] == "." {
                dotCount += 1
                if dotCount > 1 { return nil }
            } else {
                hasDigit = true
            }
            i += 1
        }
        guard hasDigit else { return nil }

        let numberRaw = String(chars[0..<i]).replacingOccurrences(of: "−", with: "-")
        guard let value = Double(numberRaw), value.isFinite else { return nil }

        let unitToken = String(chars[i...]).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let unit: EpochUnit
        if unitToken.isEmpty {
            let intDigits = numberRaw
                .trimmingCharacters(in: CharacterSet(charactersIn: "+-"))
                .split(separator: ".")
                .first?
                .count ?? 0
            switch intDigits {
            case ...11: unit = .seconds
            case 12...14: unit = .milliseconds
            case 15...17: unit = .microseconds
            default: unit = .nanoseconds
            }
        } else {
            switch unitToken {
            case "s", "sec", "secs", "second", "seconds": unit = .seconds
            case "ms", "millisecond", "milliseconds": unit = .milliseconds
            case "us", "µs", "μs", "microsecond", "microseconds": unit = .microseconds
            case "ns", "nanosecond", "nanoseconds": unit = .nanoseconds
            default: return nil
            }
        }

        let seconds = value / unit.divisor
        guard isReasonableEpochSeconds(seconds) else { return nil }
        return (Date(timeIntervalSince1970: seconds), value, unit)
    }

    private static func isReasonableEpochSeconds(_ seconds: Double) -> Bool {
        // Year 0001 to year 9999
        seconds.isFinite && seconds >= -62_135_596_800 && seconds <= 253_402_300_799
    }

    // MARK: - ISO-Style Datetime Parsing

    /// Parses strict ISO-style dates/datetimes:
    /// - `YYYY-MM-DD`
    /// - `YYYY-MM-DD HH:mm` / `YYYY-MM-DD HH:mm:ss(.fff)`
    /// - `YYYY-MM-DDTHH:mm(:ss)(.fff)(Z|±HH:MM|±HHMM)`
    /// - Optional trailing `Z`, `UTC`, `GMT`, or `±HH:MM` / `±HHMM`
    static func parseISODate(_ raw: String, defaultTimeZone: TimeZone) -> Date? {
        let pattern = #"^(\d{4})-(\d{2})-(\d{2})(?:[Tt ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d{1,9}))?)?)?(?:\s*(Z|z|UTC|utc|GMT|gmt|[+-]\d{2}:?\d{2}))?$"#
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

        let hour = group(4).flatMap(Int.init) ?? 0
        let minute = group(5).flatMap(Int.init) ?? 0
        let second = group(6).flatMap(Int.init) ?? 0

        guard (1...12).contains(month),
              (1...31).contains(day),
              (0...23).contains(hour),
              (0...59).contains(minute),
              (0...59).contains(second)
        else { return nil }

        let fractionalSeconds: Double
        if let frac = group(7), let fracInt = Double("0.\(frac)") {
            fractionalSeconds = fracInt
        } else {
            fractionalSeconds = 0.0
        }

        let resolvedTimeZone: TimeZone
        if let tzRaw = group(8) {
            guard let tz = parseTimeZoneToken(tzRaw) else { return nil }
            resolvedTimeZone = tz
        } else {
            resolvedTimeZone = defaultTimeZone
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = resolvedTimeZone

        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = resolvedTimeZone
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second

        guard let baseDate = calendar.date(from: components) else { return nil }

        // Reject invalid calendar dates like 2026-02-30 that Calendar silently rolls over
        let check = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: baseDate)
        guard check.year == year,
              check.month == month,
              check.day == day,
              check.hour == hour,
              check.minute == minute,
              check.second == second
        else { return nil }

        return baseDate.addingTimeInterval(fractionalSeconds)
    }

    private static func parseTimeZoneToken(_ token: String) -> TimeZone? {
        let upper = token.uppercased()
        if upper == "Z" || upper == "UTC" || upper == "GMT" {
            return TimeZone(secondsFromGMT: 0)
        }

        let cleaned = upper.replacingOccurrences(of: ":", with: "")
        guard cleaned.count == 5,
              let signChar = cleaned.first,
              signChar == "+" || signChar == "-",
              let hours = Int(cleaned.dropFirst().prefix(2)),
              let minutes = Int(cleaned.suffix(2)),
              (0...18).contains(hours),
              (0...59).contains(minutes)
        else { return nil }

        let sign = signChar == "+" ? 1 : -1
        return TimeZone(secondsFromGMT: sign * (hours * 3600 + minutes * 60))
    }

    // MARK: - Result Builders & Formatting

    private static func makeDateResults(
        for date: Date,
        query: String,
        inputValue: Double,
        inputLabel: String,
        inputUnitSymbol: String,
        target: TargetFormat,
        now: Date,
        timeZone: TimeZone
    ) -> [UnitConversionResult] {
        let relative = formatRelativeTime(from: date, relativeTo: now)
        let showLocal = target == .localAndUTC || target == .local
        let showUTC = target == .localAndUTC || target == .utc

        var results: [UnitConversionResult] = []
        if showLocal {
            let formatted = formatDate(date, timeZone: timeZone, isUTC: false)
            results.append(
                UnitConversionResult(
                    query: query,
                    inputValue: inputValue,
                    inputUnitSymbol: inputUnitSymbol,
                    outputValue: date.timeIntervalSince1970,
                    outputUnitSymbol: "local",
                    formattedInput: inputLabel,
                    formattedOutput: formatted,
                    subtitle: "= \(inputLabel) · Local · \(relative)"
                )
            )
        }
        if showUTC {
            let formatted = formatDate(date, timeZone: TimeZone(secondsFromGMT: 0)!, isUTC: true)
            results.append(
                UnitConversionResult(
                    query: query,
                    inputValue: inputValue,
                    inputUnitSymbol: inputUnitSymbol,
                    outputValue: date.timeIntervalSince1970,
                    outputUnitSymbol: "utc",
                    formattedInput: inputLabel,
                    formattedOutput: formatted,
                    subtitle: "= \(inputLabel) · UTC · \(relative)"
                )
            )
        }
        return results
    }

    private static func makeUnixResults(
        for date: Date,
        query: String,
        inputLabel: String,
        target: TargetFormat?
    ) -> [UnitConversionResult] {
        let epochSeconds = date.timeIntervalSince1970

        func makeRow(unit: EpochUnit, label: String) -> UnitConversionResult {
            let scaled = epochSeconds * unit.divisor
            let intValue = Int64(scaled.rounded())
            return UnitConversionResult(
                query: query,
                inputValue: epochSeconds,
                inputUnitSymbol: "date",
                outputValue: Double(intValue),
                outputUnitSymbol: unit.rawValue,
                formattedInput: inputLabel,
                formattedOutput: String(intValue),
                subtitle: "= \(inputLabel) · \(label)"
            )
        }

        switch target {
        case nil:
            let secInt = Int64(floor(epochSeconds))
            let secRow = UnitConversionResult(
                query: query,
                inputValue: epochSeconds,
                inputUnitSymbol: "date",
                outputValue: Double(secInt),
                outputUnitSymbol: "s",
                formattedInput: inputLabel,
                formattedOutput: String(secInt),
                subtitle: "= \(inputLabel) · Unix seconds"
            )
            let msRow = makeRow(unit: .milliseconds, label: "Unix milliseconds")
            return [secRow, msRow]
        case .unixSeconds:
            let secInt = Int64(floor(epochSeconds))
            return [
                UnitConversionResult(
                    query: query,
                    inputValue: epochSeconds,
                    inputUnitSymbol: "date",
                    outputValue: Double(secInt),
                    outputUnitSymbol: "s",
                    formattedInput: inputLabel,
                    formattedOutput: String(secInt),
                    subtitle: "= \(inputLabel) · Unix seconds"
                )
            ]
        case .unixMilliseconds:
            return [makeRow(unit: .milliseconds, label: "Unix milliseconds")]
        case .unixMicroseconds:
            return [makeRow(unit: .microseconds, label: "Unix microseconds")]
        case .unixNanoseconds:
            return [makeRow(unit: .nanoseconds, label: "Unix nanoseconds")]
        case .localAndUTC, .local, .utc:
            return []
        }
    }

    private static func formatDate(_ date: Date, timeZone: TimeZone, isUTC: Bool) -> String {
        let totalMillis = Int64((date.timeIntervalSince1970 * 1_000.0).rounded())
        let hasMillis = (totalMillis % 1_000) != 0

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone

        if isUTC {
            formatter.dateFormat = hasMillis ? "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'" : "yyyy-MM-dd'T'HH:mm:ss'Z'"
        } else {
            formatter.dateFormat = hasMillis ? "yyyy-MM-dd HH:mm:ss.SSS zzz" : "yyyy-MM-dd HH:mm:ss zzz"
        }

        return formatter.string(from: date)
    }

    static func formatRelativeTime(from date: Date, relativeTo now: Date) -> String {
        let delta = date.timeIntervalSince(now)
        let absSeconds = abs(delta)

        if absSeconds < 5 {
            return "just now"
        }

        let amount: String
        if absSeconds < 60 {
            amount = "\(Int(absSeconds.rounded()))s"
        } else if absSeconds < 3_600 {
            amount = "\(Int((absSeconds / 60).rounded())) min"
        } else if absSeconds < 86_400 {
            amount = "\(Int((absSeconds / 3_600).rounded()))h"
        } else if absSeconds < 86_400 * 30 {
            amount = "\(Int((absSeconds / 86_400).rounded()))d"
        } else if absSeconds < 86_400 * 365 {
            amount = "\(Int((absSeconds / (86_400 * 30)).rounded())) mo"
        } else {
            let years = Int((absSeconds / (86_400 * 365)).rounded())
            amount = years == 1 ? "1 yr" : "\(years) yr"
        }

        return delta < 0 ? "\(amount) ago" : "in \(amount)"
    }
}
