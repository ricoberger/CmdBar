import Foundation

nonisolated struct TimeZoneConverter {
    struct ResolvedZone: Equatable, Sendable {
        let displayName: String
        let timeZone: TimeZone
    }

    static func convert(
        _ input: String,
        now: Date = Date(),
        localTimeZone: TimeZone = .current
    ) -> [UnitConversionResult] {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // 1. World clock queries: `time in <place>`, `current time in <place>`, `now in <place>`
        if let place = extractWorldClockPlace(trimmed) {
            let zones = resolveZones(place)
            guard !zones.isEmpty else { return [] }
            return zones.map { zone in
                makeWorldClockResult(
                    query: trimmed,
                    zone: zone,
                    date: now,
                    localTimeZone: localTimeZone
                )
            }
        }

        // 2. Timezone conversion queries:
        //    - `<time> <from> to|in|as|-> <to>` (e.g. `3pm nyc in berlin`, `15:00 est to cet`)
        //    - `<time> to|in|as|-> <to>` (source defaults to localTimeZone, e.g. `15:00 in tokyo`, `3pm to nyc`)
        if let results = convertTimeBetweenZones(trimmed, now: now, localTimeZone: localTimeZone),
           !results.isEmpty {
            return results
        }

        return []
    }

    // MARK: - World Clock Query Parsing

    private static func extractWorldClockPlace(_ input: String) -> String? {
        let lower = input.lowercased()
        let prefixes = [
            "what time is it in ",
            "what's the time in ",
            "whats the time in ",
            "current time in ",
            "local time in ",
            "time in ",
            "now in ",
        ]

        for prefix in prefixes {
            if lower.hasPrefix(prefix) {
                let rawPlace = String(input.dropFirst(prefix.count))
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "?")))
                return rawPlace.isEmpty ? nil : rawPlace
            }
        }

        return nil
    }

    // MARK: - Timezone Conversion Parsing

    private static func convertTimeBetweenZones(
        _ input: String,
        now: Date,
        localTimeZone: TimeZone
    ) -> [UnitConversionResult]? {
        for (lhs, rhs) in splitCandidates(for: input) {
            let targetZones = resolveZones(rhs)
            guard !targetZones.isEmpty else { continue }

            // Case A: `lhs` is just a time of day -> source is localTimeZone
            if let (hour, minute) = parseTimeOfDay(lhs) {
                guard let sourceDate = dateForTimeOfDay(
                    hour: hour,
                    minute: minute,
                    in: localTimeZone,
                    referenceNow: now
                ) else { continue }

                let sourceAbbrev = shortAbbreviation(for: localTimeZone, at: sourceDate)
                let sourceLabel = String(format: "%02d:%02d %@", hour, minute, sourceAbbrev)

                return targetZones.map { target in
                    makeConversionResult(
                        query: input,
                        sourceLabel: sourceLabel,
                        sourceDate: sourceDate,
                        target: target
                    )
                }
            }

            // Case B: `lhs` is `<time> <sourcePlace>` (e.g. `3pm nyc`, `3:30 pm est`, `15:00 utc`)
            if let (hour, minute, sourcePlace) = parseTimeAndPlace(lhs),
               let sourceZone = resolveZones(sourcePlace).first {
                guard let sourceDate = dateForTimeOfDay(
                    hour: hour,
                    minute: minute,
                    in: sourceZone.timeZone,
                    referenceNow: now
                ) else { continue }

                let sourceAbbrev = shortAbbreviation(for: sourceZone.timeZone, at: sourceDate)
                let sourceLabel = String(format: "%02d:%02d %@", hour, minute, sourceAbbrev)

                return targetZones.map { target in
                    makeConversionResult(
                        query: input,
                        sourceLabel: sourceLabel,
                        sourceDate: sourceDate,
                        target: target
                    )
                }
            }
        }

        return nil
    }

    private static func splitCandidates(for input: String) -> [(String, String)] {
        var candidates: [(String, String)] = []

        var searchStart = input.startIndex
        while let range = input.range(of: "->", range: searchStart..<input.endIndex) {
            let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !lhs.isEmpty && !rhs.isEmpty {
                candidates.append((lhs, rhs))
            }
            searchStart = range.upperBound
        }

        for connector in ["to", "as", "in"] {
            let pattern = #"\s+"# + connector + #"\s+"#
            var start = input.startIndex
            while let range = input.range(
                of: pattern,
                options: [.regularExpression, .caseInsensitive],
                range: start..<input.endIndex
            ) {
                let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !lhs.isEmpty && !rhs.isEmpty {
                    candidates.append((lhs, rhs))
                }
                start = input.index(after: range.lowerBound)
            }
        }

        return candidates
    }

    /// Parses strict time-of-day strings:
    /// - 24h: `09:30`, `9:30`, `15:00`, `23:59`
    /// - 12h: `3pm`, `3 pm`, `3:30pm`, `3:30 pm`, `12am`, `12pm`
    private static func parseTimeOfDay(_ raw: String) -> (Int, Int)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed))
        else {
            return nil
        }

        func group(_ idx: Int) -> String? {
            let r = match.range(at: idx)
            guard r.location != NSNotFound, let range = Range(r, in: trimmed) else { return nil }
            return String(trimmed[range])
        }

        guard let hourRaw = group(1).flatMap(Int.init) else { return nil }
        let minuteStr = group(2)
        let meridiem = group(3)?.lowercased()

        // Require either `:mm` or `am`/`pm` so bare numbers like `3` don't match as times.
        guard minuteStr != nil || meridiem != nil else { return nil }
        let minute = minuteStr.flatMap(Int.init) ?? 0
        guard (0...59).contains(minute) else { return nil }

        if let meridiem {
            guard (1...12).contains(hourRaw) else { return nil }
            let hour24: Int
            if meridiem == "am" {
                hour24 = (hourRaw == 12) ? 0 : hourRaw
            } else {
                hour24 = (hourRaw == 12) ? 12 : hourRaw + 12
            }
            return (hour24, minute)
        } else {
            guard (0...23).contains(hourRaw) else { return nil }
            return (hourRaw, minute)
        }
    }

    /// Parses `<time> <place>` such as `3pm nyc`, `3:30 pm est`, `15:00 utc`.
    private static func parseTimeAndPlace(_ raw: String) -> (Int, Int, String)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(\d{1,2}(?::\d{2})?\s*(?:am|pm)|\d{1,2}:\d{2})\s+(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed))
        else {
            return nil
        }

        let r1 = match.range(at: 1)
        let r2 = match.range(at: 2)
        guard r1.location != NSNotFound, r2.location != NSNotFound,
              let timeRange = Range(r1, in: trimmed),
              let placeRange = Range(r2, in: trimmed)
        else {
            return nil
        }

        let timePart = String(trimmed[timeRange])
        let placePart = String(trimmed[placeRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !placePart.isEmpty, let (hour, minute) = parseTimeOfDay(timePart) else {
            return nil
        }
        return (hour, minute, placePart)
    }

    private static func dateForTimeOfDay(
        hour: Int,
        minute: Int,
        in timeZone: TimeZone,
        referenceNow: Date
    ) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var comps = calendar.dateComponents([.year, .month, .day], from: referenceNow)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        comps.timeZone = timeZone
        return calendar.date(from: comps)
    }

    // MARK: - Result Builders & Formatting

    private static func makeWorldClockResult(
        query: String,
        zone: ResolvedZone,
        date: Date,
        localTimeZone: TimeZone
    ) -> UnitConversionResult {
        let abbrev = shortAbbreviation(for: zone.timeZone, at: date)
        let timeStr = formatTime24h(date, in: zone.timeZone)
        let formattedOutput = "\(timeStr) \(abbrev)"

        let dateStr = formatShortDate(date, in: zone.timeZone)
        let utcOffset = formatUTCOffset(for: zone.timeZone, at: date)
        let localDelta = formatOffsetFromLocal(zone.timeZone, localTimeZone: localTimeZone, at: date)

        let subtitle = "\(zone.displayName) · \(dateStr) · \(utcOffset) · \(localDelta)"

        return UnitConversionResult(
            query: query,
            inputValue: date.timeIntervalSince1970,
            inputUnitSymbol: "now",
            outputValue: date.timeIntervalSince1970,
            outputUnitSymbol: abbrev,
            formattedInput: zone.displayName,
            formattedOutput: formattedOutput,
            subtitle: subtitle
        )
    }

    private static func makeConversionResult(
        query: String,
        sourceLabel: String,
        sourceDate: Date,
        target: ResolvedZone
    ) -> UnitConversionResult {
        let abbrev = shortAbbreviation(for: target.timeZone, at: sourceDate)
        let timeStr = formatTime24h(sourceDate, in: target.timeZone)
        let formattedOutput = "\(timeStr) \(abbrev)"

        let dateStr = formatShortDate(sourceDate, in: target.timeZone)
        let utcOffset = formatUTCOffset(for: target.timeZone, at: sourceDate)
        let subtitle = "= \(sourceLabel) · \(target.displayName) · \(dateStr) · \(utcOffset)"

        return UnitConversionResult(
            query: query,
            inputValue: sourceDate.timeIntervalSince1970,
            inputUnitSymbol: "time",
            outputValue: sourceDate.timeIntervalSince1970,
            outputUnitSymbol: abbrev,
            formattedInput: sourceLabel,
            formattedOutput: formattedOutput,
            subtitle: subtitle
        )
    }

    private static func formatTime24h(_ date: Date, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private static func formatShortDate(_ date: Date, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: date)
    }

    private static func shortAbbreviation(for timeZone: TimeZone, at date: Date) -> String {
        let id = timeZone.identifier
        if id == "UTC" || id == "Etc/UTC" || id == "Etc/GMT" {
            return "UTC"
        }
        let isDST = timeZone.isDaylightSavingTime(for: date)
        if let pair = knownAbbreviations[id] {
            return isDST ? pair.daylight : pair.standard
        }
        return timeZone.abbreviation(for: date) ?? formatUTCOffset(for: timeZone, at: date)
    }

    private static let knownAbbreviations: [String: (standard: String, daylight: String)] = [
        // North America
        "America/New_York": ("EST", "EDT"),
        "America/Toronto": ("EST", "EDT"),
        "America/Chicago": ("CST", "CDT"),
        "America/Winnipeg": ("CST", "CDT"),
        "America/Denver": ("MST", "MDT"),
        "America/Edmonton": ("MST", "MDT"),
        "America/Phoenix": ("MST", "MST"),
        "America/Los_Angeles": ("PST", "PDT"),
        "America/Vancouver": ("PST", "PDT"),
        "America/Anchorage": ("AKST", "AKDT"),
        "Pacific/Honolulu": ("HST", "HST"),
        // Europe
        "Europe/London": ("GMT", "BST"),
        "Europe/Dublin": ("GMT", "IST"),
        "Europe/Lisbon": ("WET", "WEST"),
        "Atlantic/Reykjavik": ("GMT", "GMT"),
        "Europe/Berlin": ("CET", "CEST"),
        "Europe/Paris": ("CET", "CEST"),
        "Europe/Madrid": ("CET", "CEST"),
        "Europe/Rome": ("CET", "CEST"),
        "Europe/Zurich": ("CET", "CEST"),
        "Europe/Vienna": ("CET", "CEST"),
        "Europe/Amsterdam": ("CET", "CEST"),
        "Europe/Brussels": ("CET", "CEST"),
        "Europe/Luxembourg": ("CET", "CEST"),
        "Europe/Warsaw": ("CET", "CEST"),
        "Europe/Prague": ("CET", "CEST"),
        "Europe/Bratislava": ("CET", "CEST"),
        "Europe/Budapest": ("CET", "CEST"),
        "Europe/Stockholm": ("CET", "CEST"),
        "Europe/Oslo": ("CET", "CEST"),
        "Europe/Copenhagen": ("CET", "CEST"),
        "Europe/Zagreb": ("CET", "CEST"),
        "Europe/Ljubljana": ("CET", "CEST"),
        "Europe/Belgrade": ("CET", "CEST"),
        "Europe/Helsinki": ("EET", "EEST"),
        "Europe/Athens": ("EET", "EEST"),
        "Europe/Bucharest": ("EET", "EEST"),
        "Europe/Sofia": ("EET", "EEST"),
        "Europe/Tallinn": ("EET", "EEST"),
        "Europe/Riga": ("EET", "EEST"),
        "Europe/Vilnius": ("EET", "EEST"),
        "Europe/Kyiv": ("EET", "EEST"),
        "Europe/Moscow": ("MSK", "MSK"),
        "Europe/Istanbul": ("TRT", "TRT"),
        // Asia & Pacific
        "Asia/Tokyo": ("JST", "JST"),
        "Asia/Seoul": ("KST", "KST"),
        "Asia/Shanghai": ("CST", "CST"),
        "Asia/Taipei": ("CST", "CST"),
        "Asia/Hong_Kong": ("HKT", "HKT"),
        "Asia/Singapore": ("SGT", "SGT"),
        "Asia/Kolkata": ("IST", "IST"),
        "Asia/Dubai": ("GST", "GST"),
        "Asia/Jerusalem": ("IST", "IDT"),
        "Asia/Bangkok": ("ICT", "ICT"),
        "Asia/Ho_Chi_Minh": ("ICT", "ICT"),
        "Asia/Jakarta": ("WIB", "WIB"),
        "Asia/Makassar": ("WITA", "WITA"),
        "Asia/Jayapura": ("WIT", "WIT"),
        "Asia/Manila": ("PHT", "PHT"),
        "Asia/Kuala_Lumpur": ("MYT", "MYT"),
        "Australia/Sydney": ("AEST", "AEDT"),
        "Australia/Melbourne": ("AEST", "AEDT"),
        "Australia/Brisbane": ("AEST", "AEST"),
        "Australia/Adelaide": ("ACST", "ACDT"),
        "Australia/Perth": ("AWST", "AWST"),
        "Pacific/Auckland": ("NZST", "NZDT"),
        // Americas & Africa
        "America/Sao_Paulo": ("BRT", "BRT"),
        "America/Argentina/Buenos_Aires": ("ART", "ART"),
        "Africa/Johannesburg": ("SAST", "SAST"),
    ]

    private static func formatUTCOffset(for timeZone: TimeZone, at date: Date) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        if seconds == 0 { return "UTC" }
        let sign = seconds >= 0 ? "+" : "-"
        let absSeconds = abs(seconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        if minutes == 0 {
            return "UTC\(sign)\(hours)"
        }
        return String(format: "UTC%@%d:%02d", sign, hours, minutes)
    }

    private static func formatOffsetFromLocal(
        _ target: TimeZone,
        localTimeZone: TimeZone,
        at date: Date
    ) -> String {
        let diffSeconds = target.secondsFromGMT(for: date) - localTimeZone.secondsFromGMT(for: date)
        if diffSeconds == 0 {
            return "same as local"
        }
        let sign = diffSeconds > 0 ? "+" : "-"
        let absSeconds = abs(diffSeconds)
        let hours = absSeconds / 3600
        let minutes = (absSeconds % 3600) / 60
        if minutes == 0 {
            return "\(sign)\(hours)h from local"
        }
        return String(format: "%@%dh %02dm from local", sign, hours, minutes)
    }

    // MARK: - Place / Timezone Resolution

    static func resolveZones(_ raw: String) -> [ResolvedZone] {
        let key = normalizePlaceKey(raw)
        guard !key.isEmpty else { return [] }

        // 1. Multi-timezone countries & single-timezone countries
        if let countryEntries = countryLookup[key] {
            let resolved = countryEntries.compactMap { entry -> ResolvedZone? in
                guard let tz = TimeZone(identifier: entry.identifier) else { return nil }
                return ResolvedZone(displayName: entry.displayName, timeZone: tz)
            }
            if !resolved.isEmpty { return resolved }
        }

        // 2. Curated cities & timezone abbreviations
        if let alias = aliasLookup[key] {
            if let tz = TimeZone(identifier: alias.identifier) {
                return [ResolvedZone(displayName: alias.displayName, timeZone: tz)]
            }
            if let offset = alias.fixedOffsetSeconds, let tz = TimeZone(secondsFromGMT: offset) {
                return [ResolvedZone(displayName: alias.displayName, timeZone: tz)]
            }
        }

        // 3. IANA city names & full identifiers (e.g. `tokyo`, `new york`, `europe/berlin`)
        if let iana = ianaLookup[key], let tz = TimeZone(identifier: iana.identifier) {
            return [ResolvedZone(displayName: iana.displayName, timeZone: tz)]
        }

        // 4. Foundation TimeZone abbreviation fallback (e.g. `AKST`, `HST`)
        let upper = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if upper.count >= 2 && upper.count <= 5 && upper.allSatisfy(\.isLetter),
           let tz = TimeZone(abbreviation: upper) {
            return [ResolvedZone(displayName: upper, timeZone: tz)]
        }

        return []
    }

    private static func normalizePlaceKey(_ raw: String) -> String {
        let folded = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")

        return folded
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
    }

    // MARK: - Lookup Tables

    private struct ZoneEntry: Sendable {
        let displayName: String
        let identifier: String
        let fixedOffsetSeconds: Int?

        init(_ displayName: String, _ identifier: String, fixedOffsetSeconds: Int? = nil) {
            self.displayName = displayName
            self.identifier = identifier
            self.fixedOffsetSeconds = fixedOffsetSeconds
        }
    }

    private static let ianaLookup: [String: ZoneEntry] = {
        var map: [String: ZoneEntry] = [:]
        for identifier in TimeZone.knownTimeZoneIdentifiers {
            let fullKey = identifier.lowercased()
            let lastComponent = identifier.split(separator: "/").last.map(String.init) ?? identifier
            let display = lastComponent.replacingOccurrences(of: "_", with: " ")
            let entry = ZoneEntry(display, identifier)

            map[fullKey] = entry
            let cityKey = normalizePlaceKey(display)
            if map[cityKey] == nil {
                map[cityKey] = entry
            }
        }
        return map
    }()

    private static let aliasLookup: [String: ZoneEntry] = {
        var map: [String: ZoneEntry] = [:]
        func add(_ aliases: [String], _ displayName: String, _ identifier: String, fixedOffset: Int? = nil) {
            let entry = ZoneEntry(displayName, identifier, fixedOffsetSeconds: fixedOffset)
            for alias in aliases {
                map[normalizePlaceKey(alias)] = entry
            }
        }

        // Standard abbreviations
        add(["utc", "coordinated universal time"], "UTC", "UTC", fixedOffset: 0)
        add(["gmt", "greenwich mean time"], "GMT", "GMT", fixedOffset: 0)
        add(["est"], "EST", "", fixedOffset: -5 * 3600)
        add(["edt"], "EDT", "", fixedOffset: -4 * 3600)
        add(["et", "eastern time", "eastern"], "Eastern Time", "America/New_York")
        add(["cst"], "CST", "", fixedOffset: -6 * 3600)
        add(["cdt"], "CDT", "", fixedOffset: -5 * 3600)
        add(["ct", "central time"], "Central Time", "America/Chicago")
        add(["mst"], "MST", "", fixedOffset: -7 * 3600)
        add(["mdt"], "MDT", "", fixedOffset: -6 * 3600)
        add(["mt", "mountain time"], "Mountain Time", "America/Denver")
        add(["pst"], "PST", "", fixedOffset: -8 * 3600)
        add(["pdt"], "PDT", "", fixedOffset: -7 * 3600)
        add(["pt", "pacific time", "pacific"], "Pacific Time", "America/Los_Angeles")
        add(["cet"], "CET", "", fixedOffset: 1 * 3600)
        add(["cest"], "CEST", "", fixedOffset: 2 * 3600)
        add(["eet"], "EET", "", fixedOffset: 2 * 3600)
        add(["eest"], "EEST", "", fixedOffset: 3 * 3600)
        add(["wet"], "WET", "", fixedOffset: 0)
        add(["west"], "WEST", "", fixedOffset: 1 * 3600)
        add(["bst"], "BST", "", fixedOffset: 1 * 3600)
        add(["ist"], "IST", "Asia/Kolkata")
        add(["jst"], "JST", "Asia/Tokyo")
        add(["kst"], "KST", "Asia/Seoul")
        add(["sgt"], "SGT", "Asia/Singapore")
        add(["hkt"], "HKT", "Asia/Hong_Kong")
        add(["aest"], "AEST", "", fixedOffset: 10 * 3600)
        add(["aedt"], "AEDT", "", fixedOffset: 11 * 3600)
        add(["nzst"], "NZST", "", fixedOffset: 12 * 3600)
        add(["nzdt"], "NZDT", "", fixedOffset: 13 * 3600)

        // Major cities & common nicknames not directly in IANA names
        add(["nyc", "new york city", "manhattan", "brooklyn"], "New York", "America/New_York")
        add(["la", "los angeles"], "Los Angeles", "America/Los_Angeles")
        add(["sf", "san francisco", "bay area", "silicon valley", "san jose"], "San Francisco", "America/Los_Angeles")
        add(["seattle", "portland", "san diego", "las vegas", "vegas"], "Seattle", "America/Los_Angeles")
        add(["boston", "miami", "atlanta", "philadelphia", "washington", "washington dc", "dc", "orlando"], "New York", "America/New_York")
        add(["austin", "dallas", "houston", "minneapolis", "new orleans", "st louis", "nashville"], "Chicago", "America/Chicago")
        add(["salt lake city", "albuquerque"], "Denver", "America/Denver")
        add(["phoenix"], "Phoenix", "America/Phoenix")
        add(["honolulu", "hawaii"], "Honolulu", "Pacific/Honolulu")
        add(["anchorage", "alaska"], "Anchorage", "America/Anchorage")

        add(["montreal", "ottawa"], "Toronto", "America/Toronto")
        add(["calgary"], "Edmonton", "America/Edmonton")

        add(["munich", "munchen", "frankfurt", "hamburg", "cologne", "koln", "stuttgart", "dusseldorf", "leipzig", "dresden"], "Berlin", "Europe/Berlin")
        add(["manchester", "birmingham", "edinburgh", "glasgow", "bristol", "liverpool", "belfast"], "London", "Europe/London")
        add(["geneva", "basel", "bern", "lausanne"], "Zurich", "Europe/Zurich")
        add(["milan", "milano", "naples", "turin", "venice", "florence"], "Rome", "Europe/Rome")
        add(["barcelona", "valencia", "seville", "bilbao"], "Madrid", "Europe/Madrid")
        add(["lyon", "marseille", "toulouse", "nice", "bordeaux"], "Paris", "Europe/Paris")
        add(["rotterdam", "the hague", "utrecht"], "Amsterdam", "Europe/Amsterdam")
        add(["antwerp", "ghent"], "Brussels", "Europe/Brussels")
        add(["porto"], "Lisbon", "Europe/Lisbon")
        add(["krakow", "gdansk", "wroclaw"], "Warsaw", "Europe/Warsaw")
        add(["gothenburg", "malmo"], "Stockholm", "Europe/Stockholm")
        add(["st petersburg", "saint petersburg"], "Moscow", "Europe/Moscow")

        add(["mumbai", "bombay", "delhi", "new delhi", "bangalore", "bengaluru", "hyderabad", "chennai", "pune"], "India", "Asia/Kolkata")
        add(["beijing", "peking", "shenzhen", "guangzhou", "chengdu", "hangzhou"], "Shanghai", "Asia/Shanghai")
        add(["osaka", "kyoto", "nagoya", "sapporo", "fukuoka"], "Tokyo", "Asia/Tokyo")
        add(["busan"], "Seoul", "Asia/Seoul")
        add(["tel aviv"], "Jerusalem", "Asia/Jerusalem")
        add(["abu dhabi"], "Dubai", "Asia/Dubai")
        add(["hanoi"], "Ho Chi Minh", "Asia/Ho_Chi_Minh")
        add(["chiang mai"], "Bangkok", "Asia/Bangkok")

        add(["rio", "rio de janeiro", "brasilia"], "Sao Paulo", "America/Sao_Paulo")
        add(["cape town"], "Johannesburg", "Africa/Johannesburg")
        add(["wellington", "christchurch"], "Auckland", "Pacific/Auckland")
        add(["canberra"], "Sydney", "Australia/Sydney")

        return map
    }()

    private static let countryLookup: [String: [ZoneEntry]] = {
        var map: [String: [ZoneEntry]] = [:]
        func addSingle(_ names: [String], _ displayName: String, _ identifier: String) {
            let entries = [ZoneEntry(displayName, identifier)]
            for name in names {
                map[normalizePlaceKey(name)] = entries
            }
        }
        func addMulti(_ names: [String], _ entries: [ZoneEntry]) {
            for name in names {
                map[normalizePlaceKey(name)] = entries
            }
        }

        // Multi-timezone countries
        addMulti(["usa", "us", "united states", "united states of america", "america"], [
            ZoneEntry("New York (Eastern)", "America/New_York"),
            ZoneEntry("Chicago (Central)", "America/Chicago"),
            ZoneEntry("Denver (Mountain)", "America/Denver"),
            ZoneEntry("Los Angeles (Pacific)", "America/Los_Angeles"),
        ])
        addMulti(["canada"], [
            ZoneEntry("Toronto (Eastern)", "America/Toronto"),
            ZoneEntry("Winnipeg (Central)", "America/Winnipeg"),
            ZoneEntry("Edmonton (Mountain)", "America/Edmonton"),
            ZoneEntry("Vancouver (Pacific)", "America/Vancouver"),
        ])
        addMulti(["australia"], [
            ZoneEntry("Sydney (Eastern)", "Australia/Sydney"),
            ZoneEntry("Adelaide (Central)", "Australia/Adelaide"),
            ZoneEntry("Perth (Western)", "Australia/Perth"),
        ])
        addMulti(["brazil", "brasil"], [
            ZoneEntry("Sao Paulo", "America/Sao_Paulo"),
            ZoneEntry("Manaus", "America/Manaus"),
        ])
        addMulti(["mexico"], [
            ZoneEntry("Mexico City", "America/Mexico_City"),
            ZoneEntry("Tijuana", "America/Tijuana"),
        ])
        addMulti(["russia"], [
            ZoneEntry("Moscow", "Europe/Moscow"),
            ZoneEntry("Yekaterinburg", "Asia/Yekaterinburg"),
            ZoneEntry("Novosibirsk", "Asia/Novosibirsk"),
            ZoneEntry("Vladivostok", "Asia/Vladivostok"),
        ])
        addMulti(["indonesia"], [
            ZoneEntry("Jakarta (WIB)", "Asia/Jakarta"),
            ZoneEntry("Makassar (WITA)", "Asia/Makassar"),
            ZoneEntry("Jayapura (WIT)", "Asia/Jayapura"),
        ])

        // Single-timezone countries
        addSingle(["germany", "deutschland"], "Germany", "Europe/Berlin")
        addSingle(["uk", "united kingdom", "great britain", "britain", "england", "scotland", "wales"], "United Kingdom", "Europe/London")
        addSingle(["ireland"], "Ireland", "Europe/Dublin")
        addSingle(["france"], "France", "Europe/Paris")
        addSingle(["spain", "espana"], "Spain", "Europe/Madrid")
        addSingle(["portugal"], "Portugal", "Europe/Lisbon")
        addSingle(["italy", "italia"], "Italy", "Europe/Rome")
        addSingle(["switzerland", "schweiz", "suisse"], "Switzerland", "Europe/Zurich")
        addSingle(["austria", "osterreich"], "Austria", "Europe/Vienna")
        addSingle(["netherlands", "holland"], "Netherlands", "Europe/Amsterdam")
        addSingle(["belgium"], "Belgium", "Europe/Brussels")
        addSingle(["luxembourg"], "Luxembourg", "Europe/Luxembourg")
        addSingle(["poland"], "Poland", "Europe/Warsaw")
        addSingle(["czechia", "czech republic"], "Czechia", "Europe/Prague")
        addSingle(["slovakia"], "Slovakia", "Europe/Bratislava")
        addSingle(["hungary"], "Hungary", "Europe/Budapest")
        addSingle(["romania"], "Romania", "Europe/Bucharest")
        addSingle(["bulgaria"], "Bulgaria", "Europe/Sofia")
        addSingle(["greece"], "Greece", "Europe/Athens")
        addSingle(["croatia"], "Croatia", "Europe/Zagreb")
        addSingle(["slovenia"], "Slovenia", "Europe/Ljubljana")
        addSingle(["serbia"], "Serbia", "Europe/Belgrade")
        addSingle(["sweden"], "Sweden", "Europe/Stockholm")
        addSingle(["norway"], "Norway", "Europe/Oslo")
        addSingle(["denmark"], "Denmark", "Europe/Copenhagen")
        addSingle(["finland"], "Finland", "Europe/Helsinki")
        addSingle(["iceland"], "Iceland", "Atlantic/Reykjavik")
        addSingle(["estonia"], "Estonia", "Europe/Tallinn")
        addSingle(["latvia"], "Latvia", "Europe/Riga")
        addSingle(["lithuania"], "Lithuania", "Europe/Vilnius")
        addSingle(["ukraine"], "Ukraine", "Europe/Kyiv")
        addSingle(["turkey", "turkiye"], "Turkey", "Europe/Istanbul")

        addSingle(["japan"], "Japan", "Asia/Tokyo")
        addSingle(["south korea", "korea"], "South Korea", "Asia/Seoul")
        addSingle(["china"], "China", "Asia/Shanghai")
        addSingle(["taiwan"], "Taiwan", "Asia/Taipei")
        addSingle(["hong kong"], "Hong Kong", "Asia/Hong_Kong")
        addSingle(["singapore"], "Singapore", "Asia/Singapore")
        addSingle(["india"], "India", "Asia/Kolkata")
        addSingle(["pakistan"], "Pakistan", "Asia/Karachi")
        addSingle(["bangladesh"], "Bangladesh", "Asia/Dhaka")
        addSingle(["sri lanka"], "Sri Lanka", "Asia/Colombo")
        addSingle(["nepal"], "Nepal", "Asia/Kathmandu")
        addSingle(["thailand"], "Thailand", "Asia/Bangkok")
        addSingle(["vietnam"], "Vietnam", "Asia/Ho_Chi_Minh")
        addSingle(["malaysia"], "Malaysia", "Asia/Kuala_Lumpur")
        addSingle(["philippines"], "Philippines", "Asia/Manila")
        addSingle(["israel"], "Israel", "Asia/Jerusalem")
        addSingle(["uae", "united arab emirates"], "UAE", "Asia/Dubai")
        addSingle(["saudi arabia"], "Saudi Arabia", "Asia/Riyadh")
        addSingle(["qatar"], "Qatar", "Asia/Qatar")
        addSingle(["iran"], "Iran", "Asia/Tehran")

        addSingle(["new zealand", "nz"], "New Zealand", "Pacific/Auckland")
        addSingle(["argentina"], "Argentina", "America/Argentina/Buenos_Aires")
        addSingle(["chile"], "Chile", "America/Santiago")
        addSingle(["colombia"], "Colombia", "America/Bogota")
        addSingle(["peru"], "Peru", "America/Lima")
        addSingle(["uruguay"], "Uruguay", "America/Montevideo")
        addSingle(["venezuela"], "Venezuela", "America/Caracas")
        addSingle(["costa rica"], "Costa Rica", "America/Costa_Rica")
        addSingle(["panama"], "Panama", "America/Panama")

        addSingle(["south africa"], "South Africa", "Africa/Johannesburg")
        addSingle(["egypt"], "Egypt", "Africa/Cairo")
        addSingle(["nigeria"], "Nigeria", "Africa/Lagos")
        addSingle(["kenya"], "Kenya", "Africa/Nairobi")
        addSingle(["morocco"], "Morocco", "Africa/Casablanca")

        return map
    }()
}
