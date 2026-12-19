import Foundation

public enum HolyDayEventKind: String, Equatable, Sendable {
    case lightingBeforeSunset
    case lightingAfterNightfall
    case finalHavdalah
}

/// Expected observance on the evening of civilDate, independent of astronomy.
public struct HolyDayEvent: Equatable, Sendable {
    public let civilDate: CivilDate
    public let kind: HolyDayEventKind
    public let departingDay: JewishCalendarDay
    public let enteringDay: JewishCalendarDay
    /// Lighting must be from a pre-existing flame when continuing from a holy day.
    public let requiresExistingFlame: Bool
    /// Shabbat into Yom Tov has Havdalah as part of festival Kiddush, not a separate end.
    public let includesShabbatToFestivalHavdalah: Bool
}

public struct HolyDayPeriod: Equatable, Sendable {
    public let days: [JewishCalendarDay]
    public let events: [HolyDayEvent]
}

public enum EventTime: Equatable, Sendable {
    case available(Date)
    case unavailable(SolarUnavailableReason)
}

public struct TimedHolyDayEvent: Equatable, Sendable {
    public let event: HolyDayEvent
    public let time: EventTime
}

public struct HolyDaySchedule: Sendable {
    public init() {}

    /// Returns the complete periods intersecting the inclusive CIVIL evening-date
    /// range, including events outside the range that belong to those periods.
    /// An individual timed event may actually occur after civil midnight.
    public func periods(from first: CivilDate, through last: CivilDate,
                        observance: FestivalCalendar) throws -> [HolyDayPeriod] {
        let start = try JewishCalendar.number(first)
        let end = try JewishCalendar.number(last)
        guard start <= end else { throw CalculationError.invalidDateRange }
        let calendar = JewishCalendar()
        func holy(_ n: Int) -> Bool {
            JewishCalendar.weekday(n) == 6 ||
                JewishCalendar.festivals(JewishCalendar.hebrewDate(number: n), observance)
                    .contains { $0.isFullFestival }
        }
        var result: [HolyDayPeriod] = []
        var cursor = start
        // If the first requested evening lies in a period, include its entire beginning.
        while holy(cursor - 1) && holy(cursor) { cursor -= 1 }
        while cursor <= end + 1 {
            if !holy(cursor) { cursor += 1; continue }
            let firstDay = cursor
            while holy(cursor) { cursor += 1 }
            let lastDay = cursor - 1
            guard lastDay >= start, firstDay - 1 <= end else { continue }
            let days = try (firstDay...lastDay).map { try calendar.day(number: $0, observance: observance) }
            let previous = try calendar.day(number: firstDay - 1, observance: observance)
            let following = try calendar.day(number: lastDay + 1, observance: observance)
            let all = [previous] + days + [following]
            let events = all.indices.dropLast().map { i in
                let from = all[i], to = all[i + 1]
                let kind: HolyDayEventKind
                if !to.isHolyDay { kind = .finalHavdalah }
                else if to.isShabbat || !from.isHolyDay { kind = .lightingBeforeSunset }
                else { kind = .lightingAfterNightfall }
                return HolyDayEvent(civilDate: from.civilDate, kind: kind,
                                    departingDay: from, enteringDay: to,
                                    requiresExistingFlame: from.isHolyDay && to.isHolyDay,
                                    includesShabbatToFestivalHavdalah: from.isShabbat && to.isHolyDay && !to.isShabbat)
            }
            result.append(HolyDayPeriod(days: days, events: events))
        }
        return result
    }

    /// Resolve the calendar preference at the selected location, never the device's current location.
    public func periods(from first: CivilDate, through last: CivilDate,
                        at location: CalculationLocation,
                        festivalPreference: FestivalPreference = .automatic) throws -> [HolyDayPeriod] {
        try periods(from: first, through: last, observance: festivalPreference.resolve(at: location))
    }

    public func timedEvents(in period: HolyDayPeriod, at location: CalculationLocation,
                            preferences: TimingPreferences = .standard) throws -> [TimedHolyDayEvent] {
        try period.events.map { event in
            let times = try SolarCalculator().times(on: event.civilDate, at: location, preferences: preferences)
            let instant = event.kind == .lightingBeforeSunset ? times.beforeSunsetLighting : times.nightfall
            let time: EventTime = instant.map { .available($0) }
                ?? .unavailable(times.unavailableReason ?? .nightfallNotReached)
            return TimedHolyDayEvent(event: event, time: time)
        }
    }
}
