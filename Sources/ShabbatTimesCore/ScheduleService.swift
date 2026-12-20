import Foundation

/// The configuration shared by the app, widgets, notifications and exports.
public struct ScheduleConfiguration: Equatable, Sendable {
    public let location: CalculationLocation
    public let timing: TimingPreferences
    public let festivalPreference: FestivalPreference

    public init(location: CalculationLocation, timing: TimingPreferences = .standard,
                festivalPreference: FestivalPreference = .automatic) {
        self.location = location
        self.timing = timing
        self.festivalPreference = festivalPreference
    }

    public var observance: FestivalCalendar { festivalPreference.resolve(at: location) }
}

/// All events in an uninterrupted period, including elapsed events.
/// Service times use conservative whole-minute rounding; the lower-level
/// astronomical engine still exposes its original unrounded instants.
public struct ScheduledPeriod: Equatable, Sendable {
    public let period: HolyDayPeriod
    public let events: [TimedHolyDayEvent]
}

public enum PeriodPhase: String, Equatable, Sendable {
    case upcoming
    /// From the first candle-lighting time until final Havdalah; not a ruling
    /// about when an individual's observance legally begins.
    case inProgress
    /// A start or end time needed to determine the phase is unavailable.
    case timingUnavailable
}

public struct ScheduleSnapshot: Equatable, Sendable {
    public let configuration: ScheduleConfiguration
    public let scheduledPeriod: ScheduledPeriod
    public let phase: PeriodPhase
    /// Next instant at which a display may need updating. This is not a promise
    /// that WidgetKit will execute at that instant, nor necessarily a ritual time.
    public let nextRefresh: Date
}

public struct ScheduleService: Sendable {
    public let configuration: ScheduleConfiguration
    private let schedule = HolyDaySchedule()

    public init(configuration: ScheduleConfiguration) {
        self.configuration = configuration
    }

    /// Select the current period (until its final displayed Havdalah time),
    /// or the next period. Never skips an intervening independent Shabbat.
    public func currentOrNext(at now: Date) throws -> ScheduleSnapshot {
        let today = try CivilDate(containing: now, in: configuration.location.timeZone)
        let todayNumber = try JewishCalendar.number(today)
        // Nightfall may occur after civil midnight; pre-sunset lighting may
        // also cross midnight with a sufficiently large custom offset.
        let lower = max(try JewishCalendar.number(CivilDate(year: 1900, month: 1, day: 1)),
                        todayNumber - 1)
        let upper = min(try JewishCalendar.number(CivilDate(year: 2100, month: 12, day: 31)),
                        todayNumber + 8)
        let periods = try schedule.periods(from: JewishCalendar.civilDate(lower),
                                           through: JewishCalendar.civilDate(upper),
                                           observance: configuration.observance)
        for period in periods {
            let timed = try scheduled(period)
            let first = timed.events[0]
            let last = timed.events[timed.events.count - 1]
            let start = first.time.instant
            let end = last.time.instant
            let startDay = try first.event.civilDate.interval(in: configuration.location.timeZone)
            let endDay = try last.event.civilDate.interval(in: configuration.location.timeZone)
            // Missing final time: only a display policy, not a declaration that
            // Shabbat/Yom Tov ended. Keep its warning visible through that civil day.
            let rollover = end ?? endDay.end
            guard now < rollover else { continue }

            let phase: PeriodPhase
            if let start = start, now < start { phase = .upcoming }
            else if start == nil && now < startDay.start { phase = .upcoming }
            else if start == nil || end == nil { phase = .timingUnavailable }
            else { phase = .inProgress }

            var refreshes = timed.events.compactMap { $0.time.instant }.filter { $0 > now }
            if start == nil && startDay.start > now { refreshes.append(startDay.start) }
            refreshes.append(rollover)
            return ScheduleSnapshot(configuration: configuration, scheduledPeriod: timed,
                                    phase: phase, nextRefresh: refreshes.min() ?? rollover)
        }
        throw CalculationError.invalidDateRange
    }

    /// Inclusive local civil-date range. Available events are included by their
    /// rounded, actual local date; unavailable events by nominal evening date.
    /// No duplicate events when a period spans a range boundary.
    public func events(from first: CivilDate, through last: CivilDate) throws -> [TimedHolyDayEvent] {
        let lower = try JewishCalendar.number(first)
        let upper = try JewishCalendar.number(last)
        guard lower <= upper else { throw CalculationError.invalidDateRange }
        let zone = configuration.location.timeZone
        let firstInstant = try first.interval(in: zone).start
        let endInstant = try last.interval(in: zone).end
        // Query an extra date at each edge for crossing local midnight.
        let minDay = try JewishCalendar.number(CivilDate(year: 1900, month: 1, day: 1))
        let maxDay = try JewishCalendar.number(CivilDate(year: 2100, month: 12, day: 31))
        let periods = try schedule.periods(from: JewishCalendar.civilDate(max(minDay, lower - 1)),
                                           through: JewishCalendar.civilDate(min(maxDay, upper + 1)),
                                           observance: configuration.observance)
        var rows: [(event: TimedHolyDayEvent, order: Date)] = []
        for period in periods {
            for item in try scheduled(period).events {
                if let instant = item.time.instant {
                    if instant >= firstInstant && instant < endInstant {
                        rows.append((item, instant))
                    }
                } else {
                    let nominal = try JewishCalendar.number(item.event.civilDate)
                    if (lower...upper).contains(nominal) {
                        // Sort unavailable evening events with their date; this
                        // key is internal and never presented as an event time.
                        let key = try item.event.civilDate.interval(in: zone).end
                        rows.append((item, key))
                    }
                }
            }
        }
        return rows.sorted {
            if $0.order != $1.order { return $0.order < $1.order }
            // Stable ordering for equal keys without inventing timestamps.
            let a = $0.event.event.civilDate
            let b = $1.event.event.civilDate
            if a.year != b.year { return a.year < b.year }
            if a.month != b.month { return a.month < b.month }
            return a.day < b.day
        }.map { $0.event }
    }

    /// The single conservative rounding policy used by both the app and diagnostics.
    public static func displayInstant(_ instant: Date, kind: HolyDayEventKind) -> Date {
        let minute = instant.timeIntervalSince1970 / 60
        let rounded = kind == .lightingBeforeSunset ? floor(minute) : ceil(minute)
        return Date(timeIntervalSince1970: rounded * 60)
    }

    private func scheduled(_ period: HolyDayPeriod) throws -> ScheduledPeriod {
        let raw = try schedule.timedEvents(in: period, at: configuration.location,
                                           preferences: configuration.timing)
        let events = raw.map { item -> TimedHolyDayEvent in
            guard let instant = item.time.instant else { return item }
            return TimedHolyDayEvent(event: item.event,
                                     time: .available(Self.displayInstant(instant, kind: item.event.kind)))
        }
        return ScheduledPeriod(period: period, events: events)
    }
}

extension EventTime {
    public var instant: Date? {
        if case .available(let date) = self { return date }
        return nil
    }
}

extension CivilDate {
    /// Resolve an instant to the local civil date, independent of device settings.
    public init(containing instant: Date, in zone: TimeZone) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: instant)
        guard let year = parts.year, let month = parts.month, let day = parts.day else {
            throw CalculationError.invalidCivilDate
        }
        try self.init(year: year, month: month, day: day)
    }
}
