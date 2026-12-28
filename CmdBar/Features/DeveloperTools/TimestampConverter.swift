import Foundation

nonisolated struct TimestampFormatItem: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let value: String
}

nonisolated enum TimestampConverter {
    static let title = "Timestamp Converter"
    static let subtitle = "Convert Unix timestamps, ISO 8601, and RFC 2822 dates"
    static let symbolName = "clock"
    static let searchPlaceholder = "Timestamp or date (empty for now)…"
    static let keywords = [
        "timestamp", "epoch", "unix", "date", "time",
        "iso", "iso8601", "rfc2822", "utc", "convert", "converter",
    ]

    /// Parses a user-entered timestamp or date string, returning `nil` for unrecognized input.
    /// Empty strings and `"now"` are handled separately by `convert(_:now:timeZone:)`.
    static func parse(_ input: String, timeZone: TimeZone = .current) -> Date? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let date = EpochConverter.parseExplicitTimestampDate(trimmed) {
            return date
        }
        if let date = EpochConverter.parseISODate(trimmed, defaultTimeZone: timeZone) {
            return date
        }
        if let date = parseRFC2822(trimmed) {
            return date
        }
        return nil
    }

    /// Converts an input string into all display rows.
    /// Empty input or `"now"` converts `now` (and omits the Relative row).
    static func convert(
        _ input: String,
        now: Date = Date(),
        timeZone: TimeZone = .current
    ) -> [TimestampFormatItem] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let isNow = trimmed.isEmpty || trimmed.lowercased() == "now"

        let date: Date
        if isNow {
            date = now
        } else if let parsed = parse(trimmed, timeZone: timeZone) {
            date = parsed
        } else {
            return []
        }

        let utc = TimeZone(secondsFromGMT: 0)!
        let epochSeconds = date.timeIntervalSince1970
        let totalMillis = Int64((epochSeconds * 1_000.0).rounded())
        let hasMillis = (totalMillis % 1_000) != 0

        var items: [TimestampFormatItem] = [
            TimestampFormatItem(
                id: "ts-local",
                label: "Local",
                value: formatLocal(date, timeZone: timeZone, includeMillis: hasMillis)
            ),
            TimestampFormatItem(
                id: "ts-iso-utc",
                label: "ISO 8601 (UTC)",
                value: formatISOUTC(date, timeZone: utc, includeMillis: hasMillis)
            ),
            TimestampFormatItem(
                id: "ts-iso-local",
                label: "ISO 8601 (Local)",
                value: formatISOLocal(date, timeZone: timeZone, includeMillis: hasMillis)
            ),
            TimestampFormatItem(
                id: "ts-unix-s",
                label: "Unix Seconds",
                value: String(Int64(floor(epochSeconds)))
            ),
            TimestampFormatItem(
                id: "ts-unix-ms",
                label: "Unix Milliseconds",
                value: String(totalMillis)
            ),
        ]

        let microsDouble = epochSeconds * 1_000_000.0
        if abs(microsDouble) < 9_000_000_000_000_000_000.0 {
            items.append(
                TimestampFormatItem(
                    id: "ts-unix-us",
                    label: "Unix Microseconds",
                    value: String(Int64(microsDouble.rounded()))
                )
            )
        }

        let nanosDouble = epochSeconds * 1_000_000_000.0
        if abs(nanosDouble) < 9_000_000_000_000_000_000.0 {
            items.append(
                TimestampFormatItem(
                    id: "ts-unix-ns",
                    label: "Unix Nanoseconds",
                    value: String(Int64(nanosDouble.rounded()))
                )
            )
        }

        items.append(
            TimestampFormatItem(
                id: "ts-rfc2822",
                label: "RFC 2822",
                value: formatRFC2822(date, timeZone: utc)
            )
        )

        if !isNow {
            items.append(
                TimestampFormatItem(
                    id: "ts-relative",
                    label: "Relative",
                    value: EpochConverter.formatRelativeTime(from: date, relativeTo: now)
                )
            )
        }

        return items
    }

    // MARK: - Formatting

    private static func formatLocal(_ date: Date, timeZone: TimeZone, includeMillis: Bool) -> String {
        let formatter = makeFormatter(timeZone: timeZone)
        formatter.dateFormat = includeMillis ? "yyyy-MM-dd HH:mm:ss.SSS zzz" : "yyyy-MM-dd HH:mm:ss zzz"
        return formatter.string(from: date)
    }

    private static func formatISOUTC(_ date: Date, timeZone: TimeZone, includeMillis: Bool) -> String {
        let formatter = makeFormatter(timeZone: timeZone)
        formatter.dateFormat = includeMillis ? "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'" : "yyyy-MM-dd'T'HH:mm:ss'Z'"
        return formatter.string(from: date)
    }

    private static func formatISOLocal(_ date: Date, timeZone: TimeZone, includeMillis: Bool) -> String {
        let formatter = makeFormatter(timeZone: timeZone)
        formatter.dateFormat = includeMillis ? "yyyy-MM-dd'T'HH:mm:ss.SSSXXX" : "yyyy-MM-dd'T'HH:mm:ssXXX"
        return formatter.string(from: date)
    }

    private static func formatRFC2822(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = makeFormatter(timeZone: timeZone)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter.string(from: date)
    }

    private static func parseRFC2822(_ raw: String) -> Date? {
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss Z",
            "EEE, d MMM yyyy HH:mm:ss Z",
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "EEE, d MMM yyyy HH:mm:ss zzz",
            "dd MMM yyyy HH:mm:ss Z",
            "dd MMM yyyy HH:mm:ss zzz",
        ]
        let formatter = makeFormatter(timeZone: TimeZone(secondsFromGMT: 0)!)
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }

    private static func makeFormatter(timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        return formatter
    }
}
