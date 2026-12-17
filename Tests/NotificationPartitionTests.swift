import XCTest
@testable import WakaLocal

final class NotificationPartitionTests: XCTestCase {
    func testReadStateDoesNotCrossProfiles() {
        var first = AccountPartition.empty(for: "a")
        let second = AccountPartition.empty(for: "b")
        first.markNotificationRead("n")
        XCTAssertTrue(first.hasReadNotification("n"))
        XCTAssertFalse(second.hasReadNotification("n"))
    }
    func testRepeatedReadPersistsOnce() throws {
        var source = AccountPartition.empty(for: "a")
        source.markNotificationRead("n")
        source.markNotificationRead("n")
        let data = try JSONEncoder().encode(source)
        let restored = try JSONDecoder().decode(AccountPartition.self, from: data)
        XCTAssertEqual(restored.readNotificationIDs?.count, 1)
        XCTAssertTrue(restored.hasReadNotification("n"))
    }
}
