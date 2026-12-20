import XCTest
@testable import WakaLocal

final class ReaderCheckpointTests: XCTestCase {
    private func sample() -> ReadingProgress {
        return ReadingProgress(
            bookID: "b",
            accountID: "a",
            format: .epub,
            chapterIndex: 0,
            paragraphIndex: 0,
            paragraphID: nil,
            pdfPageIndex: 0,
            pdfZoomScale: 1.0,
            pdfPanX: 0,
            pdfPanY: 0,
            pdfUserRotationByPage: [:],
            comicChapterIndex: 0,
            comicPanelIndex: 0,
            comicScrollOffset: 0,
            audioChapterIndex: 0,
            audioPositionSeconds: 0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: nil,
            completionFraction: 0.0,
            lastUpdatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            isConfirmedSaved: true
        )
    }
    func testRejectOtherAccountAndUnconfirmed() {
        var p = sample()
        XCTAssertNil(p.forLibrary(account: "other", prior: nil))
        p.isConfirmedSaved = false
        XCTAssertNil(p.forLibrary(account: "a", prior: nil))
    }
    func testPreserveAudioAndRejectStale() throws {
        var old = sample()
        old.audioPositionSeconds = 44
        var next = old
        next.audioPositionSeconds = 0
        next.paragraphIndex = 8
        next.lastUpdatedAt = old.lastUpdatedAt.addingTimeInterval(1)
        let merged = try XCTUnwrap(next.forLibrary(account: "a", prior: old))
        XCTAssertEqual(merged.audioPositionSeconds, 44)
        XCTAssertEqual(merged.paragraphIndex, 8)
        XCTAssertNil(old.forLibrary(account: "a", prior: next))
    }
    func testRejectStaleCheckpointEvenWithHigherProgressOrSubsecondLag() throws {
        var base = sample()
        base.audioPositionSeconds = 44
        var halfSecondNewer = base
        halfSecondNewer.paragraphIndex = 5
        halfSecondNewer.audioPositionSeconds = 30
        halfSecondNewer.lastUpdatedAt = base.lastUpdatedAt.addingTimeInterval(0.5)
        let latest = try XCTUnwrap(halfSecondNewer.forLibrary(account: "a", prior: base))
        XCTAssertEqual(latest.paragraphIndex, 5)
        XCTAssertEqual(latest.audioPositionSeconds, base.audioPositionSeconds)
        XCTAssertEqual(latest.lastUpdatedAt, halfSecondNewer.lastUpdatedAt)

        var staleHigherProgress = latest
        staleHigherProgress.paragraphIndex = 99
        staleHigherProgress.audioPositionSeconds = 300
        staleHigherProgress.lastUpdatedAt = latest.lastUpdatedAt.addingTimeInterval(-0.25)
        XCTAssertNil(staleHigherProgress.forLibrary(account: "a", prior: latest))
    }
}
