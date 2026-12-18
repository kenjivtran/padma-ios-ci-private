import XCTest
@testable import WakaLocal

final class EPUBPagingTests: XCTestCase {
    func testBoundariesAndOversizedParagraphs() {
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [25, 57, 150, 28, 50], capacity: 100),
                       [0..<2, 2..<3, 3..<5])
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [0, 12], capacity: 50).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [.nan], capacity: 100).isEmpty)
    }

    func testEveryParagraphOccursOnceAcrossRotation() {
        let heights: [CGFloat] = [12, 41, 775, 54, 5, 90, 48, 20]
        for height: CGFloat in [320, 560, 800, 1280] {
            let pages = EPUBPageBreaks.ranges(heights: heights, capacity: height)
            XCTAssertEqual(pages.flatMap { Array($0) }, Array(heights.indices))
            XCTAssertEqual(pages.filter { $0.contains(4) }.count, 1)
        }
    }

    func testExistingSettingsStayVerticalAndChoicePersists() throws {
        var prefs = ReaderPreferences()
        let legacy = try JSONEncoder().encode(prefs)
        XCTAssertFalse(String(decoding: legacy, as: UTF8.self).contains("horizontalPaging"))
        prefs = try JSONDecoder().decode(ReaderPreferences.self, from: legacy)
        XCTAssertNil(prefs.horizontalPaging)
        prefs.horizontalPaging = true
        let updated = try JSONEncoder().encode(prefs)
        XCTAssertEqual(try JSONDecoder().decode(ReaderPreferences.self, from: updated).horizontalPaging, true)
    }
}
