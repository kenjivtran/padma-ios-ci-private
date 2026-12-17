import XCTest
@testable import WakaLocal

final class NoteSyncIdentityTests: XCTestCase {
    func testSameVietnameseTextIsStableAcrossUnicodeForms() {
        let text = "Đã sửa"
        XCTAssertEqual(NoteSyncIdentity.digest(text), NoteSyncIdentity.digest(text.decomposedStringWithCanonicalMapping))
        XCTAssertNotEqual(NoteSyncIdentity.digest(text), NoteSyncIdentity.digest("Đá sửa"))
    }
    func testOperationIsScopedByBothNoteAndAccount() {
        let first = NoteSyncIdentity.scoped(account: "a", note: "b.c", key: "same")
        XCTAssertNotEqual(first, NoteSyncIdentity.scoped(account: "a.b", note: "c", key: "same"))
        XCTAssertNotEqual(first, NoteSyncIdentity.scoped(account: "d", note: "b.c", key: "same"))
    }
}
