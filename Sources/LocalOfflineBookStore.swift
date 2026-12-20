import Foundation
import CryptoKit

actor LocalOfflineBookStore {
    static let shared = LocalOfflineBookStore()
    static var defaultRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LocalOfflineBooks", isDirectory: true)
    }
    private let root: URL
    private let session: URLSession
    private let maximumBookBytes = 128 * 1024 * 1024
    private let maximumStoreBytes = 512 * 1024 * 1024
    private var generations: [String: UInt64] = [:]
    private var activeStagingPaths: Set<String> = []
    private struct Manifest: Codable {
        let book: Book
        let assets: [String: String]
    }

    init(root: URL? = nil, session: URLSession = .shared) {
        self.root = root ?? Self.defaultRoot
        self.session = session
    }

    private func scope(address: String, account: String) throws -> URL {
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !account.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !account.contains(where: { $0 == "\n" || $0 == "\r" || $0 == "\0" }),
              !trimmedAddress.isEmpty,
              !trimmedAddress.contains(where: \.isWhitespace),
              let c = URLComponents(string: trimmedAddress),
              let rawScheme = c.scheme?.lowercased(), ["http", "https"].contains(rawScheme),
              let host = c.host, !host.isEmpty,
              let encodedHost = c.encodedHost?.lowercased(), !encodedHost.isEmpty,
              c.user == nil, c.password == nil,
              c.query == nil, c.fragment == nil else { throw URLError(.badURL) }
        var normalizedPort = c.port
        if let port = normalizedPort {
            guard (1...65535).contains(port) else { throw URLError(.badURL) }
            if (rawScheme == "http" && port == 80) || (rawScheme == "https" && port == 443) {
                normalizedPort = nil
            }
        }
        let segments = c.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: true)
        for segment in segments {
            guard let decoded = segment.removingPercentEncoding,
                  decoded != ".", decoded != "..",
                  !decoded.contains("/"), !decoded.contains("\\"), !decoded.contains("\0") else {
                throw URLError(.badURL)
            }
        }
        var out = URLComponents()
        out.scheme = rawScheme
        out.encodedHost = encodedHost
        out.port = normalizedPort
        out.percentEncodedPath = segments.isEmpty ? "" : "/" + segments.joined(separator: "/")
        guard let canonical = out.string else { throw URLError(.badURL) }
        let preimage = "\(account.utf8.count):\(account)\n\(canonical)"
        let hash = SHA256.hash(data: Data(preimage.utf8))
            .map { String(format: "%02x", $0) }.joined()
        return root.appendingPathComponent(hash, isDirectory: true)
    }

    private func directory(address: String, account: String, id: String) throws -> URL {
        let sourceID = String(id.dropFirst(5))
        guard id.hasPrefix("disk-"), !sourceID.isEmpty,
              !id.contains("/"), !id.contains("\\"), !id.contains("\0"),
              LocalEPUBAssetPolicy.isID(sourceID) else {
            throw URLError(.cannotParseResponse)
        }
        let scopeURL = try scope(address: address, account: account)
        let target = scopeURL.appendingPathComponent(id, isDirectory: true)
        guard target.deletingLastPathComponent().standardizedFileURL == scopeURL.standardizedFileURL else {
            throw URLError(.cannotParseResponse)
        }
        return target
    }

    private func canonicalPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().standardizedFileURL.path
    }

    private func cleanupOrphanedStaging(in parent: URL) {
        guard let entries = try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil) else {
            return
        }
        for entry in entries where entry.lastPathComponent.hasPrefix(".pending-") {
            if !activeStagingPaths.contains(canonicalPath(entry)) {
                try? FileManager.default.removeItem(at: entry)
            }
        }
    }

    private func itemExistsIncludingSymlink(_ url: URL) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: url.path)) != nil
    }

    func download(_ book: Book, address: String, account: String) async throws {
        try Task.checkCancellation()
        guard book.format == .epub else { throw URLError(.unsupportedURL) }
        let target = try directory(address: address, account: account, id: book.id)
        let parent = target.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        let targetKey = canonicalPath(parent) + "/" + target.lastPathComponent
        let generation = (generations[targetKey] ?? 0) &+ 1
        generations[targetKey] = generation
        let sourceID = String(book.id.dropFirst(5))
        cleanupOrphanedStaging(in: parent)
        let staging = parent.appendingPathComponent(".pending-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        let stagingKey = canonicalPath(staging)
        activeStagingPaths.insert(stagingKey)
        defer {
            activeStagingPaths.remove(stagingKey)
            try? FileManager.default.removeItem(at: staging)
        }
        var assets: [String: String] = [:]
        var byteCount = 0
        for paragraph in book.chapters.flatMap(\.paragraphs) {
            try Task.checkCancellation()
            guard generations[targetKey] == generation else { throw CancellationError() }
            guard let raw = paragraph.illustrationURL, assets[raw] == nil else { continue }
            guard let u = URLComponents(string: raw), u.query == nil, u.fragment == nil,
                  let expected = LocalEPUBAssetPolicy.resolve(address: address, path: u.path, bookID: sourceID),
                  expected.absoluteString == raw else { throw URLError(.badURL) }
            var request = URLRequest(url: expected)
            request.timeoutInterval = 30
            let (bytes, response) = try await session.bytes(for: request)
            try Task.checkCancellation()
            guard generations[targetKey] == generation else { throw CancellationError() }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  http.url == expected,
                  ["image/png", "image/jpeg", "image/gif", "image/webp", "image/bmp"]
                    .contains(http.mimeType?.lowercased() ?? ""),
                  http.expectedContentLength <= 8 * 1024 * 1024 else { throw URLError(.badServerResponse) }
            var data = Data()
            for try await byte in bytes {
                try Task.checkCancellation()
                data.append(byte)
                if data.count > 8 * 1024 * 1024 || byteCount + data.count > maximumBookBytes {
                    throw URLError(.dataLengthExceedsMaximum)
                }
            }
            guard !data.isEmpty,
                  http.expectedContentLength < 0 || Int64(data.count) == http.expectedContentLength else {
                throw URLError(.networkConnectionLost)
            }
            try Task.checkCancellation()
            guard generations[targetKey] == generation else { throw CancellationError() }
            let name = expected.lastPathComponent + ".image"
            guard LocalEPUBAssetPolicy.isOfflineAssetFileName(name) else { throw URLError(.badURL) }
            try data.write(to: staging.appendingPathComponent(name), options: .atomic)
            assets[raw] = name
            byteCount += data.count
        }
        let manifest = try JSONEncoder().encode(Manifest(book: book, assets: assets))
        let stagedBytes = manifest.count + byteCount
        guard stagedBytes <= maximumBookBytes else { throw URLError(.dataLengthExceedsMaximum) }
        try manifest.write(to: staging.appendingPathComponent("manifest.json"), options: .atomic)
        try Task.checkCancellation()
        guard generations[targetKey] == generation else { throw CancellationError() }
        let existingTargetBytes = try diskBytes(target)
        let occupied = max(0, (try diskBytes(root, excluding: activeStagingPaths)) - existingTargetBytes)
        guard occupied + stagedBytes <= maximumStoreBytes else {
            throw NSError(domain: "LocalLibrary", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "Kho thử ngoại tuyến đã đầy. Hãy xóa một bản tải trước khi tải thêm."])
        }
        if itemExistsIncludingSymlink(target) {
            let attrs = try? FileManager.default.attributesOfItem(atPath: target.path)
            let isDirectory = (attrs?[.type] as? FileAttributeType) == .typeDirectory
            if isDirectory {
                _ = try FileManager.default.replaceItemAt(target, withItemAt: staging)
            } else {
                try FileManager.default.removeItem(at: target)
                try FileManager.default.moveItem(at: staging, to: target)
            }
        } else {
            try FileManager.default.moveItem(at: staging, to: target)
        }
    }

    private func diskBytes(_ directory: URL, excluding excludedPaths: Set<String> = []) throws -> Int {
        guard let topAttrs = try? FileManager.default.attributesOfItem(atPath: directory.path),
              (topAttrs[.type] as? FileAttributeType) != .typeSymbolicLink else { return 0 }
        if (topAttrs[.type] as? FileAttributeType) == .typeRegular {
            return (topAttrs[.size] as? NSNumber)?.intValue ?? 0
        }
        guard FileManager.default.fileExists(atPath: directory.path) else { return 0 }
        guard let iterator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        ) else { return 0 }
        var total = 0
        while let file = iterator.nextObject() as? URL {
            if !excludedPaths.isEmpty && excludedPaths.contains(canonicalPath(file)) {
                iterator.skipDescendants()
                continue
            }
            let value = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            if value.isSymbolicLink != true, value.isRegularFile == true {
                total += value.fileSize ?? 0
            }
        }
        return total
    }

    func books(address: String, account: String) throws -> [Book] {
        let parent = try scope(address: address, account: account)
        guard FileManager.default.fileExists(atPath: parent.path) else { return [] }
        cleanupOrphanedStaging(in: parent)
        return try FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: [.isSymbolicLinkKey])
            .filter { $0.lastPathComponent.hasPrefix("disk-") }
            .compactMap { try? load(directory: $0) }
            .sorted { ($0.title, $0.id) < ($1.title, $1.id) }
    }

    private func load(directory: URL) throws -> Book {
        let dirValues = try directory.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
        guard dirValues.isSymbolicLink != true, dirValues.isDirectory == true else {
            throw URLError(.cannotDecodeContentData)
        }
        let manifestFile = directory.appendingPathComponent("manifest.json")
        let manifestValues = try manifestFile.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard manifestValues.isSymbolicLink != true, manifestValues.isRegularFile == true else {
            throw URLError(.cannotDecodeContentData)
        }
        let raw = try Data(contentsOf: manifestFile)
        let manifest = try JSONDecoder().decode(Manifest.self, from: raw)
        let stored = manifest.book
        guard stored.id == directory.lastPathComponent, stored.format == .epub else {
            throw URLError(.cannotDecodeContentData)
        }
        var updatedChapters: [BookChapter] = []
        updatedChapters.reserveCapacity(stored.chapters.count)
        for chapter in stored.chapters {
            var updatedParagraphs: [BookParagraph] = []
            updatedParagraphs.reserveCapacity(chapter.paragraphs.count)
            for paragraph in chapter.paragraphs {
                var copy = paragraph
                if let url = paragraph.illustrationURL {
                    guard let name = manifest.assets[url],
                          LocalEPUBAssetPolicy.isOfflineAssetFileName(name) else {
                        throw URLError(.cannotDecodeContentData)
                    }
                    let file = directory.appendingPathComponent(name, isDirectory: false)
                    let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                    guard values.isSymbolicLink != true,
                          values.isRegularFile == true,
                          let size = values.fileSize, size > 0, size <= 8 * 1024 * 1024 else {
                        throw URLError(.fileDoesNotExist)
                    }
                    copy.illustrationURL = file.absoluteString
                }
                updatedParagraphs.append(copy)
            }
            updatedChapters.append(
                BookChapter(
                    id: chapter.id,
                    index: chapter.index,
                    title: chapter.title,
                    subtitle: chapter.subtitle,
                    isSampleFree: chapter.isSampleFree,
                    estimatedMinutes: chapter.estimatedMinutes,
                    paragraphs: updatedParagraphs
                )
            )
        }
        return Book(
            id: stored.id,
            title: stored.title,
            subtitle: stored.subtitle,
            author: stored.author,
            narrator: stored.narrator,
            publisher: stored.publisher,
            publishedYear: stored.publishedYear,
            format: stored.format,
            category: stored.category,
            accessTier: stored.accessTier,
            retailPriceVND: stored.retailPriceVND,
            rating: stored.rating,
            reviewCount: stored.reviewCount,
            synopsis: stored.synopsis,
            tags: stored.tags,
            cover: stored.cover,
            previewChapterCount: stored.previewChapterCount,
            chapters: updatedChapters,
            toc: stored.toc,
            pdfPages: stored.pdfPages,
            comicChapters: stored.comicChapters,
            audioChapters: stored.audioChapters,
            availableVoices: stored.availableVoices,
            fileSizeBytes: stored.fileSizeBytes,
            contentVersion: stored.contentVersion,
            branchIDs: stored.branchIDs
        )
    }

    func remove(id: String, address: String, account: String) throws {
        let path = try directory(address: address, account: account, id: id)
        let parent = path.deletingLastPathComponent()
        let targetKey = canonicalPath(parent) + "/" + path.lastPathComponent
        generations[targetKey] = (generations[targetKey] ?? 0) &+ 1
        if itemExistsIncludingSymlink(path) {
            try FileManager.default.removeItem(at: path)
        }
    }
}
