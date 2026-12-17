import XCTest
@testable import WakaLocal

final class MoreStorageCheckTests: XCTestCase {
    func testNewerBackupAndLegacyTie() {
        XCTAssertTrue(MoreStorageCheck.preferBackup(primary: 7, backup: 8))
        XCTAssertFalse(MoreStorageCheck.preferBackup(primary: 9, backup: 8))
        XCTAssertFalse(MoreStorageCheck.preferBackup(primary: nil, backup: nil))
    }
    func testIsolatedWriteAndFailure() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let bytes = Data([1,2,3])
        XCTAssertThrowsError(try MoreStorageCheck.roundTrip(bytes, directory: dir))
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: dir) }
        XCTAssertEqual(try MoreStorageCheck.roundTrip(bytes, directory: dir), bytes)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }
}
