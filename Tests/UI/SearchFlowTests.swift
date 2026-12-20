import XCTest
final class SearchFlowTests: XCTestCase {
    @MainActor func testSearchAndClear() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let tab = app.tabBars.buttons["Tìm kiếm"].firstMatch
        let search = tab.waitForExistence(timeout: 3) ? tab : app.buttons["Tìm kiếm"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 12))
        search.tap()
        let field = app.textFields["Ô nhập từ khóa tìm kiếm tiếng Việt"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.tap()
        field.typeText("mua gio phu sa")
        let result = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Mùa Gió Phù Sa")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        let resShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        resShot.name = "SearchResults"
        resShot.lifetime = .keepAlways
        add(resShot)
        let clear = app.buttons["Xóa từ khóa tìm kiếm"]
        clear.tap()
        field.tap()
        field.typeText("zzzxxyy987")
        XCTAssertTrue(app.staticTexts["Không tìm thấy ấn phẩm phù hợp"].waitForExistence(timeout: 8))
        XCTAssertFalse(result.exists)
        let emptyShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        emptyShot.name = "SearchEmpty"
        emptyShot.lifetime = .keepAlways
        add(emptyShot)
        clear.tap()
    }
}
