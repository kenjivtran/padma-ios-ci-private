import XCTest
@testable import WakaLocal

final class PDFResumeTests: XCTestCase {
    func testInvalidOrLockedPageRestoresFirstAllowedPage() {
        let pages: Set<Int> = [-1, 1, 3, 99]
        XCTAssertEqual(PDFResume.page(NSNotFound, count: 5, allowed: pages), 1)
        XCTAssertEqual(PDFResume.page(2, count: 5, allowed: pages), 1)
        XCTAssertEqual(PDFResume.page(3, count: 5, allowed: pages), 3)
    }
    func testNoAvailablePage() {
        XCTAssertNil(PDFResume.page(0, count: 0, allowed: [0]))
        XCTAssertNil(PDFResume.page(1, count: 3, allowed: []))
    }
}
