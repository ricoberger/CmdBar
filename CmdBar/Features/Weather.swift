import AppKit
import Foundation
import Observation

// MARK: - Units

nonisolated enum WeatherUnits: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case metric
    case imperial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .metric: return "Metric (°C, km/h)"
        case .imperial: return "Imperial (°F, mph)"
        }
    }

    var resolvedIsImperial: Bool {
        switch self {
        case .system:
            return Locale.current.measurementSystem == .us
        case .metric:
            return false
        case .imperial:
            return true
        }
    }

    var temperatureUnitSymbol: String {
        resolvedIsImperial ? "°F" : "°C"
    }

    var windSpeedUnitSymbol: String {
        resolvedIsImperial ? "mph" : "km/h"
    }

    func convertTemperature(_ celsius: Double) -> Double {
        resolvedIsImperial ? (celsius * 9.0 / 5.0 + 32.0) : celsius
    }

    func convertWindSpeed(_ kmh: Double) -> Double {
        resolvedIsImperial ? (kmh * 0.621371) : kmh
    }

    func formatTemperature(_ celsius: Double, includeUnit: Bool = false) -> String {
        let rounded = Int(convertTemperature(celsius).rounded())
        return includeUnit ? "\(rounded)\(temperatureUnitSymbol)" : "\(rounded)°"
    }

    func formatWindSpeed(_ kmh: Double) -> String {
        let rounded = Int(convertWindSpeed(kmh).rounded())
        return "\(rounded) \(windSpeedUnitSymbol)"
    }

    static func compassDirection(fromDegrees degrees: Double) -> String {
        let directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let normalized = ((degrees.truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360)
        let index = Int((normalized + 22.5) / 45.0) % directions.count
        return directions[index]
    }
}

// MARK: - WMO Condition Mapping

nonisolated struct WeatherCondition: Equatable, Hashable, Sendable {
    let code: Int
    let description: String
    let symbolName: String

    static func from(wmoCode: Int, isDay: Bool = true) -> WeatherCondition {
        switch wmoCode {
        case 0:
            return WeatherCondition(
                code: wmoCode,
                description: "Clear",
                symbolName: isDay ? "sun.max" : "moon.stars"
            )
        case 1:
            return WeatherCondition(
                code: wmoCode,
                description: "Mainly Clear",
                symbolName: isDay ? "sun.max" : "moon.stars"
            )
        case 2:
            return WeatherCondition(
                code: wmoCode,
                description: "Partly Cloudy",
                symbolName: isDay ? "cloud.sun" : "cloud.moon"
            )
        case 3:
            return WeatherCondition(
                code: wmoCode,
                description: "Overcast",
                symbolName: "cloud"
            )
        case 45, 48:
            return WeatherCondition(
                code: wmoCode,
                description: wmoCode == 48 ? "Rime Fog" : "Fog",
                symbolName: "cloud.fog"
            )
        case 51, 53, 55:
            let label = wmoCode == 51 ? "Light Drizzle" : (wmoCode == 55 ? "Dense Drizzle" : "Drizzle")
            return WeatherCondition(
                code: wmoCode,
                description: label,
                symbolName: "cloud.drizzle"
            )
        case 56, 57:
            return WeatherCondition(
                code: wmoCode,
                description: "Freezing Drizzle",
                symbolName: "cloud.sleet"
            )
        case 61, 63, 65:
            let label = wmoCode == 61 ? "Light Rain" : (wmoCode == 65 ? "Heavy Rain" : "Rain")
            let symbol = wmoCode == 65 ? "cloud.heavyrain" : "cloud.rain"
            return WeatherCondition(
                code: wmoCode,
                description: label,
                symbolName: symbol
            )
        case 66, 67:
            return WeatherCondition(
                code: wmoCode,
                description: "Freezing Rain",
                symbolName: "cloud.sleet"
            )
        case 71, 73, 75:
            let label = wmoCode == 71 ? "Light Snow" : (wmoCode == 75 ? "Heavy Snow" : "Snow")
            return WeatherCondition(
                code: wmoCode,
                description: label,
                symbolName: "cloud.snow"
            )
        case 77:
            return WeatherCondition(
                code: wmoCode,
                description: "Snow Grains",
                symbolName: "cloud.snow"
            )
        case 80, 81, 82:
            let label = wmoCode == 82 ? "Heavy Showers" : "Rain Showers"
            let symbol = wmoCode == 82 ? "cloud.heavyrain" : "cloud.rain"
            return WeatherCondition(
                code: wmoCode,
                description: label,
                symbolName: symbol
            )
        case 85, 86:
            return WeatherCondition(
                code: wmoCode,
                description: "Snow Showers",
                symbolName: "cloud.snow"
            )
        case 95:
            return WeatherCondition(
                code: wmoCode,
                description: "Thunderstorm",
                symbolName: "cloud.bolt.rain"
            )
        case 96, 99:
            return WeatherCondition(
                code: wmoCode,
                description: "Thunderstorm with Hail",
                symbolName: "cloud.bolt.rain"
            )
        default:
            return WeatherCondition(
                code: wmoCode,
                description: "Unknown",
                symbolName: "cloud"
            )
        }
    }
}

