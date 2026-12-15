import AppKit
import Foundation
import Observation

nonisolated enum StockChartRange: String, CaseIterable, Identifiable, Codable, Sendable {
    case oneDay = "1d"
    case oneWeek = "5d"
    case oneMonth = "1mo"
    case threeMonths = "3mo"
    case sixMonths = "6mo"
    case yearToDate = "ytd"
    case oneYear = "1y"
    case twoYears = "2y"
    case fiveYears = "5y"
    case tenYears = "10y"
    case all = "max"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oneDay: return "1D"
        case .oneWeek: return "1W"
        case .oneMonth: return "1M"
        case .threeMonths: return "3M"
        case .sixMonths: return "6M"
        case .yearToDate: return "YTD"
        case .oneYear: return "1Y"
        case .twoYears: return "2Y"
        case .fiveYears: return "5Y"
        case .tenYears: return "10Y"
        case .all: return "ALL"
        }
    }

    var yahooRange: String { rawValue }

    var yahooInterval: String {
        switch self {
        case .oneDay: return "5m"
        case .oneWeek: return "30m"
        case .oneMonth: return "1d"
        case .threeMonths: return "1d"
        case .sixMonths: return "1d"
        case .yearToDate: return "1d"
        case .oneYear: return "1wk"
        case .twoYears: return "1wk"
        case .fiveYears: return "1mo"
        case .tenYears: return "1mo"
        case .all: return "1mo"
        }
    }

    func cycled(by delta: Int) -> StockChartRange {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return self }
        let nextIndex = (index + delta % all.count + all.count) % all.count
        return all[nextIndex]
    }
}

nonisolated struct StockWatchlistItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    let symbol: String
    var name: String?

    var id: String { symbol }

    static let defaultWatchlist: [StockWatchlistItem] = [
        StockWatchlistItem(symbol: "AAPL", name: "Apple Inc.")
    ]
}

nonisolated struct StockQuote: Identifiable, Codable, Equatable, Hashable, Sendable {
    let symbol: String
    let shortName: String
    let longName: String?
    let currency: String?
    let exchangeName: String?
    let instrumentType: String?
    let price: Double
    let previousClose: Double?
    let dayHigh: Double?
    let dayLow: Double?
    let fiftyTwoWeekHigh: Double?
    let fiftyTwoWeekLow: Double?
    let volume: Int64?
    let marketTime: Date?
    let fetchedAt: Date

    var id: String { symbol }

    var displayName: String {
        if !shortName.isEmpty {
            return shortName
        }
        if let longName, !longName.isEmpty {
            return longName
        }
        return symbol
    }

    var change: Double? {
        guard let previousClose else { return nil }
        return price - previousClose
    }

    var changePercent: Double? {
        guard let previousClose, previousClose > 0 else { return nil }
        return ((price - previousClose) / previousClose) * 100.0
    }

    var isPositive: Bool {
        (change ?? 0) >= 0
    }

    var formattedPrice: String {
        StocksFormatter.formatPrice(price, currency: currency)
    }

    var formattedChangePercent: String? {
        guard let changePercent else { return nil }
        return StocksFormatter.formatPercent(changePercent)
    }

    var formattedChangeAmount: String? {
        guard let change else { return nil }
        return StocksFormatter.formatSignedDelta(change)
    }

    var formattedBadge: String {
        if let pct = formattedChangePercent {
            return "\(formattedPrice)  \(pct)"
        }
        return formattedPrice
    }

    func isStale(now: Date = Date(), maxAge: TimeInterval = 120) -> Bool {
        now.timeIntervalSince(fetchedAt) >= maxAge
    }
}

nonisolated struct StockSearchMatch: Identifiable, Equatable, Hashable, Sendable {
    let symbol: String
    let name: String
    let exchange: String?
    let quoteType: String?

    var id: String { symbol }

    var subtitle: String {
        var parts: [String] = [name]
        if let exchange, !exchange.isEmpty {
            parts.append(exchange)
        }
        if let quoteType, !quoteType.isEmpty {
            parts.append(quoteType)
        }
        return parts.joined(separator: " · ")
    }
}

nonisolated struct StockChartPoint: Equatable, Sendable {
    let timestamp: Date
    let close: Double
}

