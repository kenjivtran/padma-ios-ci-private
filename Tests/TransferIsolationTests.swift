import XCTest
@testable import WakaLocal

final class TransferIsolationTests: XCTestCase {
    func testPausingRetainsInstalledCopyAndPartialBytes() {
        var first = AccountPartition.empty(for: "userA")
        var second = AccountPartition.empty(for: "userB")
        let record = BookDownloadRecord(bookID: "same", status: .downloading,
            progressFraction: 0.5, downloadedBytes: 5, totalBytes: 10, installedVersion: 1,
            targetVersion: 2, isChecksumVerified: true, failureReason: nil, updatedAt: Date())
        first.downloadsByBook["same"] = record
        second.downloadsByBook["same"] = record
        first.pausePendingTransfers(at: Date())
        XCTAssertEqual(first.downloadsByBook["same"]?.status, .paused)
        XCTAssertEqual(first.downloadsByBook["same"]?.installedVersion, 1)
        XCTAssertEqual(first.downloadsByBook["same"]?.downloadedBytes, 5)
        XCTAssertEqual(second.downloadsByBook["same"], record)
    }
}
