import XCTest
@testable import WakaLocal

final class CheckoutScopeTests: XCTestCase {
    func testOldSheetCannotConfirmReplacement() {
        XCTAssertFalse(CheckoutScope.accepts(owner: "a", account: "a", current: "new", event: "old"))
    }
    func testOwnerMustStillBeActive() {
        XCTAssertFalse(CheckoutScope.accepts(owner: "a", account: "b", current: "1", event: "1"))
        XCTAssertTrue(CheckoutScope.accepts(owner: "a", account: "a", current: "1", event: "1"))
    }
}
