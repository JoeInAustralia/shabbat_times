import XCTest
@testable import ShabbatTimesCore

final class TravelCheckTests: XCTestCase {
    func testAccuracyAwareTravelClassification() {
        XCTAssertEqual(TravelCheck.classify(distanceMetres: 2_000, accuracyMetres: 100), .nearby)
        XCTAssertEqual(TravelCheck.classify(distanceMetres: 40_000, accuracyMetres: 500), .away)
        XCTAssertEqual(TravelCheck.classify(distanceMetres: 24_000, accuracyMetres: 2_000), .unverified)
        XCTAssertEqual(TravelCheck.classify(distanceMetres: 26_000, accuracyMetres: 2_000), .unverified)
        XCTAssertEqual(TravelCheck.classify(distanceMetres: 0, accuracyMetres: -1), .unverified)
        XCTAssertEqual(TravelCheck.classify(distanceMetres: .nan, accuracyMetres: 10), .unverified)
    }
}
