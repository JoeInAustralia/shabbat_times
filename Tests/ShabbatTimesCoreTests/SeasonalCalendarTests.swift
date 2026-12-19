import XCTest
@testable import ShabbatTimesCore

final class SeasonalCalendarTests: XCTestCase {
    let calendar = SeasonalCalendar()

    private func date(_ y: Int, _ m: Int, _ d: Int) throws -> CivilDate {
        try CivilDate(year: y, month: m, day: d)
    }

    func testChanukah2026() throws {
        XCTAssertNil(try calendar.chanukahLights(onEvening: date(2026, 12, 3)))
        for i in 1...8 {
            XCTAssertEqual(try calendar.chanukahLights(onEvening: date(2026, 12, i + 3)), i)
        }
        XCTAssertNil(try calendar.chanukahLights(onEvening: date(2026, 12, 12)))
    }

    func testChanukahCrossesGregorianYear() throws {
        XCTAssertEqual(try calendar.chanukahLights(onEvening: date(2024, 12, 25)), 1)
        XCTAssertEqual(try calendar.chanukahLights(onEvening: date(2024, 12, 31)), 7)
        XCTAssertEqual(try calendar.chanukahLights(onEvening: date(2025, 1, 1)), 8)
        XCTAssertNil(try calendar.chanukahLights(onEvening: date(2025, 1, 2)))
    }

    func testOmerAllFortyNineDays() throws {
        let first = try JewishCalendar.number(date(2026, 4, 2))
        for n in 1...49 {
            let evening = try JewishCalendar.civilDate(first + n - 1)
            let morning = try JewishCalendar.civilDate(first + n)
            let count = try XCTUnwrap(calendar.omer(onEvening: evening))
            XCTAssertEqual(count.day, n)
            XCTAssertEqual(count.weeks, n / 7)
            XCTAssertEqual(count.remainingDays, n % 7)
            XCTAssertEqual(try calendar.omer(onDaytime: morning), count)
        }
        XCTAssertNil(try calendar.omer(onEvening: date(2026, 4, 1)))
        XCTAssertNil(try calendar.omer(onEvening: date(2026, 5, 21)))
        XCTAssertEqual(try calendar.omer(onDaytime: date(2026, 5, 21))?.day, 49)
    }

    func testRainRequestIsraelAndDiaspora2026() throws {
        let israel = try calendar.rainRequestStart(inGregorianYear: 2026, convention: .israel)
        XCTAssertEqual(israel.nominalEvening, try date(2026, 10, 17))
        XCTAssertEqual(israel.firstWeekdayMaariv, try date(2026, 10, 17))
        let diaspora = try calendar.rainRequestStart(inGregorianYear: 2026, convention: .diaspora)
        XCTAssertEqual(diaspora.nominalEvening, try date(2026, 12, 4))
        XCTAssertEqual(diaspora.firstWeekdayMaariv, try date(2026, 12, 5))
    }

    func testRainRequestLeapCycleAndCenturyShift() throws {
        XCTAssertEqual(try calendar.rainRequestStart(inGregorianYear: 2023, convention: .diaspora)
            .nominalEvening, try date(2023, 12, 5))
        XCTAssertEqual(try calendar.rainRequestStart(inGregorianYear: 2024, convention: .diaspora)
            .nominalEvening, try date(2024, 12, 4))
        XCTAssertEqual(try calendar.rainRequestStart(inGregorianYear: 2099, convention: .diaspora)
            .nominalEvening, try date(2099, 12, 5))
        XCTAssertEqual(try calendar.rainRequestStart(inGregorianYear: 2100, convention: .diaspora)
            .nominalEvening, try date(2100, 12, 5))
    }
}
