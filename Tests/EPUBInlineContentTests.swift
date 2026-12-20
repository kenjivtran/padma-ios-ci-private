import Foundation
import XCTest
@testable import WakaLocal

final class EPUBInlineContentTests: XCTestCase {
    func testMixedInlineTextAndBreaks() {
        let xml = """
        <body xmlns:x="urn:x"><x:p>Before <em>bold <b>text</b></em> after<br/>next &amp; last</x:p>
        <p>  </p><p>A<script>ignored</script><![CDATA[<B>]]>C</p>
        <figcaption><p>Caption</p></figcaption></body>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = EPUBXHTMLParagraphParser()
        parser.delegate = delegate
        XCTAssertTrue(parser.parse())
        XCTAssertEqual(delegate.extractedParagraphs, ["Before bold text after\nnext & last", "A<B>C", "Caption"])
    }
}