// MARK: - Models

nonisolated struct WeatherSavedLocation: Identifiable, Codable, Equatable, Hashable, Sendable {
    let id: String
    let name: String
    let admin1: String?
    let country: String?
    let countryCode: String?
    let latitude: Double
    let longitude: Double
    let timezone: String?

    var cacheKey: String {
        Self.makeCacheKey(latitude: latitude, longitude: longitude)
    }

    var subtitle: String {
        var parts: [String] = []
        if let admin1 = admin1?.trimmingCharacters(in: .whitespacesAndNewlines),
           !admin1.isEmpty,
           admin1.caseInsensitiveCompare(name) != .orderedSame {
            parts.append(admin1)
        }
        if let country = country?.trimmingCharacters(in: .whitespacesAndNewlines),
           !country.isEmpty {
            parts.append(country)
        }
        return parts.joined(separator: ", ")
    }

    var displayTitle: String {
        if subtitle.isEmpty {
            return name
        }
        return "\(name), \(subtitle)"
    }

    var appleWeatherURL: URL? {
        Self.makeAppleWeatherURL(latitude: latitude, longitude: longitude)
    }

    static func makeCacheKey(latitude: Double, longitude: Double) -> String {
        String(format: "%.3f,%.3f", latitude, longitude)
    }

    static func makeAppleWeatherURL(latitude: Double, longitude: Double) -> URL? {
        let lat = String(format: "%.4f", latitude)
        let lon = String(format: "%.4f", longitude)
        return URL(string: "https://weather.apple.com/?lat=\(lat)&long=\(lon)")
    }

    static func currentLocation(from snapshot: CurrentLocationSnapshot) -> WeatherSavedLocation {
        let cityName = snapshot.locality?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (cityName?.isEmpty == false) ? cityName! : "Current Location"
        return WeatherSavedLocation(
            id: "current-location",
            name: name,
            admin1: nil,
            country: nil,
            countryCode: nil,
            latitude: snapshot.latitude,
            longitude: snapshot.longitude,
            timezone: TimeZone.current.identifier
        )
    }
}

nonisolated struct WeatherCurrent: Codable, Equatable, Hashable, Sendable {
    let temperatureC: Double
    let apparentTemperatureC: Double
    let humidityPercent: Int
    let windSpeedKmh: Double
    let windDirectionDegrees: Double
    let weatherCode: Int
    let isDay: Bool

    var condition: WeatherCondition {
        WeatherCondition.from(wmoCode: weatherCode, isDay: isDay)
    }
}

