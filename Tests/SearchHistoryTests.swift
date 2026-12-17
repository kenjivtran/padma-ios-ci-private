import XCTest
@testable import WakaLocal

final class SearchHistoryTests: XCTestCase {
    func testVietnameseHistoryPreservesDisplaySpelling() {
        let input = "  Đường   về  ".decomposedStringWithCanonicalMapping
        let display = VietnameseTextNormalizer.historyTerm(input)
        XCTAssertEqual(Array(display.utf8), Array("Đường về".utf8))
        XCTAssertEqual(VietnameseTextNormalizer.fold(display), VietnameseTextNormalizer.fold("duong ve"))
    }

    func testWhitespaceIsNotHistory() {
        XCTAssertTrue(VietnameseTextNormalizer.historyTerm("   ").isEmpty)
    }
}
