import XCTest
@testable import WakaLocal

final class PodcastResumeTests: XCTestCase {
    func testEpisodeBoundary() {
        XCTAssertEqual(PodcastResume.position(7, completed: false, duration: 10), 7)
        XCTAssertEqual(PodcastResume.position(8, completed: false, duration: 10), 0)
        XCTAssertEqual(PodcastResume.position(7, completed: true, duration: 10), 0)
        XCTAssertEqual(PodcastResume.position(.nan, completed: false, duration: 10), 0)
    }
    func testFreshRate() {
        XCTAssertEqual(PodcastResume.rate(nil), 1)
        XCTAssertEqual(PodcastResume.rate(.infinity), 1)
        XCTAssertEqual(PodcastResume.rate(3), 2)
    }
}