nonisolated struct StockChartData: Equatable, Sendable {
    let quote: StockQuote
    let range: StockChartRange
    let points: [StockChartPoint]
    let referenceClose: Double?
    let fetchedAt: Date

    var rangeChange: Double? {
        guard let reference = effectiveReferencePrice else { return quote.change }
        return quote.price - reference
    }

    var rangeChangePercent: Double? {
        guard let reference = effectiveReferencePrice, reference > 0 else { return quote.changePercent }
        return ((quote.price - reference) / reference) * 100.0
    }

    var isPositive: Bool {
        (rangeChange ?? 0) >= 0
    }

    var effectiveReferencePrice: Double? {
        if range == .oneDay {
            return quote.previousClose ?? referenceClose ?? points.first?.close
        }
        return points.first?.close ?? referenceClose ?? quote.previousClose
    }

    var minPrice: Double? {
        points.map(\.close).min()
    }

    var maxPrice: Double? {
        points.map(\.close).max()
    }

    func isStale(now: Date = Date(), maxAge: TimeInterval = 120) -> Bool {
        now.timeIntervalSince(fetchedAt) >= maxAge
    }
}

nonisolated enum StocksError: LocalizedError, Sendable {
    case invalidSymbol
    case invalidResponse
    case httpStatus(Int)
    case noData

    var errorDescription: String? {
        switch self {
        case .invalidSymbol: return "Invalid stock symbol."
        case .invalidResponse: return "Unexpected response from Yahoo Finance."
        case .httpStatus(let code):
            if code == 429 {
                return "Yahoo Finance rate limit reached. Try again shortly."
            }
            return "Yahoo Finance returned HTTP \(code)."
        case .noData: return "No quote data available for this symbol."
        }
    }
}

nonisolated enum StocksFormatter {
    static func currencySymbol(for code: String?) -> String? {
        guard let rawCode = code else { return nil }
        if rawCode == "GBp" { return "GBp " }
        switch rawCode.uppercased() {
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "CHF": return "CHF "
        case "CAD": return "CA$"
        case "AUD": return "A$"
        case "HKD": return "HK$"
        default: return nil
        }
    }

    static func formatPrice(_ value: Double, currency: String?) -> String {
        let absVal = abs(value)
        let fractionDigits: Int
        if absVal >= 1000 {
            fractionDigits = 2
        } else if absVal >= 1 {
            fractionDigits = 2
        } else if absVal >= 0.01 {
            fractionDigits = 4
        } else {
            fractionDigits = 6
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        let formattedNumber = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(fractionDigits)f", value)

        if let sym = currencySymbol(for: currency) {
            return "\(sym)\(formattedNumber)"
        }
        if let code = currency, !code.isEmpty {
            return "\(formattedNumber) \(code)"
        }
        return formattedNumber
    }

    static func formatSignedDelta(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        let absVal = abs(value)
        let fractionDigits = absVal >= 1 ? 2 : (absVal >= 0.01 ? 4 : 6)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        let formatted = formatter.string(from: NSNumber(value: absVal)) ?? String(format: "%.\(fractionDigits)f", absVal)
        return "\(sign)\(formatted)"
    }

    static func formatPercent(_ value: Double) -> String {
        let sign = value >= 0 ? "+" : "-"
        return String(format: "%@%.2f%%", sign, abs(value))
    }

    static func formatVolume(_ volume: Int64) -> String {
        let absVol = Double(abs(volume))
        if absVol >= 1_000_000_000 {
            return String(format: "%.2fB", absVol / 1_000_000_000)
        } else if absVol >= 1_000_000 {
            return String(format: "%.2fM", absVol / 1_000_000)
        } else if absVol >= 1_000 {
            return String(format: "%.1fK", absVol / 1_000)
        }
        return "\(volume)"
    }
}

nonisolated enum StocksLinks {
    static func yahooFinanceURL(for symbol: String) -> URL? {
        let trimmed = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "https://finance.yahoo.com/quote/\(encoded)")
    }

    static func appleStocksURL(for symbol: String) -> URL? {
        let trimmed = symbol.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "stocks"
        components.host = ""
        components.queryItems = [URLQueryItem(name: "symbol", value: trimmed)]
        return components.url
    }

    static var isAppleStocksInstalled: Bool {
        guard let url = URL(string: "stocks://") else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: url) != nil
    }
}

