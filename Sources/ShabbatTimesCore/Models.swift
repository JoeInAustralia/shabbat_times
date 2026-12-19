import Foundation

public enum CalculationError: Error, Equatable {
    case invalidCoordinates
    case invalidTimeZone
    case invalidElevation
    case missingElevation
    case invalidCivilDate
    case invalidTimingPreference
    case invalidCalendarPattern
    case invalidDateRange
}

public enum LocationSource: Equatable, Sendable {
    case named
    case measured
}

/// Coordinates are decimal degrees, north and east positive.
/// Elevation is metres above mean sea level, not height above the ground.
public struct CalculationLocation: Equatable, Sendable {
    public let name: String
    public let latitude: Double
    public let longitude: Double
    public let timeZone: TimeZone
    public let elevationMetres: Double?
    public let source: LocationSource
    /// ISO country code supplied by the named-place or reverse-geocoding provider.
    public let countryCode: String?

    public var displayName: String { source == .measured ? name + "*" : name }

    public init(name: String, latitude: Double, longitude: Double,
                timeZoneIdentifier: String, elevationMetres: Double? = nil,
                source: LocationSource = .named, countryCode: String? = nil) throws {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw CalculationError.invalidCoordinates
        }
        guard let zone = TimeZone(identifier: timeZoneIdentifier) else {
            throw CalculationError.invalidTimeZone
        }
        if let elevation = elevationMetres, !elevation.isFinite {
            throw CalculationError.invalidElevation
        }
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.timeZone = zone
        self.elevationMetres = elevationMetres
        self.source = source
        self.countryCode = countryCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}

/// A Gregorian civil date in the selected location, never in the device's
/// implicit time zone. Restricted to the modern calculation range.
public struct CivilDate: Equatable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) throws {
        guard (1900...2100).contains(year), (1...12).contains(month),
              (1...31).contains(day) else { throw CalculationError.invalidCivilDate }
        self.year = year
        self.month = month
        self.day = day
        _ = try interval(in: TimeZone(secondsFromGMT: 0)!)
    }

    public func interval(in zone: TimeZone) throws -> DateInterval {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        guard let date = calendar.date(from: components) else {
            throw CalculationError.invalidCivilDate
        }
        let actual = calendar.dateComponents([.year, .month, .day], from: date)
        guard actual.year == year, actual.month == month, actual.day == day,
              let interval = calendar.dateInterval(of: .day, for: date) else {
            throw CalculationError.invalidCivilDate
        }
        return interval
    }
}

/// The configured end-of-day convention is shared by Havdalah and
/// candle lighting that must wait until nightfall.
public enum NightfallMethod: Equatable, Sendable {
    case solarDepression(degrees: Double)
    case minutesAfterSunset(Int)
}

public struct TimingPreferences: Equatable, Sendable {
    public let candleLightingMinutesBeforeSunset: Int
    public let nightfall: NightfallMethod
    public let useElevation: Bool

    public init(candleLightingMinutesBeforeSunset: Int = 18,
                nightfall: NightfallMethod = .solarDepression(degrees: 8.5),
                useElevation: Bool = false) throws {
        guard (0...180).contains(candleLightingMinutesBeforeSunset) else {
            throw CalculationError.invalidTimingPreference
        }
        switch nightfall {
        case .solarDepression(let degrees):
            guard degrees > 0.833, degrees <= 30 else {
                throw CalculationError.invalidTimingPreference
            }
        case .minutesAfterSunset(let minutes):
            guard (1...180).contains(minutes) else {
                throw CalculationError.invalidTimingPreference
            }
        }
        self.candleLightingMinutesBeforeSunset = candleLightingMinutesBeforeSunset
        self.nightfall = nightfall
        self.useElevation = useElevation
    }

    public static let standard = try! TimingPreferences()
}

/// Absolute instants. These are astronomical candidates, not a determination
/// that an observance actually applies to the requested civil date.
/// A nil event means the crossing does not exist or cannot be resolved.
public enum SolarUnavailableReason: String, Equatable, Sendable {
    case noSunriseOrSunset
    case nightfallNotReached
}

public struct DailySolarTimes: Equatable, Sendable {
    public let sunrise: Date?
    public let unavailableReason: SolarUnavailableReason?
    public let sunset: Date?
    public let beforeSunsetLighting: Date?
    public let nightfall: Date?
}
