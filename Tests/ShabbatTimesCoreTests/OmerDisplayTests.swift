import Foundation
import XCTest
@testable import ShabbatTimesCore

final class OmerDisplayTests: XCTestCase {
    let display = OmerDisplay()

    private func location(_ name: String = "Melbourne", _ lat: Double = -37.814,
                          _ lon: Double = 144.96332,
                          _ zone: String = "Australia/Melbourne") throws -> CalculationLocation {
        try CalculationLocation(name: name, latitude: lat, longitude: lon, timeZoneIdentifier: zone)
    }

    private func instant(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0,
                         at location: CalculationLocation) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        return try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month,
                                         day: day, hour: hour, minute: minute)))
    }

    func testNoonRolloverAndMorningWording() throws {
        let loc = try location()
        // Day 6 begins the evening of April 7 in 2026.
        let evening = try display.state(at: instant(4, 7, 18, at: loc), location: loc)
        let overnight = try display.state(at: instant(4, 8, 2, at: loc), location: loc)
        let morning = try display.state(at: instant(4, 8, 10, at: loc), location: loc)
        let justBefore = try display.state(at: instant(4, 8, 11, 59, at: loc), location: loc)
        let midday = try display.state(at: instant(4, 8, 12, at: loc), location: loc)
        XCTAssertEqual(evening.count?.day, 6)
        XCTAssertEqual(overnight.count?.day, 6)
        XCTAssertEqual(morning.count?.day, 6)
        XCTAssertEqual(justBefore.count?.day, 6)
        XCTAssertEqual(midday.count?.day, 7)
        XCTAssertEqual(evening.wording, .tonight)
        XCTAssertEqual(overnight.wording, .tonight)
        XCTAssertEqual(morning.wording, .lastNight)
        XCTAssertEqual(justBefore.wording, .lastNight)
        XCTAssertEqual(midday.wording, .tonight)
        XCTAssertEqual(evening.nextRefresh, overnight.nextRefresh)
        XCTAssertEqual(morning.nextRefresh, try instant(4, 8, 12, at: loc))
    }

    func testFirstAndLastCountVisibility() throws {
        let loc = try location()
        XCTAssertNil(try display.state(at: instant(4, 2, 11, 59, at: loc), location: loc).count)
        XCTAssertEqual(try display.state(at: instant(4, 2, 12, at: loc), location: loc).count?.day, 1)
        XCTAssertEqual(try display.state(at: instant(5, 21, 11, 59, at: loc), location: loc).count?.day, 49)
        XCTAssertNil(try display.state(at: instant(5, 21, 12, at: loc), location: loc).count)
    }

    func testNoSunriseUsesNeutralMorningWording() throws {
        let loc = try location("Tromsø", 69.6492, 18.9553, "Europe/Oslo")
        let morning = try display.state(at: instant(5, 21, 10, at: loc), location: loc)
        XCTAssertEqual(morning.count?.day, 49)
        XCTAssertEqual(morning.wording, .undetermined)
        XCTAssertEqual(morning.nextRefresh, try instant(5, 21, 12, at: loc))
    }
}
