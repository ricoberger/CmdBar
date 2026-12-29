import AppKit
import CoreLocation
import Foundation
import MapKit
import Observation

// MARK: - Enums & Access State

nonisolated enum MapsViewMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case places
    case directions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .places: return "Places"
        case .directions: return "Directions"
        }
    }

    var symbolName: String {
        switch self {
        case .places: return "mappin.and.ellipse"
        case .directions: return "arrow.triangle.turn.up.right.diamond"
        }
    }
}

nonisolated enum MapsTransportMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case driving
    case walking
    case transit
    case cycling

    var id: String { rawValue }

    var title: String {
        switch self {
        case .driving: return "Driving"
        case .walking: return "Walking"
        case .transit: return "Transit"
        case .cycling: return "Cycling"
        }
    }

    var symbolName: String {
        switch self {
        case .driving: return "car"
        case .walking: return "figure.walk"
        case .transit: return "tram"
        case .cycling: return "bicycle"
        }
    }

    var mkTransportType: MKDirectionsTransportType {
        switch self {
        case .driving: return .automobile
        case .walking: return .walking
        case .transit: return .transit
        case .cycling: return .cycling
        }
    }

    var appleMapsDirFlag: String {
        switch self {
        case .driving: return "d"
        case .walking: return "w"
        case .transit: return "r"
        case .cycling: return "c"
        }
    }

    static func parse(_ raw: String) -> MapsTransportMode? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "driving", "drive", "car", "auto", "automobile":
            return .driving
        case "walking", "walk", "foot", "pedestrian":
            return .walking
        case "transit", "public_transit", "public transit", "train", "bus", "subway":
            return .transit
        case "cycling", "cycle", "bike", "bicycle", "biking":
            return .cycling
        default:
            return nil
        }
    }
}

nonisolated enum LocationAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

// MARK: - Data Models

nonisolated struct MapCoordinate: Equatable, Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

nonisolated struct MapPlace: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let formattedAddress: String
    let category: String?
    let symbolName: String
    let phoneNumber: String?
    let url: URL?
    let latitude: Double
    let longitude: Double
    let timeZoneIdentifier: String?
    let distanceMeters: Double?
    let isCurrentLocation: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var copyAddressText: String {
        if !formattedAddress.isEmpty {
            return formattedAddress
        }
        return name
    }

    var subtitleText: String {
        var parts: [String] = []
        if !formattedAddress.isEmpty, formattedAddress != name {
            parts.append(formattedAddress)
        } else if let category, !category.isEmpty {
            parts.append(category)
        }
        if let distanceMeters {
            parts.append(MapsFormatting.formatDistance(distanceMeters))
        }
        return parts.joined(separator: " · ")
    }

    var appleMapsURL: URL? {
        MapsFormatting.appleMapsPlaceURL(
            name: name,
            latitude: latitude,
            longitude: longitude,
            address: formattedAddress.isEmpty ? nil : formattedAddress
        )
    }
}

nonisolated struct MapPlaceSuggestion: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let subtitle: String

    var fullQuery: String {
        let trimmedSubtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedSubtitle.isEmpty || trimmedSubtitle.localizedCaseInsensitiveContains("Search Nearby") {
            return title
        }
        return "\(title), \(trimmedSubtitle)"
    }
}

nonisolated struct MapRouteStep: Identifiable, Equatable, Sendable {
    let id: String
    let instructions: String
    let distanceMeters: Double
    let notice: String?
}

nonisolated struct MapRouteOption: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let transportMode: MapsTransportMode
    let distanceMeters: Double
    let expectedTravelTime: TimeInterval
    let expectedDepartureDate: Date?
    let expectedArrivalDate: Date?
    let advisoryNotices: [String]
    let hasTolls: Bool
    let hasHighways: Bool
    let polylineCoordinates: [MapCoordinate]
    let steps: [MapRouteStep]

    var formattedDuration: String {
        MapsFormatting.formatDuration(expectedTravelTime)
    }

    var formattedDistance: String {
        MapsFormatting.formatDistance(distanceMeters)
    }

    func copySummary(originName: String, destinationName: String, locale: Locale = .current) -> String {
        MapsFormatting.directionsSummary(
            origin: originName,
            destination: destinationName,
            route: self,
            locale: locale
        )
    }
}

