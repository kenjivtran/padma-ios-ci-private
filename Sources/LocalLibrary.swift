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

private struct DiskServerError: Equatable, Sendable {
    let title: String
    let message: String
    let isAddressInvalid: Bool
}

private final class DiskSameOriginRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    static let session = URLSession(
        configuration: .ephemeral,
        delegate: DiskSameOriginRedirectGuard(),
        delegateQueue: nil
    )

    private static func normalizedPort(_ url: URL) -> Int? {
        if let port = url.port {
            guard (1...65535).contains(port) else { return nil }
            return port
        }
        switch url.scheme?.lowercased() {
        case "http": return 80
        case "https": return 443
        default: return nil
        }
    }

    static func isSameOrigin(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b,
              let sa = a.scheme?.lowercased(), ["http", "https"].contains(sa), sa == b.scheme?.lowercased(),
              let ha = a.host?.lowercased(), !ha.isEmpty, ha == b.host?.lowercased(),
              let pa = normalizedPort(a), pa == normalizedPort(b) else { return false }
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
    private static let invalidAddressMessage = "Nhập địa chỉ máy chứa sách hợp lệ, ví dụ http://192.168.1.10:8769"

    private static func validatedComponents(_ address: String) -> URLComponents? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains(where: \.isWhitespace),
              let c = URLComponents(string: trimmed),
              let rawScheme = c.scheme?.lowercased(), ["http", "https"].contains(rawScheme),
              let host = c.host, !host.isEmpty,
              let encodedHost = c.encodedHost?.lowercased(), !encodedHost.isEmpty,
              c.user == nil, c.password == nil,
              c.query == nil, c.fragment == nil else {
            return nil
        }
        var normalizedPort = c.port
        if let port = normalizedPort {
            guard (1...65535).contains(port) else { return nil }
            if (rawScheme == "http" && port == 80) || (rawScheme == "https" && port == 443) {
                normalizedPort = nil
            }
        }
        let segments = c.percentEncodedPath.split(separator: "/", omittingEmptySubsequences: true)
        for segment in segments {
            guard let decoded = segment.removingPercentEncoding,
                  decoded != ".", decoded != "..",
                  !decoded.contains("/"), !decoded.contains("\\"), !decoded.contains("\0") else {
                return nil
            }
        }
        var out = URLComponents()
        out.scheme = rawScheme
        out.encodedHost = encodedHost
        out.port = normalizedPort
        out.percentEncodedPath = segments.isEmpty ? "" : "/" + segments.joined(separator: "/")
        return out
    }

    static func normalizedAddress(_ address: String) -> String {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let canonical = validatedComponents(trimmed)?.string else { return trimmed }
        return canonical
    }

    static func isValidAddress(_ address: String) -> Bool {
        validatedComponents(address) != nil
    }

    static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    static func url(_ address: String, path: String, query: [URLQueryItem] = []) throws -> URL {
        guard var c = validatedComponents(address) else {
            throw NSError(domain: "LocalLibrary", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: invalidAddressMessage])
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

    static func friendlyError(_ error: Error, address: String) -> DiskServerError {
        let displayAddress = normalizedAddress(address)
        let targetText = displayAddress.isEmpty ? "máy chủ sách cục bộ" : displayAddress
        let nsError = error as NSError
        if nsError.domain == "LocalLibrary" {
            if nsError.code == 1 {
                return DiskServerError(
                    title: "Địa chỉ máy chủ chưa hợp lệ",
                    message: nsError.localizedDescription,
                    isAddressInvalid: true
                )
            }
            return DiskServerError(
                title: "Không đọc được kho sách",
                message: nsError.localizedDescription,
                isAddressInvalid: false
            )
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
                return DiskServerError(
                    title: "Không kết nối được máy chủ sách",
                    message: "Chưa tìm thấy máy chủ tại \(targetText). Hãy bật kho sách cục bộ trên máy tính cùng mạng Wi-Fi rồi thử lại.",
                    isAddressInvalid: false
                )
            case .timedOut:
                return DiskServerError(
                    title: "Kết nối quá thời gian",
                    message: "Máy chủ tại \(targetText) chưa phản hồi kịp thời. Kiểm tra lại mạng Wi-Fi hoặc tường lửa rồi thử lại.",
                    isAddressInvalid: false
                )
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return DiskServerError(
                    title: "Thiết bị đang ngoại tuyến",
                    message: "Chưa có kết nối mạng cục bộ để tải danh mục mới. Các sách đã tải về máy vẫn mở đọc bình thường.",
                    isAddressInvalid: false
                )
            case .badURL, .unsupportedURL:
                return DiskServerError(
                    title: "Địa chỉ máy chủ chưa hợp lệ",
                    message: invalidAddressMessage,
                    isAddressInvalid: true
                )
            case .appTransportSecurityRequiresSecureConnection:
                return DiskServerError(
                    title: "Kết nối bị chặn bảo mật",
                    message: "Hãy kiểm tra lại giao thức và địa chỉ máy chủ sách cục bộ.",
                    isAddressInvalid: false
                )
            default:
                return DiskServerError(
                    title: "Không kết nối được máy chủ sách",
                    message: "Không thể truy cập \(targetText). Vui lòng kiểm tra máy chủ và thử lại.",
                    isAddressInvalid: false
                )
            }
        }
        if error is DecodingError {
            return DiskServerError(
                title: "Dữ liệu máy chủ không hợp lệ",
                message: "Phản hồi từ máy chủ không đúng định dạng kho sách EPUB.",
                isAddressInvalid: false
            )
        }
        return DiskServerError(
            title: "Không đọc được kho sách",
            message: error.localizedDescription,
            isAddressInvalid: false
        )
    }

    static func formattedSize(_ bytes: Int64) -> String? {
        guard bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private extension View {
    @ViewBuilder
    func optionalAccessibilityIdentifier(_ id: String?) -> some View {
        if let id, !id.isEmpty {
            self.accessibilityIdentifier(id)
        } else {
            self
        }
    }
}

private enum LocalPillTone {
    case primary
    case secondary
    case destructive
}

private struct LocalActionPillButton: View {
    let title: String
    let systemImage: String
    let tone: LocalPillTone
    var isBusy: Bool = false
    var isDisabled: Bool = false
    var expandsWidth: Bool = false
    var accessibilityID: String? = nil
    let action: () -> Void

    private var foregroundColor: Color {
        switch tone {
        case .primary: return .white
        case .secondary: return WakaTheme.teal
        case .destructive: return WakaTheme.coral
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .primary: return WakaTheme.teal
        case .secondary: return WakaTheme.teal.opacity(0.14)
        case .destructive: return WakaTheme.coral.opacity(0.14)
        }
    }

    private var borderColor: Color {
        switch tone {
        case .primary: return .clear
        case .secondary: return WakaTheme.teal.opacity(0.32)
        case .destructive: return WakaTheme.coral.opacity(0.32)
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isBusy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(foregroundColor)
                } else {
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(expandsWidth ? 2 : 1)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: !expandsWidth, vertical: true)
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: expandsWidth ? .infinity : nil)
            .background(backgroundColor, in: Capsule())
            .overlay(Capsule().strokeBorder(borderColor, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isBusy)
        .opacity((isDisabled || isBusy) ? 0.55 : 1)
        .optionalAccessibilityIdentifier(accessibilityID)
    }
}

private struct LocalAdaptivePillButton: View {
    let title: String
    let systemImage: String
    let tone: LocalPillTone
    var isBusy: Bool = false
    var isDisabled: Bool = false
    var accessibilityID: String? = nil
    let action: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            LocalActionPillButton(
                title: title,
                systemImage: systemImage,
                tone: tone,
                isBusy: isBusy,
                isDisabled: isDisabled,
                expandsWidth: false,
                accessibilityID: accessibilityID,
                action: action
            )
            LocalActionPillButton(
                title: title,
                systemImage: systemImage,
                tone: tone,
                isBusy: isBusy,
                isDisabled: isDisabled,
                expandsWidth: true,
                accessibilityID: accessibilityID,
                action: action
            )
        }
    }
}

