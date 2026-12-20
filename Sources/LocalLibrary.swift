import SwiftUI
import Foundation

private struct DiskBook: Decodable, Identifiable, Equatable, Sendable {
    let id, title, author, language, error: String
    let size: Int64
}
private struct DiskPage: Decodable, Sendable { let total: Int; let items: [DiskBook] }
private struct DiskChapters: Decodable, Sendable { let chapters: [BookChapter] }
private struct DiskSpine: Decodable, Sendable {
    struct Entry: Decodable, Identifiable, Equatable, Sendable {
        let index: Int
        let title: String
        var id: Int { index }
    }
    let chapters: [Entry]
}
private struct DiskError: Decodable, Sendable { let error: String }

private struct PresentedReaderBook: Identifiable, Equatable, Sendable {
    let book: Book
    let accountID: String
    var id: String { "\(accountID)\n\(book.id)" }
}

private final class DiskSameOriginRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    static let session = URLSession(
        configuration: .ephemeral,
        delegate: DiskSameOriginRedirectGuard(),
        delegateQueue: nil
    )

    private static func normalizedPort(_ url: URL) -> Int? {
        if let port = url.port { return port }
        switch url.scheme?.lowercased() {
        case "http": return 80
        case "https": return 443
        default: return nil
        }
    }

    static func isSameOrigin(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b,
              let sa = a.scheme?.lowercased(), sa == b.scheme?.lowercased(),
              let ha = a.host?.lowercased(), ha == b.host?.lowercased(),
              normalizedPort(a) == normalizedPort(b) else { return false }
        return true
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(Self.isSameOrigin(task.originalRequest?.url, request.url) ? request : nil)
    }
}