nonisolated struct WeatherHourlyPoint: Identifiable, Codable, Equatable, Hashable, Sendable {
    let time: String
    let temperatureC: Double
    let precipitationProbability: Int
    let weatherCode: Int
    let isDay: Bool

    var id: String { time }

    var condition: WeatherCondition {
        WeatherCondition.from(wmoCode: weatherCode, isDay: isDay)
    }

    func hourLabel(isFirst: Bool) -> String {
        if isFirst {
            return "Now"
        }
        guard let tIndex = time.firstIndex(of: "T") else { return time }
        let hm = String(time[time.index(after: tIndex)...])
        return String(hm.prefix(5))
    }
}

nonisolated struct WeatherDailyPoint: Identifiable, Codable, Equatable, Hashable, Sendable {
    let date: String
    let weatherCode: Int
    let temperatureMaxC: Double
    let temperatureMinC: Double
    let precipitationProbabilityMax: Int
    let sunrise: String?
    let sunset: String?
    let uvIndexMax: Double?

    var id: String { date }

    var condition: WeatherCondition {
        WeatherCondition.from(wmoCode: weatherCode, isDay: true)
    }

    func dayLabel(index: Int) -> String {
        if index == 0 { return "Today" }
        if index == 1 { return "Tomorrow" }
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let parsed = parser.date(from: date) else { return date }
        let out = DateFormatter()
        out.dateFormat = "EEE"
        return out.string(from: parsed)
    }

    var sunriseTimeText: String? {
        Self.extractTimePart(from: sunrise)
    }

    var sunsetTimeText: String? {
        Self.extractTimePart(from: sunset)
    }

    private static func extractTimePart(from isoLocal: String?) -> String? {
        guard let isoLocal, let tIndex = isoLocal.firstIndex(of: "T") else { return nil }
        let timePart = String(isoLocal[isoLocal.index(after: tIndex)...])
        return String(timePart.prefix(5))
    }
}

nonisolated struct WeatherForecast: Codable, Equatable, Hashable, Sendable {
    let locationKey: String
    let latitude: Double
    let longitude: Double
    let timezone: String
    let utcOffsetSeconds: Int
    let currentTimeISO: String?
    let current: WeatherCurrent
    let hourly: [WeatherHourlyPoint]
    let daily: [WeatherDailyPoint]
    let fetchedAt: Date

    var today: WeatherDailyPoint? {
        daily.first
    }

    var appleWeatherURL: URL? {
        WeatherSavedLocation.makeAppleWeatherURL(latitude: latitude, longitude: longitude)
    }

    func localTimeText(now: Date = Date()) -> String? {
        let tz = TimeZone(identifier: timezone) ?? TimeZone(secondsFromGMT: utcOffsetSeconds)
        guard let tz else { return nil }
        let formatter = DateFormatter()
        formatter.timeZone = tz
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: now)
    }

    func summaryText(locationName: String, units: WeatherUnits) -> String {
        let temp = units.formatTemperature(current.temperatureC, includeUnit: true)
        let cond = current.condition.description
        if let today {
            let high = units.formatTemperature(today.temperatureMaxC)
            let low = units.formatTemperature(today.temperatureMinC)
            return "\(locationName): \(temp), \(cond) (H: \(high) / L: \(low))"
        }
        return "\(locationName): \(temp), \(cond)"
    }

    func subtitleText(units: WeatherUnits) -> String {
        var parts: [String] = [current.condition.description]
        if let today {
            let high = units.formatTemperature(today.temperatureMaxC)
            let low = units.formatTemperature(today.temperatureMinC)
            parts.append("H: \(high)  L: \(low)")
        }
        return parts.joined(separator: " · ")
    }
}

nonisolated enum WeatherError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case decodingFailed
    case locationNotFound(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid weather request URL."
        case .httpStatus(let code):
            return "Weather service returned HTTP \(code)."
        case .decodingFailed:
            return "Could not decode weather data."
        case .locationNotFound(let query):
            return "Could not find weather location for \"\(query)\"."
        }
    }
}