private struct LocalResponsivePillGroup<Primary: View, Secondary: View>: View {
    @ViewBuilder let primary: (_ expands: Bool) -> Primary
    @ViewBuilder let secondary: (_ expands: Bool) -> Secondary

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                primary(false)
                secondary(false)
            }
            VStack(alignment: .leading, spacing: 8) {
                primary(true)
                secondary(true)
            }
        }
    }
}

private struct LocalBookCoverView: View {
    let url: URL?
    var width: CGFloat = 48
    var height: CGFloat = 68

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(WakaTheme.teal.opacity(0.12))
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    case .empty, .failure:
                        placeholderIcon
                    @unknown default:
                        placeholderIcon
                    }
                }
            } else {
                placeholderIcon
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(WakaTheme.teal.opacity(0.22), lineWidth: 1)
        )
        .accessibilityHidden(true)
    }

    private var placeholderIcon: some View {
        Image(systemName: "book.closed.fill")
            .font(.title3)
            .foregroundStyle(WakaTheme.teal)
    }
}

private struct LocalStatusCardView: View {
    let systemImage: String
    let iconTint: Color
    let title: String
    let message: String
    var note: String? = nil
    var actionTitle: String? = nil
    var actionIcon: String = "arrow.clockwise"
    var actionDisabled: Bool = false
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(iconTint.opacity(0.14))
                    .frame(width: 52, height: 52)
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(iconTint)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(WakaTheme.primaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if let note, !note.isEmpty {
                    Text(note)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(WakaTheme.teal)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }

            if let actionTitle, let action {
                LocalAdaptivePillButton(
                    title: actionTitle,
                    systemImage: actionIcon,
                    tone: .secondary,
                    isDisabled: actionDisabled,
                    action: action
                )
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
    }
}

struct LocalLibraryView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("localLibrary.server") private var address = "http://127.0.0.1:8769"
    @State private var query = ""
    @State private var items: [DiskBook] = []
    @State private var total = 0
    @State private var loading = false
    @State private var serverError: DiskServerError?
    @State private var offlineStatusMessage: String?
    @State private var generation = UUID()
    @State private var offlineGeneration = UUID()
    @State private var loadedAddress = ""
    @State private var loadedQuery = ""
    @State private var hasAttemptedInitialLoad = false
    @State private var hasCompletedServerLoad = false
    @State private var nextOffset = 0
    @State private var catalogTask: Task<Void, Never>?
    @State private var offlineTask: Task<Void, Never>?
    @State private var removeTasks: [String: Task<Void, Never>] = [:]
    @State private var removeTokens: [String: UUID] = [:]
    @State private var removingBookIDs: Set<String> = []
    @State private var offlineBooks: [Book] = []
    @State private var offlineReading: PresentedReaderBook?

