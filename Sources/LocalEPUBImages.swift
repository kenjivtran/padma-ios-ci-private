import SwiftUI
import Foundation
import UIKit
import ImageIO

enum LocalEPUBAssetPolicy {
    enum OfflineFileResolution: Equatable, Sendable {
        case valid(URL)
        case missing
        case rejected
    }

    enum OfflineDecodeError: Error, Equatable, Sendable {
        case fileMissing
        case rejected
        case invalidSize
        case decodeFailed
    }

    static let maxOfflineImageBytes: Int64 = 8 * 1024 * 1024

    static func alt(_ value: String?) -> String {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? "Hình minh họa" : text
    }

    static func isID(_ value: String) -> Bool {
        value.utf8.count == 24 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    static func isOfflineAssetFileName(_ name: String) -> Bool {
        let suffix = ".image"
        guard name.utf8.count == 24 + suffix.utf8.count, name.hasSuffix(suffix) else { return false }
        return isID(String(name.dropLast(suffix.count)))
    }

    static func parseOfflineCandidate(_ raw: String?) -> URL? {
        guard let raw = raw, !raw.isEmpty,
              let url = URL(string: raw), url.isFileURL, !url.hasDirectoryPath,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "file",
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else { return nil }
        if let host = components.host, !host.isEmpty, host.lowercased() != "localhost" {
            return nil
        }
        let standardized = URL(fileURLWithPath: url.standardizedFileURL.path, isDirectory: false)
        guard isOfflineAssetFileName(standardized.lastPathComponent) else { return nil }
        return standardized
    }

    private static func canonicalPath(for url: URL) -> String {
        var current = url.standardizedFileURL
        var missingComponents: [String] = []
        while !FileManager.default.fileExists(atPath: current.path) {
            let name = current.lastPathComponent
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { break }
            missingComponents.append(name)
            current = parent
        }
        var resolved = current.resolvingSymlinksInPath().standardizedFileURL
        for component in missingComponents.reversed() {
            resolved.appendPathComponent(component, isDirectory: false)
        }
        return resolved.standardizedFileURL.path
    }

    static func resolveOfflineFile(_ raw: String?, root: URL) -> OfflineFileResolution {
        guard let candidate = parseOfflineCandidate(raw) else { return .rejected }
        if let linkValues = try? candidate.resourceValues(forKeys: [.isSymbolicLinkKey]),
           linkValues.isSymbolicLink == true {
            return .rejected
        }
        let basePath = canonicalPath(for: root)
        let basePrefix = basePath.hasSuffix("/") ? basePath : basePath + "/"
        let candidatePath = canonicalPath(for: candidate)
        guard candidatePath.hasPrefix(basePrefix) else { return .rejected }
        let resolvedURL = URL(fileURLWithPath: candidatePath, isDirectory: false)
        guard FileManager.default.fileExists(atPath: resolvedURL.path) else { return .missing }
        guard let values = try? resolvedURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
              values.isSymbolicLink != true,
              values.isRegularFile == true else { return .rejected }
        return .valid(resolvedURL)
    }

    static func decodeOfflineCGImage(
        rawURL: String?,
        root: URL,
        maxPixelSize: Int = 1520
    ) throws -> CGImage {
        let resolved: URL
        switch resolveOfflineFile(rawURL, root: root) {
        case .valid(let url):
            resolved = url
        case .missing:
            throw OfflineDecodeError.fileMissing
        case .rejected:
            throw OfflineDecodeError.rejected
        }
        let attrs = try FileManager.default.attributesOfItem(atPath: resolved.path)
        guard (attrs[.type] as? FileAttributeType) == .typeRegular,
              let sizeNum = attrs[.size] as? NSNumber else {
            throw OfflineDecodeError.rejected
        }
        let byteSize = sizeNum.int64Value
        guard byteSize > 0, byteSize <= maxOfflineImageBytes else {
            throw OfflineDecodeError.invalidSize
        }
        try Task.checkCancellation()
        let data = try Data(contentsOf: resolved, options: [.mappedIfSafe])
        try Task.checkCancellation()
        guard let source = CGImageSourceCreateWithData(
            data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary
        ) else {
            throw OfflineDecodeError.decodeFailed
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxPixelSize)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw OfflineDecodeError.decodeFailed
        }
        return cgImage
    }

    static func resolve(address: String, path: String?, bookID: String) -> URL? {
        guard isID(bookID), let path = path,
              let asset = URLComponents(string: path), asset.scheme == nil, asset.host == nil,
              asset.query == nil, asset.fragment == nil,
              asset.path == path else { return nil }
        let prefix = "/books/\(bookID)/assets/"
        guard path.hasPrefix(prefix), isID(String(path.dropFirst(prefix.count))),
              var base = URLComponents(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(base.scheme?.lowercased() ?? ""),
              let host = base.host, !host.isEmpty, base.user == nil, base.password == nil else { return nil }
        base.path = path
        base.query = nil
        base.fragment = nil
        return base.url
    }

    static func chapters(_ chapters: [BookChapter], address: String, bookID: String) -> [BookChapter] {
        chapters.map { chapter in
            BookChapter(id: chapter.id, index: chapter.index, title: chapter.title,
                        subtitle: chapter.subtitle, isSampleFree: chapter.isSampleFree,
                        estimatedMinutes: chapter.estimatedMinutes,
                        paragraphs: chapter.paragraphs.map { paragraph in
                            var copy = paragraph
                            copy.illustrationURL = resolve(address: address, path: paragraph.illustrationURL,
                                                           bookID: bookID)?.absoluteString
                            if paragraph.illustrationURL != nil && copy.illustrationURL == nil && copy.text.isEmpty {
                                copy = BookParagraph(id: paragraph.id, index: paragraph.index,
                                    text: alt(paragraph.illustrationAlt),
                                    headingLevel: paragraph.headingLevel, illustrationTitle: nil,
                                    illustrationSymbol: nil, illustrationPaletteHex: [], footnotes: paragraph.footnotes)
                            }
                            return copy
                        })
        }
    }
}

struct LocalEPUBImageView: View {
    let paragraph: BookParagraph
    @State private var attempt = UUID()
    @State private var offlineImage: UIImage? = nil
    @State private var decodedOfflineSize: CGSize? = nil
    @State private var loadedOfflineURL: String? = nil
    @State private var offlineErrorMessage: String? = nil