nonisolated struct MapDirectionsResult: Equatable, Sendable {
    let origin: MapPlace
    let destination: MapPlace
    let transportMode: MapsTransportMode
    let routes: [MapRouteOption]
}

nonisolated struct CurrentLocationSnapshot: Codable, Equatable, Sendable {
    let latitude: Double
    let longitude: Double
    let formattedAddress: String?
    let locality: String?
    let country: String?
    let capturedAt: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    func asMapPlace() -> MapPlace {
        MapPlace(
            id: "current-location",
            name: "Current Location",
            formattedAddress: formattedAddress ?? "\(String(format: "%.5f", latitude)), \(String(format: "%.5f", longitude))",
            category: nil,
            symbolName: "location.fill",
            phoneNumber: nil,
            url: nil,
            latitude: latitude,
            longitude: longitude,
            timeZoneIdentifier: TimeZone.current.identifier,
            distanceMeters: 0,
            isCurrentLocation: true
        )
    }
}

nonisolated enum MapsError: LocalizedError, Sendable {
    case emptyQuery
    case placeNotFound(String)
    case locationUnavailable
    case directionsUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .emptyQuery:
            return "Enter a place or address to search."
        case .placeNotFound(let query):
            return "Could not find \"\(query)\"."
        case .locationUnavailable:
            return "Location Services access is required to use your current location, or enter an origin address."
        case .directionsUnavailable(let message):
            return message
        }
    }
}

// MARK: - Formatting & Pure Helpers

nonisolated enum MapsFormatting {
    static let currentLocationTokens: Set<String> = [
        "",
        "current location",
        "my location",
        "here",
        "me",
        "current",
    ]

    static func isCurrentLocationQuery(_ query: String?) -> Bool {
        guard let query else { return true }
        return currentLocationTokens.contains(query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    static func parseCoordinateString(_ query: String) -> MapCoordinate? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2,
              let lat = Double(parts[0]),
              let lon = Double(parts[1]),
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        return MapCoordinate(latitude: lat, longitude: lon)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        if totalSeconds < 60 {
            return "< 1 min"
        }
        let totalMinutes = Int((seconds / 60.0).rounded())
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return "\(minutes) min"
        }
        if minutes == 0 {
            return "\(hours)h"
        }
        return "\(hours)h \(minutes)m"
    }

    static func formatDistance(_ meters: Double, locale: Locale = .current) -> String {
        let measurement = Measurement(value: max(0, meters), unit: UnitLength.meters)
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .naturalScale
        formatter.unitStyle = .medium
        let numberFormatter = NumberFormatter()
        numberFormatter.locale = locale
        numberFormatter.maximumFractionDigits = meters >= 1000 ? 1 : 0
        formatter.numberFormatter = numberFormatter
        return formatter.string(from: measurement)
    }

    static func directionsSummary(
        origin: String,
        destination: String,
        route: MapRouteOption,
        locale: Locale = .current
    ) -> String {
        let distance = formatDistance(route.distanceMeters, locale: locale)
        let duration = formatDuration(route.expectedTravelTime)
        var parts = ["\(origin) → \(destination)", duration]
        if route.distanceMeters > 0 {
            parts.append(distance)
        }
        parts.append(route.transportMode.title)
        return parts.joined(separator: " · ")
    }

    static func appleMapsPlaceURL(
        name: String,
        latitude: Double,
        longitude: Double,
        address: String?
    ) -> URL? {
        var components = URLComponents()
        components.scheme = "maps"
        components.queryItems = [
            URLQueryItem(name: "q", value: name),
            URLQueryItem(name: "ll", value: String(format: "%.6f,%.6f", latitude, longitude)),
        ]
        if let address, !address.isEmpty {
            components.queryItems?.append(URLQueryItem(name: "address", value: address))
        }
        return components.url
    }

    static func appleMapsDirectionsURL(
        origin: MapPlace,
        destination: MapPlace,
        transportMode: MapsTransportMode
    ) -> URL? {
        var components = URLComponents()
        components.scheme = "maps"
        var items: [URLQueryItem] = []
        if !origin.isCurrentLocation {
            let saddr = origin.formattedAddress.isEmpty
                ? String(format: "%.6f,%.6f", origin.latitude, origin.longitude)
                : origin.formattedAddress
            items.append(URLQueryItem(name: "saddr", value: saddr))
        }
        let daddr = destination.formattedAddress.isEmpty
            ? String(format: "%.6f,%.6f", destination.latitude, destination.longitude)
            : destination.formattedAddress
        items.append(URLQueryItem(name: "daddr", value: daddr))
        items.append(URLQueryItem(name: "dirflg", value: transportMode.appleMapsDirFlag))
        components.queryItems = items
        return components.url
    }

    static func categoryInfo(for category: MKPointOfInterestCategory?) -> (label: String?, symbol: String) {
        guard let category else { return (nil, "mappin") }
        switch category {
        case .airport: return ("Airport", "airplane")
        case .bakery: return ("Bakery", "birthday.cake")
        case .bank, .atm: return ("Bank", "banknote")
        case .beach: return ("Beach", "beach.umbrella")
        case .brewery, .nightlife, .winery: return ("Bar", "wineglass")
        case .cafe: return ("Cafe", "cup.and.saucer")
        case .campground: return ("Campground", "tent")
        case .carRental, .evCharger, .gasStation, .parking: return ("Auto", "car")
        case .fitnessCenter: return ("Fitness", "figure.run")
        case .foodMarket: return ("Grocery", "cart")
        case .hospital, .pharmacy: return ("Health", "cross.case")
        case .hotel: return ("Hotel", "bed.double")
        case .library: return ("Library", "books.vertical")
        case .movieTheater, .theater: return ("Entertainment", "theatermasks")
        case .museum: return ("Museum", "building.columns")
        case .nationalPark, .park: return ("Park", "leaf")
        case .postOffice: return ("Post Office", "envelope")
        case .publicTransport: return ("Transit", "tram")
        case .restaurant: return ("Restaurant", "fork.knife")
        case .school, .university: return ("Education", "graduationcap")
        case .stadium: return ("Stadium", "sportscourt")
        case .store: return ("Store", "bag")
        default:
            let raw = category.rawValue
                .replacingOccurrences(of: "MKPOICategory", with: "")
            let spaced = raw.replacingOccurrences(
                of: "([a-z])([A-Z])",
                with: "$1 $2",
                options: .regularExpression
            )
            return (spaced.isEmpty ? nil : spaced, "mappin")
        }
    }
}

