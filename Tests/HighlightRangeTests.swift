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
}
