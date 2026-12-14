import Foundation
import Observation

nonisolated struct CurrencyRates: Codable, Equatable, Sendable {
    let base: String
    let date: String
    let rates: [String: Double]
    let fetchedAt: Date

    func rate(from source: String, to target: String) -> Double? {
        let src = source.uppercased()
        let dst = target.uppercased()
        let baseCode = base.uppercased()

        let srcRate: Double? = (src == baseCode) ? 1.0 : rates[src]
        let dstRate: Double? = (dst == baseCode) ? 1.0 : rates[dst]

        guard let s = srcRate, let d = dstRate, s > 0, d > 0 else { return nil }
        return d / s
    }

    func isStale(now: Date = Date(), maxAge: TimeInterval = 12 * 3600) -> Bool {
        now.timeIntervalSince(fetchedAt) >= maxAge
    }
}

@Observable
final class CurrencyRateStore {
    private(set) var cachedRates: CurrencyRates?
    private(set) var isFetching: Bool = false

    var onRatesUpdated: (() -> Void)?

    private var lastAttemptAt: Date?
    private let cacheURL: URL?
    private let retryCooldown: TimeInterval = 60

    private static let latestEndpoint = URL(string: "https://api.frankfurter.dev/v1/latest")!

    private struct FrankfurterResponse: Decodable {
        let base: String
        let date: String
        let rates: [String: Double]
    }