// MARK: - MapsManager

@MainActor
@Observable
final class MapsManager: NSObject {
    // Places state
    private(set) var places: [MapPlace] = []
    private(set) var isSearchingPlaces = false
    private(set) var placesError: String?
    var onPlacesUpdated: (() -> Void)?

    // Directions state
    private(set) var directionsResult: MapDirectionsResult?
    private(set) var isCalculatingDirections = false
    private(set) var directionsError: String?

    // Autocomplete state
    private(set) var suggestions: [MapPlaceSuggestion] = []

    // Location state
    private(set) var cachedLocation: CurrentLocationSnapshot?
    private(set) var isFetchingLocation = false
    private(set) var locationAccessState: LocationAccessState = .notDetermined
    var onLocationAccessChanged: (() -> Void)?

    private var locationManager: CLLocationManager?
    private var pendingLocationContinuations: [CheckedContinuation<CLLocation?, Never>] = []
    private var locationTimeoutTask: Task<Void, Never>?

    private var searchCompleter: MKLocalSearchCompleter?
    private var placesCompletionFetcher: PlacesCompletionFetcher?
    private var activePlacesSearch: MKLocalSearch?
    private var activeDirections: MKDirections?

    private static let locationCacheTTL: TimeInterval = 120

    override init() {
        super.init()
        let manager = ensureLocationManager()
        let state = Self.mapAuthorizationStatus(manager.authorizationStatus)
        locationAccessState = state
        if state != .denied {
            cachedLocation = Self.loadPersistedLocation()
        }
    }

    private static func deletePersistedLocation() {
        guard let url = persistedLocationURL() else { return }
        try? FileManager.default.removeItem(at: url)
    }

