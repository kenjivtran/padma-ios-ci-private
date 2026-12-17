import XCTest
import PDFKit
import UIKit
@testable import WakaLocal

final class PadmaCacheTests: XCTestCase {
    @MainActor func testSampleIsolationAndPurge() throws {
        let cache = PadmaSampleCache()
        let url = try XCTUnwrap(URL(string: "https://padmafoundation.com/sample.pdf"))
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 100, height: 150))
        let bytes = renderer.pdfData { ctx in
            ctx.beginPage()
            ctx.beginPage()
        }
        cache.insert(bytes, url: url)
        let a = try XCTUnwrap(cache.document(url))
        let b = try XCTUnwrap(cache.document(url))
        XCTAssertFalse(a === b)
        a.removePage(at: 1)
        XCTAssertEqual(b.pageCount, 2)
        cache.clear()
        XCTAssertNil(cache.document(url))
        let other = try XCTUnwrap(URL(string: "https://example.org/sample.pdf"))
        cache.insert(bytes, url: other)
        XCTAssertNil(cache.document(other))
    }
}
