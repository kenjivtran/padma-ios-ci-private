import XCTest
@testable import WakaLocal

final class AudioCheckpointTests: XCTestCase {
    func testValidBoundariesAndAccount() {
        for position in [0.0, 30.5, 60] {
            XCTAssertTrue(AudioCheckpointPolicy.accepts(account: "A", position: position, duration: 60, rate: 1))
        }
        XCTAssertFalse(AudioCheckpointPolicy.accepts(account: "  ", position: 0, duration: 60, rate: 1))
        XCTAssertFalse(AudioCheckpointPolicy.accepts(account: "A", position: 61, duration: 60, rate: 1))
    }

    func testInvalidNumbersCannotEnterProgressStore() {
        for value in [Double.nan, .infinity, -.infinity, -1, 0] {
            if value != 0 {
                XCTAssertFalse(AudioCheckpointPolicy.accepts(account: "A", position: value, duration: 60, rate: 1))
            }
            XCTAssertFalse(AudioCheckpointPolicy.accepts(account: "A", position: 0, duration: value, rate: 1))
            XCTAssertFalse(AudioCheckpointPolicy.accepts(account: "A", position: 0, duration: 60, rate: value))
        }
    }
}
