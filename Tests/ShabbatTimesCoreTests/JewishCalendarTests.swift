import Foundation
import XCTest
@testable import ShabbatTimesCore

final class JewishCalendarTests: XCTestCase {
    let calendar = JewishCalendar()
    let schedule = HolyDaySchedule()

    func date(_ y: Int, _ m: Int, _ d: Int) throws -> CivilDate {
        try CivilDate(year: y, month: m, day: d)
    }

    func day(_ y: Int, _ m: Int, _ d: Int, _ region: FestivalCalendar = .diaspora) throws -> JewishCalendarDay {
        try calendar.day(on: date(y, m, d), observance: region)
    }

    func testHebrewDatesAndLeapYears() throws {
        XCTAssertEqual(try day(2023, 9, 16).hebrewDate, HebrewDate(year: 5784, month: .tishrei, day: 1))
        XCTAssertEqual(try day(2024, 3, 24).hebrewDate, HebrewDate(year: 5784, month: .adarII, day: 14))
        XCTAssertEqual(try day(2025, 4, 13).hebrewDate, HebrewDate(year: 5785, month: .nisan, day: 15))
        XCTAssertEqual(try day(2026, 5, 22).hebrewDate, HebrewDate(year: 5786, month: .sivan, day: 6))
        XCTAssertEqual(try day(2026, 9, 12).hebrewDate, HebrewDate(year: 5787, month: .tishrei, day: 1))
        XCTAssertTrue(JewishCalendar.isLeapYear(5784))
        XCTAssertFalse(JewishCalendar.isLeapYear(5785))
    }

    func testLocalDefaultAndOverride() throws {
        let australia = try CalculationLocation(name: "Melbourne", latitude: -37.8, longitude: 145,
            timeZoneIdentifier: "Australia/Melbourne", countryCode: "AU")
        let israel = try CalculationLocation(name: "Jerusalem", latitude: 31.78, longitude: 35.22,
            timeZoneIdentifier: "Asia/Jerusalem", countryCode: "il")
        XCTAssertEqual(FestivalPreference.automatic.resolve(at: australia), .diaspora)
        XCTAssertEqual(FestivalPreference.automatic.resolve(at: israel), .israel)
        XCTAssertEqual(FestivalPreference.israel.resolve(at: australia), .israel)
        XCTAssertEqual(FestivalPreference.diaspora.resolve(at: israel), .diaspora)
        let first = try date(2025, 4, 11)
        let last = try date(2025, 4, 14)
        XCTAssertEqual(try schedule.periods(from: first, through: last, at: australia)[0].days.count, 3)
        XCTAssertEqual(try schedule.periods(from: first, through: last, at: australia,
                                             festivalPreference: .israel)[0].days.count, 2)
    }

    func testUnknownCountryDefaultsToDiasporaEvenInIsraelTimeZone() throws {
        let unknown = try CalculationLocation(name: "At sea", latitude: 32, longitude: 34,
            timeZoneIdentifier: "Asia/Jerusalem")
        XCTAssertEqual(FestivalPreference.automatic.resolve(at: unknown), .diaspora)
        XCTAssertEqual(FestivalPreference.israel.resolve(at: unknown), .israel)
        let blank = try CalculationLocation(name: "Unknown", latitude: 32, longitude: 34,
            timeZoneIdentifier: "Asia/Jerusalem", countryCode: "")
        XCTAssertEqual(FestivalPreference.automatic.resolve(at: blank), .diaspora)
    }

    func testPesachBeginsSaturdayNight() throws {
        let periods = try schedule.periods(from: date(2025, 4, 11), through: date(2025, 4, 14),
                                            observance: .diaspora)
        let period = try XCTUnwrap(periods.first)
        XCTAssertEqual(periods.count, 1)
        XCTAssertEqual(period.days.count, 3)
        XCTAssertEqual(period.events.map(\.kind), [.lightingBeforeSunset, .lightingAfterNightfall,
                                                   .lightingAfterNightfall, .finalHavdalah])
        XCTAssertEqual(period.events.map { $0.civilDate.day }, [11, 12, 13, 14])
        XCTAssertEqual(period.events.map(\.requiresExistingFlame), [false, true, true, false])
        XCTAssertEqual(period.events.map(\.includesShabbatToFestivalHavdalah), [false, true, false, false])
        XCTAssertEqual(period.days[0].parashot, ["Tzav"])
        let clipped = try schedule.periods(from: date(2025, 4, 14), through: date(2025, 4, 14),
                                           observance: .diaspora)
        XCTAssertEqual(clipped, periods)
    }

    func testRoshHashanahAlwaysTwoDaysAndSeparatePeriods() throws {
        // RH 5785 starts Wednesday evening, then leads immediately into Shabbat.
        for region in [FestivalCalendar.israel, .diaspora] {
            let period = try XCTUnwrap(schedule.periods(from: date(2024, 10, 2),
                through: date(2024, 10, 5), observance: region).first)
            XCTAssertEqual(period.days.count, 3)
            XCTAssertEqual(period.events.map(\.kind), [.lightingBeforeSunset, .lightingAfterNightfall,
                                                       .lightingBeforeSunset, .finalHavdalah])
            XCTAssertTrue(period.events[2].requiresExistingFlame)
            XCTAssertFalse(period.events[2].includesShabbatToFestivalHavdalah)
        }
        // RH 5784 starts Friday evening and overlaps Shabbat.
        XCTAssertTrue(try day(2023, 9, 16, .israel).isShabbat)
        XCTAssertTrue(try day(2023, 9, 17, .israel).isHolyDay)
        let periods = try schedule.periods(from: date(2024, 9, 27), through: date(2024, 10, 5),
                                            observance: .diaspora)
        XCTAssertEqual(periods.map { $0.days.count }, [1, 3])
    }

