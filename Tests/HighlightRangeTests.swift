import XCTest
@testable import WakaLocal

final class HighlightRangeTests: XCTestCase {
    func testSpanShortParagraphThenReturnToLateStart() {
        XCTAssertEqual(HighlightRangePolicy.endOffset(start: 120, targetLength: 5, spanning: true), 5)
        XCTAssertEqual(HighlightRangePolicy.endOffset(start: 120, targetLength: 150, spanning: false), 128)
    }

    func testEveryValidStartHasNonemptySelection() {
        for length in [0, 1, 7, 8, 12, 79, 80, 81, 150] {
            for start in 0...length {
                let end = HighlightRangePolicy.endOffset(start: start, targetLength: length, spanning: false)
                XCTAssertLessThanOrEqual(end, length)
                if start < length { XCTAssertGreaterThan(end, start) }
            }
        }
    }

    func testInvalidParagraphBoundsNeverAccessText() {
        for (first, last) in [(1, 0), (-1, 0), (0, Int.max), (2, 2)] {
            XCTAssertEqual(HighlightRangePolicy.excerpt(first: first, last: last, start: 0, end: 1, count: 2) { _ in
                XCTFail("Unexpected paragraph lookup")
                return ""
            }, "")
        }
    }

    func testWhitespaceSeparatorsAndInvalidOffsetsCannotBecomeNotes() {
        for (start, end) in [(0, 1), (-1, 1), (0, 2)] {
            XCTAssertEqual(HighlightRangePolicy.excerpt(first: 0, last: 1, start: start, end: end, count: 2) { _ in " " }, "")
        }
        XCTAssertEqual(HighlightRangePolicy.excerpt(first: 0, last: 0, start: 2, end: 1, count: 1) { _ in "abc" }, "")
        XCTAssertEqual(HighlightRangePolicy.excerpt(first: 0, last: 0, start: 0, end: 4, count: 1) { _ in "abc" }, "")
    }

    func testUnicodeOffsetsAcrossParagraphs() {
        let paragraphs = ["a🌕", "ốb"]
        XCTAssertEqual(HighlightRangePolicy.excerpt(first: 0, last: 1, start: 1, end: 1, count: 2) { paragraphs[$0] }, "🌕 / ố")
    }
}
