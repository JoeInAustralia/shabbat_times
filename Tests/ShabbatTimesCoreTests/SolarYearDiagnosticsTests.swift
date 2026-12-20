import Foundation
import XCTest
@testable import ShabbatTimesCore

final class SolarYearDiagnosticsTests: XCTestCase {
    func testLeapYearAndAppEventTimes() throws {
        let location = try CalculationLocation(name: "Melbourne", latitude: -37.814,
            longitude: 144.96332, timeZoneIdentifier: "Australia/Melbourne", countryCode: "AU")
        let config = ScheduleConfiguration(location: location)
        let csv = try SolarYearDiagnostics().csv(year: 2024, configuration: config)
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 367)
        let rows = lines.dropFirst().map { $0.split(separator: ",", omittingEmptySubsequences: false) }
        XCTAssertTrue(rows.allSatisfy { $0.count == 25 })
        XCTAssertEqual(rows.first?[0], "2024-01-01")
        XCTAssertEqual(rows.last?[0], "2024-12-31")
        let jan = try XCTUnwrap(rows.first(where: { $0[0] == "2024-01-05" }))
        let jul = try XCTUnwrap(rows.first(where: { $0[0] == "2024-07-05" }))
        XCTAssertTrue(jan[13].hasSuffix("+11:00"))
        XCTAssertTrue(jul[13].hasSuffix("+10:00"))
        XCTAssertEqual(jan[20], "lightingBeforeSunset")
        let date = try CivilDate(year: 2024, month: 1, day: 5)
        let appEvent = try XCTUnwrap(ScheduleService(configuration: config).events(from: date, through: date).first)
        let formatter = ISO8601DateFormatter()
        XCTAssertEqual(formatter.date(from: String(jan[23])), appEvent.time.instant)
        XCTAssertEqual(rows.first(where: { $0[0] == "2024-01-04" })?[20], "")
    }

    func testPolarUnavailable() throws {
        let location = try CalculationLocation(name: "Tromso", latitude: 69.65,
            longitude: 18.96, timeZoneIdentifier: "Europe/Oslo")
        let csv = try SolarYearDiagnostics().csv(year: 2025, configuration: .init(location: location))
        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 366)
        let row = try XCTUnwrap(lines.first(where: { $0.hasPrefix("2025-06-20,") }))
            .split(separator: ",", omittingEmptySubsequences: false)
        XCTAssertEqual(row[20], "lightingBeforeSunset")
        XCTAssertEqual(row[21], "")
        XCTAssertEqual(row[23], "")
        XCTAssertEqual(row[24], "noSunriseOrSunset")
    }
}