    private static func persistedLocationURL() -> URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("CmdBar", isDirectory: true)
            .appendingPathComponent("last-location.json")
    }

    private static func loadPersistedLocation() -> CurrentLocationSnapshot? {
        guard let url = persistedLocationURL(),
              let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(CurrentLocationSnapshot.self, from: data)
        else { return nil }
        return snapshot
    }

    private static func savePersistedLocation(_ snapshot: CurrentLocationSnapshot) {
        guard let url = persistedLocationURL() else { return }
        Task.detached(priority: .utility) {
            do {
                let dir = url.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: url, options: .atomic)
            } catch {
                // Best-effort cache write
            }
        }
    }

    // MARK: - Location Permissions

    static func currentLocationAccessState() -> LocationAccessState {
        mapAuthorizationStatus(CLLocationManager().authorizationStatus)
    }

    static func mapAuthorizationStatus(_ status: CLAuthorizationStatus) -> LocationAccessState {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    static func openLocationPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }

    func requestLocationAccess() {
        let manager = ensureLocationManager()
        manager.requestWhenInUseAuthorization()
    }

    private func ensureLocationManager() -> CLLocationManager {
        if let locationManager {
            return locationManager
        }
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        self.locationManager = manager
        return manager
    }

    func fetchCurrentLocation(forceRefresh: Bool = false) async -> CurrentLocationSnapshot? {
        let manager = ensureLocationManager()
        let currentState = Self.mapAuthorizationStatus(manager.authorizationStatus)
        if currentState != locationAccessState {
            locationAccessState = currentState
        }
        guard currentState == .authorized else {
            return currentState == .denied ? nil : cachedLocation
        }

        if !forceRefresh,
           let cached = cachedLocation,
           Date().timeIntervalSince(cached.capturedAt) < Self.locationCacheTTL {
            return cached
        }

        isFetchingLocation = true
        defer { isFetchingLocation = false }

        let clLocation: CLLocation?
        if !forceRefresh,
           let existing = manager.location,
           abs(existing.timestamp.timeIntervalSinceNow) < 300 {
            clLocation = existing
        } else {
            clLocation = await fetchSingleLiveLocation(fallbackManager: manager)
        }

        guard let clLocation else { return cachedLocation }

        var formattedAddress: String?
        var locality: String?
        var country: String?

        if let request = MKReverseGeocodingRequest(location: clLocation),
           let mapItem = try? await request.mapItems.first {
            formattedAddress = Self.extractAddress(from: mapItem)
            if let reps = mapItem.addressRepresentations {
                locality = reps.cityName
                country = reps.regionName
            }
        }

        let snapshot = CurrentLocationSnapshot(
            latitude: clLocation.coordinate.latitude,
            longitude: clLocation.coordinate.longitude,
            formattedAddress: formattedAddress,
            locality: locality,
            country: country,
            capturedAt: Date()
        )
        cachedLocation = snapshot
        Self.savePersistedLocation(snapshot)
        return snapshot
    }

    private func fetchSingleLiveLocation(fallbackManager: CLLocationManager) async -> CLLocation? {
        await withCheckedContinuation { continuation in
            let wasEmpty = pendingLocationContinuations.isEmpty
            pendingLocationContinuations.append(continuation)

            if wasEmpty {
                fallbackManager.startUpdatingLocation()
                locationTimeoutTask?.cancel()
                locationTimeoutTask = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(10))
                    guard !Task.isCancelled, let self else { return }
                    self.locationManager?.stopUpdatingLocation()
                    self.resolvePendingLocations(with: self.locationManager?.location)
                }
            }
        }
    }

    private func resolvePendingLocations(with location: CLLocation?) {
        locationTimeoutTask?.cancel()
        locationTimeoutTask = nil
        let continuations = pendingLocationContinuations
        pendingLocationContinuations.removeAll()
        for continuation in continuations {
            continuation.resume(returning: location)
        }
    }

    // MARK: - Autocomplete

    func updateAutocomplete(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !MapsFormatting.isCurrentLocationQuery(trimmed) else {
            clearAutocomplete()
            return
        }

        let completer = ensureSearchCompleter()
        if let cachedLocation {
            completer.region = MKCoordinateRegion(
                center: cachedLocation.coordinate,
                latitudinalMeters: 50_000,
                longitudinalMeters: 50_000
            )
        }
        completer.queryFragment = trimmed
    }

    func clearAutocomplete() {
        searchCompleter?.cancel()
        searchCompleter?.queryFragment = ""
        suggestions = []
    }

    private func ensureSearchCompleter() -> MKLocalSearchCompleter {
        if let searchCompleter {
            return searchCompleter
        }
        let completer = MKLocalSearchCompleter()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest, .query]
        self.searchCompleter = completer
        return completer
    }

    // MARK: - Place Search (UI + AI)

    func clearPlaces() {
        activePlacesSearch?.cancel()
        activePlacesSearch = nil
        placesCompletionFetcher?.cancel()
        placesCompletionFetcher = nil
        places = []
        placesError = nil
        isSearchingPlaces = false
    }

    func searchPlacesForUI(query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearPlaces()
            return
        }

        activePlacesSearch?.cancel()
        placesCompletionFetcher?.cancel()
        isSearchingPlaces = true
        placesError = nil

        do {
            let results = try await performPlaceSearch(query: trimmed, near: nil, limit: 15)
            guard !Task.isCancelled else { return }
            places = results
            isSearchingPlaces = false
            onPlacesUpdated?()

            // When MKLocalSearch resolves <= 1 item for a partial/named query,
            // expand up to 4 additional unique MKLocalSearchCompleter suggestions.
            if results.count <= 1, MapsFormatting.parseCoordinateString(trimmed) == nil {
                let referenceLocation = cachedLocation.map {
                    CLLocation(latitude: $0.latitude, longitude: $0.longitude)
                }
                let expanded = await expandPlacesFromCompletions(
                    query: trimmed,
                    existing: results,
                    referenceLocation: referenceLocation,
                    maxAdditional: 4
                )
                guard !Task.isCancelled, expanded.count > results.count else { return }
                places = expanded
                onPlacesUpdated?()
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            places = []
            placesError = Self.friendlyErrorMessage(error)
            isSearchingPlaces = false
            onPlacesUpdated?()
        }
    }

    private func expandPlacesFromCompletions(
        query: String,
        existing: [MapPlace],
        referenceLocation: CLLocation?,
        maxAdditional: Int
    ) async -> [MapPlace] {
        let region: MKCoordinateRegion? = referenceLocation.map {
            MKCoordinateRegion(center: $0.coordinate, latitudinalMeters: 50_000, longitudinalMeters: 50_000)
        }
        let fetcher = PlacesCompletionFetcher()
        placesCompletionFetcher = fetcher
        let completions = await fetcher.fetch(query: query, region: region)
        guard !Task.isCancelled, !completions.isEmpty else { return existing }

        let candidates = completions
            .filter { !$0.subtitle.localizedCaseInsensitiveContains("Search Nearby") }
            .prefix(maxAdditional + 1)

        var resolved: [MapPlace] = []
        await withTaskGroup(of: (Int, MapPlace?).self) { group in
            for (index, completion) in candidates.enumerated() {
                group.addTask {
                    let request = MKLocalSearch.Request(completion: completion)
                    let search = MKLocalSearch(request: request)
                    guard let response = try? await search.start(),
                          let first = response.mapItems.first else {
                        return (index, nil)
                    }
                    let place = await MainActor.run {
                        Self.makeMapPlace(from: first, referenceLocation: referenceLocation)
                    }
                    return (index, place)
                }
            }

            var indexed: [(Int, MapPlace)] = []
            for await (index, place) in group {
                if let place {
                    indexed.append((index, place))
                }
            }
            resolved = indexed.sorted { $0.0 < $1.0 }.map(\.1)
        }

        guard !Task.isCancelled else { return existing }

        var merged = existing
        var seenIDs = Set(existing.map(\.id))
        var seenNamesAndAddresses = Set(existing.map { "\($0.name.lowercased())|\($0.formattedAddress.lowercased())" })

        for place in resolved {
            let key = "\(place.name.lowercased())|\(place.formattedAddress.lowercased())"
            if seenIDs.insert(place.id).inserted && seenNamesAndAddresses.insert(key).inserted {
                merged.append(place)
                if merged.count >= existing.count + maxAdditional {
                    break
                }
            }
        }
        return merged
    }

    func performPlaceSearch(
        query: String,
        near: String? = nil,
        limit: Int = 10
    ) async throws -> [MapPlace] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw MapsError.emptyQuery
        }

        // Support direct "lat, lon" coordinate lookup
        if let coord = MapsFormatting.parseCoordinateString(trimmed) {
            let location = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            var address = ""
            var name = String(format: "%.5f, %.5f", coord.latitude, coord.longitude)
            if let request = MKReverseGeocodingRequest(location: location),
               let item = try? await request.mapItems.first {
                address = Self.extractAddress(from: item)
                if let itemName = item.name, !itemName.isEmpty {
                    name = itemName
                }
            }
            return [
                MapPlace(
                    id: "coord-\(coord.latitude)-\(coord.longitude)",
                    name: name,
                    formattedAddress: address,
                    category: nil,
                    symbolName: "mappin",
                    phoneNumber: nil,
                    url: nil,
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    timeZoneIdentifier: nil,
                    distanceMeters: nil,
                    isCurrentLocation: false
                )
            ]
        }

        var referenceLocation: CLLocation?
        if let near, !near.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let nearItem = try? await resolveMapItem(query: near, biasLocation: nil) {
                referenceLocation = nearItem.location
            }
        } else if let current = await fetchCurrentLocation() {
            referenceLocation = CLLocation(latitude: current.latitude, longitude: current.longitude)
        }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        if let referenceLocation {
            request.region = MKCoordinateRegion(
                center: referenceLocation.coordinate,
                latitudinalMeters: 50_000,
                longitudinalMeters: 50_000
            )
        }

        let search = MKLocalSearch(request: request)
        activePlacesSearch = search
        let response = try await search.start()
        let clampedLimit = max(1, min(limit, 25))

        return response.mapItems.prefix(clampedLimit).map { item in
            Self.makeMapPlace(from: item, referenceLocation: referenceLocation)
        }
    }

    // MARK: - Directions (UI + AI)

    func clearDirections() {
        activeDirections?.cancel()
        activeDirections = nil
        directionsResult = nil
        directionsError = nil
        isCalculatingDirections = false
    }

    func calculateDirectionsForUI(
        originQuery: String?,
        destinationQuery: String,
        transportMode: MapsTransportMode
    ) async {
        let trimmedDest = destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDest.isEmpty else {
            clearDirections()
            return
        }

        activeDirections?.cancel()
        isCalculatingDirections = true
        directionsError = nil

        do {
            let result = try await calculateDirections(
                originQuery: originQuery,
                destinationQuery: trimmedDest,
                transportMode: transportMode,
                departureDate: nil,
                arrivalDate: nil,
                includeSteps: false
            )
            guard !Task.isCancelled else { return }
            directionsResult = result
            isCalculatingDirections = false
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            directionsResult = nil
            directionsError = Self.friendlyErrorMessage(error)
            isCalculatingDirections = false
        }
    }

    func calculateDirections(
        originQuery: String?,
        destinationQuery: String,
        transportMode: MapsTransportMode,
        departureDate: Date? = nil,
        arrivalDate: Date? = nil,
        includeSteps: Bool = false
    ) async throws -> MapDirectionsResult {
        let trimmedDest = destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedDest.isEmpty else {
            throw MapsError.emptyQuery
        }

        let currentLoc = await fetchCurrentLocation()
        let biasLocation = currentLoc.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }

        let sourceItem: MKMapItem
        let originPlace: MapPlace

        if MapsFormatting.isCurrentLocationQuery(originQuery) {
            guard let currentLoc else {
                throw MapsError.locationUnavailable
            }
            sourceItem = MKMapItem(
                location: CLLocation(latitude: currentLoc.latitude, longitude: currentLoc.longitude),
                address: nil
            )
            sourceItem.name = "Current Location"
            originPlace = currentLoc.asMapPlace()
        } else if let originQuery {
            guard let resolved = try await resolveMapItem(query: originQuery, biasLocation: biasLocation) else {
                throw MapsError.placeNotFound(originQuery)
            }
            sourceItem = resolved
            originPlace = Self.makeMapPlace(from: resolved, referenceLocation: biasLocation)
        } else {
            throw MapsError.locationUnavailable
        }

        guard let destinationItem = try await resolveMapItem(
            query: trimmedDest,
            biasLocation: sourceItem.location
        ) else {
            throw MapsError.placeNotFound(trimmedDest)
        }
        let destinationPlace = Self.makeMapPlace(from: destinationItem, referenceLocation: sourceItem.location)

        let request = MKDirections.Request()
        request.source = sourceItem
        request.destination = destinationItem
        request.transportType = transportMode.mkTransportType
        request.requestsAlternateRoutes = transportMode != .transit
        if let departureDate {
            request.departureDate = departureDate
        } else if let arrivalDate {
            request.arrivalDate = arrivalDate
        }

        let directions = MKDirections(request: request)
        activeDirections = directions

        if transportMode == .transit {
            let etaResponse = try await directions.calculateETA()
            let option = MapRouteOption(
                id: "transit-eta",
                name: "Transit",
                transportMode: .transit,
                distanceMeters: etaResponse.distance,
                expectedTravelTime: etaResponse.expectedTravelTime,
                expectedDepartureDate: etaResponse.expectedDepartureDate,
                expectedArrivalDate: etaResponse.expectedArrivalDate,
                advisoryNotices: [],
                hasTolls: false,
                hasHighways: false,
                polylineCoordinates: [],
                steps: []
            )
            return MapDirectionsResult(
                origin: originPlace,
                destination: destinationPlace,
                transportMode: .transit,
                routes: [option]
            )
        }

        let response = try await directions.calculate()
        let routes = response.routes.prefix(3).enumerated().map { index, route in
            let coords = Self.extractPolylineCoordinates(from: route.polyline)
            let steps: [MapRouteStep] = includeSteps
                ? route.steps.enumerated().compactMap { stepIndex, step in
                    let text = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return nil }
                    return MapRouteStep(
                        id: "step-\(index)-\(stepIndex)",
                        instructions: text,
                        distanceMeters: step.distance,
                        notice: step.notice
                    )
                }
                : []
            let depDate = departureDate ?? Date()
            let arrDate = arrivalDate ?? depDate.addingTimeInterval(route.expectedTravelTime)
            return MapRouteOption(
                id: "route-\(index)",
                name: route.name.isEmpty ? "Route \(index + 1)" : route.name,
                transportMode: transportMode,
                distanceMeters: route.distance,
                expectedTravelTime: route.expectedTravelTime,
                expectedDepartureDate: depDate,
                expectedArrivalDate: arrDate,
                advisoryNotices: route.advisoryNotices,
                hasTolls: route.hasTolls,
                hasHighways: route.hasHighways,
                polylineCoordinates: coords,
                steps: steps
            )
        }

        guard !routes.isEmpty else {
            throw MapsError.directionsUnavailable("No routes found for \(transportMode.title.lowercased()).")
        }

        return MapDirectionsResult(
            origin: originPlace,
            destination: destinationPlace,
            transportMode: transportMode,
            routes: routes
        )
    }

    // MARK: - Open in Apple Maps

    func openPlaceInMaps(_ place: MapPlace) {
        if let url = place.appleMapsURL {
            NSWorkspace.shared.open(url)
        }
    }

    func openDirectionsInMaps(_ result: MapDirectionsResult) {
        if let url = MapsFormatting.appleMapsDirectionsURL(
            origin: result.origin,
            destination: result.destination,
            transportMode: result.transportMode
        ) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Private Helpers

    private func resolveMapItem(query: String, biasLocation: CLLocation?) async throws -> MKMapItem? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let coord = MapsFormatting.parseCoordinateString(trimmed) {
            let item = MKMapItem(
                location: CLLocation(latitude: coord.latitude, longitude: coord.longitude),
                address: nil
            )
            item.name = trimmed
            return item
        }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        if let biasLocation {
            request.region = MKCoordinateRegion(
                center: biasLocation.coordinate,
                latitudinalMeters: 100_000,
                longitudinalMeters: 100_000
            )
        }
        let search = MKLocalSearch(request: request)
        let response = try await search.start()
        return response.mapItems.first
    }

    private static func makeMapPlace(from item: MKMapItem, referenceLocation: CLLocation?) -> MapPlace {
        let location = item.location
        let coord = location.coordinate
        let address = extractAddress(from: item)
        let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? item.name!
            : (address.isEmpty ? String(format: "%.5f, %.5f", coord.latitude, coord.longitude) : address)
        let (categoryLabel, symbol) = MapsFormatting.categoryInfo(for: item.pointOfInterestCategory)
        let distance = referenceLocation.map { $0.distance(from: location) }
        let id = "\(name)-\(String(format: "%.5f", coord.latitude))-\(String(format: "%.5f", coord.longitude))"

        return MapPlace(
            id: id,
            name: name,
            formattedAddress: address,
            category: categoryLabel,
            symbolName: symbol,
            phoneNumber: item.phoneNumber,
            url: item.url,
            latitude: coord.latitude,
            longitude: coord.longitude,
            timeZoneIdentifier: item.timeZone?.identifier,
            distanceMeters: distance,
            isCurrentLocation: false
        )
    }

    private static func extractAddress(from item: MKMapItem) -> String {
        if let shortAddress = item.address?.shortAddress, !shortAddress.isEmpty {
            return shortAddress
        }
        if let fullAddress = item.address?.fullAddress, !fullAddress.isEmpty {
            return fullAddress.replacingOccurrences(of: "\n", with: ", ")
        }
        return ""
    }

    private static func extractPolylineCoordinates(from polyline: MKPolyline) -> [MapCoordinate] {
        let count = polyline.pointCount
        guard count > 0 else { return [] }
        var coords = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: count)
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: count))
        // Downsample very dense polylines so SwiftUI Map rendering stays snappy
        let maxPoints = 300
        if coords.count <= maxPoints {
            return coords.map { MapCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        }
        let step = max(1, coords.count / maxPoints)
        var sampled: [MapCoordinate] = []
        sampled.reserveCapacity(maxPoints + 2)
        for index in stride(from: 0, to: coords.count, by: step) {
            sampled.append(MapCoordinate(latitude: coords[index].latitude, longitude: coords[index].longitude))
        }
        if let last = coords.last {
            sampled.append(MapCoordinate(latitude: last.latitude, longitude: last.longitude))
        }
        return sampled
    }

    private static func friendlyErrorMessage(_ error: Error) -> String {
        if let mapsError = error as? MapsError {
            return mapsError.localizedDescription
        }
        if let mkError = error as? MKError {
            switch mkError.code {
            case .placemarkNotFound:
                return "No matching places found."
            case .directionsNotFound:
                return "Directions are not available for this route and transport mode."
            case .serverFailure, .loadingThrottled:
                return "Apple Maps is temporarily unavailable. Try again in a moment."
            default:
                break
            }
        }
        return error.localizedDescription
    }
}

