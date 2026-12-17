import XCTest
@testable import WakaLocal

final class PadmaShelfTests: XCTestCase {
    func testMalformedRowsDoNotDiscardOtherTitles() {
        let data = Data(#"[null,{"id":"1","title":" "},{"id":" 1 ","title":" Một "},{"id":"1","title":"Duplicate"},{"id":"2","title":"Hai","pdf":null}]"#.utf8)
        let rows = PadmaTitle.decodeCatalog(data)
        XCTAssertEqual(rows.map { $0.title }, ["Một","Hai"])
        XCTAssertEqual(rows.last?.pdf, "")
    }
    func testLinksAndAccountIsolation() {
        XCTAssertNil(PadmaTitle.trusted("invalid"))
        XCTAssertNotNil(PadmaTitle.trusted("https://padmafoundation.com/a.pdf"))
        XCTAssertEqual(PadmaTitle.pageKey(account: " ", book: "42"), "padma.page.guest.42")
        XCTAssertNotEqual(PadmaTitle.pageKey(account: "A", book: "42"), PadmaTitle.pageKey(account: "B", book: "42"))
    }
    func testBundledReferenceCatalog() {
        let rows = PadmaTitle.catalog
        XCTAssertEqual(rows.count, 33)
        XCTAssertEqual(rows.filter { !$0.pdf.isEmpty }.count, 14)
        XCTAssertTrue(rows.allSatisfy { PadmaTitle.trusted($0.cover) != nil })
    }
}
