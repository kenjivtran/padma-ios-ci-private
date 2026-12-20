import Foundation
import XCTest
@testable import WakaLocal

final class LocalAssetPolicyTests: XCTestCase {
    private let book = String(repeating: "a", count: 24)
    private let asset = String(repeating: "b", count: 24)
    func testAssetKeepsConfiguredServerAndPort() {
        let path = "/books/\(book)/assets/\(asset)"
        let url = LocalEPUBAssetPolicy.resolve(address: "http://192.168.1.10:8769", path: path, bookID: book)
        XCTAssertEqual(url?.host, "192.168.1.10")
        XCTAssertEqual(url?.port, 8769)
        XCTAssertEqual(url?.path, path)
    }
    func testRejectsForeignResourcesAndWrongBook() {
        let path = "/books/\(book)/assets/\(asset)"
        for raw in ["https://example.com" + path, "//example.com" + path, "file:///tmp/book.png",
                    path + "?x=1", path + "#fragment", path.replacingOccurrences(of: book, with: asset),
                    "/books/\(book)/assets/../cover", path + "/extra"] {
            XCTAssertNil(LocalEPUBAssetPolicy.resolve(address: "http://127.0.0.1:8769", path: raw, bookID: book))
        }
        XCTAssertNil(LocalEPUBAssetPolicy.resolve(address: "file:///tmp", path: path, bookID: book))
    }
    func testMissingAndBlankAlternativeTextHaveReadableFallback() {
        XCTAssertEqual(LocalEPUBAssetPolicy.alt(nil), "Hình minh họa")
        XCTAssertEqual(LocalEPUBAssetPolicy.alt(" \n "), "Hình minh họa")
        XCTAssertEqual(LocalEPUBAssetPolicy.alt(" Chú thích "), "Chú thích")
    }
    func testOfflineFileResolutionHandlesSymlinkedRootAndMissingLeaf() throws {
        let sandbox = FileManager.default.temporaryDirectory.appendingPathComponent("AssetPolicy-" + UUID().uuidString)
        let realRoot = sandbox.appendingPathComponent("real/LocalOfflineBooks", isDirectory: true)
        let aliasParent = sandbox.appendingPathComponent("alias", isDirectory: true)
        let aliasRoot = aliasParent.appendingPathComponent("LocalOfflineBooks", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: sandbox) }

        let bookDir = realRoot.appendingPathComponent("scope/disk-\(book)", isDirectory: true)
        try FileManager.default.createDirectory(at: bookDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: aliasParent, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: aliasRoot, withDestinationURL: realRoot)

        let missingViaAlias = aliasRoot
            .appendingPathComponent("scope/disk-\(book)/\(asset).image", isDirectory: false)
        XCTAssertEqual(
            LocalEPUBAssetPolicy.resolveOfflineFile(missingViaAlias.absoluteString, root: aliasRoot),
            .missing
        )

        let realFile = bookDir.appendingPathComponent("\(asset).image", isDirectory: false)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: realFile)
        if case .valid(let resolved) = LocalEPUBAssetPolicy.resolveOfflineFile(
            missingViaAlias.absoluteString,
            root: aliasRoot
        ) {
            XCTAssertEqual(
                resolved.resolvingSymlinksInPath().standardizedFileURL.path,
                realFile.resolvingSymlinksInPath().standardizedFileURL.path
            )
        } else {
            XCTFail("Expected valid offline image resolution through symlinked container root")
        }

        let escaped = sandbox.appendingPathComponent("\(asset).image", isDirectory: false)
        XCTAssertEqual(
            LocalEPUBAssetPolicy.resolveOfflineFile(escaped.absoluteString, root: aliasRoot),
            .rejected
        )
        let badName = bookDir.appendingPathComponent("manifest.json", isDirectory: false)
        XCTAssertEqual(
            LocalEPUBAssetPolicy.resolveOfflineFile(badName.absoluteString, root: aliasRoot),
            .rejected
        )
    }
}
