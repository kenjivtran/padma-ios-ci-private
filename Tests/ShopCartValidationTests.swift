import XCTest
@testable import WakaLocal

final class ShopCartValidationTests: XCTestCase {
    func testRejectsPartialOrDuplicateOrder() {
        let stock = ["a": 2]
        XCTAssertFalse(ShopCartValidation.valid([("a", 1), ("b", 1)]) { stock[$0] })
        XCTAssertFalse(ShopCartValidation.valid([("a", 1), ("a", 1)]) { stock[$0] })
    }
    func testStockBoundary() {
        for quantity in [-1, 0, 3] {
            XCTAssertFalse(ShopCartValidation.valid([("a", quantity)]) { _ in 2 })
        }
        XCTAssertTrue(ShopCartValidation.valid([("a", 2)]) { _ in 2 })
        XCTAssertFalse(ShopCartValidation.valid([("a", 1)]) { _ in 0 })
    }
}