    func testMondayNightFestivalDoesNotMergeWithPriorShabbat() throws {
        let periods = try schedule.periods(from: date(2021, 9, 3), through: date(2021, 9, 8),
                                            observance: .diaspora)
        XCTAssertEqual(periods.map { $0.days.count }, [1, 2])
        XCTAssertEqual(periods[1].events.map { $0.civilDate.day }, [6, 7, 8])
        let yomKippur = try day(2024, 10, 12)
        XCTAssertTrue(yomKippur.isShabbat)
        XCTAssertEqual(yomKippur.festivals.map(\.festival), [.yomKippur])
        XCTAssertEqual(yomKippur.parashot, [])
    }

    func testFestivalVariantsAndCholHamoed() throws {
        XCTAssertFalse(try day(2026, 5, 23, .israel).festivals.contains { $0.isFullFestival })
        XCTAssertTrue(try day(2026, 5, 23, .diaspora).festivals.contains { $0.isFullFestival })
        let israel = try day(2025, 10, 14, .israel)
        XCTAssertEqual(israel.festivals.map(\.festival), [.sheminiAtzeret, .simchatTorah])
        XCTAssertFalse(try day(2025, 10, 15, .israel).isHolyDay)
        XCTAssertEqual(try day(2025, 10, 15).festivals.map(\.festival), [.simchatTorah])
        XCTAssertFalse(try day(2025, 4, 15).isHolyDay)
        XCTAssertEqual(try day(2025, 4, 15).festivals.map(\.festival), [.pesach])
        XCTAssertTrue(try day(2025, 4, 20).isHolyDay)
        XCTAssertFalse(try day(2025, 4, 20, .israel).isHolyDay)
        XCTAssertEqual(try day(2025, 10, 2).festivals.map(\.festival), [.yomKippur])
    }

    func testParashahDifferencesAndRejoining() throws {
        XCTAssertEqual(try day(2025, 4, 12).parashot, ["Tzav"])
        XCTAssertEqual(try day(2026, 5, 23, .israel).parashot, ["Naso"])
        XCTAssertEqual(try day(2026, 5, 23).parashot, [])
        XCTAssertEqual(try day(2026, 6, 20, .israel).parashot, ["Chukat"])
        XCTAssertEqual(try day(2026, 6, 20).parashot, ["Korach"])
        XCTAssertEqual(try day(2026, 6, 27).parashot, ["Chukat", "Balak"])
        XCTAssertEqual(try day(2026, 12, 19).parashot, ["Vayigash"])
    }

    func testAllFourteenYearPatternsCompleteReadingCycle() throws {
        var seen = Set<String>()
        for year in 5659...5860 {
            let start = JewishCalendar.newYear(year)
            let end = JewishCalendar.newYear(year + 1)
            let key = "\(JewishCalendar.weekday(start))/\(end - start)"
            guard seen.insert(key).inserted else { continue }
            // The package's civil range begins in 1900; the first representative
            // year may fall earlier, so use the internal pure reading function.
            for region in [FestivalCalendar.israel, .diaspora] {
                let offset = region == .israel ? 22 : 23
                var readings: [String] = []
                for n in (start + offset)..<(end + offset)
                    where JewishCalendar.weekday(n) == 6 &&
                          JewishCalendar.festivals(JewishCalendar.hebrewDate(number: n), region).isEmpty {
                    readings += try TorahReading.portions(on: n, observance: region)
                }
                XCTAssertEqual(readings, TorahReading.names, "year \(year), \(region)")
            }
        }
        XCTAssertEqual(seen.count, 14)
    }

    func testTypedTimesAndPolarUnavailable() throws {
        let period = try XCTUnwrap(schedule.periods(from: date(2026, 6, 19),
            through: date(2026, 6, 20), observance: .diaspora).first)
        let melbourne = try CalculationLocation(name: "Melbourne", latitude: -37.814,
            longitude: 144.96332, timeZoneIdentifier: "Australia/Melbourne")
        let timed = try schedule.timedEvents(in: period, at: melbourne)
        XCTAssertEqual(timed.count, 2)
        guard case .available(let start) = timed[0].time,
              case .available(let end) = timed[1].time else { return XCTFail("Expected available times") }
        XCTAssertLessThan(start, end)
        let tromso = try CalculationLocation(name: "Tromsø", latitude: 69.65, longitude: 18.96,
                                              timeZoneIdentifier: "Europe/Oslo")
        let polar = try schedule.timedEvents(in: period, at: tromso,
            preferences: TimingPreferences(nightfall: .minutesAfterSunset(50)))
        XCTAssertEqual(polar.map(\.time), [.unavailable(.noSunriseOrSunset), .unavailable(.noSunriseOrSunset)])
    }
}
