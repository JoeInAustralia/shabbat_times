import Foundation

public struct OmerCount: Equatable, Sendable {
    public let day: Int
    public var weeks: Int { day / 7 }
    public var remainingDays: Int { day % 7 }
}

public struct RainRequestStart: Equatable, Sendable {
    /// The conventional first evening of the season, even if it is Shabbat.
    public let nominalEvening: CivilDate
    /// The first weekday Maariv where the rain request is actually recited.
    public let firstWeekdayMaariv: CivilDate
}

/// Calendar facts independent of astronomical timing or notification policy.
/// These observances do not create or extend Shabbat/Yom Tov periods.
public struct SeasonalCalendar: Sendable {
    public init() {}

    /// Number of Chanukah lights (excluding the shamash) for the coming
    /// evening, using its nominal civil date.
    public func chanukahLights(onEvening date: CivilDate) throws -> Int? {
        let number = try JewishCalendar.number(date) + 1
        let hebrew = JewishCalendar.hebrewDate(number: number)
        let start = monthStart(.kislev, year: hebrew.year) + 24
        let count = number - start + 1
        return (1...8).contains(count) ? count : nil
    }

    /// Omer count beginning on the evening of this nominal civil date.
    public func omer(onEvening date: CivilDate) throws -> OmerCount? {
        countForDay(try JewishCalendar.number(date) + 1)
    }

    /// Count associated with this civil daytime (the previous night's count).
    /// May be useful to someone who missed the count overnight.
    public func omer(onDaytime date: CivilDate) throws -> OmerCount? {
        countForDay(try JewishCalendar.number(date))
    }

    /// Standard Israel or Diaspora rain-request season beginning in the
    /// given Gregorian year. The caller chooses the prayer convention,
    /// independently of the festival override.
    public func rainRequestStart(inGregorianYear year: Int,
                                 convention: FestivalCalendar) throws -> RainRequestStart {
        guard (1900...2100).contains(year) else { throw CalculationError.invalidCivilDate }
        let evening: Int
        if convention == .israel {
            // The autumn Hebrew year has begun by Cheshvan.
            evening = monthStart(.cheshvan, year: year + 3761) + 5
        } else {
            // Sixty-day tekufah convention, not the observed equinox.
            // Julian four-year cycle continues even across Gregorian 2100.
            // Gregorian century adjustment changes in December 2100.
            let day = 4 + (year == 2100 ? 1 : 0) + (year % 4 == 3 ? 1 : 0)
            evening = try JewishCalendar.number(CivilDate(year: year, month: 12, day: day))
        }
        // No weekday Amidah on Friday night. Resume on Saturday night.
        let actual = JewishCalendar.weekday(evening) == 5 ? evening + 1 : evening
        return RainRequestStart(nominalEvening: try JewishCalendar.civilDate(evening),
                                firstWeekdayMaariv: try JewishCalendar.civilDate(actual))
    }

    private func countForDay(_ number: Int) -> OmerCount? {
        let hebrew = JewishCalendar.hebrewDate(number: number)
        let first = monthStart(.nisan, year: hebrew.year) + 15
        let count = number - first + 1
        return (1...49).contains(count) ? OmerCount(day: count) : nil
    }

    private func monthStart(_ month: HebrewMonth, year: Int) -> Int {
        JewishCalendar.newYear(year) +
            JewishCalendar.months(year).prefix { $0.0 != month }.reduce(0) { $0 + $1.1 }
    }
}
