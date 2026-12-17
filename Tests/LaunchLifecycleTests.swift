import XCTest
@testable import WakaLocal

final class LaunchLifecycleTests: XCTestCase {
    func testColdStartAndTransientActivationDoNotCountAsResume() {
        var state = LaunchLifecycle()
        XCTAssertFalse(state.resume())
        XCTAssertTrue(state.beginLaunch())
        XCTAssertFalse(state.beginLaunch())
        XCTAssertFalse(state.resume())
    }
    func testOneResumePerBackgroundTransition() {
        var state = LaunchLifecycle()
        XCTAssertTrue(state.beginLaunch())
        XCTAssertTrue(state.enterBackground())
        XCTAssertFalse(state.enterBackground())
        XCTAssertTrue(state.resume())
        XCTAssertFalse(state.resume())
        XCTAssertTrue(state.enterBackground())
        XCTAssertTrue(state.resume())
    }
}
