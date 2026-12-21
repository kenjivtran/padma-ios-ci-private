import XCTest

final class EpubNightTests: XCTestCase {
    @MainActor func testNightReading() {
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
        func shot(_ title: String) {
            sleep(1)
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = title
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval = 6) -> Bool {
            let deadline = ProcessInfo.processInfo.systemUptime + timeout
            while ProcessInfo.processInfo.systemUptime < deadline {
                if !element.exists { return true }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
            }
            return !element.exists
        }
        let resume = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tiếp tục Mùa Gió Phù Sa")).firstMatch
        guard resume.waitForExistence(timeout: 12) else { shot("NoBook"); XCTFail("Missing EPUB"); return }
        resume.tap()
        let settings = app.buttons["Bảng chỉnh cỡ chữ, phông chữ và màu nền"]
        guard settings.waitForExistence(timeout: 10) else { shot("NoSettings"); XCTFail("Missing Aa"); return }
        let position = app.staticTexts["reader.chapterPosition"]
        XCTAssertTrue(position.waitForExistence(timeout: 5))
        let chapter = position.label
        let paragraph = position.value as? String ?? ""
        XCTAssertTrue(paragraph.hasPrefix("Đoạn "))
        settings.tap()
        let night = app.buttons["Ban đêm"]
        guard night.waitForExistence(timeout: 8) else { shot("NoNight"); XCTFail("Missing night"); return }
        let size = app.staticTexts["reader.fontSize"]
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        let preferredLight = app.buttons.matching(
            NSPredicate(format: "label IN %@", ["Giấy vàng", "Sepia", "Vàng nhạt", "Giấy ấm", "Ban ngày", "Nền sáng", "Sáng", "Trắng"])
        ).firstMatch
        if preferredLight.exists && preferredLight.isHittable {
            preferredLight.tap()
        } else {
            let excludedLabels: Set<String> = ["Ban đêm", "Xong", "Cuộn dọc", "Lật ngang", "Giảm cỡ chữ", "Tăng cỡ chữ", ""]
            let segmented = app.segmentedControls.firstMatch
            let minY = segmented.exists ? segmented.frame.maxY : night.frame.minY - 60
            let maxY = size.frame.minY
            if let lightTheme = app.buttons.allElementsBoundByIndex.first(where: { button in
                button.exists && button.isHittable
                    && !excludedLabels.contains(button.label)
                    && button.frame.minY >= minY
                    && button.frame.maxY <= maxY
            }) {
                lightTheme.tap()
            }
        }
        app.buttons["Xong"].firstMatch.tap()
        XCTAssertTrue(waitUntilGone(night, timeout: 6))
        XCTAssertTrue(position.waitForExistence(timeout: 6))
        shot("EpubDefault")
        XCTAssertEqual(position.label, chapter)
        XCTAssertEqual(position.value as? String, paragraph)
        XCTAssertTrue(settings.waitForExistence(timeout: 6))
        settings.tap()
        guard night.waitForExistence(timeout: 8) else { shot("NoNight"); XCTFail("Missing night"); return }
        night.tap()
        XCTAssertTrue(size.waitForExistence(timeout: 5))
        let previous = size.label
        app.buttons["Tăng cỡ chữ"].tap()
        XCTAssertNotEqual(size.label, previous)
        app.buttons["Giảm cỡ chữ"].tap()
        XCTAssertEqual(size.label, previous)
        shot("EpubSettings")
        app.buttons["Xong"].firstMatch.tap()
        XCTAssertTrue(waitUntilGone(night, timeout: 6))
        XCTAssertTrue(position.waitForExistence(timeout: 6))
        shot("EpubNight")
        XCTAssertEqual(position.label, chapter)
        XCTAssertEqual(position.value as? String, paragraph)
        let tocButton = app.buttons.matching(
            NSPredicate(format: "label == %@ OR identifier == %@ OR label == %@", "Mục lục nhiều cấp", "reader.tocButton", "Mục lục")
        ).firstMatch
        guard tocButton.waitForExistence(timeout: 6) else { shot("NoTOC"); XCTFail("Missing TOC button"); return }
        tocButton.tap()
        let tocDrawer = app.descendants(matching: .any).matching(identifier: "reader.toc.drawer").firstMatch
        guard tocDrawer.waitForExistence(timeout: 6) else { shot("NoTOCDrawer"); XCTFail("Missing TOC drawer"); return }
        shot("EpubTOC")
        let tocNavClose = app.navigationBars["Mục lục"].buttons["Đóng"].firstMatch
        let tocClose = tocNavClose.exists ? tocNavClose : app.buttons["Đóng"].firstMatch
        XCTAssertTrue(tocClose.waitForExistence(timeout: 5))
        tocClose.tap()
        XCTAssertTrue(waitUntilGone(tocDrawer, timeout: 6))
        XCTAssertTrue(position.waitForExistence(timeout: 6))
        XCTAssertEqual(position.label, chapter)
        XCTAssertEqual(position.value as? String, paragraph)
        app.buttons["Đóng trình đọc và lưu vị trí"].tap()
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(resume.waitForExistence(timeout: 12))
        resume.tap()
        XCTAssertTrue(position.waitForExistence(timeout: 10))
        shot("EpubResumed")
        XCTAssertEqual(position.label, chapter)
        XCTAssertEqual(position.value as? String, paragraph)
        if app.frame.width >= 768 {
            let device = XCUIDevice.shared
            defer { device.orientation = .portrait }
            func waitForRotation(landscape: Bool) {
                let deadline = ProcessInfo.processInfo.systemUptime + 10
                while ProcessInfo.processInfo.systemUptime < deadline {
                    let frame = app.frame
                    if frame.width > 0, frame.height > 0,
                       (landscape ? frame.width > frame.height : frame.height > frame.width),
                       position.exists, position.label == chapter, position.value as? String == paragraph {
                        return
                    }
                    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
                }
                XCTFail("Reader did not restore its position after rotation")
            }
            device.orientation = .landscapeLeft
            waitForRotation(landscape: true)
            shot("EpubLandscape")
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            XCTAssertEqual(position.label, chapter)
            XCTAssertEqual(position.value as? String, paragraph)
            device.orientation = .portrait
            waitForRotation(landscape: false)
            shot("EpubPortrait")
            XCTAssertGreaterThan(app.frame.height, app.frame.width)
            XCTAssertEqual(position.value as? String, paragraph)
        }
        let footnote = app.buttons["Mở chú thích [2]"]
        XCTAssertTrue(footnote.waitForExistence(timeout: 6))
        footnote.tap()
        let body = app.staticTexts["reader.footnote.body"]
        XCTAssertTrue(body.waitForExistence(timeout: 6))
        XCTAssertTrue(body.label.contains("1998"))
        XCTAssertTrue(app.buttons["reader.footnote.follow"].exists)
        shot("EpubFootnote")
        app.buttons["reader.footnote.close"].tap()
        XCTAssertTrue(position.waitForExistence(timeout: 6))
        XCTAssertEqual(position.value as? String, paragraph)
        let delete = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "reader.delete.")).firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 6))
        let originalID = delete.identifier
        delete.tap()
        let alert = app.alerts["Xóa đánh dấu và ghi chú?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Hủy"].tap()
        XCTAssertTrue(app.buttons[originalID].waitForExistence(timeout: 5))
        XCTAssertFalse(alert.exists)
        let noteID = String(originalID.dropFirst("reader.delete.".count))
        app.buttons["reader.notesDrawer"].tap()
        let edit = app.buttons["reader.drawer.edit." + noteID]
        XCTAssertTrue(edit.waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["v1"].exists)
        shot("EpubDrawer")
        edit.tap()
        let cancel = app.buttons["reader.editor.cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 8))
        let selected = app.buttons["reader.editor.delete." + noteID]
        if !selected.exists || !selected.isHittable { app.swipeUp() }
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        shot("EpubEdit")
        cancel.tap()
        XCTAssertTrue(app.buttons[originalID].waitForExistence(timeout: 6))
        XCTAssertFalse(cancel.exists)
        XCTAssertLessThan(app.buttons["Đóng trình đọc và lưu vị trí"].frame.height, 55)
        XCTAssertFalse(app.buttons["Tô sáng 2 dòng"].exists)
        if app.frame.width < 600 {
            settings.tap()
            let horizontal = app.segmentedControls.buttons["Lật ngang"].firstMatch
            XCTAssertTrue(horizontal.waitForExistence(timeout: 5))
            horizontal.tap()
            app.buttons["Xong"].firstMatch.tap()
            let counter = app.staticTexts["reader.pageNumber"]
            XCTAssertTrue(counter.waitForExistence(timeout: 8))
            shot("EpubPageOne")
            let first = counter.label
            app.swipeLeft()
            shot("EpubPageTwo")
            XCTAssertNotEqual(counter.label, first)
            app.swipeRight()
            shot("EpubPageReturn")
            XCTAssertEqual(counter.label, first)
            settings.tap()
            app.segmentedControls.buttons["Cuộn dọc"].firstMatch.tap()
            app.buttons["Xong"].firstMatch.tap()
            XCTAssertTrue(position.waitForExistence(timeout: 6))
            sleep(1)
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.49)).tap()
        shot("EpubFocus")
        XCTAssertFalse(settings.exists)
        XCTAssertFalse(app.buttons["Lưu nháp"].exists)
        app.swipeUp()
        shot("EpubScroll")
    }
}
