import XCTest
@testable import WakaLocal

final class EPUBAnchorTests: XCTestCase {
    func testShortLineAtTopAndLongParagraph() {
        XCTAssertTrue(EPUBAnchor.visible(top: 0, height: 21, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: -300, height: 450, viewport: 700))
    }
    func testOutsideAndInvalidFrames() {
        XCTAssertFalse(EPUBAnchor.visible(top: -21, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 700, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: .nan, height: 21, viewport: 700))
    }
}