    private var effectiveOfflineAddress: String {
        let connected = DiskAPI.normalizedAddress(loadedAddress)
        return connected.isEmpty ? DiskAPI.normalizedAddress(address) : connected
    }

    private var offlineBookIDs: Set<String> {
        Set(offlineBooks.map(\.id))
    }

    private var connectionBadge: (label: String, tint: Color, icon: String) {
        if loading {
            return ("Đang kết nối…", WakaTheme.teal, "arrow.triangle.2.circlepath")
        }
        if serverError != nil {
            return ("Chưa kết nối", WakaTheme.vipGold, "wifi.slash")
        }
        if hasCompletedServerLoad {
            return ("Đã kết nối", WakaTheme.teal, "checkmark.circle.fill")
        }
        return ("Sẵn sàng", WakaTheme.secondaryText, "externaldrive")
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 8) {
                            Text("Địa chỉ máy chủ")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(WakaTheme.primaryText)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: true)
                            Spacer(minLength: 6)
                            connectionStatusPill
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Địa chỉ máy chủ")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(WakaTheme.primaryText)
                                .fixedSize(horizontal: false, vertical: true)
                            connectionStatusPill
                        }
                    }

                    TextField("http://192.168.1.10:8769", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .onSubmit { connectToServer() }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                        )
                        .accessibilityLabel("Địa chỉ máy chủ")

                    Text("Dùng địa chỉ IP của máy tính khi thử trên iPhone hoặc iPad cùng mạng Wi-Fi.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    LocalAdaptivePillButton(
                        title: "Kết nối",
                        systemImage: "arrow.triangle.2.circlepath",
                        tone: .primary,
                        isBusy: loading,
                        accessibilityID: "localLibrary.connectButton"
                    ) {
                        connectToServer()
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("Máy chứa sách")
            }

            if !offlineBooks.isEmpty {
                Section {
                    ForEach(offlineBooks) { book in
                        offlineBookRow(book)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Xóa bản tải", role: .destructive) {
                                    startRemoveOfflineBook(book)
                                }
                                .disabled(removingBookIDs.contains(book.id))
                            }
                    }
                    if let offlineStatusMessage {
                        Label(offlineStatusMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.coral)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } header: {
                    Text("Sách đã tải trên thiết bị (\(offlineBooks.count))")
                }
            }

            Section {
                if loading && items.isEmpty {
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(WakaTheme.teal)
                        Text("Đang đọc danh mục sách…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(WakaTheme.secondaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else if items.isEmpty, let error = serverError {
                    LocalStatusCardView(
                        systemImage: error.isAddressInvalid ? "link.badge.plus" : "wifi.slash",
                        iconTint: error.isAddressInvalid ? WakaTheme.coral : WakaTheme.vipGold,
                        title: error.title,
                        message: error.message,
                        note: offlineBooks.isEmpty
                            ? "Khi máy chủ trực tuyến, bạn có thể tải sách để đọc ngoại tuyến ngay trên thiết bị."
                            : "Bạn vẫn có thể mở \(offlineBooks.count) sách đã tải ngoại tuyến ở mục phía trên.",
                        actionTitle: "Thử kết nối lại",
                        actionIcon: "arrow.clockwise",
                        actionDisabled: loading
                    ) {
                        connectToServer()
                    }
                } else if items.isEmpty && hasCompletedServerLoad {
                    LocalStatusCardView(
                        systemImage: loadedQuery.isEmpty ? "books.vertical" : "magnifyingglass",
                        iconTint: WakaTheme.teal,
                        title: loadedQuery.isEmpty ? "Kho sách cục bộ đang trống" : "Không tìm thấy sách phù hợp",
                        message: loadedQuery.isEmpty
                            ? "Chưa có tệp EPUB nào trên máy chủ \(effectiveOfflineAddress). Hãy thêm sách rồi nhấn Kết nối để làm mới."
                            : "Không có đầu sách nào khớp với từ khóa “\(loadedQuery)”.",
                        actionTitle: loadedQuery.isEmpty ? "Làm mới danh mục" : "Xóa từ khóa",
                        actionIcon: loadedQuery.isEmpty ? "arrow.clockwise" : "xmark.circle"
                    ) {
                        if loadedQuery.isEmpty {
                            connectToServer()
                        } else {
                            query = ""
                        }
                    }
                } else {
                    ForEach(items) { book in
                        catalogBookRow(book)
                    }
                    if nextOffset < total {
                        HStack {
                            Spacer()
                            LocalAdaptivePillButton(
                                title: "Tải thêm",
                                systemImage: "arrow.down.circle",
                                tone: .secondary,
                                isBusy: loading
                            ) {
                                startLoadMore()
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    if let error = serverError {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(error.message, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                            LocalAdaptivePillButton(
                                title: "Thử lại",
                                systemImage: "arrow.clockwise",
                                tone: .secondary,
                                isDisabled: loading
                            ) {
                                startLoadMore()
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            } header: {
                Text(hasCompletedServerLoad && serverError == nil ? "\(total) sách EPUB" : "Danh mục máy chủ cục bộ")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Kho sách trên máy")
        .searchable(text: $query, prompt: "Tên sách hoặc tác giả")
        .task(id: query) {
            let interrupted = items.isEmpty && serverError == nil && !loading && !hasCompletedServerLoad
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
            cancelAllTasks()
        }
        .fullScreenCover(item: $offlineReading) { presented in
            ReaderView(book: presented.book, accountID: presented.accountID)
        }
        .onChange(of: appState.activeAccountID) { _, newAccount in
            offlineReading = nil
            offlineBooks = []
            offlineStatusMessage = nil
            cancelOfflineAndRemoveTasks()
            let source = effectiveOfflineAddress
            offlineTask = Task { await reloadOffline(source: source, account: newAccount) }
        }
    }

    private var connectionStatusPill: some View {
        Label(connectionBadge.label, systemImage: connectionBadge.icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(connectionBadge.tint)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(connectionBadge.tint.opacity(0.14), in: Capsule())
    }

    @ViewBuilder
    private func offlineBookRow(_ book: Book) -> some View {
        let isRemoving = removingBookIDs.contains(book.id)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                LocalBookCoverView(url: nil, width: 42, height: 58)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundStyle(WakaTheme.primaryText)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    let meta = offlineMetadata(for: book)
                    if !meta.isEmpty {
                        Text(meta)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            LocalResponsivePillGroup { expands in
                LocalActionPillButton(
                    title: "Mở ngoại tuyến",
                    systemImage: "book.fill",
                    tone: .primary,
                    isDisabled: isRemoving,
                    expandsWidth: expands,
                    accessibilityID: "localLibrary.openOffline.\(book.id)"
                ) {
                    offlineReading = PresentedReaderBook(book: book, accountID: appState.activeAccountID)
                }
            } secondary: { expands in
                LocalActionPillButton(
                    title: "Xóa bản tải",
                    systemImage: "trash",
                    tone: .destructive,
                    isBusy: isRemoving,
                    expandsWidth: expands,
                    accessibilityID: "localLibrary.deleteOffline.\(book.id)"
                ) {
                    startRemoveOfflineBook(book)
                }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func catalogBookRow(_ book: DiskBook) -> some View {
        let coverURL = try? DiskAPI.url(effectiveOfflineAddress, path: DiskAPI.bookPath(book.id, suffix: "cover"))
        let isDownloaded = offlineBookIDs.contains("disk-\(book.id)")
        NavigationLink {
            LocalDiskBookView(
                item: book,
                address: effectiveOfflineAddress,
                onOfflineChanged: { scheduleOfflineReload() }
            )
        } label: {
            HStack(alignment: .top, spacing: 12) {
                LocalBookCoverView(url: coverURL, width: 48, height: 68)
                VStack(alignment: .leading, spacing: 5) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundStyle(WakaTheme.primaryText)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    if !book.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(book.author)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if isDownloaded || DiskAPI.formattedSize(book.size) != nil {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                catalogMetaBadges(isDownloaded: isDownloaded, size: book.size)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                catalogMetaBadges(isDownloaded: isDownloaded, size: book.size)
                            }
                        }
                    }
                    if !book.error.isEmpty {
                        Label("Cần kiểm tra tệp EPUB", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(WakaTheme.vipGold)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private func catalogMetaBadges(isDownloaded: Bool, size: Int64) -> some View {
        if isDownloaded {
            Label("Đã tải", systemImage: "checkmark.circle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WakaTheme.teal)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(WakaTheme.teal.opacity(0.14), in: Capsule())
        }
        if let sizeText = DiskAPI.formattedSize(size) {
            Text(sizeText)
                .font(.caption2.weight(.medium))
                .foregroundStyle(WakaTheme.secondaryText)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
        }
    }

    private func offlineMetadata(for book: Book) -> String {
        var parts: [String] = []
        let author = book.author.trimmingCharacters(in: .whitespacesAndNewlines)
        if !author.isEmpty { parts.append(author) }
        if !book.chapters.isEmpty { parts.append("\(book.chapters.count) chương") }
        if let sizeText = DiskAPI.formattedSize(book.fileSizeBytes) { parts.append(sizeText) }
        return parts.joined(separator: " • ")
    }

    @MainActor private func connectToServer() {
        let previousSource = effectiveOfflineAddress
        let normalized = DiskAPI.normalizedAddress(address)
        if DiskAPI.isValidAddress(normalized) && address != normalized {
            address = normalized
        }
        offlineStatusMessage = nil
        if previousSource != normalized {
            cancelOfflineAndRemoveTasks()
        }
        startRefresh()
        scheduleOfflineReload()
    }

    @MainActor private func cancelOfflineAndRemoveTasks() {
        offlineTask?.cancel()
        offlineTask = nil
        offlineGeneration = UUID()
        for task in removeTasks.values {
            task.cancel()
        }
        removeTasks.removeAll()
        removeTokens.removeAll()
        removingBookIDs.removeAll()
    }

    @MainActor private func cancelAllTasks() {
        catalogTask?.cancel()
        catalogTask = nil
        generation = UUID()
        loading = false
        cancelOfflineAndRemoveTasks()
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

    @MainActor private func startLoadMore() {
        guard !loading else { return }
        catalogTask?.cancel()
        loading = true
        catalogTask = Task { await more() }
    }

    @MainActor private func scheduleOfflineReload() {
        offlineTask?.cancel()
        let source = effectiveOfflineAddress
        let account = appState.activeAccountID
        offlineTask = Task { await reloadOffline(source: source, account: account) }
    }

    @MainActor private func startRemoveOfflineBook(_ book: Book) {
        guard !removingBookIDs.contains(book.id) else { return }
        let account = appState.activeAccountID
        let source = effectiveOfflineAddress
        let bookID = book.id
        let token = UUID()
        removingBookIDs.insert(bookID)
        removeTokens[bookID] = token
        offlineStatusMessage = nil
        removeTasks[bookID]?.cancel()
        removeTasks[bookID] = Task {
            defer {
                if removeTokens[bookID] == token {
                    removeTokens[bookID] = nil
                    removingBookIDs.remove(bookID)
                    removeTasks[bookID] = nil
                }
            }
            do {
                try await LocalOfflineBookStore.shared.remove(id: bookID, address: source, account: account)
                guard !Task.isCancelled,
                      removeTokens[bookID] == token,
                      appState.activeAccountID == account,
                      effectiveOfflineAddress == source else { return }
                if offlineReading?.book.id == bookID { offlineReading = nil }
                await reloadOffline(source: source, account: account)
            } catch {
                guard !Task.isCancelled,
                      !DiskAPI.isCancellation(error),
                      removeTokens[bookID] == token,
                      appState.activeAccountID == account,
                      effectiveOfflineAddress == source else { return }
                offlineStatusMessage = error.localizedDescription
            }
        }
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
        serverError = nil
        hasCompletedServerLoad = false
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
        let token = UUID()
        generation = token
        loading = true
        serverError = nil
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
            hasCompletedServerLoad = true
            serverError = nil
        } catch {
            if generation == token, !Task.isCancelled, !DiskAPI.isCancellation(error) {
                serverError = DiskAPI.friendlyError(error, address: loadedAddress)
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
    @State private var spineLoading = false
    @State private var spineError: DiskServerError?
    @State private var reading: PresentedReaderBook?
    @State private var offlineBook: Book?
    @State private var loading = false
    @State private var activeDownload = false
    @State private var removingOffline = false
    @State private var feedbackMessage: String?
    @State private var feedbackIsError = false
    @State private var readingGeneration = UUID()
    @State private var offlineGeneration = UUID()
    @State private var spineGeneration = UUID()
    @State private var readingTask: Task<Void, Never>?
    @State private var offlineTask: Task<Void, Never>?
    @State private var spineTask: Task<Void, Never>?

    private var offlineBookID: String { "disk-\(item.id)" }

    private var isBusy: Bool { loading || removingOffline }

    private var coverURL: URL? {
        try? DiskAPI.url(address, path: DiskAPI.bookPath(item.id, suffix: "cover"))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 14) {
                        LocalBookCoverView(url: coverURL, width: 64, height: 92)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title)
                                .font(.title3.bold())
                                .foregroundStyle(WakaTheme.primaryText)
                                .fixedSize(horizontal: false, vertical: true)

                            if !item.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text(item.author)
                                    .font(.subheadline)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 6) {
                                    detailPrimaryMetaChips
                                    detailOfflineBadge
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        detailPrimaryMetaChips
                                    }
                                    detailOfflineBadge
                                }
                            }
                        }
                    }

                    LocalResponsivePillGroup { expands in
                        LocalActionPillButton(
                            title: "Đọc sách",
                            systemImage: "book.fill",
                            tone: .primary,
                            isBusy: loading && !activeDownload,
                            isDisabled: isBusy,
                            expandsWidth: expands,
                            accessibilityID: "localDiskBook.readButton"
                        ) {
                            startOpen(nil, download: false)
                        }
                    } secondary: { expands in
                        LocalActionPillButton(
                            title: "Tải ngoại tuyến",
                            systemImage: "arrow.down.circle.fill",
                            tone: .secondary,
                            isBusy: loading && activeDownload,
                            isDisabled: isBusy,
                            expandsWidth: expands,
                            accessibilityID: "localDiskBook.downloadOfflineButton"
                        ) {
                            startOpen(nil, download: true)
                        }
                    }

                    if let cached = offlineBook {
                        LocalResponsivePillGroup { expands in
                            LocalActionPillButton(
                                title: "Mở ngoại tuyến",
                                systemImage: "arrow.down.doc.fill",
                                tone: .secondary,
                                isDisabled: isBusy,
                                expandsWidth: expands,
                                accessibilityID: "localDiskBook.openOfflineButton"
                            ) {
                                reading = PresentedReaderBook(book: cached, accountID: appState.activeAccountID)
                            }
                        } secondary: { expands in
                            LocalActionPillButton(
                                title: "Xóa bản tải",
                                systemImage: "trash",
                                tone: .destructive,
                                isBusy: removingOffline,
                                isDisabled: loading,
                                expandsWidth: expands,
                                accessibilityID: "localDiskBook.deleteOfflineButton"
                            ) {
                                startRemoveOffline()
                            }
                        }
                    }

                    if loading {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(WakaTheme.teal)
                            Text(activeDownload ? "Đang tải sách và ảnh ngoại tuyến…" : "Đang mở nội dung EPUB…")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(WakaTheme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let feedbackMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: feedbackIsError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(feedbackIsError ? WakaTheme.coral : WakaTheme.teal)
                            Text(feedbackMessage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(WakaTheme.primaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            (feedbackIsError ? WakaTheme.coral : WakaTheme.teal).opacity(0.10),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Mở từng phần") {
                if spineLoading && chapters.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(WakaTheme.teal)
                        Text("Đang tải danh sách phần…")
                            .font(.subheadline)
                            .foregroundStyle(WakaTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 6)
                } else if chapters.isEmpty, let spineError {
                    LocalStatusCardView(
                        systemImage: "wifi.slash",
                        iconTint: WakaTheme.vipGold,
                        title: spineError.title,
                        message: spineError.message,
                        note: offlineBook != nil
                            ? "Sách này đã lưu trên máy. Bạn có thể nhấn Mở ngoại tuyến ở phía trên."
                            : nil,
                        actionTitle: "Thử tải lại mục lục",
                        actionIcon: "arrow.clockwise",
                        actionDisabled: spineLoading
                    ) {
                        reloadSpine()
                    }
                } else if chapters.isEmpty {
                    Text("Chưa có danh sách phần. Bạn có thể nhấn Đọc sách để mở toàn bộ nội dung EPUB.")
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                } else {
                    ForEach(chapters) { entry in
                        Button {
                            startOpen(entry.index, download: false)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(entry.index + 1)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                                    .frame(minWidth: 26, alignment: .center)
                                    .padding(.vertical, 2)
                                    .background(WakaTheme.teal.opacity(0.12), in: Capsule())
                                Text(entry.title)
                                    .font(.subheadline)
                                    .foregroundStyle(WakaTheme.primaryText)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 4)
                            }
                            .padding(.vertical, 2)
                        }
                        .disabled(isBusy)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Chi tiết sách")
        .task(id: "\(address)\n\(item.id)") {
            cancelActionTasks()
            chapters = []
            spineError = nil
            feedbackMessage = nil
            scheduleOfflineCheck(account: appState.activeAccountID)
            await loadSpine()
        }
        .fullScreenCover(item: $reading) { presented in
            ReaderView(book: presented.book, accountID: presented.accountID)
        }
        .onAppear {
            scheduleOfflineCheck(account: appState.activeAccountID)
        }
        .onDisappear {
            cancelAllTasks()
        }
        .onChange(of: appState.activeAccountID) { _, newAccount in
            cancelAllTasks()
            reading = nil
            offlineBook = nil
            feedbackMessage = nil
            scheduleOfflineCheck(account: newAccount)
        }
    }

    @ViewBuilder
    private var detailPrimaryMetaChips: some View {
        Text("EPUB")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(WakaTheme.tealDeep, in: Capsule())

        if let sizeText = DiskAPI.formattedSize(item.size) {
            Text(sizeText)
                .font(.caption2.weight(.medium))
                .foregroundStyle(WakaTheme.secondaryText)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
        }
    }

    @ViewBuilder
    private var detailOfflineBadge: some View {
        if offlineBook != nil {
            Label("Đã tải", systemImage: "checkmark.circle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WakaTheme.teal)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
        }
    }

    @MainActor private func cancelActionTasks() {
        readingTask?.cancel()
        readingTask = nil
        spineTask?.cancel()
        spineTask = nil
        readingGeneration = UUID()
        spineGeneration = UUID()
        loading = false
        activeDownload = false
        removingOffline = false
        spineLoading = false
    }

    @MainActor private func cancelAllTasks() {
        cancelActionTasks()
        offlineTask?.cancel()
        offlineTask = nil
        offlineGeneration = UUID()
    }

    @MainActor private func scheduleOfflineCheck(account: String) {
        offlineTask?.cancel()
        let token = UUID()
        offlineGeneration = token
        let source = address
        let targetID = offlineBookID
        offlineTask = Task {
            let found = (try? await LocalOfflineBookStore.shared.books(address: source, account: account))?
                .first(where: { $0.id == targetID })
            guard !Task.isCancelled, offlineGeneration == token,
                  appState.activeAccountID == account else { return }
            offlineBook = found
        }
    }

    @MainActor private func reloadSpine() {
        spineTask?.cancel()
        spineTask = Task { await loadSpine() }
    }

    @MainActor private func loadSpine() async {
        let token = UUID()
        spineGeneration = token
        spineLoading = true
        spineError = nil
        defer {
            if spineGeneration == token {
                spineLoading = false
            }
        }
        do {
            let spine: DiskSpine = try await DiskAPI.load(address, path: DiskAPI.bookPath(item.id, suffix: "spine"))
            guard !Task.isCancelled, spineGeneration == token else { return }
            var seen = Set<Int>()
            chapters = spine.chapters.filter { seen.insert($0.index).inserted }
        } catch {
            if !Task.isCancelled, !DiskAPI.isCancellation(error), spineGeneration == token {
                spineError = DiskAPI.friendlyError(error, address: address)
            }
        }
    }

    @MainActor private func startRemoveOffline() {
        guard !removingOffline, !loading else { return }
        readingTask?.cancel()
        let account = appState.activeAccountID
        let token = UUID()
        readingGeneration = token
        removingOffline = true
        feedbackMessage = nil
        feedbackIsError = false
        readingTask = Task {
            defer {
                if readingGeneration == token { removingOffline = false }
            }
            do {
                try await LocalOfflineBookStore.shared.remove(id: offlineBookID, address: address, account: account)
                guard !Task.isCancelled, readingGeneration == token, appState.activeAccountID == account else { return }
                offlineBook = nil
                if reading?.book.id == offlineBookID { reading = nil }
                onOfflineChanged()
                feedbackIsError = false
                feedbackMessage = "Đã xóa bản tải ngoại tuyến khỏi thiết bị."
            } catch {
                guard !Task.isCancelled, !DiskAPI.isCancellation(error),
                      readingGeneration == token, appState.activeAccountID == account else { return }
                feedbackIsError = true
                feedbackMessage = error.localizedDescription
            }
        }
    }

    @MainActor private func startOpen(_ chapter: Int?, download: Bool) {
        guard !removingOffline else { return }
        readingTask?.cancel()
        readingTask = Task { await open(chapter, download: download) }
    }

    @MainActor private func open(_ chapter: Int?, download: Bool = false) async {
        let account = appState.activeAccountID
        let token = UUID()
        readingGeneration = token
        loading = true
        activeDownload = download
        feedbackMessage = nil
        feedbackIsError = false
        defer {
            if readingGeneration == token {
                loading = false
                activeDownload = false
            }
        }
        do {
            let response: DiskChapters = try await DiskAPI.load(address, path: DiskAPI.bookPath(item.id, suffix: "reader"),
                query: chapter.map { [URLQueryItem(name: "chapter", value: String($0))] } ?? [])
            try Task.checkCancellation()
            guard readingGeneration == token, appState.activeAccountID == account else { return }
            guard !response.chapters.isEmpty else {
                feedbackIsError = true
                feedbackMessage = "Phần này không có nội dung chữ để đọc."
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
                let stored = (try? await LocalOfflineBookStore.shared.books(address: address, account: account))?
                    .first(where: { $0.id == offlineBookID })
                guard !Task.isCancelled, readingGeneration == token, appState.activeAccountID == account else { return }
                offlineBook = stored ?? book
                onOfflineChanged()
                feedbackIsError = false
                feedbackMessage = "Đã tải xong sách và ảnh để đọc ngoại tuyến."
            } else {
                reading = PresentedReaderBook(book: book, accountID: account)
            }
        } catch {
            guard !Task.isCancelled, !DiskAPI.isCancellation(error),
                  readingGeneration == token, appState.activeAccountID == account else { return }
            if !download && chapter == nil {
                let cached = (try? await LocalOfflineBookStore.shared.books(address: address, account: account))?
                    .first(where: { $0.id == offlineBookID })
                guard !Task.isCancelled, readingGeneration == token, appState.activeAccountID == account else { return }
                if let cached = cached {
                    offlineBook = cached
                    reading = PresentedReaderBook(book: cached, accountID: account)
                    return
                }
            }
            feedbackIsError = true
            feedbackMessage = DiskAPI.friendlyError(error, address: address).message
        }
    }
}
