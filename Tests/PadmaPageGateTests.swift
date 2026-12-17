import XCTest
@testable import WakaLocal

final class PadmaPageGateTests: XCTestCase {
    func testInitialLayoutDoesNotOverwriteSavedPage() {
        var gate = PadmaPageGate(target: 4)
        XCTAssertFalse(gate.accept(0, count: 10))
        XCTAssertTrue(gate.accept(4, count: 10))
        XCTAssertTrue(gate.accept(0, count: 10))
    }

    func testClosedReaderRejectsLatePageEvents() {
        var gate = PadmaPageGate(target: 0)
        XCTAssertTrue(gate.accept(0, count: 2))
        XCTAssertFalse(gate.accept(2, count: 2))
        gate.close()
        XCTAssertFalse(gate.accept(1, count: 2))
    }
}
