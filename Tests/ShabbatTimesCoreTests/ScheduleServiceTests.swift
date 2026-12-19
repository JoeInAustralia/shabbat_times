import Foundation
import XCTest
@testable import ShabbatTimesCore

final class ScheduleServiceTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> CivilDate {
        try CivilDate(year: year, month: month, day: day)
    }

    private func service(_ name: String = "Melbourne", _ latitude: Double = -37.814,
                         _ longitude: Double = 144.96332, _ zone: String = "Australia/Melbourne",
                         preference: FestivalPreference = .diaspora,
                         timing: TimingPreferences = .standard) throws -> ScheduleService {
        let location = try CalculationLocation(name: name, latitude: latitude, longitude: longitude,
                                               timeZoneIdentifier: zone)
        return ScheduleService(configuration: ScheduleConfiguration(location: location,
                                timing: timing, festivalPreference: preference))
    }

    private func instant(_ date: CivilDate, _ hour: Int, _ minute: Int,
                         _ service: ScheduleService) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = service.configuration.location.timeZone
        return try XCTUnwrap(calendar.date(from: DateComponents(
            year: date.year, month: date.month, day: date.day, hour: hour, minute: minute)))
    }

    func testOrdinaryWeekTransitionsAtDisplayedHavdalah() throws {
        let s = try service()
        let friday = try date(2026, 12, 18)
        let now = try instant(friday, 12, 0, s)
        let before = try s.currentOrNext(at: now)
        XCTAssertEqual(before.phase, .upcoming)
        XCTAssertEqual(before.scheduledPeriod.period.days[0].parashot, ["Vayigash"])
        let events = before.scheduledPeriod.events
        let lighting = try XCTUnwrap(events.first?.time.instant)
        let havdalah = try XCTUnwrap(events.last?.time.instant)
        XCTAssertEqual(before.nextRefresh, lighting)
        let during = try s.currentOrNext(at: lighting)
        XCTAssertEqual(during.phase, .inProgress)
        XCTAssertEqual(during.nextRefresh, havdalah)
        XCTAssertEqual(try s.currentOrNext(at: havdalah.addingTimeInterval(-1)).scheduledPeriod,
                       before.scheduledPeriod)
        let after = try s.currentOrNext(at: havdalah)
        XCTAssertEqual(after.phase, .upcoming)
        XCTAssertEqual(after.scheduledPeriod.period.days[0].civilDate, try date(2026, 12, 26))
    }

    func testThreeDayPeriodRetainedUntilFinalEnd() throws {
        let s = try service()
        let previous = try s.currentOrNext(at: instant(date(2025, 4, 5), 12, 0, s))
        XCTAssertEqual(previous.scheduledPeriod.period.days.count, 1)
        let priorEnd = try XCTUnwrap(previous.scheduledPeriod.events.last?.time.instant)
        let next = try s.currentOrNext(at: priorEnd)
        XCTAssertEqual(next.scheduledPeriod.period.days.count, 3)
        let events = next.scheduledPeriod.events
        XCTAssertEqual(events.map { $0.event.kind }, [.lightingBeforeSunset,
                         .lightingAfterNightfall, .lightingAfterNightfall, .finalHavdalah])
        for i in 0..<events.count - 1 {
            let time = try XCTUnwrap(events[i].time.instant)
            let snapshot = try s.currentOrNext(at: time)
            XCTAssertEqual(snapshot.scheduledPeriod, next.scheduledPeriod)
            XCTAssertEqual(snapshot.nextRefresh, try XCTUnwrap(events[i + 1].time.instant))
        }
        let end = try XCTUnwrap(events.last?.time.instant)
        XCTAssertNotEqual(try s.currentOrNext(at: end).scheduledPeriod, next.scheduledPeriod)
    }

    func testNoDistantFestivalReplacesInterveningShabbat() throws {
        let s = try service()
        let prior = try s.currentOrNext(at: instant(date(2021, 9, 3), 12, 0, s))
        XCTAssertEqual(prior.scheduledPeriod.period.days.count, 1)
        let end = try XCTUnwrap(prior.scheduledPeriod.events.last?.time.instant)
        let festival = try s.currentOrNext(at: end)
        XCTAssertEqual(festival.scheduledPeriod.period.days.count, 2)
        XCTAssertEqual(festival.scheduledPeriod.events.first?.event.civilDate, try date(2021, 9, 6))
    }

    func testActualDateRangeIncludesAfterMidnightHavdalah() throws {
        let s = try service("Gothenburg", 57.7089, 11.9746, "Europe/Stockholm")
        let saturday = try date(2026, 6, 20)
        let sunday = try date(2026, 6, 21)
        let snapshot = try s.currentOrNext(at: instant(sunday, 0, 10, s))
        XCTAssertEqual(snapshot.phase, .inProgress)
        let end = try XCTUnwrap(snapshot.scheduledPeriod.events.last?.time.instant)
        XCTAssertEqual(try CivilDate(containing: end, in: s.configuration.location.timeZone), sunday)
        XCTAssertTrue(try s.events(from: saturday, through: saturday).isEmpty)
        let rows = try s.events(from: sunday, through: sunday)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.event.kind, .finalHavdalah)
        XCTAssertEqual(rows.first?.event.civilDate, saturday)
        XCTAssertEqual(rows.first?.time.instant, end)
        XCTAssertNotEqual(try s.currentOrNext(at: end).scheduledPeriod, snapshot.scheduledPeriod)
    }

    func testConservativeRoundingAtHolyDayConjunctions() throws {
        let s = try service()
        let location = s.configuration.location
        let solar = SolarCalculator()
        // Friday of Rosh Hashanah 5785 leads into Shabbat.
        let friday = try date(2024, 10, 4)
        let pre = try XCTUnwrap(s.events(from: friday, through: friday).first)
        XCTAssertEqual(pre.event.kind, .lightingBeforeSunset)
        XCTAssertTrue(pre.event.requiresExistingFlame)
        let rawPre = try XCTUnwrap(solar.times(on: friday, at: location).beforeSunsetLighting)
        let roundedPre = try XCTUnwrap(pre.time.instant)
        XCTAssertLessThanOrEqual(roundedPre, rawPre)
        XCTAssertLessThan(rawPre.timeIntervalSince(roundedPre), 60)
        // Saturday preceding Pesach 5785 leads into Yom Tov.
        let saturday = try date(2025, 4, 12)
        let post = try XCTUnwrap(s.events(from: saturday, through: saturday).first)
        XCTAssertEqual(post.event.kind, .lightingAfterNightfall)
        XCTAssertTrue(post.event.includesShabbatToFestivalHavdalah)
        let rawPost = try XCTUnwrap(solar.times(on: saturday, at: location).nightfall)
        let roundedPost = try XCTUnwrap(post.time.instant)
        XCTAssertGreaterThanOrEqual(roundedPost, rawPost)
        XCTAssertLessThan(roundedPost.timeIntervalSince(rawPost), 60)
    }

    func testConservativeRoundingAndDateRange() throws {
        let s = try service()
        let friday = try date(2026, 12, 18)
        let saturday = try date(2026, 12, 19)
        let rows = try s.events(from: friday, through: saturday)
        XCTAssertEqual(rows.count, 2)
        let solar = SolarCalculator()
        let rawLight = try XCTUnwrap(solar.times(on: friday, at: s.configuration.location).beforeSunsetLighting)
        let rawEnd = try XCTUnwrap(solar.times(on: saturday, at: s.configuration.location).nightfall)
        let lighting = try XCTUnwrap(rows[0].time.instant)
        let end = try XCTUnwrap(rows[1].time.instant)
        XCTAssertLessThanOrEqual(lighting, rawLight)
        XCTAssertLessThan(rawLight.timeIntervalSince(lighting), 60)
        XCTAssertGreaterThanOrEqual(end, rawEnd)
        XCTAssertLessThan(end.timeIntervalSince(rawEnd), 60)
        XCTAssertEqual(lighting.timeIntervalSince1970.truncatingRemainder(dividingBy: 60), 0)
        XCTAssertEqual(end.timeIntervalSince1970.truncatingRemainder(dividingBy: 60), 0)
        XCTAssertEqual(try s.events(from: friday, through: friday), [rows[0]])
        XCTAssertEqual(try s.events(from: saturday, through: saturday), [rows[1]])
        XCTAssertThrowsError(try s.events(from: saturday, through: friday))
    }

    func testUnavailableFinalTimeNeverInventsHavdalah() throws {
        let s = try service("Helsinki", 60.1699, 24.9384, "Europe/Helsinki")
        let saturday = try date(2026, 6, 20)
        let current = try s.currentOrNext(at: instant(saturday, 12, 0, s))
        XCTAssertEqual(current.phase, .timingUnavailable)
        XCTAssertEqual(current.scheduledPeriod.events.last?.time, .unavailable(.nightfallNotReached))
        let midnight = try saturday.interval(in: s.configuration.location.timeZone).end
        XCTAssertEqual(current.nextRefresh, midnight)
        let next = try s.currentOrNext(at: midnight)
        XCTAssertNotEqual(next.scheduledPeriod, current.scheduledPeriod)
        XCTAssertEqual(try s.events(from: saturday, through: saturday).first?.time,
                       .unavailable(.nightfallNotReached))
    }

    func testPolarUnavailableRetainsCalendarEvents() throws {
        let s = try service("Tromsø", 69.6492, 18.9553, "Europe/Oslo")
        let friday = try date(2026, 6, 19)
        let saturday = try date(2026, 6, 20)
        let rows = try s.events(from: friday, through: saturday)
        XCTAssertEqual(rows.map(\.time), [.unavailable(.noSunriseOrSunset), .unavailable(.noSunriseOrSunset)])
        let current = try s.currentOrNext(at: instant(friday, 12, 0, s))
        XCTAssertEqual(current.phase, .timingUnavailable)
    }

    func testIsraelOverrideAndYearBoundary() throws {
        let s = try service(preference: .israel)
        let first = try date(2025, 4, 11)
        let last = try date(2025, 4, 14)
        XCTAssertEqual(try s.events(from: first, through: last).count, 3)
        XCTAssertEqual(s.configuration.observance, .israel)
        let ordinary = try service()
        // Friday Dec 31, 2027 and Saturday Jan 1, 2028.
        let rows = try ordinary.events(from: date(2027, 12, 31), through: date(2028, 1, 1))
        XCTAssertEqual(rows.map { $0.event.kind }, [.lightingBeforeSunset, .finalHavdalah])
    }
}
