import Foundation
import XCTest
@testable import WakaLocal

final class LocalIllustrationContractTests: XCTestCase {
    func testLegacyParagraphStillDecodesWithoutImageFields() throws {
        let data = Data(#"{"id":"p","index":0,"text":"Chữ Việt བོད་","illustrationPaletteHex":[],"footnotes":[]}"#.utf8)
        let paragraph = try JSONDecoder().decode(BookParagraph.self, from: data)
        XCTAssertNil(paragraph.illustrationURL)
        XCTAssertNil(paragraph.illustrationAlt)
        XCTAssertNil(paragraph.illustrationWidth)
        XCTAssertNil(paragraph.illustrationHeight)
        XCTAssertEqual(paragraph.text, "Chữ Việt བོད་")
    }

    func testImageParagraphRetainsPayloadThroughPersistence() throws {
        let data = Data(#"{"id":"image","index":2,"text":"","illustrationPaletteHex":[],"footnotes":[],"illustrationURL":"http://127.0.0.1:8769/books/test/assets/cover","illustrationAlt":"Hình minh họa","illustrationWidth":640,"illustrationHeight":960}"#.utf8)
        let original = try JSONDecoder().decode(BookParagraph.self, from: data)
        let restored = try JSONDecoder().decode(BookParagraph.self, from: JSONEncoder().encode(original))
        XCTAssertEqual(restored, original)
        XCTAssertEqual(restored.illustrationWidth, 640)
        XCTAssertEqual(restored.illustrationHeight, 960)
        XCTAssertEqual(restored.illustrationAlt, "Hình minh họa")
        XCTAssertEqual(restored.text, "")
    }
}
