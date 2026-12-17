import XCTest

final class EpubNightTests: XCTestCase {
    @MainActor func testNightReading() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        // A previous test may have persisted another tab.
        let homeTab = app.buttons["Trang chủ"].firstMatch
        if homeTab.waitForExistence(timeout: 5), !homeTab.isSelected {
            homeTab.tap()
        }
        func shot(_ title: String) {
            sleep(1)
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = title
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let resume = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tiếp tục Mùa Gió Phù Sa")).firstMatch
        guard resume.waitForExistence(timeout: 12) else { shot("NoBook"); XCTFail("Missing EPUB"); return }
        resume.tap()
        let settings = app.buttons["Bảng chỉnh cỡ chữ, phông chữ và màu nền"]
        guard settings.waitForExistence(timeout: 10) else { shot("NoSettings"); XCTFail("Missing Aa"); return }
        shot("EpubDefault")
        settings.tap()
        let night = app.buttons["Ban đêm"]
        guard night.waitForExistence(timeout: 8) else { shot("NoNight"); XCTFail("Missing night"); return }
        night.tap()
        shot("EpubSettings")
        app.buttons["Xong"].firstMatch.tap()
        shot("EpubNight")
        XCTAssertLessThan(app.buttons["Đóng trình đọc và lưu vị trí"].frame.height, 55)
        XCTAssertFalse(app.buttons["Tô sáng 2 dòng"].exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.49)).tap()
        shot("EpubFocus")
        app.swipeUp()
        shot("EpubScroll")
    }
}