nonisolated enum StocksParser {
    private struct ChartEnvelope: Decodable {
        let chart: ChartBody?
    }

    private struct ChartBody: Decodable {
        let result: [ChartResult]?
    }

    private struct ChartResult: Decodable {
        let meta: ChartMeta
        let timestamp: [TimeInterval]?
        let indicators: ChartIndicators?
    }

    private struct ChartMeta: Decodable {
        let symbol: String?
        let shortName: String?
        let longName: String?
        let currency: String?
        let exchangeName: String?
        let instrumentType: String?
        let regularMarketPrice: Double?
        let chartPreviousClose: Double?
        let previousClose: Double?
        let regularMarketDayHigh: Double?
        let regularMarketDayLow: Double?
        let fiftyTwoWeekHigh: Double?
        let fiftyTwoWeekLow: Double?
        let regularMarketVolume: Int64?
        let regularMarketTime: TimeInterval?
    }

    private struct ChartIndicators: Decodable {
        let quote: [ChartIndicatorQuote]?
    }

    private struct ChartIndicatorQuote: Decodable {
        let close: [Double?]?
    }

    private struct SearchEnvelope: Decodable {
        let quotes: [SearchQuote]?
    }

    private struct SearchQuote: Decodable {
        let symbol: String?
        let shortname: String?
        let longname: String?
        let exchDisp: String?
        let exchange: String?
        let quoteType: String?
    }

    private static func normalizeName(_ value: String?) -> String? {
        guard let value else { return nil }
        let collapsed = value
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
    }

    static func parseChartResponse(
        _ data: Data,
        requestedSymbol: String,
        range: StockChartRange,
        now: Date = Date()
    ) throws -> StockChartData {
        let envelope = try JSONDecoder().decode(ChartEnvelope.self, from: data)
        guard let result = envelope.chart?.result?.first else {
            throw StocksError.noData
        }

        let meta = result.meta
        let timestamps = result.timestamp ?? []
        let closes = result.indicators?.quote?.first?.close ?? []
        var points: [StockChartPoint] = []
        points.reserveCapacity(min(timestamps.count, closes.count))
        for (ts, maybeClose) in zip(timestamps, closes) {
            if let close = maybeClose, close.isFinite {
                points.append(StockChartPoint(timestamp: Date(timeIntervalSince1970: ts), close: close))
            }
        }

        guard let price = meta.regularMarketPrice ?? points.last?.close else {
            throw StocksError.noData
        }

        let symbol = (meta.symbol?.isEmpty == false ? meta.symbol! : requestedSymbol).uppercased()
        let normalizedShortName = normalizeName(meta.shortName)
        let normalizedLongName = normalizeName(meta.longName)
        let shortName = normalizedShortName ?? normalizedLongName ?? symbol
        let referenceClose = meta.previousClose ?? meta.chartPreviousClose

        let quote = StockQuote(
            symbol: symbol,
            shortName: shortName,
            longName: normalizedLongName,
            currency: meta.currency,
            exchangeName: normalizeName(meta.exchangeName),
            instrumentType: meta.instrumentType,
            price: price,
            previousClose: referenceClose,
            dayHigh: meta.regularMarketDayHigh,
            dayLow: meta.regularMarketDayLow,
            fiftyTwoWeekHigh: meta.fiftyTwoWeekHigh,
            fiftyTwoWeekLow: meta.fiftyTwoWeekLow,
            volume: meta.regularMarketVolume,
            marketTime: meta.regularMarketTime.map { Date(timeIntervalSince1970: $0) },
            fetchedAt: now
        )

        return StockChartData(
            quote: quote,
            range: range,
            points: points,
            referenceClose: meta.chartPreviousClose ?? referenceClose,
            fetchedAt: now
        )
    }

    static func parseSearchResponse(_ data: Data) throws -> [StockSearchMatch] {
        let envelope = try JSONDecoder().decode(SearchEnvelope.self, from: data)
        var seen = Set<String>()
        var matches: [StockSearchMatch] = []
        for item in envelope.quotes ?? [] {
            guard let rawSymbol = item.symbol?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rawSymbol.isEmpty else { continue }
            let symbol = rawSymbol.uppercased()
            guard seen.insert(symbol).inserted else { continue }
            let name = normalizeName(item.shortname) ?? normalizeName(item.longname) ?? symbol
            let exchange = normalizeName(item.exchDisp) ?? normalizeName(item.exchange)
            matches.append(
                StockSearchMatch(
                    symbol: symbol,
                    name: name,
                    exchange: exchange,
                    quoteType: item.quoteType
                )
            )
        }
        return matches
    }
}

