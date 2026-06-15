import CoreLocation
import Foundation

actor WeatherService {
    static let shared = WeatherService()

    struct Snapshot: Equatable, Sendable {
        let temperatureText: String
        let symbolName: String
        let accessibilityLabel: String
    }

    private struct CacheEntry {
        let snapshot: Snapshot
        let expiresAt: Date
    }

    private struct PointResponse: Decodable {
        let properties: PointProperties
    }

    private struct PointProperties: Decodable {
        let observationStations: String?
        let forecast: String?
    }

    private struct StationsResponse: Decodable {
        let features: [StationFeature]
    }

    private struct StationFeature: Decodable {
        let properties: StationProperties
    }

    private struct StationProperties: Decodable {
        let stationIdentifier: String?
    }

    private struct ObservationResponse: Decodable {
        let properties: ObservationProperties
    }

    private struct ObservationProperties: Decodable {
        let rawMessage: String?
        let textDescription: String?
        let temperature: WeatherMeasurement?
    }

    private struct ForecastResponse: Decodable {
        let properties: ForecastProperties
    }

    private struct ForecastProperties: Decodable {
        let periods: [ForecastPeriod]
    }

    private struct ForecastPeriod: Decodable {
        let temperature: Double?
        let temperatureUnit: String?
        let shortForecast: String?
        let detailedForecast: String?
        let isDaytime: Bool?
    }

    private struct WeatherMeasurement: Decodable {
        let value: Double?
        let unitCode: String?
    }

    private enum ConditionCategory {
        case thunder, rain, snow, fog, wind, clear, partlyCloudy, cloudy
    }

    private static let cacheLifetime: TimeInterval = 15 * 60
    private var cache: [String: CacheEntry] = [:]

    func currentConditions(for coordinate: CLLocationCoordinate2D) async -> Snapshot? {
        guard CLLocationCoordinate2DIsValid(coordinate) else { return nil }

        let key = Self.cacheKey(for: coordinate)
        if let cached = cache[key], cached.expiresAt > Date() {
            return cached.snapshot
        }

        do {
            let point = try await Self.fetchPoint(for: coordinate)

            if let observationStations = point.properties.observationStations,
               let stationID = try await Self.fetchStationID(from: observationStations) {
                let observation = try await Self.fetchLatestObservation(stationID: stationID)
                if let snapshot = Self.snapshot(from: observation.properties) {
                    cache[key] = CacheEntry(snapshot: snapshot, expiresAt: Date().addingTimeInterval(Self.cacheLifetime))
                    return snapshot
                }
            }

            if let forecastURL = point.properties.forecast {
                let forecast = try await Self.fetchForecast(forecastURL: forecastURL)
                if let snapshot = Self.snapshot(from: forecast.properties.periods.first) {
                    cache[key] = CacheEntry(snapshot: snapshot, expiresAt: Date().addingTimeInterval(Self.cacheLifetime))
                    return snapshot
                }
            }

            return nil
        } catch {
            return nil
        }
    }

    private static func fetchPoint(for coordinate: CLLocationCoordinate2D) async throws -> PointResponse {
        let url = URL(string: "https://api.weather.gov/points/\(coordinateString(coordinate.latitude)),\(coordinateString(coordinate.longitude))")!
        return try await fetch(url)
    }

    private static func fetchStationID(from stationsURLString: String) async throws -> String? {
        guard let url = URL(string: stationsURLString) else { return nil }
        let response: StationsResponse = try await fetch(url)
        return response.features.compactMap { $0.properties.stationIdentifier }.first
    }

    private static func fetchLatestObservation(stationID: String) async throws -> ObservationResponse {
        let url = URL(string: "https://api.weather.gov/stations/\(stationID)/observations/latest")!
        return try await fetch(url)
    }

    private static func fetchForecast(forecastURL: String) async throws -> ForecastResponse {
        guard let url = URL(string: forecastURL) else {
            throw URLError(.badURL)
        }
        return try await fetch(url)
    }

    private static func fetch<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("application/geo+json, application/json", forHTTPHeaderField: "Accept")
        request.setValue(userAgentString, forHTTPHeaderField: "User-Agent")

        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static var userAgentString: String {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.ecoapp.app"
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "EcoApp/\(version) (\(bundleID))"
    }

    private static func snapshot(from observation: ObservationProperties) -> Snapshot? {
        guard let temperatureText = formattedTemperature(from: observation.temperature) else { return nil }
        let conditionText = conditionText(from: observation.textDescription, rawMessage: observation.rawMessage)
        let symbolName = symbolName(for: observation.textDescription ?? observation.rawMessage ?? "")
        let accessibilityLabel = [temperatureText, conditionText]
            .compactMap { trimmedNonEmpty($0) }
            .joined(separator: ", ")

        return Snapshot(
            temperatureText: temperatureText,
            symbolName: symbolName,
            accessibilityLabel: accessibilityLabel.isEmpty ? "Current weather" : accessibilityLabel
        )
    }

    private static func snapshot(from period: ForecastPeriod?) -> Snapshot? {
        guard let period else { return nil }
        guard let temperatureText = formattedTemperature(from: period.temperature, unitCode: period.temperatureUnit) else { return nil }
        let conditionText = period.shortForecast ?? period.detailedForecast
        let symbolName = symbolName(for: period.shortForecast ?? period.detailedForecast ?? "", isDaytime: period.isDaytime ?? true)
        let accessibilityLabel = [temperatureText, conditionText]
            .compactMap { trimmedNonEmpty($0) }
            .joined(separator: ", ")

        return Snapshot(
            temperatureText: temperatureText,
            symbolName: symbolName,
            accessibilityLabel: accessibilityLabel.isEmpty ? "Current weather" : accessibilityLabel
        )
    }

    private static func formattedTemperature(from measurement: WeatherMeasurement?) -> String? {
        guard let value = measurement?.value else { return nil }
        let sourceUnit: UnitTemperature = (measurement?.unitCode?.lowercased().contains("degc") == true) ? .celsius : .fahrenheit
        return formattedTemperature(from: value, sourceUnit: sourceUnit)
    }

    private static func formattedTemperature(from temperature: Double?, unitCode: String?) -> String? {
        guard let temperature else { return nil }
        let sourceUnit: UnitTemperature
        switch (unitCode ?? "").uppercased() {
        case "C":
            sourceUnit = .celsius
        case "F":
            sourceUnit = .fahrenheit
        default:
            sourceUnit = Locale.current.measurementSystem == .metric ? .celsius : .fahrenheit
        }
        return formattedTemperature(from: temperature, sourceUnit: sourceUnit)
    }

    private static func formattedTemperature(from value: Double, sourceUnit: UnitTemperature) -> String {
        let displayUnit: UnitTemperature = Locale.current.measurementSystem == .metric ? .celsius : .fahrenheit
        let measurement = Measurement(value: value, unit: sourceUnit).converted(to: displayUnit)

        let formatter = MeasurementFormatter()
        formatter.locale = .current
        formatter.unitStyle = .short
        formatter.unitOptions = .providedUnit
        formatter.numberFormatter.maximumFractionDigits = 0
        formatter.numberFormatter.minimumFractionDigits = 0
        return formatter.string(from: measurement)
    }

    private static func conditionText(from textDescription: String?, rawMessage: String?) -> String? {
        if let textDescription = trimmedNonEmpty(textDescription) { return textDescription }
        if let rawMessage = trimmedNonEmpty(rawMessage) { return humanReadableCondition(from: rawMessage) }
        return nil
    }

    private static func symbolName(for text: String, isDaytime: Bool = true) -> String {
        let sourceText = text.lowercased()
        let category = conditionCategory(from: sourceText)

        switch category {
        case .thunder: return "cloud.bolt.rain.fill"
        case .rain: return "cloud.rain.fill"
        case .snow: return "cloud.snow.fill"
        case .fog: return "cloud.fog.fill"
        case .wind: return "wind"
        case .clear: return isDaytime ? "sun.max.fill" : "moon.stars.fill"
        case .partlyCloudy: return isDaytime ? "cloud.sun.fill" : "cloud.moon.fill"
        case .cloudy: return "cloud.fill"
        }
    }

    private static func conditionCategory(from sourceText: String) -> ConditionCategory {
        if sourceText.contains("thunder") || sourceText.contains("tstm") || sourceText.contains("ts ") { return .thunder }
        if sourceText.contains("snow") || sourceText.contains("sleet") || sourceText.contains("ice") || sourceText.contains("hail") {
            return .snow
        }
        if sourceText.contains("rain") || sourceText.contains("shower") || sourceText.contains("drizzle") || sourceText.contains("-ra") {
            return .rain
        }
        if sourceText.contains("fog") || sourceText.contains("mist") || sourceText.contains("haze") {
            return .fog
        }
        if sourceText.contains("wind") || sourceText.contains("gust") { return .wind }
        if sourceText.contains("partly") || sourceText.contains("mostly sunny") { return .partlyCloudy }
        if sourceText.contains("clear") || sourceText.contains("sunny") || sourceText.contains("few") || sourceText.contains("skc") {
            return .clear
        }
        if sourceText.contains("cloud") || sourceText.contains("overcast") || sourceText.contains("bkn") || sourceText.contains("ovc") {
            return .cloudy
        }
        return .cloudy
    }

    private static func humanReadableCondition(from rawMessage: String) -> String {
        let lookup: [(String, String)] = [
            ("thunder", "Thunderstorm"),
            ("tstm", "Thunderstorm"),
            ("snow", "Snow"),
            ("sleet", "Wintry mix"),
            ("hail", "Hail"),
            ("rain", "Rain"),
            ("shower", "Showers"),
            ("drizzle", "Drizzle"),
            ("fog", "Fog"),
            ("mist", "Mist"),
            ("haze", "Haze"),
            ("wind", "Wind"),
            ("cloud", "Cloudy"),
            ("clear", "Clear")
        ]

        let lowercased = rawMessage.lowercased()
        for (needle, label) in lookup where lowercased.contains(needle) {
            return label
        }
        return "Current conditions"
    }

    private static func cacheKey(for coordinate: CLLocationCoordinate2D) -> String {
        "\(coordinateString(coordinate.latitude)),\(coordinateString(coordinate.longitude))"
    }

    private static func coordinateString(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func trimmedNonEmpty(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
