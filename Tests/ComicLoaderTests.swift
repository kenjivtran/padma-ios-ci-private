import XCTest
@testable import WakaLocal

final class ComicLoaderTests: XCTestCase {
    private let panel = ComicPanelItem(id: "p1", panelIndex: 0, caption: "A", dialogue: "",
        sceneSymbol: "book", aspectRatioHeightOverWidth: 2, paletteHex: [],
        simulatedLoadDelayMs: 50, failsOnFirstLoad: false)
    private var chapters: [ComicChapterItem] {
        [ComicChapterItem(id: "ch", index: 1, title: "Test", isSampleFree: false, panels: [panel])]
    }

    @MainActor func testReopeningAfterCancelStartsFresh() {
        let loader = WakaComicPanelLoader()
        loader.startLoadingChapters(chapters, unlockedIndices: [1])
        loader.cancelAll()
        XCTAssertNil(loader.phaseByPanelID[panel.id])
        loader.startLoadingChapters(chapters, unlockedIndices: [1])
        XCTAssertEqual(loader.phaseByPanelID[panel.id], .loading(attempt: 1))
        loader.cancelAll()
    }

    @MainActor func testRevokedAccessCancelsRetry() async {
        let loader = WakaComicPanelLoader()
        loader.startLoadingChapters(chapters, unlockedIndices: [1])
        loader.forceSimulateError(on: panel)
        loader.retryPanel(panel)
        XCTAssertEqual(loader.phaseByPanelID[panel.id], .loading(attempt: 2))
        loader.startLoadingChapters(chapters, unlockedIndices: [])
        loader.retryPanel(panel)
        try? await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertNil(loader.phaseByPanelID[panel.id])
        XCTAssertTrue(loader.arrivalOrderLog.isEmpty)
    }
}
