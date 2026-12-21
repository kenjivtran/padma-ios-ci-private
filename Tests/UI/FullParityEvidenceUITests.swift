import XCTest
import UIKit

final class FullParityEvidenceUITests: XCTestCase {

    @MainActor
    private func prepare(_ app: XCUIApplication) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        addTeardownBlock { @MainActor in
            XCUIDevice.shared.orientation = .portrait
        }
        app.launch()
    }

    @MainActor
    private func dismissKeyboardIfNeeded(in app: XCUIApplication) {
        guard app.keyboards.firstMatch.exists else { return }
        for keyLabel in ["Search", "Tìm", "Return", "Nhập", "Done", "Xong"] {
            let key = app.keyboards.buttons[keyLabel].firstMatch
            if key.exists && key.isHittable {
                key.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                if !app.keyboards.firstMatch.exists { return }
            }
        }
        let navBar = app.navigationBars.firstMatch
        if navBar.exists {
            navBar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
    }

    @MainActor
    private func selectTab(_ label: String, in app: XCUIApplication) {
        dismissKeyboardIfNeeded(in: app)
        let inBar = app.tabBars.buttons[label].firstMatch
        let btn = inBar.waitForExistence(timeout: 3) ? inBar : app.buttons[label].firstMatch
        XCTAssertTrue(btn.waitForExistence(timeout: 10), "Missing tab \(label)")
        if !btn.isSelected {
            if btn.isHittable {
                btn.tap()
            } else {
                btn.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
    }

    @MainActor
    private func keepShot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func tapBack(in app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.firstMatch
        if navBack.waitForExistence(timeout: 4), navBack.isHittable {
            navBack.tap()
        }
    }

    @MainActor
    private func tapElement(_ element: XCUIElement) {
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    @MainActor
    private func findButton(
        identifier: String,
        fallbackLabelContains: String,
        in app: XCUIApplication
    ) -> XCUIElement {
        let byID = app.buttons[identifier].firstMatch
        if byID.exists {
            return byID
        }
        return app.buttons.matching(
            NSPredicate(format: "identifier == %@ OR label CONTAINS %@", identifier, fallbackLabelContains)
        ).firstMatch
    }

    @MainActor
    private func isChipVisibleOnScreen(_ chip: XCUIElement, in app: XCUIApplication) -> Bool {
        guard chip.exists && chip.isHittable else { return false }
        let frame = chip.frame
        let appFrame = app.frame
        guard !frame.isEmpty, !appFrame.isEmpty else { return false }
        let insetX = min(20, appFrame.width * 0.05)
        return frame.midX >= appFrame.minX + insetX
            && frame.midX <= appFrame.maxX - insetX
            && frame.midY >= appFrame.minY + 44
            && frame.midY <= appFrame.maxY - 44
    }

    @MainActor
    private func findAccountSectionBar(in app: XCUIApplication) -> XCUIElement? {
        let chipPredicate = NSPredicate(
            format: "identifier == %@ OR identifier == %@ OR identifier == %@ OR label CONTAINS %@ OR label CONTAINS %@",
            "account.section.sync",
            "account.section.settings",
            "account.section.commerce",
            "F16 • Người dùng",
            "F17 • Đồng bộ"
        )
        let candidates = app.scrollViews.allElementsBoundByIndex.filter { sv in
            guard sv.exists, !sv.frame.isEmpty else { return false }
            return sv.frame.height > 20 && sv.frame.height < 180
        }
        if let matched = candidates.first(where: { $0.buttons.matching(chipPredicate).firstMatch.exists }) {
            return matched
        }
        return candidates.min(by: { $0.frame.height < $1.frame.height })
    }

    @MainActor
    private func swipeAccountSectionBar(left: Bool, anchorY: CGFloat?, in app: XCUIApplication) {
        if let bar = findAccountSectionBar(in: app),
           bar.exists,
           !bar.frame.isEmpty,
           bar.frame.width <= app.frame.width + 1 {
            let start = bar.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.85 : 0.15, dy: 0.5))
            let end = bar.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.15 : 0.85, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
        } else {
            let appFrame = app.frame
            let rawY = anchorY ?? appFrame.midY
            let clampedY = min(max(rawY, appFrame.minY + 80), appFrame.maxY - 120)
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: appFrame.width * (left ? 0.85 : 0.15), dy: clampedY))
            let end = origin.withOffset(CGVector(dx: appFrame.width * (left ? 0.15 : 0.85), dy: clampedY))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
    }

    @MainActor
    private func openAccountSection(
        identifier: String,
        fallbackLabel: String,
        headingSubstrings: [String],
        shotName: String,
        in app: XCUIApplication
    ) {
        let chip = findButton(identifier: identifier, fallbackLabelContains: fallbackLabel, in: app)
        _ = chip.waitForExistence(timeout: 4)

        for _ in 0..<5 {
            if isChipVisibleOnScreen(chip, in: app) { break }
            if chip.exists && !chip.frame.isEmpty {
                if chip.frame.midY > app.frame.maxY - 90 {
                    app.swipeUp()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                    continue
                } else if chip.frame.midY < app.frame.minY + 60 {
                    app.swipeDown()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                    continue
                }
            }
            let swipeLeft = !chip.exists || chip.frame.isEmpty || chip.frame.midX >= app.frame.midX
            let anchorY = (chip.exists && !chip.frame.isEmpty) ? chip.frame.midY : nil
            swipeAccountSectionBar(left: swipeLeft, anchorY: anchorY, in: app)
        }

        XCTAssertTrue(
            chip.waitForExistence(timeout: 6),
            "Missing account section chip \(identifier) (\(fallbackLabel))"
        )
        tapElement(chip)

        let headingPredicate = NSCompoundPredicate(
            orPredicateWithSubpredicates: headingSubstrings.map {
                NSPredicate(format: "label CONTAINS %@", $0)
            }
        )
        let sectionHeading = app.staticTexts.matching(headingPredicate).firstMatch
        if !sectionHeading.waitForExistence(timeout: 3) {
            tapElement(chip)
        }
        XCTAssertTrue(
            sectionHeading.waitForExistence(timeout: 6),
            "Expected section heading for \(shotName) after tapping \(identifier)"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        keepShot(shotName)
    }

    // MARK: - F04, F05, F11, F12, F13, F14, F18

    @MainActor
    func testDetailFormatsAndAudioMiniPlayer() {
        let app = XCUIApplication()
        prepare(app)

        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        selectTab("Tìm kiếm", in: app)

        let field = app.textFields["Ô nhập từ khóa tìm kiếm tiếng Việt"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))

        func searchAndOpen(_ query: String, titleContains: String) {
            for attempt in 0..<2 {
                let clear = app.buttons["Xóa từ khóa tìm kiếm"]
                if clear.exists && clear.isHittable {
                    clear.tap()
                    RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                }
                field.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.35))
                field.typeText(query)
                let typed = (field.value as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                if typed == query.lowercased() || attempt == 1 {
                    break
                }
            }
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", titleContains)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10), "Missing search result \(titleContains)")
            row.tap()
        }

        // 1) F04 + F05 + F11: BookDetailView + Native PDF Reader
        searchAndOpen("kien truc go", titleContains: "Khảo Cứu Kiến Trúc Gỗ")
        let expandBtn = app.buttons["Bung toàn bộ mô tả"]
        if expandBtn.waitForExistence(timeout: 5), expandBtn.isHittable {
            expandBtn.tap()
        }
        keepShot("F04_BookDetail_PDF")

        let primaryPDF = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "Đọc", "Mở")
        ).firstMatch
        XCTAssertTrue(primaryPDF.waitForExistence(timeout: 6))
        primaryPDF.tap()

        let pdfCanvas = app.descendants(matching: .any)["reader.pdf.canvas"].firstMatch
        XCTAssertTrue(pdfCanvas.waitForExistence(timeout: 10))
        keepShot("F11_PDF_Page1")

        let page2Chip = app.buttons["reader.pdf.pageChip.2"].firstMatch
        if page2Chip.waitForExistence(timeout: 4), page2Chip.isHittable {
            page2Chip.tap()
            keepShot("F11_PDF_Page2_Landscape")
        }

        let closeReader = app.buttons["Đóng trình đọc và lưu vị trí"].firstMatch
        XCTAssertTrue(closeReader.waitForExistence(timeout: 6))
        closeReader.tap()
        tapBack(in: app)

        // 2) F12: Comic Webtoon Reader + Failed Panel Retry
        searchAndOpen("sao khue", titleContains: "Hành Trình Sao Khuê")
        let primaryComic = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Đọc")
        ).firstMatch
        XCTAssertTrue(primaryComic.waitForExistence(timeout: 6))
        primaryComic.tap()

        let comicScroll = app.descendants(matching: .any)["reader.comic.scrollView"].firstMatch
        XCTAssertTrue(comicScroll.waitForExistence(timeout: 10))
        keepShot("F12_Comic_Initial")

        let retryBtn = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "reader.comic.retry.")
        ).firstMatch
        for _ in 0..<4 {
            if retryBtn.exists && retryBtn.isHittable { break }
            app.swipeUp()
        }
        if retryBtn.waitForExistence(timeout: 5), retryBtn.isHittable {
            keepShot("F12_Comic_FailedPanel")
            retryBtn.tap()
            let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: retryBtn)
            _ = XCTWaiter.wait(for: [gone], timeout: 5)
            keepShot("F12_Comic_RetriedRecovered")
        }

        XCTAssertTrue(closeReader.waitForExistence(timeout: 6))
        closeReader.tap()
        tapBack(in: app)
        dismissKeyboardIfNeeded(in: app)

        // 3) F13 + F14 + F18: Audiobook Full Player, #181818 Mini Player & Podcast Studio
        selectTab("Tủ sách", in: app)

        let localLibButton = findButton(
            identifier: "library.localLibraryLink",
            fallbackLabelContains: "Kho sách trên máy",
            in: app
        )
        let localLibLink: XCUIElement
        if localLibButton.waitForExistence(timeout: 6) {
            localLibLink = localLibButton
        } else {
            localLibLink = app.descendants(matching: .any).matching(
                NSPredicate(format: "identifier == %@ OR label CONTAINS %@", "library.localLibraryLink", "Kho sách trên máy")
            ).firstMatch
        }
        XCTAssertTrue(
            localLibLink.waitForExistence(timeout: 6),
            "Missing F15 Local Library link (Kho sách trên máy) in Tủ sách"
        )
        tapElement(localLibLink)

        let localLibBackBtn = app.navigationBars.buttons.matching(
            NSPredicate(
                format: "label CONTAINS %@ OR label == %@ OR label == %@ OR identifier == %@",
                "Tủ sách",
                "Back",
                "Quay lại",
                "BackButton"
            )
        ).firstMatch
        if !localLibBackBtn.waitForExistence(timeout: 6) {
            let linkHidden = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == false OR hittable == false"),
                object: localLibLink
            )
            XCTAssertEqual(
                XCTWaiter.wait(for: [linkHidden], timeout: 6),
                .completed,
                "Failed to open F15 Local Library screen"
            )
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.45))
        keepShot("F15_LocalLibrary_Offline")

        if localLibBackBtn.exists && localLibBackBtn.isHittable {
            localLibBackBtn.tap()
        } else {
            tapBack(in: app)
        }
        XCTAssertTrue(
            localLibLink.waitForExistence(timeout: 6),
            "Failed to return to Tủ sách from F15 Local Library"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))

        let audioBtn = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Đêm Trăng Phố Cổ")
        ).firstMatch
        for _ in 0..<4 {
            if audioBtn.exists && audioBtn.isHittable { break }
            app.swipeUp()
        }
        let listenBtn = app.buttons["Nghe"].firstMatch
        if audioBtn.waitForExistence(timeout: 6), audioBtn.isHittable {
            audioBtn.tap()
        } else if listenBtn.waitForExistence(timeout: 6), listenBtn.isHittable {
            listenBtn.tap()
        }

        let audioClose = app.buttons["audio.closeButton"].firstMatch
        if !audioClose.waitForExistence(timeout: 5) {
            let detailListen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Nghe")).firstMatch
            if detailListen.waitForExistence(timeout: 5) { detailListen.tap() }
        }
        XCTAssertTrue(audioClose.waitForExistence(timeout: 8))
        keepShot("F13_Audiobook_FullPlayer")

        let toggleMini = app.buttons["audio.toggleMiniModeButton"].firstMatch
        XCTAssertTrue(toggleMini.waitForExistence(timeout: 5))
        toggleMini.tap()
        let miniLabelReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "Mở rộng trình phát đầy đủ"),
            object: toggleMini
        )
        XCTAssertEqual(XCTWaiter.wait(for: [miniLabelReady], timeout: 5), .completed)
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        keepShot("F14_Audio_MiniPlayer_181818")

        toggleMini.tap()
        let fullLabelReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "Thu nhỏ về thanh phát nổi"),
            object: toggleMini
        )
        XCTAssertEqual(XCTWaiter.wait(for: [fullLabelReady], timeout: 5), .completed)

        let compactPodcastTab = app.buttons["audio.sectionTab.Podcast & FM"].firstMatch
        let padPodcastTab = app.buttons["Podcast & FM"].firstMatch
        if compactPodcastTab.waitForExistence(timeout: 4), compactPodcastTab.isHittable {
            compactPodcastTab.tap()
        } else if isPad, padPodcastTab.waitForExistence(timeout: 4), padPodcastTab.isHittable {
            padPodcastTab.tap()
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.45))
        keepShot("F18_Podcast_Studio")
        audioClose.tap()
    }

    // MARK: - F16, F17, F19, F20, F21, F22, F23, F24

    @MainActor
    func testAccountAndMoreWorkspaces() {
        let app = XCUIApplication()
        prepare(app)

        // Account Center (F16 - F20)
        selectTab("Tài khoản", in: app)
        XCTAssertTrue(app.staticTexts["Tài khoản & Trung tâm Cá nhân"].waitForExistence(timeout: 8))
        keepShot("F16_Account_Overview")

        let quickMenu = app.buttons["Tác vụ kiểm thử nhanh"].firstMatch
        if quickMenu.waitForExistence(timeout: 5), quickMenu.isHittable {
            quickMenu.tap()
            let abaBtn = app.buttons["Chạy kiểm thử A → B → A (F16)"].firstMatch
            if abaBtn.waitForExistence(timeout: 5) {
                abaBtn.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.35))
                keepShot("F16_ABA_Audit_Completed")
            }
        }

        openAccountSection(
            identifier: "account.section.sync",
            fallbackLabel: "F17 • Đồng bộ",
            headingSubstrings: [
                "Chính sách Đồng bộ Cục bộ",
                "Phòng Thử nghiệm 2 Thiết bị"
            ],
            shotName: "F17_Sync_Conflicts_Section",
            in: app
        )

        openAccountSection(
            identifier: "account.section.settings",
            fallbackLabel: "F19 • Hồ sơ",
            headingSubstrings: [
                "Độ Bền Lưu trữ Hồ sơ",
                "Quyền Thông báo"
            ],
            shotName: "F19_Profile_Settings_Section",
            in: app
        )

        openAccountSection(
            identifier: "account.section.commerce",
            fallbackLabel: "F20 • VIP",
            headingSubstrings: [
                "Môi trường Mô phỏng Thanh toán Cục bộ",
                "Gói Hội viên WakaLocal VIP"
            ],
            shotName: "F20_Sandbox_VIP_Commerce",
            in: app
        )

        // More / Explore Hub (F21 - F24)
        selectTab("Khám phá", in: app)
        XCTAssertTrue(app.staticTexts["Không gian Khám phá WakaLocal"].waitForExistence(timeout: 8))
        keepShot("More_Hub_Overview")

        func openMoreCard(_ badgePrefix: String, shotName: String) {
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", badgePrefix)).firstMatch
            for _ in 0..<4 {
                if card.exists && card.isHittable { break }
                app.swipeUp()
            }
            if card.waitForExistence(timeout: 5), card.isHittable {
                card.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                keepShot(shotName)
                tapBack(in: app)
                RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            }
        }

        openMoreCard("F21 • Waka Shop", shotName: "F21_WakaShop_Catalog")

        let cartBtn = app.buttons["Giỏ hàng thử Waka Shop"].firstMatch
        if cartBtn.waitForExistence(timeout: 5), cartBtn.isHittable {
            cartBtn.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            keepShot("F21_WakaShop_Cart")
            tapBack(in: app)
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }

        openMoreCard("F22 • Cộng đồng", shotName: "F22_Community_Stories")
        openMoreCard("F23 • Thư viện nhánh", shotName: "F23_Branch_Directory")
        openMoreCard("F24 • Độ bền P0", shotName: "F24_Durability_Lab")
    }
}
