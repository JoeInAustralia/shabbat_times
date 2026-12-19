import Foundation

public enum OmerDisplayWording: String, Equatable, Sendable {
    case tonight
    case lastNight
    /// The morning boundary cannot be determined. Do not claim a solar time.
    case undetermined
}

public struct OmerDisplayState: Equatable, Sendable {
    public let count: OmerCount?
    public let wording: OmerDisplayWording?
    /// A display update suggestion, not a religious deadline.
    public let nextRefresh: Date
}

/// Display-only selection; never determines whether a blessing may be recited.
/// The count advances at local civil noon, not midnight or nightfall.
public struct OmerDisplay: Sendable {
    private let calendar = SeasonalCalendar()
    public init() {}

    public func state(at now: Date, location: CalculationLocation) throws -> OmerDisplayState {
        let zone = location.timeZone
        let today = try CivilDate(containing: now, in: zone)
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = zone
        let noon = try localNoon(today, calendar: gregorian)
        if now < noon {
            let count = try calendar.omer(onDaytime: today)
            guard let count = count else {
                return OmerDisplayState(count: nil, wording: nil, nextRefresh: noon)
            }
            // Sunrise is an unambiguous morning indicator for the wording,
            // not the halachic dawn or the deadline for a blessing.
            let sunrise = try SolarCalculator().times(on: today, at: location).sunrise
            if let sunrise = sunrise {
                if now < sunrise {
                    return OmerDisplayState(count: count, wording: .tonight,
                                            nextRefresh: min(noon, sunrise))
                }
                return OmerDisplayState(count: count, wording: .lastNight, nextRefresh: noon)
            }
            return OmerDisplayState(count: count, wording: .undetermined, nextRefresh: noon)
        }

        let count = try calendar.omer(onEvening: today)
        let tomorrowStart = try today.interval(in: zone).end
        let tomorrow = try CivilDate(containing: tomorrowStart, in: zone)
        let tomorrowNoon = try localNoon(tomorrow, calendar: gregorian)
        guard let count = count else {
            return OmerDisplayState(count: nil, wording: nil, nextRefresh: tomorrowNoon)
        }
        let sunrise = try SolarCalculator().times(on: tomorrow, at: location).sunrise
        // If morning has no calculable sunrise, refresh at the next civil day
        // to switch to neutral wording, without inventing a solar time.
        let refresh = sunrise.map { min($0, tomorrowNoon) } ?? tomorrowStart
        return OmerDisplayState(count: count, wording: .tonight, nextRefresh: refresh)
    }

    private func localNoon(_ date: CivilDate, calendar: Calendar) throws -> Date {
        guard let result = calendar.date(from: DateComponents(year: date.year, month: date.month,
                                day: date.day, hour: 12)) else {
            throw CalculationError.invalidCivilDate
        }
        return result
    }
}
