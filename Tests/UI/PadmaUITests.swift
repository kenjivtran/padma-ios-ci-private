import XCTest

final class PadmaUITests: XCTestCase {
    @MainActor func testReadAndReopen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        func capture(_ title: String) {
            let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            item.name = title
            item.lifetime = .keepAlways
            add(item)
        }
        let book = app.buttons["padma-book-2307"]
        let pdf = app.descendants(matching: .any)["padma-pdf"]
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        capture("Home")
        book.tap()
        XCTAssertTrue(pdf.waitForExistence(timeout: 55))
        sleep(2)
        capture("First")
        pdf.swipeLeft()
        sleep(2)
        capture("Next")
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(book.waitForExistence(timeout: 5))
        book.tap()
        XCTAssertTrue(pdf.waitForExistence(timeout: 55))
        sleep(2)
        capture("Reopened")
    }
}