@Observable
final class StocksService {
    typealias DataFetcher = @Sendable (URL) async throws -> (Data, Int)

    private struct ChartCacheKey: Hashable {
        let symbol: String
        let range: StockChartRange
    }

    private struct DiskCachePayload: Codable {
        let quotes: [String: StockQuote]
    }

    private(set) var quotesBySymbol: [String: StockQuote] = [:]
    private(set) var isRefreshingWatchlist: Bool = false
    private(set) var watchlistError: String?

    var onQuotesUpdated: (() -> Void)?

    private var chartCache: [ChartCacheKey: StockChartData] = [:]
    private let cacheURL: URL?
    private let fetchData: DataFetcher
    private let maxConcurrentFetches = 4
    private let cacheTTL: TimeInterval = 120

    private nonisolated static let hosts = [
        "query1.finance.yahoo.com",
        "query2.finance.yahoo.com"
    ]

    static var defaultCacheURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return appSupport
            .appendingPathComponent("CmdBar", isDirectory: true)
            .appendingPathComponent("stocks-cache.json")
    }

    init(
        cacheURL: URL? = StocksService.defaultCacheURL,
        fetchData: DataFetcher? = nil
    ) {
        self.cacheURL = cacheURL
        self.fetchData = fetchData ?? Self.defaultFetchData
        if let cacheURL {
            self.quotesBySymbol = Self.loadFromDisk(at: cacheURL)
        }
    }

    func cachedQuote(for symbol: String) -> StockQuote? {
        quotesBySymbol[symbol.uppercased()]
    }

    func cachedChart(for symbol: String, range: StockChartRange) -> StockChartData? {
        chartCache[ChartCacheKey(symbol: symbol.uppercased(), range: range)]
    }

    func clearChartCache(for symbol: String? = nil) {
        if let symbol {
            let keySymbol = symbol.uppercased()
            chartCache = chartCache.filter { $0.key.symbol != keySymbol }
        } else {
            chartCache.removeAll()
        }
    }

    func removeCachedSymbol(_ symbol: String) {
        let normalized = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return }
        let removedQuote = quotesBySymbol.removeValue(forKey: normalized) != nil
        clearChartCache(for: normalized)
        if removedQuote {
            saveToDisk()
            onQuotesUpdated?()
        }
    }

    func pruneCache(keeping symbols: [String]) {
        let keep = Set(symbols.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() })
        let previousCount = quotesBySymbol.count
        quotesBySymbol = quotesBySymbol.filter { keep.contains($0.key) }
        chartCache = chartCache.filter { keep.contains($0.key.symbol) }
        if quotesBySymbol.count != previousCount {
            saveToDisk()
            onQuotesUpdated?()
        }
    }

    func refreshWatchlist(symbols: [String], force: Bool = false) async {
        let normalized = symbols
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
            .filter { !$0.isEmpty }
        guard !normalized.isEmpty else {
            watchlistError = nil
            return
        }

        let now = Date()
        let symbolsToFetch: [String]
        if force {
            symbolsToFetch = normalized
            clearChartCache()
        } else {
            symbolsToFetch = normalized.filter { symbol in
                guard let cached = quotesBySymbol[symbol] else { return true }
                return cached.isStale(now: now, maxAge: cacheTTL)
            }
        }

        guard !symbolsToFetch.isEmpty else { return }

        isRefreshingWatchlist = true
        watchlistError = nil

        let fetcher = self.fetchData
        let maxConcurrency = self.maxConcurrentFetches
        var updatedQuotes: [String: StockQuote] = [:]
        var lastError: String?

        await withTaskGroup(of: (String, Result<StockChartData, Error>).self) { group in
            var iterator = symbolsToFetch.makeIterator()
            var inFlight = 0

            while inFlight < maxConcurrency, let symbol = iterator.next() {
                inFlight += 1
                group.addTask {
                    let result = await Self.fetchChartRemote(symbol: symbol, range: .oneDay, fetcher: fetcher)
                    return (symbol, result)
                }
            }

            while let (symbol, result) = await group.next() {
                inFlight -= 1
                switch result {
                case .success(let chartData):
                    updatedQuotes[symbol] = chartData.quote
                    chartCache[ChartCacheKey(symbol: symbol, range: .oneDay)] = chartData
                case .failure(let error):
                    if !(error is CancellationError) {
                        lastError = error.localizedDescription
                    }
                }

                if let nextSymbol = iterator.next() {
                    inFlight += 1
                    group.addTask {
                        let result = await Self.fetchChartRemote(symbol: nextSymbol, range: .oneDay, fetcher: fetcher)
                        return (nextSymbol, result)
                    }
                }
            }
        }

        for (symbol, quote) in updatedQuotes {
            quotesBySymbol[symbol] = quote
        }

        if !updatedQuotes.isEmpty {
            saveToDisk()
            onQuotesUpdated?()
        }

        if updatedQuotes.isEmpty, let lastError {
            watchlistError = lastError
        }

        isRefreshingWatchlist = false
    }

    func fetchChart(
        symbol: String,
        range: StockChartRange,
        force: Bool = false,
        persistQuote: Bool = false
    ) async throws -> StockChartData {
        let normalized = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { throw StocksError.invalidSymbol }

        let key = ChartCacheKey(symbol: normalized, range: range)
        if !force, let cached = chartCache[key], !cached.isStale(maxAge: cacheTTL) {
            return cached
        }

        let result = await Self.fetchChartRemote(symbol: normalized, range: range, fetcher: fetchData)
        switch result {
        case .success(let chartData):
            chartCache[key] = chartData
            if persistQuote && (range == .oneDay || quotesBySymbol[normalized] == nil) {
                quotesBySymbol[normalized] = chartData.quote
                saveToDisk()
                onQuotesUpdated?()
            }
            return chartData
        case .failure(let error):
            throw error
        }
    }

    func searchSymbols(query: String) async throws -> [StockSearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let fetcher = self.fetchData
        var lastError: Error = StocksError.invalidResponse

        for host in Self.hosts {
            var components = URLComponents()
            components.scheme = "https"
            components.host = host
            components.path = "/v1/finance/search"
            components.queryItems = [
                URLQueryItem(name: "q", value: trimmed),
                URLQueryItem(name: "quotesCount", value: "8"),
                URLQueryItem(name: "newsCount", value: "0")
            ]
            guard let url = components.url else { continue }

            do {
                let (data, statusCode) = try await fetcher(url)
                if statusCode == 200 {
                    return try StocksParser.parseSearchResponse(data)
                }
                lastError = StocksError.httpStatus(statusCode)
                if statusCode < 500 && statusCode != 429 {
                    throw lastError
                }
            } catch {
                if error is CancellationError { throw error }
                lastError = error
            }
        }

        throw lastError
    }

    private nonisolated static func fetchChartRemote(
        symbol: String,
        range: StockChartRange,
        fetcher: DataFetcher
    ) async -> Result<StockChartData, Error> {
        guard let encodedSymbol = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return .failure(StocksError.invalidSymbol)
        }

        var lastError: Error = StocksError.invalidResponse
        for host in hosts {
            var components = URLComponents()
            components.scheme = "https"
            components.host = host
            components.percentEncodedPath = "/v8/finance/chart/\(encodedSymbol)"
            components.queryItems = [
                URLQueryItem(name: "range", value: range.yahooRange),
                URLQueryItem(name: "interval", value: range.yahooInterval)
            ]
            guard let url = components.url else { continue }

            do {
                let (data, statusCode) = try await fetcher(url)
                if statusCode == 200 {
                    let parsed = try StocksParser.parseChartResponse(data, requestedSymbol: symbol, range: range)
                    return .success(parsed)
                }
                lastError = StocksError.httpStatus(statusCode)
                if statusCode < 500 && statusCode != 429 {
                    return .failure(lastError)
                }
            } catch {
                if error is CancellationError {
                    return .failure(error)
                }
                lastError = error
            }
        }

        return .failure(lastError)
    }

    private nonisolated static func defaultFetchData(url: URL) async throws -> (Data, Int) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw StocksError.invalidResponse
        }
        return (data, http.statusCode)
    }

    private func saveToDisk() {
        guard let cacheURL else { return }
        let payload = DiskCachePayload(quotes: quotesBySymbol)
        do {
            try FileManager.default.createDirectory(
                at: cacheURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(payload)
            try data.write(to: cacheURL, options: .atomic)
        } catch {
            // Non-fatal: in-memory cache still holds the quotes.
        }
    }

    private static func loadFromDisk(at url: URL) -> [String: StockQuote] {
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(DiskCachePayload.self, from: data) else {
            return [:]
        }
        return payload.quotes
    }
}
