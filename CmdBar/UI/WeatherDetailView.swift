import SwiftUI

struct WeatherDetailView: View {
    let viewModel: LauncherViewModel

    var body: some View {
        let location = viewModel.weatherDetailLocation
        let forecast = viewModel.weatherDetailForecast
        let units = viewModel.settings.weatherUnits

        Group {
            if let forecast, let location {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        headerSection(location: location, forecast: forecast, units: units)

                        if !forecast.hourly.isEmpty {
                            hourlySection(hourly: forecast.hourly, units: units)
                        }

                        if !forecast.daily.isEmpty {
                            dailySection(daily: forecast.daily, units: units)
                        }

                        detailsGrid(forecast: forecast, units: units)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            } else if let error = viewModel.weatherDetailError {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            } else {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Loading weather…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Header

    private func headerSection(
        location: WeatherSavedLocation,
        forecast: WeatherForecast,
        units: WeatherUnits
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: forecast.current.condition.symbolName)
                .font(.system(size: 32, weight: .regular))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(units.formatTemperature(forecast.current.temperatureC, includeUnit: true))
                        .font(.system(size: 28, weight: .bold).monospacedDigit())
                        .foregroundStyle(.primary)

                    Text(forecast.current.condition.description)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)

                    if viewModel.isLoadingWeatherDetail {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    }
                }

                HStack(spacing: 8) {
                    if let today = forecast.today {
                        Text("H: \(units.formatTemperature(today.temperatureMaxC))  L: \(units.formatTemperature(today.temperatureMinC))")
                    }
                    Text("·")
                    Text("Feels like \(units.formatTemperature(forecast.current.apparentTemperatureC))")
                    if let localTime = forecast.localTimeText() {
                        Text("·")
                        Text(localTime)
                    }
                }
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)

                if !location.subtitle.isEmpty {
                    Text(location.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - Hourly Strip

    private func hourlySection(hourly: [WeatherHourlyPoint], units: WeatherUnits) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hourly Forecast")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(hourly.enumerated()), id: \.element.id) { index, point in
                        VStack(spacing: 4) {
                            Text(point.hourLabel(isFirst: index == 0))
                                .font(.system(size: 10.5, weight: index == 0 ? .semibold : .regular).monospacedDigit())
                                .foregroundStyle(index == 0 ? .primary : .secondary)

                            Image(systemName: point.condition.symbolName)
                                .font(.system(size: 14))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.primary)
                                .frame(height: 18)

                            Text(point.precipitationProbability >= 10 ? "\(point.precipitationProbability)%" : " ")
                                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(.blue)

                            Text(units.formatTemperature(point.temperatureC))
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                                .foregroundStyle(.primary)
                        }
                        .frame(width: 46)
                        .padding(.vertical, 7)
                        .background(
                            Color.primary.opacity(index == 0 ? 0.08 : 0.04),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    }
                }
            }
        }
    }

    // MARK: - 7-Day Forecast

    private func dailySection(daily: [WeatherDailyPoint], units: WeatherUnits) -> some View {
        let weekMin = daily.map(\.temperatureMinC).min() ?? 0
        let weekMax = daily.map(\.temperatureMaxC).max() ?? 1
        let weekSpan = max(weekMax - weekMin, 1)

        return VStack(alignment: .leading, spacing: 6) {
            Text("7-Day Forecast")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(Array(daily.enumerated()), id: \.element.id) { index, day in
                    HStack(spacing: 10) {
                        Text(day.dayLabel(index: index))
                            .font(.system(size: 12, weight: index == 0 ? .semibold : .regular))
                            .foregroundStyle(.primary)
                            .frame(width: 68, alignment: .leading)

                        HStack(spacing: 4) {
                            Image(systemName: day.condition.symbolName)
                                .font(.system(size: 13))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.primary)
                                .frame(width: 18)

                            if day.precipitationProbabilityMax >= 10 {
                                Text("\(day.precipitationProbabilityMax)%")
                                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                                    .foregroundStyle(.blue)
                            }
                        }
                        .frame(width: 52, alignment: .leading)

                        Text(units.formatTemperature(day.temperatureMinC))
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)

                        temperatureRangeBar(
                            low: day.temperatureMinC,
                            high: day.temperatureMaxC,
                            weekMin: weekMin,
                            weekSpan: weekSpan
                        )

                        Text(units.formatTemperature(day.temperatureMaxC))
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(.primary)
                            .frame(width: 34, alignment: .trailing)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)

                    if index < daily.count - 1 {
                        Divider()
                            .opacity(0.25)
                            .padding(.horizontal, 10)
                    }
                }
            }
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func temperatureRangeBar(
        low: Double,
        high: Double,
        weekMin: Double,
        weekSpan: Double
    ) -> some View {
        GeometryReader { geo in
            let width = geo.size.width
            let startFrac = max(0, min(1, (low - weekMin) / weekSpan))
            let endFrac = max(startFrac, min(1, (high - weekMin) / weekSpan))
            let barX = width * startFrac
            let barWidth = max(6, width * (endFrac - startFrac))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.10))
                    .frame(height: 5)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.cyan, .orange],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: barWidth, height: 5)
                    .offset(x: barX)
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .frame(height: 14)
    }

    // MARK: - Details Grid

    private func detailsGrid(forecast: WeatherForecast, units: WeatherUnits) -> some View {
        let windDir = WeatherUnits.compassDirection(fromDegrees: forecast.current.windDirectionDegrees)
        let windValue = "\(units.formatWindSpeed(forecast.current.windSpeedKmh)) \(windDir)"
        let humidityValue = "\(forecast.current.humidityPercent)%"

        let uvValue: String = {
            guard let uv = forecast.today?.uvIndexMax else { return "—" }
            let rounded = Int(uv.rounded())
            let level: String
            switch rounded {
            case ..<3: level = "Low"
            case 3..<6: level = "Moderate"
            case 6..<8: level = "High"
            case 8..<11: level = "Very High"
            default: level = "Extreme"
            }
            return "\(rounded) · \(level)"
        }()

        let sunValue: String = {
            let rise = forecast.today?.sunriseTimeText ?? "—"
            let set = forecast.today?.sunsetTimeText ?? "—"
            return "\(rise) / \(set)"
        }()

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8),
                GridItem(.flexible(), spacing: 8),
            ],
            spacing: 8
        ) {
            metricTile(title: "Wind", value: windValue, symbol: "wind")
            metricTile(title: "Humidity", value: humidityValue, symbol: "humidity")
            metricTile(title: "UV Index", value: uvValue, symbol: "sun.max")
            metricTile(title: "Sunrise / Sunset", value: sunValue, symbol: "sunrise")
        }
    }

    private func metricTile(title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
