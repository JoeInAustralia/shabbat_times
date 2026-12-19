import Foundation
import XCTest
@testable import ShabbatTimesCore

final class SolarCalculatorTests: XCTestCase {
    private let calculator = SolarCalculator()

    private func melbourne(elevation: Double? = nil) throws -> CalculationLocation {
        try CalculationLocation(name: "Melbourne", latitude: -37.814, longitude: 144.96332,
                                timeZoneIdentifier: "Australia/Melbourne", elevationMetres: elevation)
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> CivilDate {
        try CivilDate(year: year, month: month, day: day)
    }

    private func localInstant(_ day: CivilDate, _ hour: Int, _ minute: Int,
                              _ location: CalculationLocation) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        return try XCTUnwrap(calendar.date(from: DateComponents(
            year: day.year, month: day.month, day: day.day, hour: hour, minute: minute
        )))
    }

    private func assertNear(_ actual: Date?, _ expected: Date,
                            file: StaticString = #filePath, line: UInt = #line) throws {
        let instant = try XCTUnwrap(actual, file: file, line: line)
        XCTAssertEqual(instant.timeIntervalSince(expected), 0, accuracy: 120, file: file, line: line)
    }

    func testMelbourneWinterReference() throws {
        // Hebcal Melbourne 5786: June 19 candle lighting 16:49;
        // June 20 Havdalah 17:51 (angular convention).
        let location = try melbourne()
        let friday = try day(2026, 6, 19)
        let saturday = try day(2026, 6, 20)
        let first = try calculator.times(on: friday, at: location)
        let second = try calculator.times(on: saturday, at: location)
        try assertNear(first.beforeSunsetLighting, localInstant(friday, 16, 49, location))
        try assertNear(first.sunset, localInstant(friday, 17, 7, location))
        try assertNear(second.nightfall, localInstant(saturday, 17, 51, location))
    }

    func testMelbourneSummerReference() throws {
        // Hebcal Melbourne City Centre: December 18 candle lighting 20:22;
        // December 19 Havdalah 21:28 (angular convention).
        let location = try melbourne()
        let friday = try day(2026, 12, 18)
        let saturday = try day(2026, 12, 19)
        let first = try calculator.times(on: friday, at: location)
        let second = try calculator.times(on: saturday, at: location)
        try assertNear(first.beforeSunsetLighting, localInstant(friday, 20, 22, location))
        try assertNear(first.sunset, localInstant(friday, 20, 40, location))
        try assertNear(second.nightfall, localInstant(saturday, 21, 28, location))
    }

    func testExactFixedOffsets() throws {
        let preferences = try TimingPreferences(candleLightingMinutesBeforeSunset: 40,
                                                nightfall: .minutesAfterSunset(72))
        let result = try calculator.times(on: day(2026, 6, 19), at: melbourne(),
                                          preferences: preferences)
        let sunset = try XCTUnwrap(result.sunset)
        XCTAssertEqual(try XCTUnwrap(result.beforeSunsetLighting).timeIntervalSince(sunset), -2400)
        XCTAssertEqual(try XCTUnwrap(result.nightfall).timeIntervalSince(sunset), 4320)
    }

    func testElevationOptIn() throws {
        let date = try day(2026, 6, 19)
        let high = try melbourne(elevation: 100)
        let sea = try calculator.times(on: date, at: melbourne())
        let ignored = try calculator.times(on: date, at: high)
        XCTAssertEqual(sea, ignored)
        let elevated = try calculator.times(on: date, at: high,
                                             preferences: TimingPreferences(useElevation: true))
        XCTAssertGreaterThan(try XCTUnwrap(elevated.sunset), try XCTUnwrap(sea.sunset))
        XCTAssertEqual(try XCTUnwrap(elevated.nightfall).timeIntervalSince(XCTUnwrap(sea.nightfall)),
                       0, accuracy: 0.5)
        XCTAssertThrowsError(try calculator.times(on: date, at: melbourne(),
                                                   preferences: TimingPreferences(useElevation: true)))
    }

    func testDaylightSavingUsesDateAtLocation() throws {
        let location = try melbourne()
        // Victoria moves from UTC+10 to UTC+11 on 4 October 2026.
        let before = try day(2026, 10, 3)
        let after = try day(2026, 10, 4)
        XCTAssertEqual(try before.interval(in: location.timeZone).duration, 86400)
        XCTAssertEqual(try after.interval(in: location.timeZone).duration, 82800)
        let sunset1 = try XCTUnwrap(calculator.times(on: before, at: location).sunset)
        let sunset2 = try XCTUnwrap(calculator.times(on: after, at: location).sunset)
        XCTAssertEqual(location.timeZone.secondsFromGMT(for: sunset1), 36000)
        XCTAssertEqual(location.timeZone.secondsFromGMT(for: sunset2), 39600)
        XCTAssertEqual(sunset2.timeIntervalSince(sunset1), 86400, accuracy: 180)
    }

    func testNightfallCanOccurNextCivilDay() throws {
        let location = try CalculationLocation(name: "Gothenburg", latitude: 57.7089,
                                                 longitude: 11.9746, timeZoneIdentifier: "Europe/Stockholm")
        let date = try day(2026, 6, 21)
        let result = try calculator.times(on: date, at: location)
        XCTAssertNotNil(result.sunset)
        XCTAssertGreaterThan(try XCTUnwrap(result.nightfall), try date.interval(in: location.timeZone).end)
    }

    func testSunsetWithoutAngularNightfall() throws {
        let location = try CalculationLocation(name: "Helsinki", latitude: 60.1699,
                                                 longitude: 24.9384, timeZoneIdentifier: "Europe/Helsinki")
        let result = try calculator.times(on: day(2026, 6, 21), at: location)
        XCTAssertNotNil(result.sunset)
        XCTAssertNil(result.nightfall)
    }

    func testPolarDayAndNight() throws {
        let location = try CalculationLocation(name: "Tromsø", latitude: 69.6492,
                                                 longitude: 18.9553, timeZoneIdentifier: "Europe/Oslo")
        for month in [6, 12] {
            let result = try calculator.times(on: day(2026, month, 21), at: location)
            XCTAssertNil(result.sunset)
            XCTAssertNil(result.beforeSunsetLighting)
            XCTAssertNil(result.nightfall)
        }
    }

    func testInvalidInputsAndSkippedCivilDay() throws {
        XCTAssertThrowsError(try day(2026, 2, 29))
        XCTAssertNoThrow(try day(2024, 2, 29))
        XCTAssertThrowsError(try CalculationLocation(name: "Invalid", latitude: 91,
                                                       longitude: 0, timeZoneIdentifier: "UTC"))
        XCTAssertThrowsError(try TimingPreferences(nightfall: .solarDepression(degrees: .nan)))
        let skipped = try CivilDate(year: 2011, month: 12, day: 30)
        XCTAssertThrowsError(try skipped.interval(in: XCTUnwrap(TimeZone(identifier: "Pacific/Apia"))))
    }

    func testMeasuredLocationLabel() throws {
        let location = try CalculationLocation(name: "Melbourne", latitude: -37.81, longitude: 145,
                                                 timeZoneIdentifier: "Australia/Melbourne",
                                                 elevationMetres: 20, source: .measured)
        XCTAssertEqual(location.displayName, "Melbourne*")
        XCTAssertEqual(location.elevationMetres, 20)
        XCTAssertFalse(TimingPreferences.standard.useElevation)
    }
}