// MARK: - CLLocationManagerDelegate

extension MapsManager: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        Task { @MainActor in
            self.locationManager?.stopUpdatingLocation()
            self.resolvePendingLocations(with: latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let clError = error as? CLError, clError.code == .locationUnknown {
            // Transient error on macOS while Wi-Fi location fix is still warming up; keep waiting.
            return
        }
        Task { @MainActor in
            self.locationManager?.stopUpdatingLocation()
            self.resolvePendingLocations(with: self.locationManager?.location)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            let newState = Self.mapAuthorizationStatus(status)
            let previousState = self.locationAccessState
            self.locationAccessState = newState
            if newState == .denied {
                self.cachedLocation = nil
                Self.deletePersistedLocation()
                self.resolvePendingLocations(with: nil)
            } else if newState == .authorized, self.cachedLocation == nil {
                self.cachedLocation = Self.loadPersistedLocation()
            }
            if newState != previousState {
                self.onLocationAccessChanged?()
            }
        }
    }
}

// MARK: - MKLocalSearchCompleterDelegate

extension MapsManager: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let mapped = completer.results.prefix(6).enumerated().map { index, completion in
            MapPlaceSuggestion(
                id: "suggestion-\(index)-\(completion.title)-\(completion.subtitle)",
                title: completion.title,
                subtitle: completion.subtitle
            )
        }
        Task { @MainActor in
            self.suggestions = mapped
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            self.suggestions = []
        }
    }
}

