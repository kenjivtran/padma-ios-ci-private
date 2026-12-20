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

    func testExactBoundaries() {
        XCTAssertFalse(EPUBAnchor.visible(top: -20.5, height: 21, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: -20.4375, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 0.5, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 0, height: 0.5625, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0.25, height: 0.25, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 10, height: 0.25, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 0, height: 700, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 679, height: 21, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 699.9375, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 700, height: 21, viewport: 700))
    }

    func testPartiallyVisibleParagraphs() {
        XCTAssertTrue(EPUBAnchor.visible(top: -15, height: 40, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: -39.25, height: 40, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: -39.75, height: 40, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 680, height: 60, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: 699.75, height: 60, viewport: 700))
        XCTAssertTrue(EPUBAnchor.visible(top: -200, height: 1200, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: -120, height: 80, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 750, height: 80, viewport: 700))
    }

    func testInvalidGeometry() {
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 0, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 100, height: 0, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 100, height: -20, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: -21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: .infinity, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: -.infinity, height: 21, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: -.infinity, height: .infinity, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: .nan, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: .infinity, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: -.infinity, viewport: 700))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 21, viewport: .nan))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 21, viewport: .infinity))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 21, viewport: -.infinity))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 21, viewport: 0))
        XCTAssertFalse(EPUBAnchor.visible(top: 0, height: 21, viewport: -700))
        XCTAssertFalse(EPUBAnchor.visible(top: -10, height: 21, viewport: -10))
        XCTAssertFalse(EPUBAnchor.visible(top: -10, height: 21, viewport: 0))
        XCTAssertFalse(EPUBAnchor.visible(top: -10, height: 21, viewport: -5))
    }
}
