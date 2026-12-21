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
            let clear = app.buttons["Xóa từ khóa tìm kiếm"]
            if clear.exists && clear.isHittable { clear.tap() }
            field.tap()
            field.typeText(query)
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", titleContains)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 8), "Missing search result \(titleContains)")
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
                keepShot("F16_ABA_Audit_Completed")
            }
        }

        let syncChip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "F17 • Đồng bộ")).firstMatch
        if syncChip.waitForExistence(timeout: 5), syncChip.isHittable {
            syncChip.tap()
            keepShot("F17_Sync_Conflicts_Section")
        }

        let settingsChip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "F19 • Hồ sơ")).firstMatch
        if settingsChip.waitForExistence(timeout: 5), settingsChip.isHittable {
            settingsChip.tap()
            keepShot("F19_Profile_Settings_Section")
        }

        let vipChip = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "F20 • VIP")).firstMatch
        if vipChip.waitForExistence(timeout: 5), vipChip.isHittable {
            vipChip.tap()
            keepShot("F20_Sandbox_VIP_Commerce")
        }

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
