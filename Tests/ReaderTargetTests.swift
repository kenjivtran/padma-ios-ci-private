import XCTest
@testable import WakaLocal

final class ReaderTargetTests: XCTestCase {
    func testPreferredUnitRespectsAvailableSamples() {
        XCTAssertNil(ReaderTarget.preferred(1, allowed: []))
        XCTAssertEqual(ReaderTarget.preferred(0, allowed: [2, 4]), 2)
        XCTAssertEqual(ReaderTarget.preferred(4, allowed: [2, 4]), 4)
    }
    func testChangingChapterDoesNotReuseOldParagraph() {
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 8, sameChapter: false, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 8, sameChapter: true, count: 12), 8)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 5, saved: 8, sameChapter: false, count: 3), 2)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 5, saved: nil, sameChapter: true, count: 0), 0)
    }
}
