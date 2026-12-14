import Foundation

nonisolated struct UnitConversionResult: Equatable, Sendable {
    let query: String
    let inputValue: Double
    let inputUnitSymbol: String
    let outputValue: Double
    let outputUnitSymbol: String
    let formattedInput: String
    let formattedOutput: String
    let subtitle: String

    init(
        query: String,
        inputValue: Double,
        inputUnitSymbol: String,
        outputValue: Double,
        outputUnitSymbol: String,
        formattedInput: String,
        formattedOutput: String,
        subtitle: String? = nil
    ) {
        self.query = query
        self.inputValue = inputValue
        self.inputUnitSymbol = inputUnitSymbol
        self.outputValue = outputValue
        self.outputUnitSymbol = outputUnitSymbol
        self.formattedInput = formattedInput
        self.formattedOutput = formattedOutput
        self.subtitle = subtitle ?? "= \(formattedInput)"
    }
}

/// Pure-Swift inline converter for physical units, currencies (Frankfurter ECB rates),
/// world clock / timezone conversions, date durations, and Unix timestamps.
nonisolated struct UnitConverter {
    /// Evaluates physical unit conversions, currency conversions, date durations (`time until/since`),
    /// Unix timestamp ↔ datetime conversions, and world clock / timezone conversions,
    /// returning one or more results.
    static func convertAll(
        _ input: String,
        now: Date = Date(),
        timeZone: TimeZone = .current,
        currencyRates: CurrencyRates? = nil
    ) -> [UnitConversionResult] {
        if let unitResult = convert(input) {
            return [unitResult]
        }
        if let currencyResult = CurrencyConverter.convert(input, rates: currencyRates) {
            return [currencyResult]
        }
        let durationResults = DateDurationConverter.convert(input, now: now, timeZone: timeZone)
        if !durationResults.isEmpty {
            return durationResults
        }
        let epochResults = EpochConverter.convert(input, now: now, timeZone: timeZone)
        if !epochResults.isEmpty {
            return epochResults
        }
        return TimeZoneConverter.convert(input, now: now, localTimeZone: timeZone)
    }

    static func convert(_ input: String) -> UnitConversionResult? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        for (lhs, rhs) in splitCandidates(for: trimmed) {
            guard let (value, sourceRaw) = parseNumberAndUnit(lhs) else { continue }
            let targetRaw = normalizeUnitToken(rhs)
            guard !sourceRaw.isEmpty, !targetRaw.isEmpty else { continue }

            let sourceCandidates = resolveUnits(sourceRaw)
            let targetCandidates = resolveUnits(targetRaw)
            guard !sourceCandidates.isEmpty, !targetCandidates.isEmpty else { continue }

            for source in sourceCandidates {
                guard let target = targetCandidates.first(where: { $0.category == source.category }) else {
                    continue
                }
                guard let outputValue = convertValue(value, from: source, to: target),
                      outputValue.isFinite
                else {
                    continue
                }

                let formattedInput = formatQuantity(Calculator.formatResult(value), symbol: source.symbol)
                let formattedOutput = formatQuantity(formatResult(outputValue), symbol: target.symbol)

                return UnitConversionResult(
                    query: trimmed,
                    inputValue: value,
                    inputUnitSymbol: source.symbol,
                    outputValue: outputValue,
                    outputUnitSymbol: target.symbol,
                    formattedInput: formattedInput,
                    formattedOutput: formattedOutput
                )
            }
        }

        return nil
    }

    static func formatResult(_ value: Double) -> String {
        let cleaned = abs(value) < 1e-12 ? 0.0 : value

        if abs(cleaned) >= 1e15 || (abs(cleaned) > 0 && abs(cleaned) < 1e-4) {
            return String(format: "%.4g", cleaned)
        }

        let rounded = (cleaned * 1e4).rounded() / 1e4
        let finalValue = abs(rounded) < 1e-12 ? 0.0 : rounded

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 4

        return formatter.string(from: NSNumber(value: finalValue)) ?? String(finalValue)
    }

    private static func formatQuantity(_ numberString: String, symbol: String) -> String {
        if symbol == "°" {
            return "\(numberString)\(symbol)"
        }
        return "\(numberString) \(symbol)"
    }

    // MARK: - Query Parsing

    /// Returns candidate (lhs, rhs) splits across supported connectors (`->`, `to`, `in`, `as`).
    /// Trying all split positions handles queries like `10 in to cm` or `10 in in cm`.
    private static func splitCandidates(for input: String) -> [(String, String)] {
        var candidates: [(String, String)] = []

        // Arrow connector (`->`) works with or without surrounding spaces
        var searchStart = input.startIndex
        while let range = input.range(of: "->", range: searchStart..<input.endIndex) {
            let lhs = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            let rhs = String(input[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !lhs.isEmpty && !rhs.isEmpty {
                candidates.append((lhs, rhs))
            }
            searchStart = range.upperBound
        }

        // Word connectors (`to`, `in`, `as`) must be surrounded by whitespace.
        // Prioritize `to` and `as` before `in` so `10 in to cm` resolves cleanly first.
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

    /// Parses a leading numeric literal and trailing unit token from `lhs` (e.g. `"-40c"`, `"1.5 fl oz"`).
    private static func parseNumberAndUnit(_ lhs: String) -> (Double, String)? {
        let chars = Array(lhs)
        var i = 0

        if i < chars.count && (chars[i] == "+" || chars[i] == "-" || chars[i] == "−") {
            i += 1
        }

        let digitsStart = i
        var dotCount = 0
        var hasDigit = false
        while i < chars.count && (chars[i].isNumber || chars[i] == ".") {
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
        guard i < chars.count else { return nil }

        // Require at least one digit already consumed; remainder is the unit string.
        _ = digitsStart
        let unitRaw = normalizeUnitToken(String(chars[i...]))
        guard !unitRaw.isEmpty else { return nil }

        return (value, unitRaw)
    }

    private static func normalizeUnitToken(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        // Collapse internal runs of whitespace to a single space
        return trimmed.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    // MARK: - Unit Model & Conversion

    private enum Category: Equatable, Sendable {
        case length
        case mass
        case temperature
        case area
        case volume
        case speed
        case duration
        case data
        case energy
        case power
        case pressure
        case angle
        case frequency
        case fuelEfficiency
    }

    private enum ConversionKind: Sendable {
        case linear(Double)
        case celsius
        case fahrenheit
        case kelvin
        case kmPerLiter
        case litersPer100Km
        case mpgUS
        case mpgImperial
    }

    private struct UnitDefinition: Sendable {
        let category: Category
        let symbol: String
        let kind: ConversionKind
        let exactAliases: [String]
        let aliases: [String]

        init(
            category: Category,
            symbol: String,
            kind: ConversionKind,
            exactAliases: [String] = [],
            aliases: [String] = []
        ) {
            self.category = category
            self.symbol = symbol
            self.kind = kind
            self.exactAliases = exactAliases
            self.aliases = aliases
        }
    }

    private static func convertValue(_ value: Double, from source: UnitDefinition, to target: UnitDefinition) -> Double? {
        guard source.category == target.category else { return nil }
        guard let base = toBase(value, kind: source.kind) else { return nil }
        return fromBase(base, kind: target.kind)
    }

    private static func toBase(_ value: Double, kind: ConversionKind) -> Double? {
        switch kind {
        case .linear(let factor):
            return value * factor
        case .celsius:
            return value
        case .fahrenheit:
            return (value - 32.0) * (5.0 / 9.0)
        case .kelvin:
            return value - 273.15
        case .kmPerLiter:
            return value > 0 ? value : nil
        case .litersPer100Km:
            return value > 0 ? 100.0 / value : nil
        case .mpgUS:
            // 1 mile (1.609344 km) / 1 US gallon (3.785411784 L)
            return value > 0 ? value * (1.609344 / 3.785411784) : nil
        case .mpgImperial:
            // 1 mile (1.609344 km) / 1 Imperial gallon (4.54609 L)
            return value > 0 ? value * (1.609344 / 4.54609) : nil
        }
    }

    private static func fromBase(_ base: Double, kind: ConversionKind) -> Double? {
        switch kind {
        case .linear(let factor):
            return base / factor
        case .celsius:
            return base
        case .fahrenheit:
            return base * (9.0 / 5.0) + 32.0
        case .kelvin:
            return base + 273.15
        case .kmPerLiter:
            return base > 0 ? base : nil
        case .litersPer100Km:
            return base > 0 ? 100.0 / base : nil
        case .mpgUS:
            return base > 0 ? base / (1.609344 / 3.785411784) : nil
        case .mpgImperial:
            return base > 0 ? base / (1.609344 / 4.54609) : nil
        }
    }

    // MARK: - Lookup Tables

    private static let exactLookup: [String: [UnitDefinition]] = {
        var map: [String: [UnitDefinition]] = [:]
        for unit in allUnits {
            for alias in unit.exactAliases {
                map[alias, default: []].append(unit)
            }
        }
        return map
    }()

    private static let lowercasedLookup: [String: [UnitDefinition]] = {
        var map: [String: [UnitDefinition]] = [:]
        for unit in allUnits {
            for alias in unit.aliases {
                map[alias.lowercased(), default: []].append(unit)
            }
        }
        return map
    }()

    private static func resolveUnits(_ token: String) -> [UnitDefinition] {
        if let exact = exactLookup[token], !exact.isEmpty {
            return exact
        }
        return lowercasedLookup[token.lowercased()] ?? []
    }

    // MARK: - Unit Catalog

    private static let allUnits: [UnitDefinition] = [
        // MARK: Length (base: m)
        UnitDefinition(category: .length, symbol: "nm", kind: .linear(1e-9), aliases: ["nm", "nanometer", "nanometers", "nanometre", "nanometres"]),
        UnitDefinition(category: .length, symbol: "µm", kind: .linear(1e-6), aliases: ["µm", "μm", "um", "micrometer", "micrometers", "micrometre", "micrometres", "micron", "microns"]),
        UnitDefinition(category: .length, symbol: "mm", kind: .linear(0.001), aliases: ["mm", "millimeter", "millimeters", "millimetre", "millimetres"]),
        UnitDefinition(category: .length, symbol: "cm", kind: .linear(0.01), aliases: ["cm", "centimeter", "centimeters", "centimetre", "centimetres"]),
        UnitDefinition(category: .length, symbol: "dm", kind: .linear(0.1), aliases: ["dm", "decimeter", "decimeters", "decimetre", "decimetres"]),
        UnitDefinition(category: .length, symbol: "m", kind: .linear(1.0), aliases: ["m", "meter", "meters", "metre", "metres"]),
        UnitDefinition(category: .length, symbol: "km", kind: .linear(1_000.0), aliases: ["km", "kilometer", "kilometers", "kilometre", "kilometres"]),
        UnitDefinition(category: .length, symbol: "in", kind: .linear(0.0254), aliases: ["in", "inch", "inches", "\""]),
        UnitDefinition(category: .length, symbol: "ft", kind: .linear(0.3048), aliases: ["ft", "foot", "feet", "'"]),
        UnitDefinition(category: .length, symbol: "yd", kind: .linear(0.9144), aliases: ["yd", "yds", "yard", "yards"]),
        UnitDefinition(category: .length, symbol: "mi", kind: .linear(1_609.344), aliases: ["mi", "mile", "miles"]),
        UnitDefinition(category: .length, symbol: "nmi", kind: .linear(1_852.0), aliases: ["nmi", "nmile", "nautical mile", "nautical miles"]),
        UnitDefinition(category: .length, symbol: "ly", kind: .linear(9.4607304725808e15), aliases: ["ly", "light year", "light years", "lightyear", "lightyears"]),

        // MARK: Mass / Weight (base: kg)
        UnitDefinition(category: .mass, symbol: "µg", kind: .linear(1e-9), aliases: ["µg", "μg", "ug", "mcg", "microgram", "micrograms"]),
        UnitDefinition(category: .mass, symbol: "mg", kind: .linear(1e-6), aliases: ["mg", "milligram", "milligrams"]),
        UnitDefinition(category: .mass, symbol: "g", kind: .linear(0.001), aliases: ["g", "gram", "grams"]),
        UnitDefinition(category: .mass, symbol: "kg", kind: .linear(1.0), aliases: ["kg", "kgs", "kilogram", "kilograms", "kilo", "kilos"]),
        UnitDefinition(category: .mass, symbol: "t", kind: .linear(1_000.0), aliases: ["t", "tonne", "tonnes", "metric ton", "metric tons"]),
        UnitDefinition(category: .mass, symbol: "oz", kind: .linear(0.028349523125), aliases: ["oz", "ounce", "ounces"]),
        UnitDefinition(category: .mass, symbol: "lb", kind: .linear(0.45359237), aliases: ["lb", "lbs", "pound", "pounds"]),
        UnitDefinition(category: .mass, symbol: "st", kind: .linear(6.35029318), aliases: ["st", "stone", "stones"]),
        UnitDefinition(category: .mass, symbol: "ton", kind: .linear(907.18474), aliases: ["ton", "tons", "short ton", "short tons", "us ton", "us tons"]),

        // MARK: Temperature (base: °C)
        UnitDefinition(category: .temperature, symbol: "°C", kind: .celsius, aliases: ["c", "°c", "celsius", "centigrade"]),
        UnitDefinition(category: .temperature, symbol: "°F", kind: .fahrenheit, aliases: ["f", "°f", "fahrenheit"]),
        UnitDefinition(category: .temperature, symbol: "K", kind: .kelvin, aliases: ["k", "kelvin"]),

        // MARK: Area (base: m²)
        UnitDefinition(category: .area, symbol: "mm²", kind: .linear(1e-6), aliases: ["mm²", "mm2", "sq mm", "sqmm", "square millimeter", "square millimeters", "square millimetre", "square millimetres"]),
        UnitDefinition(category: .area, symbol: "cm²", kind: .linear(1e-4), aliases: ["cm²", "cm2", "sq cm", "sqcm", "square centimeter", "square centimeters", "square centimetre", "square centimetres"]),
        UnitDefinition(category: .area, symbol: "m²", kind: .linear(1.0), aliases: ["m²", "m2", "sqm", "sq m", "square meter", "square meters", "square metre", "square metres"]),
        UnitDefinition(category: .area, symbol: "ha", kind: .linear(10_000.0), aliases: ["ha", "hectare", "hectares"]),
        UnitDefinition(category: .area, symbol: "km²", kind: .linear(1_000_000.0), aliases: ["km²", "km2", "sqkm", "sq km", "square kilometer", "square kilometers", "square kilometre", "square kilometres"]),
        UnitDefinition(category: .area, symbol: "in²", kind: .linear(0.00064516), aliases: ["in²", "in2", "sqin", "sq in", "square inch", "square inches"]),
        UnitDefinition(category: .area, symbol: "ft²", kind: .linear(0.09290304), aliases: ["ft²", "ft2", "sqft", "sq ft", "square foot", "square feet"]),
        UnitDefinition(category: .area, symbol: "yd²", kind: .linear(0.83612736), aliases: ["yd²", "yd2", "sqyd", "sq yd", "square yard", "square yards"]),
        UnitDefinition(category: .area, symbol: "ac", kind: .linear(4_046.8564224), aliases: ["ac", "acre", "acres"]),
        UnitDefinition(category: .area, symbol: "mi²", kind: .linear(2_589_988.110336), aliases: ["mi²", "mi2", "sqmi", "sq mi", "square mile", "square miles"]),

        // MARK: Volume (base: L)
        UnitDefinition(category: .volume, symbol: "mL", kind: .linear(0.001), aliases: ["ml", "milliliter", "milliliters", "millilitre", "millilitres", "cc", "cm3", "cm³"]),
        UnitDefinition(category: .volume, symbol: "cL", kind: .linear(0.01), aliases: ["cl", "centiliter", "centiliters", "centilitre", "centilitres"]),
        UnitDefinition(category: .volume, symbol: "dL", kind: .linear(0.1), aliases: ["dl", "deciliter", "deciliters", "decilitre", "decilitres"]),
        UnitDefinition(category: .volume, symbol: "L", kind: .linear(1.0), aliases: ["l", "liter", "liters", "litre", "litres", "dm3", "dm³"]),
        UnitDefinition(category: .volume, symbol: "m³", kind: .linear(1_000.0), aliases: ["m³", "m3", "cbm", "cubic meter", "cubic meters", "cubic metre", "cubic metres"]),
        UnitDefinition(category: .volume, symbol: "in³", kind: .linear(0.016387064), aliases: ["in³", "in3", "cu in", "cubic inch", "cubic inches"]),
        UnitDefinition(category: .volume, symbol: "ft³", kind: .linear(28.316846592), aliases: ["ft³", "ft3", "cu ft", "cubic foot", "cubic feet"]),
        UnitDefinition(category: .volume, symbol: "tsp", kind: .linear(0.00492892159375), aliases: ["tsp", "teaspoon", "teaspoons"]),
        UnitDefinition(category: .volume, symbol: "tbsp", kind: .linear(0.01478676478125), aliases: ["tbsp", "tablespoon", "tablespoons"]),
        UnitDefinition(category: .volume, symbol: "fl oz", kind: .linear(0.0295735295625), aliases: ["fl oz", "floz", "fluid ounce", "fluid ounces", "us fl oz"]),
        UnitDefinition(category: .volume, symbol: "cup", kind: .linear(0.2365882365), aliases: ["cup", "cups"]),
        UnitDefinition(category: .volume, symbol: "pt", kind: .linear(0.473176473), aliases: ["pt", "pint", "pints", "us pt", "us pint", "us pints"]),
        UnitDefinition(category: .volume, symbol: "qt", kind: .linear(0.946352946), aliases: ["qt", "quart", "quarts", "us qt", "us quart", "us quarts"]),
        UnitDefinition(category: .volume, symbol: "gal", kind: .linear(3.785411784), aliases: ["gal", "gallon", "gallons", "us gal", "us gallon", "us gallons"]),
        UnitDefinition(category: .volume, symbol: "imp fl oz", kind: .linear(0.0284130625), aliases: ["imp fl oz", "uk fl oz", "imperial fluid ounce", "imperial fluid ounces"]),
        UnitDefinition(category: .volume, symbol: "imp pt", kind: .linear(0.56826125), aliases: ["imp pt", "uk pt", "uk pint", "uk pints", "imperial pint", "imperial pints"]),
        UnitDefinition(category: .volume, symbol: "imp qt", kind: .linear(1.1365225), aliases: ["imp qt", "uk qt", "uk quart", "uk quarts", "imperial quart", "imperial quarts"]),
        UnitDefinition(category: .volume, symbol: "imp gal", kind: .linear(4.54609), aliases: ["imp gal", "uk gal", "uk gallon", "uk gallons", "imperial gallon", "imperial gallons"]),

        // MARK: Speed (base: m/s)
        UnitDefinition(category: .speed, symbol: "m/s", kind: .linear(1.0), aliases: ["m/s", "mps", "meter per second", "meters per second", "metre per second", "metres per second"]),
        UnitDefinition(category: .speed, symbol: "km/h", kind: .linear(1.0 / 3.6), aliases: ["km/h", "kph", "kmh", "kmph", "kilometer per hour", "kilometers per hour", "kilometre per hour", "kilometres per hour"]),
        UnitDefinition(category: .speed, symbol: "mph", kind: .linear(0.44704), aliases: ["mph", "mi/h", "mile per hour", "miles per hour"]),
        UnitDefinition(category: .speed, symbol: "ft/s", kind: .linear(0.3048), aliases: ["ft/s", "fps", "foot per second", "feet per second"]),
        UnitDefinition(category: .speed, symbol: "kn", kind: .linear(1_852.0 / 3_600.0), aliases: ["kn", "kt", "kts", "knot", "knots"]),
        UnitDefinition(category: .speed, symbol: "mach", kind: .linear(340.29), aliases: ["mach"]),

        // MARK: Duration / Time (base: s)
        UnitDefinition(category: .duration, symbol: "ns", kind: .linear(1e-9), aliases: ["ns", "nanosecond", "nanoseconds"]),
        UnitDefinition(category: .duration, symbol: "µs", kind: .linear(1e-6), aliases: ["µs", "μs", "us", "microsecond", "microseconds"]),
        UnitDefinition(category: .duration, symbol: "ms", kind: .linear(0.001), aliases: ["ms", "millisecond", "milliseconds"]),
        UnitDefinition(category: .duration, symbol: "s", kind: .linear(1.0), aliases: ["s", "sec", "secs", "second", "seconds"]),
        UnitDefinition(category: .duration, symbol: "min", kind: .linear(60.0), aliases: ["min", "mins", "minute", "minutes"]),
        UnitDefinition(category: .duration, symbol: "h", kind: .linear(3_600.0), aliases: ["h", "hr", "hrs", "hour", "hours"]),
        UnitDefinition(category: .duration, symbol: "d", kind: .linear(86_400.0), aliases: ["d", "day", "days"]),
        UnitDefinition(category: .duration, symbol: "wk", kind: .linear(604_800.0), aliases: ["wk", "wks", "week", "weeks"]),
        UnitDefinition(category: .duration, symbol: "mo", kind: .linear(2_592_000.0), aliases: ["mo", "mos", "month", "months"]),
        UnitDefinition(category: .duration, symbol: "yr", kind: .linear(31_536_000.0), aliases: ["yr", "yrs", "year", "years"]),

        // MARK: Data / Digital Storage (base: B)
        // Exact-case precedence for b/B and Kb/Mb/Gb/Tb/Pb (bits) vs KB/MB/GB/TB/PB (bytes).
        // Lowercase kb/mb/gb/tb/pb default to bytes (SI decimal 1000); KiB/MiB/GiB/TiB/PiB are IEC binary (1024).
        UnitDefinition(category: .data, symbol: "b", kind: .linear(0.125), exactAliases: ["b"], aliases: ["bit", "bits"]),
        UnitDefinition(category: .data, symbol: "Kb", kind: .linear(125.0), exactAliases: ["Kb"], aliases: ["kbit", "kilobit", "kilobits"]),
        UnitDefinition(category: .data, symbol: "Mb", kind: .linear(125_000.0), exactAliases: ["Mb"], aliases: ["mbit", "megabit", "megabits"]),
        UnitDefinition(category: .data, symbol: "Gb", kind: .linear(125_000_000.0), exactAliases: ["Gb"], aliases: ["gbit", "gigabit", "gigabits"]),
        UnitDefinition(category: .data, symbol: "Tb", kind: .linear(125_000_000_000.0), exactAliases: ["Tb"], aliases: ["tbit", "terabit", "terabits"]),
        UnitDefinition(category: .data, symbol: "Pb", kind: .linear(125_000_000_000_000.0), exactAliases: ["Pb"], aliases: ["pbit", "petabit", "petabits"]),
        UnitDefinition(category: .data, symbol: "Kib", kind: .linear(128.0), exactAliases: ["Kib"], aliases: ["kibit", "kibibit", "kibibits"]),
        UnitDefinition(category: .data, symbol: "Mib", kind: .linear(131_072.0), exactAliases: ["Mib"], aliases: ["mibit", "mebibit", "mebibits"]),
        UnitDefinition(category: .data, symbol: "Gib", kind: .linear(134_217_728.0), exactAliases: ["Gib"], aliases: ["gibit", "gibibit", "gibibits"]),
        UnitDefinition(category: .data, symbol: "Tib", kind: .linear(137_438_953_472.0), exactAliases: ["Tib"], aliases: ["tibit", "tebibit", "tebibits"]),

        UnitDefinition(category: .data, symbol: "B", kind: .linear(1.0), exactAliases: ["B"], aliases: ["byte", "bytes"]),
        UnitDefinition(category: .data, symbol: "KB", kind: .linear(1_000.0), exactAliases: ["KB"], aliases: ["kb", "kilobyte", "kilobytes"]),
        UnitDefinition(category: .data, symbol: "MB", kind: .linear(1_000_000.0), exactAliases: ["MB"], aliases: ["mb", "megabyte", "megabytes"]),
        UnitDefinition(category: .data, symbol: "GB", kind: .linear(1_000_000_000.0), exactAliases: ["GB"], aliases: ["gb", "gigabyte", "gigabytes"]),
        UnitDefinition(category: .data, symbol: "TB", kind: .linear(1_000_000_000_000.0), exactAliases: ["TB"], aliases: ["tb", "terabyte", "terabytes"]),
        UnitDefinition(category: .data, symbol: "PB", kind: .linear(1_000_000_000_000_000.0), exactAliases: ["PB"], aliases: ["pb", "petabyte", "petabytes"]),
        UnitDefinition(category: .data, symbol: "KiB", kind: .linear(1_024.0), exactAliases: ["KiB"], aliases: ["kib", "kibibyte", "kibibytes"]),
        UnitDefinition(category: .data, symbol: "MiB", kind: .linear(1_048_576.0), exactAliases: ["MiB"], aliases: ["mib", "mebibyte", "mebibytes"]),
        UnitDefinition(category: .data, symbol: "GiB", kind: .linear(1_073_741_824.0), exactAliases: ["GiB"], aliases: ["gib", "gibibyte", "gibibytes"]),
        UnitDefinition(category: .data, symbol: "TiB", kind: .linear(1_099_511_627_776.0), exactAliases: ["TiB"], aliases: ["tib", "tebibyte", "tebibytes"]),
        UnitDefinition(category: .data, symbol: "PiB", kind: .linear(1_125_899_906_842_624.0), exactAliases: ["PiB"], aliases: ["pib", "pebibyte", "pebibytes"]),

        // MARK: Energy (base: J)
        UnitDefinition(category: .energy, symbol: "J", kind: .linear(1.0), aliases: ["j", "joule", "joules"]),
        UnitDefinition(category: .energy, symbol: "kJ", kind: .linear(1_000.0), aliases: ["kj", "kilojoule", "kilojoules"]),
        UnitDefinition(category: .energy, symbol: "MJ", kind: .linear(1_000_000.0), aliases: ["mj", "megajoule", "megajoules"]),
        UnitDefinition(category: .energy, symbol: "cal", kind: .linear(4.184), exactAliases: ["cal"], aliases: ["cal", "calorie", "calories"]),
        UnitDefinition(category: .energy, symbol: "kcal", kind: .linear(4_184.0), exactAliases: ["Cal"], aliases: ["kcal", "kilocalorie", "kilocalories"]),
        UnitDefinition(category: .energy, symbol: "Wh", kind: .linear(3_600.0), aliases: ["wh", "watt hour", "watt hours", "watthour", "watthours"]),
        UnitDefinition(category: .energy, symbol: "kWh", kind: .linear(3_600_000.0), aliases: ["kwh", "kilowatt hour", "kilowatt hours", "kilowatthour", "kilowatthours"]),
        UnitDefinition(category: .energy, symbol: "MWh", kind: .linear(3_600_000_000.0), aliases: ["mwh", "megawatt hour", "megawatt hours"]),
        UnitDefinition(category: .energy, symbol: "BTU", kind: .linear(1_055.05585262), aliases: ["btu"]),
        UnitDefinition(category: .energy, symbol: "eV", kind: .linear(1.602176634e-19), aliases: ["ev", "electronvolt", "electronvolts"]),

        // MARK: Power (base: W)
        UnitDefinition(category: .power, symbol: "mW", kind: .linear(0.001), exactAliases: ["mW"], aliases: ["milliwatt", "milliwatts"]),
        UnitDefinition(category: .power, symbol: "W", kind: .linear(1.0), aliases: ["w", "watt", "watts"]),
        UnitDefinition(category: .power, symbol: "kW", kind: .linear(1_000.0), aliases: ["kw", "kilowatt", "kilowatts"]),
        UnitDefinition(category: .power, symbol: "MW", kind: .linear(1_000_000.0), exactAliases: ["MW"], aliases: ["mw", "megawatt", "megawatts"]),
        UnitDefinition(category: .power, symbol: "GW", kind: .linear(1_000_000_000.0), aliases: ["gw", "gigawatt", "gigawatts"]),
        UnitDefinition(category: .power, symbol: "hp", kind: .linear(745.6998715822702), aliases: ["hp", "horsepower"]),
        UnitDefinition(category: .power, symbol: "PS", kind: .linear(735.49875), aliases: ["ps", "metric hp", "cv"]),

        // MARK: Pressure (base: Pa)
        UnitDefinition(category: .pressure, symbol: "Pa", kind: .linear(1.0), aliases: ["pa", "pascal", "pascals"]),
        UnitDefinition(category: .pressure, symbol: "hPa", kind: .linear(100.0), aliases: ["hpa", "hectopascal", "hectopascals", "mbar", "millibar", "millibars"]),
        UnitDefinition(category: .pressure, symbol: "kPa", kind: .linear(1_000.0), aliases: ["kpa", "kilopascal", "kilopascals"]),
        UnitDefinition(category: .pressure, symbol: "MPa", kind: .linear(1_000_000.0), aliases: ["mpa", "megapascal", "megapascals"]),
        UnitDefinition(category: .pressure, symbol: "bar", kind: .linear(100_000.0), aliases: ["bar", "bars"]),
        UnitDefinition(category: .pressure, symbol: "atm", kind: .linear(101_325.0), aliases: ["atm", "atmosphere", "atmospheres"]),
        UnitDefinition(category: .pressure, symbol: "psi", kind: .linear(6_894.757293168361), aliases: ["psi"]),
        UnitDefinition(category: .pressure, symbol: "mmHg", kind: .linear(133.32236842105263), aliases: ["mmhg", "torr"]),

        // MARK: Angle (base: °)
        UnitDefinition(category: .angle, symbol: "°", kind: .linear(1.0), aliases: ["°", "deg", "degs", "degree", "degrees"]),
        UnitDefinition(category: .angle, symbol: "rad", kind: .linear(180.0 / Double.pi), aliases: ["rad", "rads", "radian", "radians"]),
        UnitDefinition(category: .angle, symbol: "grad", kind: .linear(0.9), aliases: ["grad", "grads", "gradian", "gradians", "gon"]),
        UnitDefinition(category: .angle, symbol: "turn", kind: .linear(360.0), aliases: ["turn", "turns", "rev", "revolution", "revolutions"]),

        // MARK: Frequency (base: Hz)
        UnitDefinition(category: .frequency, symbol: "Hz", kind: .linear(1.0), aliases: ["hz", "hertz"]),
        UnitDefinition(category: .frequency, symbol: "kHz", kind: .linear(1_000.0), aliases: ["khz", "kilohertz"]),
        UnitDefinition(category: .frequency, symbol: "MHz", kind: .linear(1_000_000.0), aliases: ["mhz", "megahertz"]),
        UnitDefinition(category: .frequency, symbol: "GHz", kind: .linear(1_000_000_000.0), aliases: ["ghz", "gigahertz"]),
        UnitDefinition(category: .frequency, symbol: "rpm", kind: .linear(1.0 / 60.0), aliases: ["rpm"]),

        // MARK: Fuel Efficiency (base: km/L)
        UnitDefinition(category: .fuelEfficiency, symbol: "km/L", kind: .kmPerLiter, aliases: ["km/l", "kml", "kmpl"]),
        UnitDefinition(category: .fuelEfficiency, symbol: "L/100km", kind: .litersPer100Km, aliases: ["l/100km", "l100km"]),
        UnitDefinition(category: .fuelEfficiency, symbol: "mpg", kind: .mpgUS, aliases: ["mpg", "us mpg", "mpg us", "mi/gal"]),
        UnitDefinition(category: .fuelEfficiency, symbol: "imp mpg", kind: .mpgImperial, aliases: ["imp mpg", "uk mpg", "mpg uk", "mpg imp"]),
    ]
}
