import Foundation
import ShabbatTimesCore

struct SavedPlace: Codable, Equatable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String
    var countryCode: String?
    var elevation: Double?
    var measured: Bool = false
    var horizontalAccuracy: Double? = nil

    var id: String { name + timeZoneID }
    var displayName: String { measured ? name + "*" : name }

    var coordinateName: String {
        String(format: "%.4f°, %.4f°", latitude, longitude)
    }

    var calculationLocation: CalculationLocation {
        get throws {
            try CalculationLocation(name: name, latitude: latitude, longitude: longitude,
                timeZoneIdentifier: timeZoneID, elevationMetres: elevation,
                source: measured ? .measured : .named, countryCode: countryCode)
        }
    }

    // Starter offline city-centre presets; users may choose precise coordinates instead.
    static let presets: [SavedPlace] = [
        .init(name: "Melbourne, Australia", latitude: -37.814, longitude: 144.96332, timeZoneID: "Australia/Melbourne", countryCode: "AU"),
        .init(name: "Sydney, Australia", latitude: -33.8688, longitude: 151.2093, timeZoneID: "Australia/Sydney", countryCode: "AU"),
        .init(name: "Perth, Australia", latitude: -31.9523, longitude: 115.8613, timeZoneID: "Australia/Perth", countryCode: "AU"),
        .init(name: "Jerusalem, Israel", latitude: 31.778, longitude: 35.235, timeZoneID: "Asia/Jerusalem", countryCode: "IL"),
        .init(name: "Tel Aviv, Israel", latitude: 32.0853, longitude: 34.7818, timeZoneID: "Asia/Jerusalem", countryCode: "IL"),
        .init(name: "London, United Kingdom", latitude: 51.5074, longitude: -0.1278, timeZoneID: "Europe/London", countryCode: "GB"),
        .init(name: "New York, USA", latitude: 40.7128, longitude: -74.0060, timeZoneID: "America/New_York", countryCode: "US"),
        .init(name: "Los Angeles, USA", latitude: 34.0522, longitude: -118.2437, timeZoneID: "America/Los_Angeles", countryCode: "US"),
        .init(name: "Toronto, Canada", latitude: 43.6532, longitude: -79.3832, timeZoneID: "America/Toronto", countryCode: "CA"),
        .init(name: "Paris, France", latitude: 48.8566, longitude: 2.3522, timeZoneID: "Europe/Paris", countryCode: "FR"),
        .init(name: "Johannesburg, South Africa", latitude: -26.2041, longitude: 28.0473, timeZoneID: "Africa/Johannesburg", countryCode: "ZA"),
        .init(name: "Buenos Aires, Argentina", latitude: -34.6037, longitude: -58.3816, timeZoneID: "America/Argentina/Buenos_Aires", countryCode: "AR")
    ]
}

enum EndMethod: String, Codable, CaseIterable {
    case degrees, minutes
}

struct AppSettings: Codable, Equatable {
    var place: SavedPlace?
    var festivalPreference: FestivalPreference = .automatic
    var lightingMinutes = 18
    var endMethod: EndMethod = .degrees
    var endDegrees = 8.5
    var endMinutes = 50
    var useElevation = false
    var showChanukah = true
    var showOmer = true
    var showRain = true

    var configuration: ScheduleConfiguration {
        get throws {
            guard let place else { throw CalculationError.invalidCoordinates }
            if useElevation && place.elevation == nil { throw CalculationError.missingElevation }
            return ScheduleConfiguration(location: try place.calculationLocation, timing: try timingPreferences,
                                         festivalPreference: festivalPreference)
        }
    }
    var timingPreferences: TimingPreferences {
        get throws {
            let nightfall: NightfallMethod = endMethod == .degrees ?
                .solarDepression(degrees: endDegrees) : .minutesAfterSunset(endMinutes)
            return try TimingPreferences(candleLightingMinutesBeforeSunset: lightingMinutes,
                                         nightfall: nightfall, useElevation: useElevation)
        }
    }

    static func decode(_ data: Data) -> AppSettings {
        (try? JSONDecoder().decode(AppSettings.self, from: data)) ?? AppSettings()
    }
    func encoded() throws -> Data { try JSONEncoder().encode(self) }
}

/// Keep the original app preferences so existing installs do not lose their
/// location. Mirror them into an App Group for the independently run widget.
enum WidgetSettingsStore {
    static let groupID = "group.com.joeinaustralia.shabbattimes"
    static let key = "shabbatTimes.settings.v1"
    static let widgetKind = "ShabbatTimesWidget"

    private static var defaults: UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil
        else { return nil }
        return UserDefaults(suiteName: groupID)
    }

    static func read() -> AppSettings? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AppSettings.self, from: data)
    }

    /// True only if a new shared copy was actually written.
    @discardableResult
    static func publish(_ data: Data) -> Bool {
        guard let defaults, defaults.data(forKey: key) != data else { return false }
        defaults.set(data, forKey: key)
        return true
    }
}