    static var defaultCacheURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return appSupport
            .appendingPathComponent("CmdBar", isDirectory: true)
            .appendingPathComponent("currency-rates.json")
    }

    init(cacheURL: URL? = CurrencyRateStore.defaultCacheURL, initialRates: CurrencyRates? = nil) {
        self.cacheURL = cacheURL
        if let initialRates {
            self.cachedRates = initialRates
        } else if let cacheURL {
            self.cachedRates = Self.loadFromDisk(at: cacheURL)
        }
    }

    /// Triggers a background refresh from Frankfurter if rates are missing or older than 12 hours.
    func refreshIfNeeded(now: Date = Date()) {
        if let cachedRates, !cachedRates.isStale(now: now) {
            return
        }
        guard !isFetching else { return }
        if let lastAttemptAt, now.timeIntervalSince(lastAttemptAt) < retryCooldown {
            return
        }

        isFetching = true
        lastAttemptAt = now

        Task { [weak self] in
            await self?.fetchLatestRates()
        }
    }

    private func fetchLatestRates() async {
        defer { isFetching = false }

        do {
            var request = URLRequest(url: Self.latestEndpoint)
            request.setValue("CmdBar-macOS", forHTTPHeaderField: "User-Agent")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 10

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return
            }

            let decoded = try JSONDecoder().decode(FrankfurterResponse.self, from: data)
            guard !decoded.rates.isEmpty else { return }

            let updated = CurrencyRates(
                base: decoded.base.uppercased(),
                date: decoded.date,
                rates: decoded.rates,
                fetchedAt: Date()
            )
            cachedRates = updated
            if let cacheURL {
                Self.saveToDisk(updated, at: cacheURL)
            }
            onRatesUpdated?()
        } catch {
            // Silently keep any existing cached rates when offline or request fails.
        }
    }

    private static func loadFromDisk(at url: URL) -> CurrencyRates? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CurrencyRates.self, from: data)
    }

    private static func saveToDisk(_ rates: CurrencyRates, at url: URL) {
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(rates) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

nonisolated struct CurrencyConverter {
    private static let zeroDecimalCurrencies: Set<String> = ["JPY", "KRW", "HUF", "ISK", "IDR"]

    /// Returns true if the input syntactically parses as a currency conversion query
    /// (used to lazily trigger background rate fetching without waiting on network).
    static func looksLikeCurrencyQuery(_ input: String) -> Bool {
        parseQuery(input) != nil
    }

    static func convert(_ input: String, rates: CurrencyRates?) -> UnitConversionResult? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let (value, sourceCode, targetCode) = parseQuery(trimmed),
              let rates,
              let unitRate = rates.rate(from: sourceCode, to: targetCode)
        else {
            return nil
        }

        let outputValue = value * unitRate
        guard outputValue.isFinite else { return nil }

        let formattedInput = "\(Calculator.formatResult(value)) \(sourceCode)"
        let formattedOutput = "\(formatAmount(outputValue, currencyCode: targetCode)) \(targetCode)"
        let rateText = formatUnitRate(unitRate)

        let subtitle: String
        if sourceCode == targetCode {
            subtitle = "= \(formattedInput)"
        } else {
            subtitle = "= \(formattedInput) · 1 \(sourceCode) = \(rateText) \(targetCode) (\(rates.date))"
        }

        return UnitConversionResult(
            query: trimmed,
            inputValue: value,
            inputUnitSymbol: sourceCode,
            outputValue: outputValue,
            outputUnitSymbol: targetCode,
            formattedInput: formattedInput,
            formattedOutput: formattedOutput,
            subtitle: subtitle
        )
    }

    // MARK: - Query Parsing

    private static func parseQuery(_ input: String) -> (Double, String, String)? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        for (lhs, rhs) in splitCandidates(for: trimmed) {
            guard let targetCode = resolveCurrency(rhs) else { continue }
            guard let (value, sourceCode) = parseAmountAndCurrency(lhs) else { continue }
            return (value, sourceCode, targetCode)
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

    /// Parses either leading-currency (`$100`, `€ 50.25`, `-$20`, `CHF 100`)
    /// or trailing-currency (`100 usd`, `1,000.50 €`, `50 dollars`).
    private static func parseAmountAndCurrency(_ raw: String) -> (Double, String)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Try leading sign + number + trailing currency token
        if let result = parseTrailingCurrency(trimmed) {
            return result
        }

        // 2. Try leading currency symbol/code + number (with optional sign before or after symbol)
        if let result = parseLeadingCurrency(trimmed) {
            return result
        }

        return nil
    }

    private static func parseTrailingCurrency(_ raw: String) -> (Double, String)? {
        let chars = Array(raw)
        var i = 0

        if i < chars.count && (chars[i] == "+" || chars[i] == "-" || chars[i] == "−") {
            i += 1
        }

        let numStart = i
        while i < chars.count && (chars[i].isNumber || chars[i] == "." || chars[i] == ",") {
            i += 1
        }

        guard i > numStart, i < chars.count else { return nil }
        let numberPart = String(chars[0..<i])
        let currencyPart = String(chars[i...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !currencyPart.isEmpty,
              let value = parseNumber(numberPart),
              let code = resolveCurrency(currencyPart)
        else {
            return nil
        }
        return (value, code)
    }

    private static func parseLeadingCurrency(_ raw: String) -> (Double, String)? {
        var working = raw
        var leadingSign: Double = 1.0

        if working.hasPrefix("-") || working.hasPrefix("−") {
            leadingSign = -1.0
            working = String(working.dropFirst()).trimmingCharacters(in: .whitespaces)
        } else if working.hasPrefix("+") {
            working = String(working.dropFirst()).trimmingCharacters(in: .whitespaces)
        }

        // Match longest prefix symbol first (e.g. `US$`, `HK$`, `R$`, `zł`, `$`, `€`, `£`, `¥`)
        let lowerWorking = working.lowercased()
        for prefix in sortedLeadingPrefixes {
            if lowerWorking.hasPrefix(prefix) {
                let remainder = String(working.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespaces)
                guard !remainder.isEmpty else { continue }
                // For alphabetic prefixes (like `USD 100`, `CHF 50`), require whitespace or sign/digit separation
                // and ensure the remainder is strictly a number.
                if let value = parseNumber(remainder), let code = currencyLookup[prefix] {
                    // If prefix is pure ASCII letters (e.g. "usd"), require a space before digits or a direct number
                    // (`USD 100` or `USD100` both work cleanly since `remainder` is strictly numeric).
                    return (leadingSign * value, code)
                }
            }
        }

        return nil
    }

    private static func parseNumber(_ raw: String) -> Double? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
        guard !cleaned.isEmpty else { return nil }

        // If commas are present, validate US/standard thousand grouping (`1,000` or `1,234,567.89`)
        if cleaned.contains(",") {
            let pattern = #"^[+-]?\d{1,3}(,\d{3})+(\.\d+)?$"#
            guard cleaned.range(of: pattern, options: .regularExpression) != nil else {
                return nil
            }
            let stripped = cleaned.replacingOccurrences(of: ",", with: "")
            guard let val = Double(stripped), val.isFinite else { return nil }
            return val
        }

        let pattern = #"^[+-]?(\d+(\.\d+)?|\.\d+)$"#
        guard cleaned.range(of: pattern, options: .regularExpression) != nil else {
            return nil
        }
        guard let val = Double(cleaned), val.isFinite else { return nil }
        return val
    }

    private static func resolveCurrency(_ raw: String) -> String? {
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
        guard !normalized.isEmpty else { return nil }
        return currencyLookup[normalized]
    }

    // MARK: - Formatting

    private static func formatAmount(_ value: Double, currencyCode: String) -> String {
        let cleaned = abs(value) < 1e-12 ? 0.0 : value

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false

        if zeroDecimalCurrencies.contains(currencyCode) {
            if abs(cleaned) > 0 && abs(cleaned) < 1 {
                formatter.minimumFractionDigits = 0
                formatter.maximumFractionDigits = 4
            } else {
                formatter.minimumFractionDigits = 0
                formatter.maximumFractionDigits = 0
            }
        } else if abs(cleaned) > 0 && abs(cleaned) < 0.01 {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 4
        } else {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        }

        return formatter.string(from: NSNumber(value: cleaned)) ?? String(format: "%.2f", cleaned)
    }

    private static func formatUnitRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = rate < 0.01 ? 6 : 4
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: "%.4f", rate)
    }

    // MARK: - Currency Catalog (Frankfurter / ECB)

    private static let currencyDefinitions: [(code: String, aliases: [String])] = [
        ("EUR", ["eur", "€", "euro", "euros"]),
        ("USD", ["usd", "$", "us$", "dollar", "dollars", "us dollar", "us dollars", "buck", "bucks"]),
        ("GBP", ["gbp", "£", "pound", "pounds", "british pound", "british pounds", "sterling", "quid"]),
        ("CHF", ["chf", "sfr", "franc", "francs", "swiss franc", "swiss francs"]),
        ("JPY", ["jpy", "¥", "jp¥", "yen", "japanese yen"]),
        ("AUD", ["aud", "a$", "au$", "australian dollar", "australian dollars"]),
        ("CAD", ["cad", "c$", "ca$", "canadian dollar", "canadian dollars"]),
        ("CNY", ["cny", "rmb", "cn¥", "yuan", "renminbi", "chinese yuan"]),
        ("HKD", ["hkd", "hk$", "hong kong dollar", "hong kong dollars"]),
        ("NZD", ["nzd", "nz$", "new zealand dollar", "new zealand dollars"]),
        ("SGD", ["sgd", "s$", "sg$", "singapore dollar", "singapore dollars"]),
        ("SEK", ["sek", "swedish krona", "swedish kronor"]),
        ("NOK", ["nok", "norwegian krone", "norwegian kroner"]),
        ("DKK", ["dkk", "danish krone", "danish kroner"]),
        ("PLN", ["pln", "zł", "zl", "zloty", "zlotys", "polish zloty"]),
        ("CZK", ["czk", "kč", "kc", "koruna", "czech koruna"]),
        ("HUF", ["huf", "forint", "forints"]),
        ("INR", ["inr", "₹", "rupee", "rupees", "indian rupee", "indian rupees"]),
        ("KRW", ["krw", "₩", "won", "south korean won"]),
        ("BRL", ["brl", "r$", "real", "reais", "brazilian real"]),
        ("MXN", ["mxn", "mx$", "peso", "pesos", "mexican peso", "mexican pesos"]),
        ("ZAR", ["zar", "rand", "south african rand"]),
        ("TRY", ["try", "₺", "lira", "turkish lira"]),
        ("ILS", ["ils", "₪", "shekel", "shekels", "israeli shekel"]),
        ("IDR", ["idr", "rp", "rupiah", "indonesian rupiah"]),
        ("MYR", ["myr", "rm", "ringgit", "malaysian ringgit"]),
        ("PHP", ["php", "₱", "philippine peso", "philippine pesos"]),
        ("THB", ["thb", "฿", "baht", "thai baht"]),
        ("RON", ["ron", "leu", "lei", "romanian leu"]),
        ("BGN", ["bgn", "lev", "bulgarian lev"]),
        ("ISK", ["isk", "icelandic krona", "icelandic kronur"]),
    ]

    private static let currencyLookup: [String: String] = {
        var map: [String: String] = [:]
        for entry in currencyDefinitions {
            for alias in entry.aliases {
                map[alias.lowercased()] = entry.code
            }
        }
        return map
    }()

    /// Leading prefixes allowed before a number (`$100`, `US$100`, `€50`, `CHF 100`, `USD 100`),
    /// sorted longest-first so `US$` matches before `$`.
    private static let sortedLeadingPrefixes: [String] = {
        var prefixes: Set<String> = [
            "$", "us$", "a$", "au$", "c$", "ca$", "hk$", "nz$", "s$", "sg$", "r$", "mx$",
            "€", "£", "¥", "jp¥", "cn¥", "₹", "₩", "₺", "₪", "₱", "฿", "zł", "kč",
        ]
        for entry in currencyDefinitions {
            prefixes.insert(entry.code.lowercased())
        }
        return prefixes.sorted { $0.count > $1.count }
    }()
}
