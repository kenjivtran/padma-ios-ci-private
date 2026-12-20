import Foundation
import XCTest
@testable import WakaLocal

final class LocalOfflineBookStoreTests: XCTestCase {
    private func book(_ text: String = "Chữ Việt བོད་", id: String? = nil, format: BookFormat = .epub) -> Book {
        let paragraph = BookParagraph(id: "p", index: 0, text: text, headingLevel: nil,
            illustrationTitle: nil, illustrationSymbol: nil, illustrationPaletteHex: [], footnotes: [])
        let chapter = BookChapter(id: "ch", index: 0, title: "Chương", subtitle: nil,
            isSampleFree: true, estimatedMinutes: 1, paragraphs: [paragraph])
        return Book(id: id ?? "disk-" + String(repeating: "a", count: 24), title: "Sách thử", subtitle: "",
            author: "Tác giả", narrator: nil, publisher: "", publishedYear: 0, format: format,
            category: .heritage, accessTier: .free, retailPriceVND: 0, rating: 0, reviewCount: 0,
            synopsis: "", tags: [], cover: CoverArtworkSpec(primaryHex: "#000000", secondaryHex: "#333333",
                accentHex: "#FFFFFF", symbolName: "book", ornamentPattern: "", editionTag: ""),
            previewChapterCount: 1, chapters: [chapter], toc: [], pdfPages: [], comicChapters: [],
            audioChapters: [], availableVoices: [], fileSizeBytes: 100, contentVersion: 1, branchIDs: [])
    }
    private func location() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("OfflineTest-" + UUID().uuidString)
    }

    func testReopensTextWithoutContactingServer() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        let original = book()
        try await store.download(original, address: "http://127.0.0.1:1", account: "A")
        let reopened = try await store.books(address: "http://127.0.0.1:1", account: "A")
        XCTAssertEqual(reopened, [original])
    }

    func testAccountAndSourceIsolationAndScopedRemoval() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        let original = book()
        try await store.download(original, address: "http://127.0.0.1:1", account: "A")
        try await store.download(original, address: "http://127.0.0.1:1", account: "B")
        let foreignSource = try await store.books(address: "http://127.0.0.1:2", account: "A")
        XCTAssertTrue(foreignSource.isEmpty)
        try await store.remove(id: original.id, address: "http://127.0.0.1:1", account: "A")
        let removed = try await store.books(address: "http://127.0.0.1:1", account: "A")
        let retained = try await store.books(address: "http://127.0.0.1:1", account: "B")
        XCTAssertTrue(removed.isEmpty)
        XCTAssertEqual(retained, [original])
    }

    func testDefaultPortAndTrailingSlashNormalizeToSameScope() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        let original = book()
        try await store.download(original, address: "HTTP://Example.COM:80/", account: "A")
        let reopened = try await store.books(address: "http://example.com", account: "A")
        XCTAssertEqual(reopened, [original])
        let distinctSubpath = try await store.books(address: "http://example.com/sub", account: "A")
        XCTAssertTrue(distinctSubpath.isEmpty)
    }

    func testReplacingOneDownloadedBookKeepsItsIdentity() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        try await store.download(book("old"), address: "http://127.0.0.1:1", account: "A")
        let updated = book("new")
        try await store.download(updated, address: "http://127.0.0.1:1", account: "A")
        let reopened = try await store.books(address: "http://127.0.0.1:1", account: "A")
        XCTAssertEqual(reopened, [updated])
    }

    func testRejectsNonEPUBAndControlAccountsAndCleansOrphanedStaging() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        do {
            try await store.download(book(format: .pdf), address: "http://127.0.0.1:1", account: "A")
            XCTFail("Non-EPUB format should be rejected")
        } catch { }
        do {
            try await store.download(book(), address: "http://127.0.0.1:1", account: "A\nB")
            XCTFail("Control characters in account should be rejected")
        } catch { }
        let valid = book()
        try await store.download(valid, address: "http://127.0.0.1:1", account: "A")
        let scopeDirs = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
        XCTAssertEqual(scopeDirs.count, 1)
        let orphan = scopeDirs[0].appendingPathComponent(".pending-orphan", isDirectory: true)
        try FileManager.default.createDirectory(at: orphan, withIntermediateDirectories: true)
        try Data("stale".utf8).write(to: orphan.appendingPathComponent("junk.bin"))
        let reopened = try await store.books(address: "http://127.0.0.1:1", account: "A")
        XCTAssertEqual(reopened, [valid])
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphan.path))
    }

    func testInvalidBookIDDoesNotCreateAPackage() async throws {
        let root = location()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LocalOfflineBookStore(root: root)
        do {
            try await store.download(book(id: "disk-../wrong"), address: "http://127.0.0.1:1", account: "A")
            XCTFail("Invalid book ID was accepted")
        } catch { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
    }
}
