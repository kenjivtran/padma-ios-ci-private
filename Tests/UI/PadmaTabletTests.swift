import XCTest

final class PadmaTabletTests: XCTestCase {
    @MainActor func testTabletLayout() throws {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        let app = XCUIApplication()
        device.orientation = .portrait
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
        }
        app.launch()
        // A previous test may have persisted another tab.
        let homeTab = app.buttons["Trang chủ"].firstMatch
        if homeTab.waitForExistence(timeout: 5), !homeTab.isSelected {
            homeTab.tap()
        }
        func capture(_ title: String) {
            sleep(2)
            let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            item.name = title
            item.lifetime = .keepAlways
            add(item)
        }
        let book = app.buttons["padma-book-2307"]
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        capture("TabletHomePortrait")
        XCTAssertGreaterThan(app.frame.height, app.frame.width)
        device.orientation = .landscapeLeft
        capture("TabletHomeLandscape")
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        XCTAssertTrue(book.isHittable)
        book.tap()
        let pdf = app.descendants(matching: .any)["padma-pdf"]
        func verifyPage(_ page: Int) {
            let target = NSPredicate(format: "value BEGINSWITH %@", "Trang \(page) / ")
            let ready = XCTNSPredicateExpectation(predicate: target, object: pdf)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed,
                           "Expected page \(page), got \(String(describing: pdf.value))")
        }
        guard pdf.waitForExistence(timeout: 55) else {
            capture("TabletReaderFailed")
            XCTFail("Reader missing")
            return
        }
        verifyPage(1)
        capture("TabletReaderLandscape")
        XCTAssertGreaterThan(pdf.frame.width, app.frame.width * 0.88)
        XCTAssertGreaterThan(pdf.frame.height, app.frame.height * 0.72)
        pdf.swipeLeft()
        verifyPage(2)
        capture("TabletNext")
        device.orientation = .portrait
        verifyPage(2)
        capture("TabletReaderPortrait")
        XCTAssertGreaterThan(pdf.frame.width, app.frame.width * 0.88)
        XCTAssertGreaterThan(pdf.frame.height, app.frame.height * 0.72)
        XCTAssertTrue(pdf.exists)
        XCTAssertGreaterThan(app.frame.height, app.frame.width)
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(book.waitForExistence(timeout: 8))
    }
}
