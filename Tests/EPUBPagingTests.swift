import XCTest
@testable import WakaLocal

final class EPUBPagingTests: XCTestCase {
    func testBoundariesAndOversizedParagraphs() {
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [25, 57, 150, 28, 50], capacity: 100),
                       [0..<2, 2..<3, 3..<5])
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [0, 12], capacity: 50).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [.nan], capacity: 100).isEmpty)
    }

    func testEveryParagraphOccursOnceAcrossRotation() {
        let heights: [CGFloat] = [12, 41, 775, 54, 5, 90, 48, 20]
        for height: CGFloat in [320, 560, 800, 1280] {
            let pages = EPUBPageBreaks.ranges(heights: heights, capacity: height)
            XCTAssertEqual(pages.flatMap { Array($0) }, Array(heights.indices))
            XCTAssertEqual(pages.filter { $0.contains(4) }.count, 1)
        }
    }

    func testExistingSettingsStayVerticalAndChoicePersists() throws {
        var prefs = ReaderPreferences()
        let legacy = try JSONEncoder().encode(prefs)
        XCTAssertFalse(String(decoding: legacy, as: UTF8.self).contains("horizontalPaging"))
        prefs = try JSONDecoder().decode(ReaderPreferences.self, from: legacy)
        XCTAssertNil(prefs.horizontalPaging)
        prefs.horizontalPaging = true
        let updated = try JSONEncoder().encode(prefs)
        XCTAssertEqual(try JSONDecoder().decode(ReaderPreferences.self, from: updated).horizontalPaging, true)
    }

    func testDeterministicExactFitOverflowAndSpacingBoundaries() {
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [40], capacity: 100), [0..<1])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [100], capacity: 100), [0..<1])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [250], capacity: 100), [0..<1])

        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [40, 42], capacity: 100), [0..<2])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [40, 42.5], capacity: 100), [0..<1, 1..<2])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [20, 22, 22, 82, 18], capacity: 100),
                       [0..<3, 3..<4, 4..<5])

        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [150, 120, 30, 30, 200], capacity: 100),
                       [0..<1, 1..<2, 2..<4, 4..<5])

        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [50, 50, 50], capacity: 100, spacing: 0),
                       [0..<2, 2..<3])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [40, 35, 35], capacity: 100, spacing: 30),
                       [0..<1, 1..<3])

        let repeated = EPUBPageBreaks.ranges(heights: [20, 22, 22, 82, 18], capacity: 100)
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: [20, 22, 22, 82, 18], capacity: 100), repeated)
    }

    func testInvalidInputsAndPartiallyMeasuredChaptersReturnEmpty() {
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [], capacity: 100).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [30], capacity: 0).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [30], capacity: -76).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [30], capacity: .nan).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [30], capacity: .infinity).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [30], capacity: -.infinity).isEmpty)

        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [60, 60, 0], capacity: 100).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [60, 60, -5], capacity: 100).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [60, 60, .nan], capacity: 100).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [60, 60, .infinity], capacity: 100).isEmpty)
        XCTAssertTrue(EPUBPageBreaks.ranges(heights: [60, 60, -.infinity], capacity: 100).isEmpty)
    }

    func testDeterministicReflowAcrossTypographyAndRotation() {
        let baseHeights: [CGFloat] = [40, 42, 35, 45, 50]
        let enlargedHeights: [CGFloat] = [62, 68, 55, 72, 115]
        let compactHeights: [CGFloat] = [22, 24, 18, 25, 28]

        let basePages = EPUBPageBreaks.ranges(heights: baseHeights, capacity: 100)
        let enlargedPages = EPUBPageBreaks.ranges(heights: enlargedHeights, capacity: 100)
        let compactPages = EPUBPageBreaks.ranges(heights: compactHeights, capacity: 100)
        let restoredPages = EPUBPageBreaks.ranges(heights: baseHeights, capacity: 100)

        XCTAssertEqual(basePages, [0..<2, 2..<4, 4..<5])
        XCTAssertEqual(enlargedPages, [0..<1, 1..<2, 2..<3, 3..<4, 4..<5])
        XCTAssertEqual(compactPages, [0..<3, 3..<5])
        XCTAssertEqual(restoredPages, basePages)

        let portraitHeights: [CGFloat] = [90, 110, 85, 130, 95, 80]
        let landscapeHeights: [CGFloat] = [60, 74, 58, 88, 64, 54]
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: portraitHeights, capacity: 260),
                       [0..<2, 2..<4, 4..<6])
        XCTAssertEqual(EPUBPageBreaks.ranges(heights: landscapeHeights, capacity: 150),
                       [0..<1, 1..<3, 3..<4, 4..<6])

        let chapterHeights: [CGFloat] = [34, 62, 19, 145, 48, 71, 29, 83]
        let capacities: [CGFloat] = [120, 180, 260, 400, 700]
        var previousPageCount = Int.max
        for capacity in capacities {
            let pages = EPUBPageBreaks.ranges(heights: chapterHeights, capacity: capacity)
            XCTAssertFalse(pages.isEmpty)
            XCTAssertEqual(pages.first?.lowerBound, 0)
            XCTAssertEqual(pages.last?.upperBound, chapterHeights.count)
            for index in pages.indices {
                XCTAssertFalse(pages[index].isEmpty)
                if index > 0 {
                    XCTAssertEqual(pages[index - 1].upperBound, pages[index].lowerBound)
                }
            }
            XCTAssertLessThanOrEqual(pages.count, previousPageCount)
            previousPageCount = pages.count
        }
    }

    func testAnchorPreservationAcrossReflowsAndPageSelection() throws {
        let initialHeights: [CGFloat] = [30, 32, 30, 35, 35, 30]
        let mediumHeights: [CGFloat] = [50, 54, 50, 58, 58, 50]
        let largeHeights: [CGFloat] = [80, 85, 80, 90, 90, 80]

        let initialPages = EPUBPageBreaks.ranges(heights: initialHeights, capacity: 130)
        let mediumPages = EPUBPageBreaks.ranges(heights: mediumHeights, capacity: 130)
        let largePages = EPUBPageBreaks.ranges(heights: largeHeights, capacity: 130)
        let restoredPages = EPUBPageBreaks.ranges(heights: initialHeights, capacity: 130)

        XCTAssertEqual(initialPages, [0..<3, 3..<5, 5..<6])
        XCTAssertEqual(mediumPages, [0..<2, 2..<4, 4..<6])
        XCTAssertEqual(largePages, [0..<1, 1..<2, 2..<3, 3..<4, 4..<5, 5..<6])

        XCTAssertEqual(initialPages.firstIndex { $0.contains(1) }, 0)
        XCTAssertEqual(mediumPages.firstIndex { $0.contains(1) }, 0)
        XCTAssertEqual(largePages.firstIndex { $0.contains(1) }, 1)

        XCTAssertEqual(initialPages.firstIndex { $0.contains(2) }, 0)
        XCTAssertEqual(mediumPages.firstIndex { $0.contains(2) }, 1)
        XCTAssertEqual(largePages.firstIndex { $0.contains(2) }, 2)
        XCTAssertEqual(restoredPages.firstIndex { $0.contains(2) }, 0)

        XCTAssertEqual(initialPages.firstIndex { $0.contains(4) }, 1)
        XCTAssertEqual(mediumPages.firstIndex { $0.contains(4) }, 2)
        XCTAssertEqual(largePages.firstIndex { $0.contains(4) }, 4)
        XCTAssertEqual(restoredPages.firstIndex { $0.contains(4) }, 1)

        let portraitHeights: [CGFloat] = [45, 55, 40, 420, 35, 50, 45]
        let landscapeHeights: [CGFloat] = [32, 38, 28, 310, 26, 36, 32]
        let portraitPages = EPUBPageBreaks.ranges(heights: portraitHeights, capacity: 180)
        let landscapePages = EPUBPageBreaks.ranges(heights: landscapeHeights, capacity: 110)

        XCTAssertEqual(portraitPages, [0..<3, 3..<4, 4..<7])
        XCTAssertEqual(landscapePages, [0..<2, 2..<3, 3..<4, 4..<6, 6..<7])

        for layout in [portraitPages, landscapePages] {
            var lastPageIndex = 0
            for anchor in 0..<portraitHeights.count {
                let firstMatch = try XCTUnwrap(layout.firstIndex { $0.contains(anchor) })
                let lastMatch = try XCTUnwrap(layout.lastIndex { $0.contains(anchor) })
                XCTAssertEqual(firstMatch, lastMatch)
                XCTAssertTrue(layout[firstMatch].contains(anchor))
                XCTAssertGreaterThanOrEqual(firstMatch, lastPageIndex)
                lastPageIndex = firstMatch
            }
        }

        for page in portraitPages.indices {
            let pageAnchor = portraitPages[page].lowerBound
            XCTAssertEqual(portraitPages.firstIndex { $0.contains(pageAnchor) }, page)
            let rotatedPage = try XCTUnwrap(landscapePages.firstIndex { $0.contains(pageAnchor) })
            XCTAssertTrue(landscapePages[rotatedPage].contains(pageAnchor))
        }

        XCTAssertNil(landscapePages.firstIndex { $0.contains(-1) })
        XCTAssertNil(landscapePages.firstIndex { $0.contains(landscapeHeights.count) })
        XCTAssertNil(EPUBPageBreaks.ranges(heights: [0, 0, 0], capacity: 180).firstIndex { $0.contains(1) })
    }
}
