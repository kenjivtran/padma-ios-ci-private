import XCTest

final class PadmaUITests: XCTestCase {
    @MainActor func testReadAndReopen() {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        device.orientation = .portrait
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
        }
        let app = XCUIApplication()
        app.launch()
        // A previous test may have persisted another tab.
        let homeTab = app.buttons["Trang chủ"].firstMatch
        if homeTab.waitForExistence(timeout: 5), !homeTab.isSelected {
            homeTab.tap()
        }
        func capture(_ title: String) {
            let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            item.name = title
            item.lifetime = .keepAlways
            add(item)
        }
        let book = app.buttons["padma-book-2307"]
        let pdf = app.descendants(matching: .any)["padma-pdf"]
        func verifyPage(_ page: Int) {
            let target = NSPredicate(format: "value BEGINSWITH %@", "Trang \(page) / ")
            let ready = XCTNSPredicateExpectation(predicate: target, object: pdf)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed,
                           "Expected page \(page), got \(String(describing: pdf.value))")
        }
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        capture("Home")
        book.tap()
        guard pdf.waitForExistence(timeout: 55) else {
            capture("PadmaOpenFailure")
            XCTFail("Missing PDF. Retry visible: \(app.buttons["Thử lại"].exists), loading: \(app.progressIndicators.firstMatch.exists)")
            return
        }
        sleep(2)
        verifyPage(1)
        capture("First")
        let right = pdf.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let left = pdf.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        right.press(forDuration: 0.08, thenDragTo: left)
        sleep(2)
        verifyPage(2)
        capture("Next")
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(book.waitForExistence(timeout: 5))
        book.tap()
        XCTAssertTrue(pdf.waitForExistence(timeout: 55))
        sleep(2)
        verifyPage(2)
        capture("Reopened")
        func changeAccount(_ id: String, photo: String) {
            app.buttons["Đóng"].firstMatch.tap()
            let change = app.buttons["Chuyển đổi tài khoản thử nghiệm"]
            XCTAssertTrue(change.waitForExistence(timeout: 8))
            change.tap()
            let target = app.buttons["acct-switch-" + id]
            for _ in 0..<5 {
                if target.waitForExistence(timeout: 2) && target.isHittable { break }
                app.swipeUp()
            }
            capture(photo + "Selector")
            XCTAssertTrue(target.isHittable)
            target.tap()
            let selected = NSPredicate(format: "value == %@", "Đang hoạt động")
            let ready = XCTNSPredicateExpectation(predicate: selected, object: target)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 6), .completed)
            let tabHome = app.tabBars.buttons["Trang chủ"].firstMatch
            let homeBtn = tabHome.waitForExistence(timeout: 3) ? tabHome : app.buttons["Trang chủ"].firstMatch
            XCTAssertTrue(homeBtn.waitForExistence(timeout: 8))
            homeBtn.tap()
            XCTAssertTrue(book.waitForExistence(timeout: 8))
            sleep(1)
            capture(photo + "Home")
            book.tap()
            guard pdf.waitForExistence(timeout: 55) else {
                capture(photo + "Failed")
                XCTFail("PDF unavailable after account change")
                return
            }
            sleep(2)
            verifyPage(id == "acct-user-b" ? 1 : 2)
            capture(photo)
        }
        changeAccount("acct-user-b", photo: "ProfileB")
        changeAccount("acct-user-a", photo: "ProfileA")
        app.terminate()
        app.launch()
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        book.tap()
        XCTAssertTrue(pdf.waitForExistence(timeout: 55))
        sleep(2)
        verifyPage(2)
        capture("Restarted")
    }

    @MainActor func testSwipeForwardAndBackOnce() throws {
        continueAfterFailure = false
        let device = XCUIDevice.shared
        device.orientation = .portrait
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
        }
        let app = XCUIApplication()
        app.launch()
        let home = app.buttons["Trang chủ"].firstMatch
        if home.waitForExistence(timeout: 5), !home.isSelected { home.tap() }
        let book = app.buttons["padma-book-2307"]
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        book.tap()
        let pdf = app.descendants(matching: .any)["padma-pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 55))
        let loaded = NSPredicate(format: "value BEGINSWITH %@", "Trang ")
        expectation(for: loaded, evaluatedWith: pdf)
        waitForExpectations(timeout: 10)
        let value = try XCTUnwrap(pdf.value as? String)
        let parts = value.split(separator: " ")
        XCTAssertEqual(parts.count, 4)
        let start = try XCTUnwrap(Int(parts[1]))
        let total = try XCTUnwrap(Int(parts[3]))
        XCTAssertGreaterThan(start, 0)
        XCTAssertLessThan(start, total)
        func check(_ page: Int) {
            let target = NSPredicate(format: "value == %@", "Trang \(page) / \(total)")
            let ready = XCTNSPredicateExpectation(predicate: target, object: pdf)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed,
                           "Expected page \(page), got \(String(describing: pdf.value))")
        }
        pdf.swipeLeft(velocity: .fast)
        check(start + 1)
        pdf.swipeRight(velocity: .fast)
        check(start)
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(book.waitForExistence(timeout: 5))
    }
}
