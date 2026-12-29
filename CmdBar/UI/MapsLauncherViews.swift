import CoreLocation
import MapKit
import SwiftUI

// MARK: - Places Preview Pane

struct MapsPlacePreviewPane: View {
    let place: MapPlace

    private var mapPosition: MapCameraPosition {
        let span = MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
        return .region(MKCoordinateRegion(center: place.coordinate, span: span))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Map(position: .constant(mapPosition), interactionModes: []) {
                Marker(place.name, coordinate: place.coordinate)
            }
            .id(place.id)
            .mapStyle(.standard)
            .frame(height: 195)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(place.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)

                    HStack(spacing: 6) {
                        if let category = place.category, !category.isEmpty {
                            Text(category)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.07), in: Capsule())
                        }
                        if let distance = place.distanceMeters {
                            Text(MapsFormatting.formatDistance(distance))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !place.formattedAddress.isEmpty {
                        Label {
                            Text(place.formattedAddress)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        } icon: {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    if let phone = place.phoneNumber, !phone.isEmpty {
                        Label {
                            Text(phone)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        } icon: {
                            Image(systemName: "phone")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    if let url = place.url {
                        Label {
                            Text(url.host ?? url.absoluteString)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } icon: {
                            Image(systemName: "globe")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Text(String(format: "%.5f, %.5f", place.latitude, place.longitude))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
    }
}

// MARK: - Directions View

struct MapsDirectionsView: View {
    @Bindable var viewModel: LauncherViewModel
    @FocusState private var focusedField: LauncherViewModel.MapsDirectionsField?

    private var isLocationAuthorized: Bool {
        MapsManager.currentLocationAccessState() == .authorized
    }

    var body: some View {
        VStack(spacing: 0) {
            directionsInputsHeader
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

            Divider()
                .opacity(0.35)

            ZStack(alignment: .top) {
                directionsResultBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !viewModel.mapsSuggestions.isEmpty {
                    suggestionsOverlay
                        .padding(.horizontal, 14)
                        .padding(.top, 4)
                }
            }
        }
        .onAppear {
            DispatchQueue.main.async {
                focusedField = viewModel.mapsActiveDirectionsField
            }
        }
        .onChange(of: viewModel.mapsActiveDirectionsField) { _, newValue in
            if focusedField != newValue {
                focusedField = newValue
            }
        }
        .onChange(of: focusedField) { _, newValue in
            if let newValue, viewModel.mapsActiveDirectionsField != newValue {
                viewModel.mapsActiveDirectionsField = newValue
            }
        }
    }

    private var directionsInputsHeader: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 7))
                            .foregroundStyle(.blue)
                            .frame(width: 14)
                        TextField(
                            isLocationAuthorized ? "Current Location" : "Origin (e.g. Berlin)",
                            text: Binding(
                                get: { viewModel.mapsOriginText },
                                set: { viewModel.updateMapsDirectionsField(.origin, text: $0) }
                            )
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($focusedField, equals: .origin)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                    HStack(spacing: 8) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.red)
                            .frame(width: 14)
                        TextField(
                            "Destination (e.g. Munich)",
                            text: Binding(
                                get: { viewModel.mapsDestinationText },
                                set: { viewModel.updateMapsDirectionsField(.destination, text: $0) }
                            )
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($focusedField, equals: .destination)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }

                VStack(spacing: 6) {
                    Button {
                        viewModel.swapMapsDirectionsEndpoints()
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 28, height: 26)
                    }
                    .buttonStyle(.plain)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .help("Swap origin and destination (⌘S)")

                    Button {
                        viewModel.triggerMapsDirectionsCalculation()
                    } label: {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 26)
                    }
                    .buttonStyle(.plain)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .help("Calculate route (↩)")
                }
            }

            HStack(spacing: 6) {
                ForEach(MapsTransportMode.allCases) { mode in
                    let selected = viewModel.mapsTransportMode == mode
                    Button {
                        viewModel.setMapsTransportMode(mode)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.symbolName)
                                .font(.system(size: 11))
                            Text(mode.title)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .foregroundStyle(selected ? .white : .primary)
                        .background(
                            selected ? Color.accentColor : Color.primary.opacity(0.07),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
    }

    private var suggestionsOverlay: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(viewModel.mapsSuggestions.enumerated()), id: \.element.id) { index, suggestion in
                let isSelected = index == min(max(0, viewModel.mapsSelectedSuggestionIndex), max(0, viewModel.mapsSuggestions.count - 1))
                Button {
                    viewModel.selectMapsSuggestion(suggestion)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "mappin")
                            .font(.system(size: 11))
                            .foregroundStyle(isSelected ? .white : .secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(suggestion.title)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(isSelected ? .white : .primary)
                                .lineLimit(1)
                            if !suggestion.subtitle.isEmpty {
                                Text(suggestion.subtitle)
                                    .font(.system(size: 11))
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : .secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        isSelected ? Color.accentColor : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering {
                        viewModel.mapsSelectedSuggestionIndex = index
                    }
                }
                if suggestion.id != viewModel.mapsSuggestions.last?.id {
                    Divider().opacity(isSelected ? 0 : 0.25)
                }
            }
        }
        .padding(4)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
    }

    @ViewBuilder
    private var directionsResultBody: some View {
        if viewModel.mapsManager.isCalculatingDirections {
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Calculating route…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
        } else if let error = viewModel.mapsManager.directionsError {
            VStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                Text(error)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                if viewModel.mapsOriginText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && MapsManager.currentLocationAccessState() != .authorized {
                    if MapsManager.currentLocationAccessState() == .notDetermined {
                        Button("Allow Location Access") {
                            viewModel.mapsManager.requestLocationAccess()
                        }
                    } else {
                        Button("Open Location Settings") {
                            MapsManager.openLocationPrivacySettings()
                        }
                    }
                }
            }
        } else if let result = viewModel.mapsDirectionsResult, let selectedRoute = viewModel.selectedMapsRoute {
            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedRoute.formattedDuration)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.primary)

