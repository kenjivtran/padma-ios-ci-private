import XCTest
@testable import WakaLocal

final class AudioInterruptionTests: XCTestCase {
    func testOnlyOneResumeEvenWithRepeatedEvents() {
        var gate = AudioInterruptionGate()
        gate.begin(generation: 5, playing: true)
        gate.begin(generation: 5, playing: false)
        XCTAssertTrue(gate.consume(generation: 5, userPaused: false, allowed: true))
        XCTAssertFalse(gate.consume(generation: 5, userPaused: false, allowed: true))
    }

    func testUserPauseSystemDenialAndChangedSessionInvalidateResume() {
        for (generation, paused, allowed) in [(UInt64(6), false, true), (UInt64(5), true, true), (UInt64(5), false, false)] {
            var gate = AudioInterruptionGate()
            gate.begin(generation: 5, playing: true)
            XCTAssertFalse(gate.consume(generation: generation, userPaused: paused, allowed: allowed))
            XCTAssertFalse(gate.consume(generation: 5, userPaused: false, allowed: true))
        }
    }

    func testManualPlaybackCancelsPendingResume() {
        var gate = AudioInterruptionGate()
        gate.begin(generation: 2, playing: true)
        gate.cancel()
        XCTAssertFalse(gate.consume(generation: 2, userPaused: false, allowed: true))
    }

    func testSeekRejectsInvalidValuesAndClampsFiniteOffsets() {
        for value in [Double.nan, Double.infinity, -Double.infinity] {
            XCTAssertNil(AudioSeekPolicy.position(value, duration: 60))
            XCTAssertNil(AudioSeekPolicy.position(3, duration: value))
        }
        XCTAssertNil(AudioSeekPolicy.position(1, duration: 0))
        XCTAssertEqual(AudioSeekPolicy.position(-5, duration: 60), 0)
        XCTAssertEqual(AudioSeekPolicy.position(90, duration: 60), 60)
    }
}
