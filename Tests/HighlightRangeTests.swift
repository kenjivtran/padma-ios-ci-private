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

    func testSampleMatchesSourceAndUnchangedLegacyExcerptIsPreserved() throws {
        let id = "epub-mua-gio-phu-sa"
        let partition = try XCTUnwrap(WakaSampleCatalog.defaultPartitions()["userA"])
        var note = try XCTUnwrap(partition.highlightsByBook[id]?.first)
        let book = try XCTUnwrap(WakaSampleCatalog.books.first { $0.id == id })
        let chapter = try XCTUnwrap(book.chapters.first { $0.index == note.chapterIndex })
        let paragraphs = chapter.paragraphs
        func quote(_ original: HighlightNote?, end: Int) -> String {
            HighlightRangePolicy.excerpt(first: note.paragraphIndex, last: note.endParagraphIndex,
                                         start: note.startCharOffset, end: end, count: paragraphs.count,
                                         original: original, chapterIndex: chapter.index) { paragraphs[$0].text }
        }
        XCTAssertFalse(note.highlightedText.isEmpty)
        XCTAssertEqual(note.highlightedText, quote(nil, end: note.endCharOffset))
        note.highlightedText = "Trích đoạn cũ"
        XCTAssertEqual(quote(note, end: note.endCharOffset), note.highlightedText)
        XCTAssertEqual(quote(note, end: 15), quote(nil, end: 15))
        XCTAssertEqual(quote(note, end: Int.max), "")
    }
}
