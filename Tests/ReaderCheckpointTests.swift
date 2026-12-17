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
            lastUpdatedAt: Date(),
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
}