                            HStack(spacing: 6) {
                                if selectedRoute.distanceMeters > 0 {
                                    Text(selectedRoute.formattedDistance)
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                }
                                if let arrival = selectedRoute.expectedArrivalDate {
                                    Text("· Arrive \(arrival.formatted(date: .omitted, time: .shortened))")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        if selectedRoute.hasTolls || !selectedRoute.advisoryNotices.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                if selectedRoute.hasTolls {
                                    Label("Includes tolls", systemImage: "dollarsign.circle")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.orange)
                                }
                                ForEach(selectedRoute.advisoryNotices.prefix(2), id: \.self) { notice in
                                    Text(notice)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }

                        if result.routes.count > 1 {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Routes")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 2)

                                ForEach(Array(result.routes.enumerated()), id: \.element.id) { index, route in
                                    let isSelected = index == viewModel.mapsSelectedRouteIndex
                                    Button {
                                        viewModel.selectMapsRoute(index: index)
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(route.name)
                                                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Text(route.formattedDistance)
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            Text(route.formattedDuration)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .background(
                                            isSelected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05),
                                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                }
                .frame(width: 245)

                Divider()
                    .opacity(0.35)

                routeMapPreview(result: result, route: selectedRoute)
                    .padding(12)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "arrow.triangle.turn.up.right.diamond")
                    .font(.system(size: 24))
                    .foregroundStyle(.tertiary)
                Text(
                    isLocationAuthorized
                        ? "Enter a destination and press ↩ to calculate route"
                        : "Enter an origin and destination, then press ↩"
                )
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            }
        }
    }

    private func routeMapPreview(result: MapDirectionsResult, route: MapRouteOption) -> some View {
        let coords = route.polylineCoordinates.map(\.clCoordinate)
        let position = Self.cameraPosition(origin: result.origin.coordinate, destination: result.destination.coordinate, polyline: coords)
        return Map(position: .constant(position), interactionModes: []) {
            Marker(result.origin.name, coordinate: result.origin.coordinate)
                .tint(.blue)
            Marker(result.destination.name, coordinate: result.destination.coordinate)
                .tint(.red)
            if coords.count >= 2 {
                MapPolyline(coordinates: coords)
                    .stroke(Color.accentColor, lineWidth: 4)
            }
        }
        .id("\(result.origin.id)-\(result.destination.id)-\(route.id)")
        .mapStyle(.standard)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
    }

    private static func cameraPosition(
        origin: CLLocationCoordinate2D,
        destination: CLLocationCoordinate2D,
        polyline: [CLLocationCoordinate2D]
    ) -> MapCameraPosition {
        let allPoints = polyline.isEmpty ? [origin, destination] : polyline + [origin, destination]
        var minLat = allPoints[0].latitude
        var maxLat = allPoints[0].latitude
        var minLon = allPoints[0].longitude
        var maxLon = allPoints[0].longitude
        for p in allPoints {
            minLat = min(minLat, p.latitude)
            maxLat = max(maxLat, p.latitude)
            minLon = min(minLon, p.longitude)
            maxLon = max(maxLon, p.longitude)
        }
        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let latDelta = max((maxLat - minLat) * 1.4, 0.01)
        let lonDelta = max((maxLon - minLon) * 1.4, 0.01)
        return .region(MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        ))
    }
}
