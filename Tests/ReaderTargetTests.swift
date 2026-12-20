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
    func testPreferredUnitHandlesEmptySingleAndMultiSampleOrder() {
        XCTAssertNil(ReaderTarget.preferred(0, allowed: []))
        XCTAssertNil(ReaderTarget.preferred(-1, allowed: []))
        XCTAssertEqual(ReaderTarget.preferred(7, allowed: [7]), 7)
        XCTAssertEqual(ReaderTarget.preferred(3, allowed: [7]), 7)
        XCTAssertEqual(ReaderTarget.preferred(2, allowed: [2, 4, 6]), 2)
        XCTAssertEqual(ReaderTarget.preferred(4, allowed: [2, 4, 6]), 4)
        XCTAssertEqual(ReaderTarget.preferred(6, allowed: [2, 4, 6]), 6)
    }
    func testPreferredUnitFallsBackToLowestNonnegativeAllowedWhenUnavailable() {
        XCTAssertEqual(ReaderTarget.preferred(-1, allowed: [2, 4]), 2)
        XCTAssertEqual(ReaderTarget.preferred(1, allowed: [2, 4]), 2)
        XCTAssertEqual(ReaderTarget.preferred(3, allowed: [2, 4]), 2)
        XCTAssertEqual(ReaderTarget.preferred(9, allowed: [2, 4]), 2)
        XCTAssertEqual(ReaderTarget.preferred(9, allowed: [5, 2, 8]), 2)
        XCTAssertNil(ReaderTarget.preferred(-1, allowed: [-1, -2]))
        XCTAssertEqual(ReaderTarget.preferred(nil, allowed: [-1, 4, 0]), 0)
        XCTAssertEqual(ReaderTarget.preferred(2, allowed: [5, 2, 8]), 2)
    }
    func testParagraphPrioritizesExplicitRequestOverSavedPosition() {
        XCTAssertEqual(ReaderTarget.paragraph(requested: 3, saved: 8, sameChapter: true, count: 12), 3)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 0, saved: 8, sameChapter: true, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 4, saved: 8, sameChapter: false, count: 12), 4)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 9, saved: 2, sameChapter: true, count: 5), 4)
    }
    func testParagraphClampsSavedPositionAndDefaultsWhenUnset() {
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: nil, sameChapter: true, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: nil, sameChapter: false, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 0, sameChapter: true, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 8, sameChapter: true, count: 5), 4)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 5, sameChapter: true, count: 5), 4)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: 8, sameChapter: true, count: 0), 0)
    }
    func testParagraphClampsUpperLowerAndNonPositiveCountBoundaries() {
        XCTAssertEqual(ReaderTarget.paragraph(requested: 4, saved: nil, sameChapter: false, count: 5), 4)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 5, saved: nil, sameChapter: false, count: 5), 4)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 0, saved: nil, sameChapter: false, count: 1), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 3, saved: 2, sameChapter: true, count: 1), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: -1, saved: 8, sameChapter: false, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: nil, saved: -3, sameChapter: true, count: 12), 0)
        XCTAssertEqual(ReaderTarget.paragraph(requested: 2, saved: 4, sameChapter: true, count: -2), 0)
    }
}