    private var isOfflineCandidate: Bool {
        LocalEPUBAssetPolicy.parseOfflineCandidate(paragraph.illustrationURL) != nil
    }

    private var imageURL: URL? {
        guard !isOfflineCandidate,
              let raw = paragraph.illustrationURL, let c = URLComponents(string: raw),
              ["http", "https"].contains(c.scheme?.lowercased() ?? ""),
              let host = c.host, !host.isEmpty, c.user == nil, c.password == nil else { return nil }
        return c.url
    }

    private var ratio: CGFloat {
        if let width = paragraph.illustrationWidth, let height = paragraph.illustrationHeight,
           width.isFinite, height.isFinite, width > 0, height > 0 {
            return CGFloat(max(0.2, min(5, width / height)))
        }
        if isOfflineCandidate,
           loadedOfflineURL == paragraph.illustrationURL,
           let size = decodedOfflineSize, size.width > 0, size.height > 0 {
            return CGFloat(max(0.2, min(5, size.width / size.height)))
        }
        return 0.75
    }

    @ViewBuilder
    private func errorPlaceholder(_ text: String, action: @escaping () -> Void) -> some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 8) {
                Image(systemName: "photo").accessibilityHidden(true)
                Text(text).font(.caption).multilineTextAlignment(.center)
                Button("Thử lại", action: action).buttonStyle(.bordered).controlSize(.small)
            }
            .padding(8)
            HStack(spacing: 8) {
                Image(systemName: "photo").accessibilityHidden(true)
                Text(text).font(.caption).lineLimit(1)
                Button("Thử lại", action: action).buttonStyle(.bordered).controlSize(.mini)
            }
            .padding(.horizontal, 8)
        }
        .foregroundStyle(.black)
    }

    var body: some View {
        ZStack {
            Color.white
            if isOfflineCandidate {
                if loadedOfflineURL == paragraph.illustrationURL, let img = offlineImage {
                    Image(uiImage: img).resizable().scaledToFit()
                        .accessibilityLabel(LocalEPUBAssetPolicy.alt(paragraph.illustrationAlt))
                } else if loadedOfflineURL == paragraph.illustrationURL, let errorText = offlineErrorMessage {
                    errorPlaceholder(errorText) {
                        offlineErrorMessage = nil
                        attempt = UUID()
                    }
                } else {
                    ProgressView().tint(.gray)
                }
            } else if let imageURL = imageURL {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit()
                            .accessibilityLabel(LocalEPUBAssetPolicy.alt(paragraph.illustrationAlt))
                    case .failure:
                        errorPlaceholder("Không tải được hình") { attempt = UUID() }
                    case .empty:
                        ProgressView().tint(.gray)
                    @unknown default:
                        EmptyView()
                    }
                }
                .id(imageURL.absoluteString + attempt.uuidString)
            } else {
                Text(LocalEPUBAssetPolicy.alt(paragraph.illustrationAlt))
                    .foregroundStyle(.black)
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
        .frame(maxWidth: 760)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityIdentifier("reader.image.\(paragraph.id)")
        .task(id: (paragraph.illustrationURL ?? "") + "\n" + attempt.uuidString) {
            offlineImage = nil
            offlineErrorMessage = nil
            guard isOfflineCandidate else {
                loadedOfflineURL = nil
                decodedOfflineSize = nil
                return
            }
            let rawURL = paragraph.illustrationURL
            loadedOfflineURL = rawURL
            let root = LocalOfflineBookStore.defaultRoot
            let worker = Task.detached(priority: .utility) { () throws -> UIImage in
                let cgImage = try LocalEPUBAssetPolicy.decodeOfflineCGImage(rawURL: rawURL, root: root)
                return UIImage(cgImage: cgImage)
            }
            do {
                let decoded = try await withTaskCancellationHandler {
                    try await worker.value
                } onCancel: {
                    worker.cancel()
                }
                try Task.checkCancellation()
                decodedOfflineSize = decoded.size
                offlineImage = decoded
            } catch is CancellationError {
            } catch let error as LocalEPUBAssetPolicy.OfflineDecodeError {
                guard !Task.isCancelled else { return }
                switch error {
                case .fileMissing:
                    offlineErrorMessage = "Ảnh ngoại tuyến không còn trên thiết bị"
                case .rejected, .invalidSize, .decodeFailed:
                    offlineErrorMessage = "Không đọc được hình ngoại tuyến"
                }
            } catch {
                guard !Task.isCancelled else { return }
                let ns = error as NSError
                if (ns.domain == NSCocoaErrorDomain && (ns.code == NSFileNoSuchFileError || ns.code == NSFileReadNoSuchFileError))
                    || (ns.domain == NSPOSIXErrorDomain && ns.code == Int(ENOENT)) {
                    offlineErrorMessage = "Ảnh ngoại tuyến không còn trên thiết bị"
                } else {
                    offlineErrorMessage = "Không đọc được hình ngoại tuyến"
                }
            }
        }
        .onDisappear {
            offlineImage = nil
        }
    }
}