// MARK: - Open-Meteo Wire Models

private nonisolated struct OpenMeteoForecastResponse: Decodable {
    let latitude: Double
    let longitude: Double
    let utcOffsetSeconds: Int?
    let timezone: String?
    let current: CurrentPayload
    let hourly: HourlyPayload?
    let daily: DailyPayload?

    enum CodingKeys: String, CodingKey {
        case latitude
        case longitude
        case utcOffsetSeconds = "utc_offset_seconds"
        case timezone
        case current
        case hourly
        case daily
    }

    struct CurrentPayload: Decodable {
        let time: String?
        let temperature2m: Double
        let relativeHumidity2m: Int?
        let apparentTemperature: Double?
        let isDay: Int?
        let weatherCode: Int
        let windSpeed10m: Double?
        let windDirection10m: Double?

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case relativeHumidity2m = "relative_humidity_2m"
            case apparentTemperature = "apparent_temperature"
            case isDay = "is_day"
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
        }
    }

    struct HourlyPayload: Decodable {
        let time: [String]
        let temperature2m: [Double]
        let precipitationProbability: [Int?]?
        let weatherCode: [Int]
        let isDay: [Int]?

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
            case isDay = "is_day"
        }
    }

    struct DailyPayload: Decodable {
        let time: [String]
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        let sunrise: [String]?
        let sunset: [String]?
        let uvIndexMax: [Double?]?
        let precipitationProbabilityMax: [Int?]?

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
            case sunrise
            case sunset
            case uvIndexMax = "uv_index_max"
            case precipitationProbabilityMax = "precipitation_probability_max"
        }
    }
}

private nonisolated struct OpenMeteoGeocodingResponse: Decodable {
    let results: [ResultItem]?

    struct ResultItem: Decodable {
        let id: Int
        let name: String
        let latitude: Double
        let longitude: Double
        let countryCode: String?
        let country: String?
        let admin1: String?
        let timezone: String?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case latitude
            case longitude
            case countryCode = "country_code"
            case country
            case admin1
            case timezone
        }
    }
}

// MARK: - WeatherService

@Observable
final class WeatherService {
    nonisolated static let cacheTTL: TimeInterval = 15 * 60

    private(set) var forecasts: [String: WeatherForecast] = [:]

    private let session: URLSession
    private let cacheURL: URL?

    init(
        cacheURL: URL? = WeatherService.defaultCacheURL(),
        session: URLSession = .shared
    ) {
        self.cacheURL = cacheURL
        self.session = session
        loadCache()
    }

