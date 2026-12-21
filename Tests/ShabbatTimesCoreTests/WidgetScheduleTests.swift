import Foundation
import XCTest
@testable import ShabbatTimesCore

final class WidgetScheduleTests: XCTestCase {
    private let zone = TimeZone(identifier: "Australia/Melbourne")!

    private func instant(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func configuration() throws -> ScheduleConfiguration {
        let location = try CalculationLocation(name: "Melbourne", latitude: -37.814,
            longitude: 144.96332, timeZoneIdentifier: zone.identifier, countryCode: "AU")
        return ScheduleConfiguration(location: location)
    }

    func testTimelineKeepsThreeDayPeriodUntilFinalHavdalah() throws {
        let config = try configuration()
        let service = ScheduleService(configuration: config)
        let initial = try service.currentOrNext(at: instant(2025, 4, 11))
        XCTAssertEqual(initial.scheduledPeriod.events.count, 4)
        let events = initial.scheduledPeriod.events
        let final = try XCTUnwrap(events.last?.time.instant)
        let entries = try WidgetSchedule(configuration: config)
            .entries(from: instant(2025, 4, 11), until: final.addingTimeInterval(60))
        XCTAssertEqual(entries.first?.snapshot.scheduledPeriod, initial.scheduledPeriod)
        for item in events.dropLast() {
            let boundary = try XCTUnwrap(item.time.instant)
            let entry = try XCTUnwrap(entries.first { $0.date == boundary })
            XCTAssertEqual(entry.snapshot.scheduledPeriod, initial.scheduledPeriod)
        }
        let next = try XCTUnwrap(entries.first { $0.date == final })
        XCTAssertNotEqual(next.snapshot.scheduledPeriod, initial.scheduledPeriod)
        XCTAssertEqual(entries.map(\.date), entries.map(\.date).sorted())
        XCTAssertEqual(Set(entries.map(\.date)).count, entries.count)
    }

    func testRainReminderDefersUntilSaturdayAndOptionsDisableNotes() throws {
        let config = try configuration()
        let start = try instant(2026, 12, 4, 12)
        let end = try instant(2026, 12, 6, 1)
        let normal = try WidgetSchedule(configuration: config).entries(from: start, until: end)
        let saturdayStart = try instant(2026, 12, 5, 0)
        XCTAssertTrue(normal.filter { $0.date < saturdayStart }
            .allSatisfy { !$0.notes.contains { $0.title == "V’tein Tal U’Matar" } })
        let saturday = try instant(2026, 12, 5, 12)
        XCTAssertTrue(normal.first { $0.date == saturday }?.notes.contains {
            $0.title == "V’tein Tal U’Matar"
        } == true)
        let disabled = try WidgetSchedule(configuration: config,
            options: WidgetSeasonalOptions(chanukah: false, omer: false, rain: false))
            .entries(from: start, until: end)
        XCTAssertTrue(disabled.allSatisfy { $0.notes.isEmpty })
    }

    func testOmerChangesAtNoonRatherThanMidnight() throws {
        let config = try configuration()
        let entries = try WidgetSchedule(configuration: config)
            .entries(from: instant(2025, 4, 15, 0), until: instant(2025, 4, 15, 13))
        let first = try XCTUnwrap(entries.first)
        XCTAssertTrue(first.notes.contains { $0.title == "Omer" && $0.text == "Tonight: count 2" })
        let noon = try instant(2025, 4, 15, 12)
        XCTAssertTrue(entries.first { $0.date == noon }?.notes.contains {
            $0.title == "Omer" && $0.text == "Tonight: count 3"
        } == true)
    }
}