private enum DiskAPI {
    static func normalizedAddress(_ address: String) -> String {
        address.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    static func url(_ address: String, path: String, query: [URLQueryItem] = []) throws -> URL {
        guard var c = URLComponents(string: normalizedAddress(address)),
              ["http", "https"].contains(c.scheme?.lowercased() ?? ""),
              let host = c.host, !host.isEmpty, c.user == nil, c.password == nil else {
            throw NSError(domain: "LocalLibrary", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Nhập địa chỉ máy chứa sách, ví dụ http://192.168.1.10:8769"])
        }
        c.path = path
        c.queryItems = query.isEmpty ? nil : query
        c.fragment = nil
        guard let u = c.url else { throw URLError(.badURL) }
        return u
    }

    static func bookPath(_ id: String, suffix: String) throws -> String {
        guard LocalEPUBAssetPolicy.isID(id) else { throw URLError(.cannotParseResponse) }
        return "/books/\(id)/\(suffix)"
    }

    static func load<T: Decodable & Sendable>(_ address: String, path: String,
                                              query: [URLQueryItem] = []) async throws -> T {
        let u = try url(address, path: path, query: query)
        var request = URLRequest(url: u)
        request.timeoutInterval = path == "/books" ? 15 : 120
        let (data, response) = try await DiskSameOriginRedirectGuard.session.data(for: request)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let raw = (try? JSONDecoder().decode(DiskError.self, from: data))?
                .error.trimmingCharacters(in: .whitespacesAndNewlines)
            let message = (raw?.isEmpty == false ? raw : nil) ?? "Không đọc được kho sách."
            throw NSError(domain: "LocalLibrary", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

struct LocalLibraryView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("localLibrary.server") private var address = "http://127.0.0.1:8769"
    @State private var query = ""
    @State private var items: [DiskBook] = []
    @State private var total = 0
    @State private var loading = false
    @State private var message: String?
    @State private var generation = UUID()
    @State private var offlineGeneration = UUID()
    @State private var loadedAddress = ""
    @State private var loadedQuery = ""
    @State private var hasAttemptedInitialLoad = false
    @State private var nextOffset = 0
    @State private var catalogTask: Task<Void, Never>?
    @State private var offlineTask: Task<Void, Never>?
    @State private var offlineBooks: [Book] = []
    @State private var offlineReading: PresentedReaderBook?

    private var effectiveOfflineAddress: String {
        let connected = DiskAPI.normalizedAddress(loadedAddress)
        return connected.isEmpty ? DiskAPI.normalizedAddress(address) : connected
    }

    var body: some View {
        List {
            Section("Máy chứa sách") {
                TextField("Địa chỉ máy chủ", text: $address)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(.URL)
                Text("Dùng địa chỉ IP của máy Windows khi thử trên iPhone hoặc iPad cùng mạng.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Kết nối") {
                    startRefresh()
                    scheduleOfflineReload()
                }
            }
            if !offlineBooks.isEmpty {
                Section("Sách đã tải trên thiết bị") {
                    ForEach(offlineBooks) { book in
                        Button {
                            offlineReading = PresentedReaderBook(book: book, accountID: appState.activeAccountID)
                        } label: {
                            Label(book.title, systemImage: "book.closed")
                        }
                        .swipeActions {
                            Button("Xóa bản tải", role: .destructive) {
                                let account = appState.activeAccountID
                                let source = effectiveOfflineAddress
                                Task {
                                    do {
                                        try await LocalOfflineBookStore.shared.remove(id: book.id, address: source, account: account)
                                        if appState.activeAccountID == account && effectiveOfflineAddress == source {
                                            if offlineReading?.book.id == book.id { offlineReading = nil }
                                            await reloadOffline(source: source, account: account)
                                        }
                                    } catch {
                                        if !DiskAPI.isCancellation(error),
                                           appState.activeAccountID == account,
                                           effectiveOfflineAddress == source {
                                            message = error.localizedDescription
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Section("\(total) sách EPUB") {
                ForEach(items) { book in
                    NavigationLink {
                        LocalDiskBookView(
                            item: book,
                            address: effectiveOfflineAddress,
                            onOfflineChanged: { scheduleOfflineReload() }
                        )
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            AsyncImage(url: try? DiskAPI.url(effectiveOfflineAddress, path: DiskAPI.bookPath(book.id, suffix: "cover"))) { image in
                                image.resizable().scaledToFit()
                            } placeholder: { Image(systemName: "book.closed").foregroundStyle(.teal) }
                                .frame(width: 48, height: 68).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(book.title).font(.headline).lineLimit(3)
                                Text(book.author).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                if !book.error.isEmpty {
                                    Text("Cần kiểm tra tệp EPUB").font(.caption).foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
                if nextOffset < total {
                    Button("Tải thêm") {
                        guard !loading else { return }
                        catalogTask?.cancel()
                        catalogTask = Task { await more() }
                    }.disabled(loading)
                }
                if loading { ProgressView("Đang đọc danh mục…") }
                if let message = message { Text(message).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Kho sách trên máy")
        .searchable(text: $query, prompt: "Tên sách hoặc tác giả")
        .task(id: query) {
            let interrupted = items.isEmpty && message == nil && !loading
            if !hasAttemptedInitialLoad || loadedQuery != query || interrupted {
                hasAttemptedInitialLoad = true
                beginCatalogRefresh()
                await catalogTask?.value
            }
        }
        .onAppear {
            scheduleOfflineReload()
        }
        .onDisappear {
            catalogTask?.cancel()
            offlineTask?.cancel()
        }
        .fullScreenCover(item: $offlineReading) { presented in
            ReaderView(book: presented.book, accountID: presented.accountID)
        }
        .onChange(of: appState.activeAccountID) { _, newAccount in
            offlineReading = nil
            offlineBooks = []
            offlineTask?.cancel()
            let source = effectiveOfflineAddress
            offlineTask = Task { await reloadOffline(source: source, account: newAccount) }
        }
    }

    @MainActor private func beginCatalogRefresh() {
        catalogTask?.cancel()
        generation = UUID()
        loading = true
        catalogTask = Task { await refresh() }
    }

    @MainActor private func startRefresh() {
        hasAttemptedInitialLoad = true
        loadedAddress = DiskAPI.normalizedAddress(address)
        beginCatalogRefresh()
    }

    @MainActor private func scheduleOfflineReload() {
        offlineTask?.cancel()
        let source = effectiveOfflineAddress
        let account = appState.activeAccountID
        offlineTask = Task { await reloadOffline(source: source, account: account) }
    }

    @MainActor private func reloadOffline(source: String, account: String) async {
        let token = UUID()
        offlineGeneration = token
        do {
            let books = try await LocalOfflineBookStore.shared.books(address: source, account: account)
            guard !Task.isCancelled, offlineGeneration == token,
                  effectiveOfflineAddress == source, appState.activeAccountID == account else { return }
            offlineBooks = books
        } catch {
            guard !Task.isCancelled, !DiskAPI.isCancellation(error), offlineGeneration == token,
                  effectiveOfflineAddress == source, appState.activeAccountID == account else { return }
            offlineBooks = []
        }
    }

    @MainActor private func refresh() async {
        let token = UUID()
        generation = token
        loading = true
        message = nil
        if loadedAddress.isEmpty {
            loadedAddress = DiskAPI.normalizedAddress(address)
        }
        loadedQuery = query
        items = []
        total = 0
        nextOffset = 0
        await page(offset: 0, token: token)
    }

    @MainActor private func more() async {
        guard !loading else { return }
        let token = UUID()
        generation = token
        loading = true
        message = nil
        await page(offset: nextOffset, token: token)
    }

    @MainActor private func page(offset: Int, token: UUID) async {
        defer { if generation == token { loading = false } }
        do {
            let page: DiskPage = try await DiskAPI.load(loadedAddress, path: "/books", query: [
                URLQueryItem(name: "q", value: loadedQuery), URLQueryItem(name: "limit", value: "40"),
                URLQueryItem(name: "offset", value: String(offset))])
            guard generation == token, !Task.isCancelled else { return }
            var seen = Set(items.map(\.id))
            var uniqueNew: [DiskBook] = []
            for item in page.items where seen.insert(item.id).inserted {
                uniqueNew.append(item)
            }
            items.append(contentsOf: uniqueNew)
            let safeTotal = max(page.total, items.count)
            total = safeTotal
            nextOffset = page.items.isEmpty ? safeTotal : min(safeTotal, offset + page.items.count)
            if total == 0 && items.isEmpty { message = "Không tìm thấy sách phù hợp." }
        } catch {
            if generation == token, !Task.isCancelled, !DiskAPI.isCancellation(error) {
                message = error.localizedDescription
            }
        }
    }
}

private struct LocalDiskBookView: View {
    @EnvironmentObject private var appState: AppState
    let item: DiskBook
    let address: String
    var onOfflineChanged: @MainActor () -> Void = {}
    @State private var chapters: [DiskSpine.Entry] = []
    @State private var reading: PresentedReaderBook?
    @State private var loading = false
    @State private var message: String?
    @State private var readingGeneration = UUID()
    @State private var readingTask: Task<Void, Never>?

    var body: some View {
        List {
            Section {
                Text(item.title).font(.title2)
                Text(item.author).foregroundStyle(.secondary)
                Button("Đọc sách") { startOpen(nil, download: false) }.disabled(loading)
                Button("Tải cuốn này để đọc ngoại tuyến") {
                    startOpen(nil, download: true)
                }.disabled(loading)
                if loading { ProgressView("Đang mở nội dung EPUB…") }
                if let message = message { Text(message).foregroundStyle(.secondary) }
            }
            Section("Mở từng phần") {
                ForEach(chapters) { entry in
                    Button("\(entry.index + 1). \(entry.title)") { startOpen(entry.index, download: false) }
                        .disabled(loading)
                }
            }
        }
        .navigationTitle("Chi tiết sách")
        .task(id: "\(address)\n\(item.id)") {
            readingTask?.cancel()
            chapters = []
            message = nil
            do {
                let spine: DiskSpine = try await DiskAPI.load(address, path: DiskAPI.bookPath(item.id, suffix: "spine"))
                guard !Task.isCancelled else { return }
                var seen = Set<Int>()
                chapters = spine.chapters.filter { seen.insert($0.index).inserted }
            } catch {
                if !Task.isCancelled, !DiskAPI.isCancellation(error) {
                    message = error.localizedDescription
                }
            }
        }
        .fullScreenCover(item: $reading) { presented in
            ReaderView(book: presented.book, accountID: presented.accountID)
        }
        .onDisappear { readingTask?.cancel() }
        .onChange(of: appState.activeAccountID) { _, _ in
            readingTask?.cancel()
            readingGeneration = UUID()
            loading = false
            reading = nil
            message = nil
        }
    }

    @MainActor private func startOpen(_ chapter: Int?, download: Bool) {
        readingTask?.cancel()
        readingTask = Task { await open(chapter, download: download) }
    }

    @MainActor private func open(_ chapter: Int?, download: Bool = false) async {
        let account = appState.activeAccountID
        let token = UUID()
        readingGeneration = token
        loading = true
        message = nil
        defer { if readingGeneration == token { loading = false } }
        do {
            let response: DiskChapters = try await DiskAPI.load(address, path: DiskAPI.bookPath(item.id, suffix: "reader"),
                query: chapter.map { [URLQueryItem(name: "chapter", value: String($0))] } ?? [])
            try Task.checkCancellation()
            guard readingGeneration == token, appState.activeAccountID == account else { return }
            guard !response.chapters.isEmpty else {
                message = "Phần này không có nội dung chữ để đọc."
                return
            }
            let id = "disk-\(item.id)" + (chapter.map { "-part-\($0)" } ?? "")
            let resolved = LocalEPUBAssetPolicy.chapters(response.chapters, address: address, bookID: item.id)
            let content: [BookChapter]
            if chapter != nil {
                content = resolved.enumerated().map { offset, ch in
                    BookChapter(id: ch.id, index: offset, title: ch.title, subtitle: ch.subtitle,
                                isSampleFree: ch.isSampleFree, estimatedMinutes: ch.estimatedMinutes,
                                paragraphs: ch.paragraphs)
                }
            } else {
                content = resolved
            }
            let book = Book(id: id, title: item.title, subtitle: "Kho sách trên máy", author: item.author,
                           narrator: nil, publisher: "Kho cục bộ", publishedYear: 0, format: .epub,
                           category: .heritage, accessTier: .free, retailPriceVND: 0, rating: 0, reviewCount: 0,
                           synopsis: "", tags: [item.language],
                           cover: CoverArtworkSpec(primaryHex: "#125D56", secondaryHex: "#193C38",
                              accentHex: "#E7C886", symbolName: "book.closed", ornamentPattern: "", editionTag: "EPUB"),
                           previewChapterCount: content.count, chapters: content,
                           toc: [], pdfPages: [], comicChapters: [], audioChapters: [], availableVoices: [],
                           fileSizeBytes: item.size, contentVersion: 1, branchIDs: [])
            try Task.checkCancellation()
            guard readingGeneration == token, appState.activeAccountID == account else { return }
            if download {
                try await LocalOfflineBookStore.shared.download(book, address: address, account: account)
                guard !Task.isCancelled, readingGeneration == token, appState.activeAccountID == account else { return }
                onOfflineChanged()
                message = "Đã tải xong sách và ảnh để đọc ngoại tuyến."
            } else {
                reading = PresentedReaderBook(book: book, accountID: account)
            }
        } catch {
            guard !Task.isCancelled, !DiskAPI.isCancellation(error),
                  readingGeneration == token, appState.activeAccountID == account else { return }
            if !download && chapter == nil {
                let cached = (try? await LocalOfflineBookStore.shared.books(address: address, account: account))?
                    .first(where: { $0.id == "disk-\(item.id)" })
                guard !Task.isCancelled, readingGeneration == token, appState.activeAccountID == account else { return }
                if let cached = cached {
                    reading = PresentedReaderBook(book: cached, accountID: account)
                    return
                }
            }
            message = error.localizedDescription
        }
    }
}
