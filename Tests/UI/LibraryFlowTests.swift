import XCTest

final class LibraryFlowTests: XCTestCase {
    @MainActor func testLibrarySections() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let tab = app.tabBars.buttons["Tủ sách"].firstMatch
        let library = tab.waitForExistence(timeout: 3) ? tab : app.buttons["Tủ sách"].firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 12))
        library.tap()
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 8))
        let storage = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Dung lượng trống mô phỏng")).firstMatch
        for (index, label) in ["Ngoại tuyến", "Ghi chú & Đánh dấu", "Tủ sách & Đang đọc"].enumerated() {
            let segment = picker.buttons[label]
            XCTAssertTrue(segment.waitForExistence(timeout: 5))
            segment.tap()
            XCTAssertTrue(segment.isSelected)
            if index == 0 {
                XCTAssertTrue(storage.waitForExistence(timeout: 5))
            } else {
                XCTAssertFalse(storage.exists)
            }
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "Library-\(index)"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
