import XCTest
@testable import WakaLocal

final class HighlightReconciliationTests: XCTestCase {
    private func note(_ id: String, account: String = "A", book: String = "B") -> HighlightNote {
        HighlightNote(id: id, bookID: book, accountID: account, chapterIndex: 0,
            paragraphIndex: 2, endParagraphIndex: 2, startCharOffset: 1, endCharOffset: 8,
            highlightedText: "Ghi chú", noteText: id, color: .teal, createdAt: Date(),
            updatedAt: Date(), deviceName: "test", revision: 1, dedupSignature: "legacy")
    }

    func testRevisionAndProfileBoundaries() {
        let old = note("1")
        var fresh = old
        fresh.revision = 2
        fresh.noteText = "Đã sửa"
        let results = HighlightReconciliation.merge(library: [old], reader: [fresh, note("2", account: "other"), note("3", book: "other")], accountID: "A", bookID: "B", removing: nil)
        XCTAssertEqual(results.map { $0.noteText }, ["Đã sửa"])
    }

    func testReplayAndDeleteOneOfTwoOnSamePassage() {
        let first = HighlightReconciliation.merge(library: [note("1")], reader: [note("2")], accountID: "A", bookID: "B", removing: nil)
        XCTAssertEqual(Set(first.map { $0.dedupSignature }).count, 2)
        XCTAssertEqual(HighlightReconciliation.merge(library: first, reader: first, accountID: "A", bookID: "B", removing: nil), first)
        let remaining = HighlightReconciliation.merge(library: first, reader: first, accountID: "A", bookID: "B", removing: "1")
        XCTAssertEqual(remaining.map { $0.id }, ["2"])
    }
}
