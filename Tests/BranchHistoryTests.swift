import XCTest
@testable import WakaLocal

final class BranchHistoryTests: XCTestCase {
    func testBranchAccountIsolation() {
        XCTAssertNotEqual(BranchHistory.key(account: "a", branch: "b|c"),
                          BranchHistory.key(account: "a|b", branch: "c"))
    }
    func testReturnOnlyWhenPoppingToParent() {
        XCTAssertTrue(BranchHistory.returned(from: [1,2], to: [1]))
        XCTAssertFalse(BranchHistory.returned(from: [1,2], to: [1,2,3]))
        XCTAssertFalse(BranchHistory.returned(from: [1,2], to: [3]))
    }
}
