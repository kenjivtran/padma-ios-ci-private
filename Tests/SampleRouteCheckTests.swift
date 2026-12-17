import XCTest
@testable import WakaLocal

final class SampleRouteCheckTests: XCTestCase {
    func testMissingAndAmbiguousTargets() {
        XCTAssertFalse(SampleRouteCheck.valid(bookID: "gone", episodeID: nil, books: [], episodes: []))
        XCTAssertFalse(SampleRouteCheck.valid(bookID: "a", episodeID: "b", books: ["a"], episodes: ["b"]))
    }
    func testTabAndPodcast() {
        XCTAssertTrue(SampleRouteCheck.valid(bookID: nil, episodeID: nil, books: [], episodes: []))
        XCTAssertTrue(SampleRouteCheck.valid(bookID: nil, episodeID: "b", books: [], episodes: ["b"]))
    }
}
