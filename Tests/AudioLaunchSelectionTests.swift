import XCTest
@testable import WakaLocal

final class AudioLaunchSelectionTests: XCTestCase {
    func testReopenKeepsLiveChapterUnlessExplicitlyChosen() {
        XCTAssertEqual(AudioLaunchSelection.chapter(requested: nil, live: 4, checkpoint: 2, library: 1), 4)
        XCTAssertEqual(AudioLaunchSelection.chapter(requested: 0, live: 4, checkpoint: 2, library: 1), 0)
    }
    func testResumePrefersEngineCheckpointThenLibrary() {
        XCTAssertEqual(AudioLaunchSelection.chapter(requested: nil, live: nil, checkpoint: 2, library: 1), 2)
        XCTAssertEqual(AudioLaunchSelection.chapter(requested: nil, live: nil, checkpoint: nil, library: 1), 1)
        XCTAssertEqual(AudioLaunchSelection.chapter(requested: nil, live: nil, checkpoint: nil, library: nil), 0)
    }
}
