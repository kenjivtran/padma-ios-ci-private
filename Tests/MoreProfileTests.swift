import XCTest
@testable import WakaLocal
final class MoreProfileTests: XCTestCase {
    func testMapping() {
        for id in ["userA", "userB", "guest"] {
            XCTAssertEqual(MoreProfileLink.core(MoreProfileLink.ids[id] ?? ""), id)
        }
        XCTAssertNil(MoreProfileLink.core("unknown"))
    }
}