    static func defaultCacheURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("CmdBar", isDirectory: true)
            .appendingPathComponent("weather-cache.json")
    }

    func cachedForecast(for location: WeatherSavedLocation) -> WeatherForecast? {
        forecasts[location.cacheKey]
    }

    func isFresh(_ forecast: WeatherForecast, now: Date = Date()) -> Bool {
        now.timeIntervalSince(forecast.fetchedAt) < Self.cacheTTL
    }

    func fetchForecast(
        for location: WeatherSavedLocation,
        forceRefresh: Bool = false
    ) async throws -> WeatherForecast {
        let key = location.cacheKey
        if !forceRefresh, let cached = forecasts[key], isFresh(cached) {
            return cached
        }

        let url = try Self.makeForecastURL(latitude: location.latitude, longitude: location.longitude)
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw WeatherError.httpStatus(http.statusCode)
        }

        let forecast = try Self.decodeForecastResponse(data: data, locationKey: key, fetchedAt: Date())
        forecasts[key] = forecast
        saveCache()
        return forecast
    }

    func fetchForecasts(
        for locations: [WeatherSavedLocation],
        forceRefresh: Bool = false
    ) async -> [String: WeatherForecast] {
        var results: [String: WeatherForecast] = [:]
        var toFetch: [WeatherSavedLocation] = []

        for location in locations {
            let key = location.cacheKey
            if !forceRefresh, let cached = forecasts[key], isFresh(cached) {
                results[key] = cached
            } else {
                toFetch.append(location)
            }
        }

        guard !toFetch.isEmpty else { return results }

        let session = self.session
        let fetched: [(String, WeatherForecast)] = await withTaskGroup(of: (String, WeatherForecast)?.self) { group in
            for location in toFetch {
                let key = location.cacheKey
                let lat = location.latitude
                let lon = location.longitude
                group.addTask {
                    guard let url = try? Self.makeForecastURL(latitude: lat, longitude: lon) else {
                        return nil
                    }
                    do {
                        let (data, response) = try await session.data(from: url)
                        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                            return nil
                        }
                        let forecast = try Self.decodeForecastResponse(data: data, locationKey: key, fetchedAt: Date())
                        return (key, forecast)
                    } catch {
                        return nil
                    }
                }
            }

            var collected: [(String, WeatherForecast)] = []
            for await pair in group {
                if let pair {
                    collected.append(pair)
                }
            }
            return collected
        }

        if !fetched.isEmpty {
            for (key, forecast) in fetched {
                forecasts[key] = forecast
                results[key] = forecast
            }
            saveCache()
        }

        return results
    }

    func searchLocations(query: String, count: Int = 8) async throws -> [WeatherSavedLocation] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let url = try Self.makeGeocodingURL(query: trimmed, count: count)
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw WeatherError.httpStatus(http.statusCode)
        }
        return try Self.decodeGeocodingResponse(data: data)
    }

    func pruneCache(keeping keys: Set<String>) {
        let originalCount = forecasts.count
        forecasts = forecasts.filter { keys.contains($0.key) }
        if forecasts.count != originalCount {
            saveCache()
        }
    }

    // MARK: - Persistence

    private func loadCache() {
        guard let cacheURL,
              let data = try? Data(contentsOf: cacheURL),
              let decoded = try? JSONDecoder().decode([String: WeatherForecast].self, from: data)
        else { return }
        forecasts = decoded
    }

    private func saveCache() {
        guard let cacheURL else { return }
        let snapshot = forecasts
        Task.detached(priority: .utility) {
            do {
                let dir = cacheURL.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: cacheURL, options: .atomic)
            } catch {
                // Best-effort cache write
            }
        }
    }

    // MARK: - Pure URL & Decoding Helpers

    nonisolated static func makeForecastURL(latitude: Double, longitude: Double) throws -> URL {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(
                name: "current",
                value: "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m,wind_direction_10m"
            ),
            URLQueryItem(
                name: "hourly",
                value: "temperature_2m,precipitation_probability,weather_code,is_day"
            ),
            URLQueryItem(
                name: "daily",
                value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max"
            ),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "7"),
        ]
        guard let url = components?.url else { throw WeatherError.invalidURL }
        return url
    }

    nonisolated static func makeGeocodingURL(query: String, count: Int = 8) throws -> URL {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "\(max(1, min(count, 20)))"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json"),
        ]
        guard let url = components?.url else { throw WeatherError.invalidURL }
        return url
    }

    nonisolated static func decodeForecastResponse(
        data: Data,
        locationKey: String,
        fetchedAt: Date = Date()
    ) throws -> WeatherForecast {
        let payload: OpenMeteoForecastResponse
        do {
            payload = try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
        } catch {
            throw WeatherError.decodingFailed
        }

        let current = WeatherCurrent(
            temperatureC: payload.current.temperature2m,
            apparentTemperatureC: payload.current.apparentTemperature ?? payload.current.temperature2m,
            humidityPercent: payload.current.relativeHumidity2m ?? 0,
            windSpeedKmh: payload.current.windSpeed10m ?? 0,
            windDirectionDegrees: payload.current.windDirection10m ?? 0,
            weatherCode: payload.current.weatherCode,
            isDay: (payload.current.isDay ?? 1) != 0
        )

        var hourlyPoints: [WeatherHourlyPoint] = []
        if let hourly = payload.hourly {
            let count = min(hourly.time.count, hourly.temperature2m.count, hourly.weatherCode.count)
            let startIndex: Int
            if let currentTime = payload.current.time {
                let currentHourPrefix = String(currentTime.prefix(13)) // "YYYY-MM-DDTHH"
                if let exact = hourly.time.firstIndex(where: { $0.hasPrefix(currentHourPrefix) }) {
                    startIndex = exact
                } else if let next = hourly.time.firstIndex(where: { $0 >= currentTime }) {
                    startIndex = next
                } else {
                    startIndex = 0
                }
            } else {
                startIndex = 0
            }

            let endIndex = min(count, startIndex + 24)
            if startIndex < endIndex {
                for i in startIndex..<endIndex {
                    let precip = (hourly.precipitationProbability != nil && i < hourly.precipitationProbability!.count)
                        ? (hourly.precipitationProbability![i] ?? 0)
                        : 0
                    let isDayVal = (hourly.isDay != nil && i < hourly.isDay!.count)
                        ? (hourly.isDay![i] != 0)
                        : true
                    hourlyPoints.append(
                        WeatherHourlyPoint(
                            time: hourly.time[i],
                            temperatureC: hourly.temperature2m[i],
                            precipitationProbability: precip,
                            weatherCode: hourly.weatherCode[i],
                            isDay: isDayVal
                        )
                    )
                }
            }
        }

        var dailyPoints: [WeatherDailyPoint] = []
        if let daily = payload.daily {
            let count = min(
                daily.time.count,
                daily.weatherCode.count,
                daily.temperature2mMax.count,
                daily.temperature2mMin.count
            )
            for i in 0..<count {
                let sunrise = (daily.sunrise != nil && i < daily.sunrise!.count) ? daily.sunrise![i] : nil
                let sunset = (daily.sunset != nil && i < daily.sunset!.count) ? daily.sunset![i] : nil
                let uv = (daily.uvIndexMax != nil && i < daily.uvIndexMax!.count) ? daily.uvIndexMax![i] : nil
                let precip = (daily.precipitationProbabilityMax != nil && i < daily.precipitationProbabilityMax!.count)
                    ? (daily.precipitationProbabilityMax![i] ?? 0)
                    : 0
                dailyPoints.append(
                    WeatherDailyPoint(
                        date: daily.time[i],
                        weatherCode: daily.weatherCode[i],
                        temperatureMaxC: daily.temperature2mMax[i],
                        temperatureMinC: daily.temperature2mMin[i],
                        precipitationProbabilityMax: precip,
                        sunrise: sunrise,
                        sunset: sunset,
                        uvIndexMax: uv
                    )
                )
            }
        }

        return WeatherForecast(
            locationKey: locationKey,
            latitude: payload.latitude,
            longitude: payload.longitude,
            timezone: payload.timezone ?? "UTC",
            utcOffsetSeconds: payload.utcOffsetSeconds ?? 0,
            currentTimeISO: payload.current.time,
            current: current,
            hourly: hourlyPoints,
            daily: dailyPoints,
            fetchedAt: fetchedAt
        )
    }

    nonisolated static func decodeGeocodingResponse(data: Data) throws -> [WeatherSavedLocation] {
        let payload: OpenMeteoGeocodingResponse
        do {
            payload = try JSONDecoder().decode(OpenMeteoGeocodingResponse.self, from: data)
        } catch {
            throw WeatherError.decodingFailed
        }

        return (payload.results ?? []).map { item in
            WeatherSavedLocation(
                id: "geo:\(item.id)",
                name: item.name,
                admin1: item.admin1,
                country: item.country,
                countryCode: item.countryCode,
                latitude: item.latitude,
                longitude: item.longitude,
                timezone: item.timezone
            )
        }
    }
}