// MARK: - One-Shot Places Completion Fetcher

@MainActor
private final class PlacesCompletionFetcher: NSObject, MKLocalSearchCompleterDelegate {
    private var completer: MKLocalSearchCompleter?
    private var continuation: CheckedContinuation<[MKLocalSearchCompletion], Never>?
    private var timeoutTask: Task<Void, Never>?

    func fetch(query: String, region: MKCoordinateRegion?) async -> [MKLocalSearchCompletion] {
        await withCheckedContinuation { cont in
            self.continuation = cont
            let comp = MKLocalSearchCompleter()
            comp.delegate = self
            comp.resultTypes = [.address, .pointOfInterest]
            if let region {
                comp.region = region
            }
            self.completer = comp
            comp.queryFragment = query

            self.timeoutTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(1500))
                guard !Task.isCancelled, let self else { return }
                self.finish(with: self.completer?.results ?? [])
            }
        }
    }

    func cancel() {
        finish(with: [])
    }

    private func finish(with results: [MKLocalSearchCompletion]) {
        timeoutTask?.cancel()
        timeoutTask = nil
        completer?.cancel()
        completer?.delegate = nil
        completer = nil
        if let cont = continuation {
            continuation = nil
            cont.resume(returning: results)
        }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor in
            self.finish(with: results)
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            self.finish(with: [])
        }
    }
}
