import SwiftUI
import PDFKit

struct PadmaTitle: Identifiable {
    let id, title, cover, url, pdf: String
    let sample: Bool
    static func trusted(_ raw: String) -> URL? {
        guard let url = URL(string: raw), url.scheme == "https",
              url.host == "padmafoundation.com", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else { return nil }
        return url
    }

    static func decodeCatalog(_ data: Data) -> [Self] {
        guard let entries = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return [] }
        var seen = Set<String>()
        return entries.compactMap { entry -> PadmaTitle? in
            guard let row = entry as? [String: Any] else { return nil }
            func text(_ key: String) -> String {
                (row[key] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let id = text("id"), title = text("title")
            guard !id.isEmpty, !title.isEmpty, seen.insert(id).inserted else { return nil }
            return PadmaTitle(id: id, title: title, cover: text("cover"), url: text("url"),
                              pdf: text("pdf"), sample: row["sample"] as? Bool ?? false)
        }
    }

    static func pageKey(account: String, book: String) -> String {
        let id = account.trimmingCharacters(in: .whitespacesAndNewlines)
        return "padma.page." + (id.isEmpty ? "guest" : id) + "." + book
    }

    static let catalog: [PadmaTitle] = {
        guard let url = Bundle.main.url(forResource: "PadmaCatalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return decodeCatalog(data)
    }()
}

@MainActor
final class PadmaSampleCache {
    static let shared = PadmaSampleCache()
    private let files = NSCache<NSURL, NSData>()
    init() {
        files.countLimit = 3
        files.totalCostLimit = 64 * 1024 * 1024
    }
    func insert(_ data: Data, url: URL) {
        guard data.count <= files.totalCostLimit, PadmaTitle.trusted(url.absoluteString) != nil else { return }
        files.setObject(data as NSData, forKey: url as NSURL, cost: data.count)
    }
    func document(_ url: URL) -> PDFDocument? {
        guard let data = files.object(forKey: url as NSURL) else { return nil }
        return PDFDocument(data: data as Data)
    }
    func clear() { files.removeAllObjects() }
}

struct PadmaShelf: View {
    let accountID: String
    @State private var selection: PadmaTitle?
    @State private var all = false
    @State private var shelfWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private var horizontalPadding: CGFloat {
        shelfWidth > 0 && shelfWidth < 360 ? 12 : 16
    }

    private var contentWidth: CGFloat {
        max(0, shelfWidth - horizontalPadding * 2)
    }

    private var gridSpacing: CGFloat {
        contentWidth > 0 && contentWidth < 340 ? 12 : 16
    }

    private var carouselSpacing: CGFloat {
        contentWidth > 0 && contentWidth < 340 ? 12 : 14
    }

    private var baseCardWidth: CGFloat {
        guard contentWidth > 0 else { return sizeClass == .regular ? 156 : 136 }
        if contentWidth < 330 { return 134 }
        if contentWidth < 430 { return 136 }
        if contentWidth < 600 { return 146 }
        if contentWidth < 730 { return 150 }
        return 162
    }

    private var typeScale: CGFloat {
        switch typeSize {
        case .xSmall, .small, .medium, .large: return 1.0
        case .xLarge: return 1.08
        case .xxLarge: return 1.16
        case .xxxLarge: return 1.26
        case .accessibility1: return 1.40
        case .accessibility2: return 1.55
        case .accessibility3: return 1.72
        case .accessibility4: return 1.90
        case .accessibility5: return 2.10
        @unknown default: return typeSize.isAccessibilitySize ? 1.72 : 1.0
        }
    }

    private var scaledCardWidth: CGFloat {
        (baseCardWidth * typeScale).rounded(.toNearestOrAwayFromZero)
    }

    private var carouselCardWidth: CGFloat {
        guard contentWidth > 0 else { return scaledCardWidth }
        let maxAllowed = max(min(contentWidth, 120), contentWidth - 24)
        return min(scaledCardWidth, maxAllowed)
    }

    private var gridMinColumnWidth: CGFloat {
        let desired = max(112, scaledCardWidth - 6)
        guard contentWidth > 0 else { return desired }
        return min(desired, contentWidth)
    }

    private var coverHeight: CGFloat {
        (baseCardWidth * min(typeScale, 1.22) * 1.28).rounded(.toNearestOrAwayFromZero)
    }

    private var titleLineLimit: Int? {
        if typeSize.isAccessibilitySize { return nil }
        if typeSize >= .xLarge { return all ? 6 : 5 }
        return all ? 5 : 4
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if PadmaTitle.catalog.isEmpty {
                    Text("Tủ sách Padma")
                        .font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("Tủ sách Padma")
                                .font(.title3.bold())
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 12)
                            Button(all ? "Thu gọn" : "Xem tất cả") { all.toggle() }
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Tủ sách Padma")
                                .font(.title3.bold())
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Button(all ? "Thu gọn" : "Xem tất cả") { all.toggle() }
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.horizontal, horizontalPadding)

            if PadmaTitle.catalog.isEmpty {
                Text("Chưa tải được danh mục Padma.")
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, horizontalPadding)
            } else if all {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: gridMinColumnWidth), spacing: gridSpacing, alignment: .top)],
                    alignment: .leading,
                    spacing: 20
                ) {
                    ForEach(PadmaTitle.catalog) { card($0) }
                }
                .padding(.horizontal, horizontalPadding)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: carouselSpacing) {
                        ForEach(PadmaTitle.catalog) {
                            card($0).frame(width: carouselCardWidth, alignment: .topLeading)
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear.onChange(of: proxy.size.width, initial: true) { _, width in
                    let rounded = width.rounded(.down)
                    if rounded > 0, abs(rounded - shelfWidth) >= 1 {
                        shelfWidth = rounded
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            PadmaSampleCache.shared.clear()
        }
        .onChange(of: accountID) { _, _ in selection = nil }
        .modifier(PadmaReaderPresentation(selection: $selection, accountID: accountID))
    }

    private func card(_ book: PadmaTitle) -> some View {
        Button { selection = book } label: {
            VStack(alignment: .leading, spacing: 7) {
                AsyncImage(url: PadmaTitle.trusted(book.cover)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                    } else {
                        Image(systemName: "book.closed")
                            .font(.largeTitle)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: coverHeight)
                .accessibilityHidden(true)

                Text(book.title)
                    .font(.caption.bold())
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)
                    .lineLimit(titleLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(book.pdf.isEmpty ? "Xem trên Padma" : "Đọc thử")
                    .font(.caption)
                    .foregroundStyle(.teal)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("padma-book-" + book.id)
    }
}

private struct PadmaReaderPresentation: ViewModifier {
    @Binding var selection: PadmaTitle?
    let accountID: String

    private func reader(_ book: PadmaTitle) -> some View {
        PadmaReading(book: book, accountID: accountID)
            .id(PadmaTitle.pageKey(account: accountID, book: book.id))
    }

    @ViewBuilder func body(content: Content) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            content.fullScreenCover(item: $selection) { reader($0) }
        } else {
            content.sheet(item: $selection) { reader($0) }
        }
    }
}

private struct PadmaReading: View {
    let book: PadmaTitle
    let accountID: String
    @Environment(\.dismiss) private var dismiss
    @State private var document: PDFDocument?
    @State private var failed = false
    @State private var attempt = 0
    var body: some View {
        NavigationStack {
            VStack {
                if let document {
                    PadmaPages(document: document, key: PadmaTitle.pageKey(account: accountID, book: book.id))
                } else if book.pdf.isEmpty || failed {
                    Text(book.title).font(.headline).multilineTextAlignment(.center)
                    Text(failed ? "Không tải được bản đọc thử." : "Mở trang sách để xem nội dung Padma cung cấp.")
                    if failed { Button("Thử lại") { failed = false; attempt += 1 } }
                } else { ProgressView("Đang tải bản đọc thử…") }
                if let link = PadmaTitle.trusted(book.url) { Link("Xem trên Padma", destination: link).padding(8) }
            }
            .navigationTitle("Padma Foundation").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Đóng") { dismiss() } }
            .task(id: attempt) {
                guard !book.pdf.isEmpty else { return }
                guard let url = PadmaTitle.trusted(book.pdf) else { failed = true; return }
                do {
                    try Task.checkCancellation()
                    if book.sample, let cached = PadmaSampleCache.shared.document(url), !cached.isLocked, cached.pageCount > 0 {
                        document = cached
                        return
                    }
                    var request = URLRequest(url: url)
                    request.timeoutInterval = 45
                    let (file, response) = try await URLSession.shared.download(for: request)
                    defer { try? FileManager.default.removeItem(at: file) }
                    try Task.checkCancellation()
                    guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                          PadmaTitle.trusted(http.url?.absoluteString ?? "") != nil,
                          let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                          size > 0, size <= 256 * 1024 * 1024,
                          let data = try? Data(contentsOf: file, options: .mappedIfSafe),
                          let doc = PDFDocument(data: data),
                          !doc.isLocked, doc.pageCount > 0 else { if !Task.isCancelled { failed = true }; return }
                    try Task.checkCancellation()
                    if book.sample { PadmaSampleCache.shared.insert(data, url: url) }
                    document = doc
                } catch { if !Task.isCancelled { failed = true } }
            }
        }
    }
}

private struct PadmaPages: UIViewRepresentable {
    let document: PDFDocument
    let key: String
    func makeUIView(context: Context) -> PDFView {
        let v = PadmaPDFView()
        v.accessibilityIdentifier = "padma-pdf"
        v.displayMode = .singlePage
        v.displayDirection = .horizontal
        v.usePageViewController(true)
        v.document = document
        v.autoScales = true
        let saved = UserDefaults.standard.integer(forKey: key)
        let index = (0..<document.pageCount).contains(saved) ? saved : 0
        v.resumeIndex = index
        v.setNeedsLayout()
        context.coordinator.token = NotificationCenter.default.addObserver(forName: .PDFViewPageChanged, object: v, queue: .main) { [weak v, key] _ in
            MainActor.assumeIsolated { v?.saveCurrentPage(key: key) }
        }
        context.coordinator.key = key
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {}
    static func dismantleUIView(_ v: PDFView, coordinator: Observer) {
        if let token = coordinator.token {
            NotificationCenter.default.removeObserver(token)
            coordinator.token = nil
        }
        (v as? PadmaPDFView)?.finish(key: coordinator.key)
    }
    func makeCoordinator() -> Observer { Observer() }
    final class Observer {
        var key = ""
        var token: NSObjectProtocol?
        deinit { if let token { NotificationCenter.default.removeObserver(token) } }
    }
}

struct PadmaPageGate {
    let target: Int
    private(set) var ready = false
    private(set) var closed = false

    init(target: Int) { self.target = target }

    mutating func accept(_ index: Int, count: Int) -> Bool {
        guard !closed, (0..<count).contains(index) else { return false }
        if index == target { ready = true }
        return ready
    }

    mutating func close() { closed = true }
}

private final class PadmaPDFView: PDFView {
    override var accessibilityValue: String? {
        get {
            guard gate.ready, !gate.closed, let doc = document, let page = currentPage else { return nil }
            let index = doc.index(for: page)
            guard (0..<doc.pageCount).contains(index) else { return nil }
            return "Trang \(index + 1) / \(doc.pageCount)"
        }
        set { super.accessibilityValue = newValue }
    }

    var resumeIndex: Int? {
        didSet { if let index = resumeIndex { gate = PadmaPageGate(target: index) } }
    }
    private var gate = PadmaPageGate(target: 0)

    func saveCurrentPage(key: String) {
        guard !key.isEmpty, resumeIndex == nil, let doc = document, let page = currentPage else { return }
        let index = doc.index(for: page)
        if gate.accept(index, count: doc.pageCount) { UserDefaults.standard.set(index, forKey: key) }
    }

    func finish(key: String) {
        saveCurrentPage(key: key)
        gate.close()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !gate.closed, bounds.width > 0, bounds.height > 0, let index = resumeIndex,
              let page = document?.page(at: index) else { return }
        resumeIndex = nil
        go(to: page)
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.gate.closed, !self.gate.ready, let doc = self.document else { return }
            if self.currentPage !== page { self.go(to: page) }
            if let current = self.currentPage {
                _ = self.gate.accept(doc.index(for: current), count: doc.pageCount)
            }
        }
    }
}
