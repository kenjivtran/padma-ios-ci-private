import CryptoKit
import SwiftUI
import Foundation
import Combine

// MARK: - Module Domain Models (Scoped to Account.swift for Zero Symbol Collision)

fileprivate enum AcctSectionTab: String, CaseIterable, Identifiable {
    case accountDevices = "account"
    case syncConflicts = "sync"
    case profileSettings = "settings"
    case vipCommerce = "vip"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accountDevices: return "Tài khoản"
        case .syncConflicts: return "Đồng bộ"
        case .profileSettings: return "Cài đặt"
        case .vipCommerce: return "VIP & Mua"
        }
    }

    var subtitleCode: String {
        switch self {
        case .accountDevices: return "F16 • Người dùng & Thiết bị"
        case .syncConflicts: return "F17 • Đồng bộ & Xung đột"
        case .profileSettings: return "F19 • Hồ sơ & Thông báo"
        case .vipCommerce: return "F20 • VIP, Mua lẻ & Quà"
        }
    }

    var iconName: String {
        switch self {
        case .accountDevices: return "person.2.badge.key.fill"
        case .syncConflicts: return "arrow.triangle.2.circlepath.circle.fill"
        case .profileSettings: return "bell.badge.fill"
        case .vipCommerce: return "crown.fill"
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .accountDevices: return "account.section.account"
        case .syncConflicts: return "account.section.sync"
        case .profileSettings: return "account.section.settings"
        case .vipCommerce: return "account.section.commerce"
        }
    }
}

fileprivate struct AcctCoverPalette: Codable, Hashable {
    var primaryHex: String
    var secondaryHex: String
    var accentHex: String
    var symbolName: String
    var editionLabel: String
}

fileprivate struct AcctShelfBook: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var accountID: String
    var bookID: String
    var title: String
    var author: String
    var format: BookFormat
    var category: BookCategory
    var accessTier: BookAccessTier
    var progressLabel: String
    var completionFraction: Double
    var lastOpenedAt: Date
    var cover: AcctCoverPalette
}

fileprivate struct AcctNoteRecord: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var accountID: String
    var bookID: String
    var bookTitle: String
    var chapterLabel: String
    var highlightedText: String
    var noteText: String
    var color: HighlightColorOption
    var deviceName: String
    var revision: Int
    var updatedAt: Date
}

fileprivate struct AcctNoteRevisionSnapshot: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var noteID: String
    var bookTitle: String
    var noteText: String
    var deviceName: String
    var revision: Int
    var reasonLabel: String
    var archivedAt: Date
}

fileprivate struct AcctDeviceSession: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var deviceName: String
    var platformSummary: String
    var authMethodLabel: String
    var isCurrentDevice: Bool
    var lastActiveAt: Date
}

fileprivate struct AcctHistoryEntry: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var title: String
    var detail: String
    var iconName: String
    var timestamp: Date
}

fileprivate struct AcctUserRecord: Codable, Identifiable, Equatable {
    var id: String
    var shortSlotLabel: String
    var fullName: String
    var phoneOrEmail: String
    var bio: String
    var avatarHex: String
    var avatarSymbol: String
    var role: AccountRoleState
    var vipExpiryDate: Date?
    var dailyGoalMinutes: Int
    var favoriteCategories: [BookCategory]
    var purchasedBookIDs: [String]
    var shelfBooks: [AcctShelfBook]
    var notes: [AcctNoteRecord]
    var devices: [AcctDeviceSession]
    var history: [AcctHistoryEntry]
}

// MARK: - F16 Isolation Verification Models

fileprivate struct AcctIsolationCheckRow: Codable, Identifiable, Equatable {
    var id: String
    var dimension: String
    var summaryAInitial: String
    var summaryBDuringSwitch: String
    var summaryARestored: String
    var passed: Bool
}

fileprivate struct AcctIsolationAuditReport: Codable, Equatable {
    var verifiedAt: Date
    var stepsSummary: String
    var rows: [AcctIsolationCheckRow]
    var allPassed: Bool
}

// MARK: - F17 Sync & Conflict Models

fileprivate struct AcctSyncOperation: Codable, Identifiable, Equatable {
    var id: String
    var opID: String
    var idempotencyKey: String
    var accountID: String
    var noteID: String
    var bookTitle: String
    var deviceName: String
    var baseRevision: Int
    var proposedNoteText: String
    var attemptNumber: Int
    var queuedAt: Date
}

fileprivate struct AcctNoteConflict: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var noteID: String
    var bookTitle: String
    var chapterLabel: String
    var highlightedText: String
    var baseRevision: Int
    var deviceAName: String
    var deviceAText: String
    var deviceATimestamp: Date
    var deviceAOpID: String
    var deviceBName: String
    var deviceBText: String
    var deviceBTimestamp: Date
    var deviceBOpID: String
    var detectedAt: Date
}

fileprivate enum AcctConflictResolutionStrategy: String, CaseIterable, Identifiable {
    case mergeKeepBoth
    case splitDuplicateNote
    case keepDeviceAArchiveB
    case keepDeviceBArchiveA

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mergeKeepBoth:
            return "Gộp giữ cả hai bản sửa vào cùng ghi chú"
        case .splitDuplicateNote:
            return "Tách thành 2 ghi chú riêng (Máy 1 & Máy 2)"
        case .keepDeviceAArchiveB:
            return "Chọn bản Thiết bị 1 (Lưu bản Thiết bị 2 vào lịch sử)"
        case .keepDeviceBArchiveA:
            return "Chọn bản Thiết bị 2 (Lưu bản Thiết bị 1 vào lịch sử)"
        }
    }
}

fileprivate enum AcctSyncAuditKind: String, Codable {
    case queuedOffline
    case appliedCleanly
    case duplicateSuppressed
    case conflictPreservedBoth
    case conflictResolved
}

fileprivate struct AcctSyncAuditEvent: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var kind: AcctSyncAuditKind
    var title: String
    var detail: String
    var timestamp: Date
}

// MARK: - F19 Profile, Settings & Notifications Models

fileprivate enum AcctNotificationPermissionState: String, Codable, CaseIterable, Identifiable {
    case notDetermined
    case authorized
    case denied

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notDetermined: return "Chưa cấp quyền"
        case .authorized: return "Đã cho phép"
        case .denied: return "Đã từ chối"
        }
    }

    var badgeHex: String {
        switch self {
        case .notDetermined: return "#F59E0B"
        case .authorized: return "#00A88F"
        case .denied: return "#EF4444"
        }
    }

    var iconName: String {
        switch self {
        case .notDetermined: return "bell.badge.waveform"
        case .authorized: return "bell.badge.fill"
        case .denied: return "bell.slash.fill"
        }
    }
}

fileprivate enum AcctAudioQualityOption: String, Codable, CaseIterable, Identifiable {
    case standard64 = "Tiêu chuẩn (64 kbps • Tiết kiệm)"
    case high128 = "Cao (128 kbps • Khuyên dùng)"
    case studio256 = "Rõ nét (256 kbps • Wi-Fi)"

    var id: String { rawValue }
}

fileprivate struct AcctAppSettings: Codable, Equatable {
    var readerPreferences: ReaderPreferences = ReaderPreferences()
    var wifiOnlyDownload: Bool = true
    var autoCleanupFinishedDownloads: Bool = false
    var audioQuality: AcctAudioQualityOption = .high128
    var autoplayNextChapter: Bool = true
    var defaultPlaybackSpeed: Double = 1.0
    var highContrastMode: Bool = false
    var reduceMotionEffects: Bool = false
    var notificationPermission: AcctNotificationPermissionState = .notDetermined
    var notifyDailyReadingReminder: Bool = true
    var notifyNewReleases: Bool = true
    var notifyVIPOffers: Bool = false
    var notifySyncConflicts: Bool = true
    var reminderHour: Int = 21
    var reminderMinute: Int = 0
    var lastPersistedAt: Date = Date()
}

fileprivate enum AcctSampleNotificationTargetKind: String, Codable, Hashable {
    case bookDetailFromNotification
    case audiobookResumePlayer
    case vipPlanHighlight
    case syncConflictCenter

    var thumbnailSymbolName: String {
        switch self {
        case .bookDetailFromNotification: return "book.fill"
        case .audiobookResumePlayer: return "headphones"
        case .vipPlanHighlight: return "crown.fill"
        case .syncConflictCenter: return "arrow.triangle.2.circlepath"
        }
    }

    var thumbnailCaption: String {
        switch self {
        case .bookDetailFromNotification: return "EPUB"
        case .audiobookResumePlayer: return "AUDIO"
        case .vipPlanHighlight: return "VIP"
        case .syncConflictCenter: return "SYNC"
        }
    }
}

fileprivate struct AcctSampleNotificationItem: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let timeAgoLabel: String
    let destinationBadge: String
    let targetKind: AcctSampleNotificationTargetKind
    let targetBookID: String?
    let targetPlanID: String?
    let cover: AcctCoverPalette
}

fileprivate struct AcctNotificationRouteLog: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String? = nil
    var notificationTitle: String
    var destinationSummary: String
    var entrySourceLabel: String
    var wasAllowed: Bool
    var timestamp: Date
}

fileprivate struct AcctMiniAudioPreviewState: Codable, Equatable {
    var isActive: Bool
    var isPlaying: Bool
    var bookID: String
    var bookTitle: String
    var authorAndNarrator: String
    var chapterTitle: String
    var currentSeconds: Double
    var durationSeconds: Double
    var playbackRate: Double
    var entrySource: DetailEntrySource
    var cover: AcctCoverPalette
}

// MARK: - F20 VIP, Retail & Gift Commerce Models

fileprivate enum AcctCommerceKind: String, Codable, Equatable {
    case vipSubscription
    case retailBook
    case giftVoucherPurchase
}

fileprivate struct AcctVIPPlanOffering: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let priceVND: Int
    let durationDays: Int
    let highlightTag: String?
    let perks: [String]
}

fileprivate struct AcctRetailBookOffering: Identifiable, Equatable {
    let id: String
    let title: String
    let author: String
    let format: BookFormat
    let category: BookCategory
    let accessTier: BookAccessTier
    let priceVND: Int
    let synopsis: String
    let cover: AcctCoverPalette
}

fileprivate enum AcctTransactionStatus: String, Codable, Equatable {
    case succeeded
    case failed
    case cancelled
    case duplicateIgnored
    case giftRedeemed

    var title: String {
        switch self {
        case .succeeded: return "Thành công"
        case .failed: return "Thất bại"
        case .cancelled: return "Đã hủy"
        case .duplicateIgnored: return "Chặn trùng (1 lần)"
        case .giftRedeemed: return "Đổi quà tặng"
        }
    }

    var badgeHex: String {
        switch self {
        case .succeeded, .giftRedeemed: return "#00A88F"
        case .failed: return "#EF4444"
        case .cancelled: return "#64748B"
        case .duplicateIgnored: return "#F59E0B"
        }
    }
}

fileprivate struct AcctTransactionRecord: Codable, Identifiable, Equatable {
    var id: String
    var accountID: String
    var idempotencyKey: String
    var itemTitle: String
    var amountVND: Int
    var status: AcctTransactionStatus
    var note: String
    var receiptCode: String?
    var createdAt: Date
}

fileprivate struct AcctGeneratedGiftVoucher: Codable, Identifiable, Equatable {
    var id: String
    var code: String
    var title: String
    var durationDaysVIP: Int
    var createdByAccountID: String
    var redeemedByAccountID: String?
    var createdAt: Date
}

enum CheckoutScope {
    static func accepts(owner: String, account: String, current: String, event: String) -> Bool {
        !owner.isEmpty && owner == account && current == event
    }
}

fileprivate enum AcctCheckoutStage: String, Equatable {
    case ready
    case failedRetryable
    case succeededCompleted
    case cancelledClosed
}

fileprivate struct AcctCheckoutSheetModel: Identifiable, Equatable {
    let id: String
    let ownerID: String
    let idempotencyKey: String
    let kind: AcctCommerceKind
    let targetItemID: String
    let itemTitle: String
    let itemSubtitle: String
    let priceVND: Int
    let durationDays: Int
    var stage: AcctCheckoutStage
    var statusMessage: String
    var attemptCount: Int
    var duplicateBlockedCount: Int
    var receiptCode: String?
    var generatedGiftCode: String?
}

// MARK: - Persistence Envelope

fileprivate struct AcctPersistentSnapshot: Codable {
    var activeAccountID: String
    var accounts: [AcctUserRecord]
    var isNetworkOnline: Bool
    var pendingSyncOps: [AcctSyncOperation]
    var processedIdempotencyKeys: [String]
    var activeConflicts: [AcctNoteConflict]
    var noteRevisionArchive: [AcctNoteRevisionSnapshot]
    var syncAuditEvents: [AcctSyncAuditEvent]
    var settings: AcctAppSettings
    var notificationRouteLogs: [AcctNotificationRouteLog]
    var transactions: [AcctTransactionRecord]
    var completedPaymentIdempotencyKeys: [String]
    var redeemedGiftCodesByCode: [String: String]
    var generatedGiftVouchers: [AcctGeneratedGiftVoucher]
    var lastIsolationReport: AcctIsolationAuditReport?
    var simulatedAppRelaunchCount: Int
}

// MARK: - Active Modal Destinations

fileprivate enum AcctModalSheet: Identifiable {
    case authSwitcher(initialTab: Int)
    case profileEditor
    case addNoteComposer
    case bookNotificationLanding(AcctSampleNotificationItem)
    case audioPlayerFull

    var id: String {
        switch self {
        case let .authSwitcher(tab): return "auth-\(tab)"
        case .profileEditor: return "profile-editor"
        case .addNoteComposer: return "add-note"
        case let .bookNotificationLanding(item): return "notif-book-\(item.id)"
        case .audioPlayerFull: return "audio-player-full"
        }
    }
}

// MARK: - Formatting Helpers

fileprivate func acctFormatVND(_ amount: Int) -> String {
    if amount <= 0 { return "Miễn phí" }
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = "."
    let digits = formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
    return "\(digits) đ"
}

fileprivate func acctFormatClock(_ seconds: Double) -> String {
    let total = max(0, Int(seconds.rounded()))
    let mins = total / 60
    let secs = total % 60
    return String(format: "%02d:%02d", mins, secs)
}

fileprivate func acctFormatDateShort(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "vi_VN")
    formatter.dateFormat = "dd/MM/yyyy HH:mm"
    return formatter.string(from: date)
}

fileprivate func acctFormatDayOnly(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "vi_VN")
    formatter.dateFormat = "dd/MM/yyyy"
    return formatter.string(from: date)
}

// MARK: - Account Module Store / Controller (F16, F17, F19, F20)

fileprivate final class AcctController: ObservableObject {
    private static let storageKey = "waka_local_account_module_v1"
    private static let sharedReaderPrefsKey = "waka_local_reader_preferences_v1"

    @Published var selectedSection: AcctSectionTab = .accountDevices
    @Published var activeAccountID: String
    @Published var accounts: [AcctUserRecord]

    // F16 Auth Mock State (OTP & QR)
    @Published var otpTargetAccountID: String = "acct-user-b"
    @Published var otpGeneratedCode: String? = nil
    @Published var otpTypedCode: String = ""
    @Published var otpFeedbackMessage: String? = nil
    @Published var otpFeedbackIsError: Bool = false
    @Published var qrTokenSeed: String = "WAKA-QR-LOCAL-849201"
    @Published var lastIsolationReport: AcctIsolationAuditReport? = nil

    // F17 Sync & Conflict State
    @Published var isNetworkOnline: Bool
    @Published var selectedSyncNoteID: String = ""
    @Published var device1DraftText: String = ""
    @Published var device2DraftText: String = ""
    @Published var lastDevice1Op: AcctSyncOperation? = nil
    @Published var lastDevice2Op: AcctSyncOperation? = nil
    @Published var pendingSyncOps: [AcctSyncOperation]
    @Published var processedIdempotencyKeys: [String]
    @Published var activeConflicts: [AcctNoteConflict]
    @Published var noteRevisionArchive: [AcctNoteRevisionSnapshot]
    @Published var syncAuditEvents: [AcctSyncAuditEvent]

    // F19 Profile, Settings & Notifications
    @Published var settings: AcctAppSettings
    @Published var notificationRouteLogs: [AcctNotificationRouteLog]
    @Published var simulatedAppRelaunchCount: Int
    @Published var audioPreview: AcctMiniAudioPreviewState

    // F20 VIP, Retail, Gift & Checkout Sandbox
    @Published var highlightedVIPPlanID: String? = nil
    @Published var activeCheckout: AcctCheckoutSheetModel? = nil
    @Published var giftCodeInput: String = ""
    @Published var giftRedeemBanner: String? = nil
    @Published var giftRedeemIsError: Bool = false
    @Published var transactions: [AcctTransactionRecord]
    @Published var completedPaymentIdempotencyKeys: [String]
    @Published var redeemedGiftCodesByCode: [String: String]
    @Published var generatedGiftVouchers: [AcctGeneratedGiftVoucher]

    // Global Toast / Banner
    @Published var statusBannerText: String? = nil
    @Published var statusBannerToneHex: String = "#00A88F"

    init() {
        let loaded = Self.loadFromDisk() ?? Self.makeDefaultSnapshot()
        self.activeAccountID = loaded.activeAccountID
        self.accounts = loaded.accounts
        self.isNetworkOnline = loaded.isNetworkOnline
        self.pendingSyncOps = loaded.pendingSyncOps
        self.processedIdempotencyKeys = loaded.processedIdempotencyKeys
        self.activeConflicts = loaded.activeConflicts
        self.noteRevisionArchive = loaded.noteRevisionArchive
        self.syncAuditEvents = loaded.syncAuditEvents
        self.settings = loaded.settings
        self.notificationRouteLogs = loaded.notificationRouteLogs
        self.transactions = loaded.transactions
        self.completedPaymentIdempotencyKeys = loaded.completedPaymentIdempotencyKeys
        self.redeemedGiftCodesByCode = loaded.redeemedGiftCodesByCode
        self.generatedGiftVouchers = loaded.generatedGiftVouchers
        self.lastIsolationReport = loaded.lastIsolationReport
        self.simulatedAppRelaunchCount = loaded.simulatedAppRelaunchCount
        self.audioPreview = Self.makeInitialAudioPreview()

        syncSelectedNoteDrafts()
        persistToDisk()
    }

    // MARK: - Computed Properties

    var activeAccount: AcctUserRecord {
        if let match = accounts.first(where: { $0.id == activeAccountID }) {
            return match
        }
        return accounts[0]
    }

    var activeAccountIndex: Int? {
        accounts.firstIndex(where: { $0.id == activeAccountID })
    }

    var currentAccountPendingOps: [AcctSyncOperation] {
        pendingSyncOps.filter { $0.accountID == activeAccountID }
    }

    var currentAccountConflicts: [AcctNoteConflict] {
        activeConflicts.filter { $0.accountID == activeAccountID }
    }

    var currentAccountRevisionArchive: [AcctNoteRevisionSnapshot] {
        noteRevisionArchive.filter { $0.accountID == activeAccountID }
    }

    var currentAccountSyncEvents: [AcctSyncAuditEvent] {
        syncAuditEvents.filter { $0.accountID == activeAccountID }
    }

    var currentAccountTransactions: [AcctTransactionRecord] {
        transactions.filter { $0.accountID == activeAccountID }
    }

    var selectedSyncNote: AcctNoteRecord? {
        let notes = activeAccount.notes
        if let found = notes.first(where: { $0.id == selectedSyncNoteID }) {
            return found
        }
        return notes.first
    }

    // MARK: - Catalog Offerings (Original Vietnamese Content)

    var vipOfferings: [AcctVIPPlanOffering] {
        [
            AcctVIPPlanOffering(
                id: "vip-1m",
                title: "Hội viên VIP 1 Tháng",
                subtitle: "Linh hoạt theo tháng • Mở kho EPUB, PDF, Truyện tranh & Sách nói VIP",
                priceVND: 39_000,
                durationDays: 30,
                highlightTag: nil,
                perks: [
                    "Đọc & nghe không giới hạn kho sách Hội viên VIP",
                    "Đồng bộ tủ sách, tiến độ và ghi chú tối đa 3 thiết bị",
                    "Tải sách ngoại tuyến phục vụ chế độ máy bay"
                ]
            ),
            AcctVIPPlanOffering(
                id: "vip-3m",
                title: "Hội viên VIP 3 Tháng",
                subtitle: "Tiết kiệm 15% • Gói được chọn nhiều nhất",
                priceVND: 99_000,
                durationDays: 90,
                highlightTag: "Phổ biến nhất",
                perks: [
                    "Toàn bộ quyền lợi VIP 90 ngày liên tục",
                    "Âm thanh sách nói chất lượng cao 256 kbps",
                    "Ưu tiên mở sớm các tuyển tập Văn học & Di sản Việt"
                ]
            ),
            AcctVIPPlanOffering(
                id: "vip-12m",
                title: "Hội viên VIP 12 Tháng",
                subtitle: "Tiết kiệm 30% • Trọn năm đọc & nghe sâu",
                priceVND: 329_000,
                durationDays: 365,
                highlightTag: "Tiết kiệm 30%",
                perks: [
                    "365 ngày quyền lợi Hội viên VIP toàn diện",
                    "Hỗ trợ lưu trữ lịch sử phiên bản ghi chú dài hạn",
                    "Không tự động trừ tiền thật — chỉ mô phỏng cục bộ"
                ]
            )
        ]
    }

    var retailOfferings: [AcctRetailBookOffering] {
        [
            AcctRetailBookOffering(
                id: "book-quan-tri-bien-dong",
                title: "Quản Trị Trong Biến Động",
                author: "Đỗ Quang Huy",
                format: .epub,
                category: .business,
                accessTier: .retailOnly,
                priceVND: 85_000,
                synopsis: "Khung ra quyết định thực chiến cho doanh nghiệp vừa và nhỏ tại Việt Nam trước biến động chuỗi cung ứng.",
                cover: AcctCoverPalette(
                    primaryHex: "#1D3557",
                    secondaryHex: "#0B132B",
                    accentHex: "#38BDF8",
                    symbolName: "chart.line.uptrend.xyaxis",
                    editionLabel: "Ấn bản Mua lẻ"
                )
            ),
            AcctRetailBookOffering(
                id: "book-di-san-pho-co",
                title: "Di Sản Phố Cổ Hà Nội",
                author: "Nguyễn Bảo Châu",
                format: .pdf,
                category: .heritage,
                accessTier: .vipOrRetail,
                priceVND: 69_000,
                synopsis: "Bản vẽ mặt cắt kiến trúc nhà ống truyền thống, bản đồ phố nghề và tư liệu ảnh quét độ phân giải cao.",
                cover: AcctCoverPalette(
                    primaryHex: "#6B3E26",
                    secondaryHex: "#2C1810",
                    accentHex: "#F59E0B",
                    symbolName: "building.columns.fill",
                    editionLabel: "Hồ sơ PDF"
                )
            ),
            AcctRetailBookOffering(
                id: "book-ban-do-tu-duy-viet",
                title: "Bản Đồ Tư Duy Việt",
                author: "Lê Minh Tuấn",
                format: .epub,
                category: .skills,
                accessTier: .retailOnly,
                priceVND: 55_000,
                synopsis: "Phương pháp hệ thống hóa kiến thức tiếng Việt, ghi chú liên kết và ôn tập chủ động dành cho người đi làm.",
                cover: AcctCoverPalette(
                    primaryHex: "#0F766E",
                    secondaryHex: "#042F2E",
                    accentHex: "#2DD4BF",
                    symbolName: "brain.head.profile",
                    editionLabel: "Sách kỹ năng"
                )
            ),
            AcctRetailBookOffering(
                id: "book-ky-uc-song-hong-audio",
                title: "Ký Ức Sông Hồng (Sách nói)",
                author: "Vũ Đình Khôi • NSƯT Thanh Hương đọc",
                format: .audiobook,
                category: .literature,
                accessTier: .vipOrRetail,
                priceVND: 79_000,
                synopsis: "Mười hai khúc tự sự dọc bãi bồi sông Hồng với giọng đọc truyền cảm chuẩn phòng thu.",
                cover: AcctCoverPalette(
                    primaryHex: "#4C1D95",
                    secondaryHex: "#1E1B4B",
                    accentHex: "#C084FC",
                    symbolName: "headphones",
                    editionLabel: "Sách nói"
                )
            )
        ]
    }

    var sampleNotifications: [AcctSampleNotificationItem] {
        [
            AcctSampleNotificationItem(
                id: "notif-book-1",
                title: "Chương mới: Hương Thời Gian — Chương 5",
                body: "Tác giả Nguyễn Nhật Minh vừa cập nhật phần tiếp theo. Nhấn để mở đúng trang Chi tiết sách.",
                timeAgoLabel: "Vừa xong",
                destinationBadge: "Điểm vào: Chi tiết sách (Nguồn: Thông báo)",
                targetKind: .bookDetailFromNotification,
                targetBookID: "book-huong-thoi-gian",
                targetPlanID: nil,
                cover: AcctCoverPalette(
                    primaryHex: "#0A7B6A",
                    secondaryHex: "#062C26",
                    accentHex: "#14C8AC",
                    symbolName: "book.pages.fill",
                    editionLabel: "EPUB"
                )
            ),
            AcctSampleNotificationItem(
                id: "notif-audio-2",
                title: "Nhắc nghe tiếp: Nghệ Thuật Tỉnh Thức",
                body: "Tiếp tục Chương 3 tại mốc 08:42 trên trình phát sách nói #181818.",
                timeAgoLabel: "12 phút trước",
                destinationBadge: "Điểm vào: Sách nói Chương 3 @ 08:42",
                targetKind: .audiobookResumePlayer,
                targetBookID: "book-nghe-thuat-tinh-thuc",
                targetPlanID: nil,
                cover: AcctCoverPalette(
                    primaryHex: "#1E3A5F",
                    secondaryHex: "#0F172A",
                    accentHex: "#38BDF8",
                    symbolName: "headphones",
                    editionLabel: "Sách nói"
                )
            ),
            AcctSampleNotificationItem(
                id: "notif-vip-3",
                title: "Ưu đãi Hội viên VIP 3 Tháng (Mô phỏng)",
                body: "Tiết kiệm 15% cho gói đọc & nghe không giới hạn. Nhấn để mở thẳng bảng gói VIP 3 Tháng.",
                timeAgoLabel: "1 giờ trước",
                destinationBadge: "Điểm vào: Gói VIP 3 Tháng (F20)",
                targetKind: .vipPlanHighlight,
                targetBookID: nil,
                targetPlanID: "vip-3m",
                cover: AcctCoverPalette(
                    primaryHex: "#92400E",
                    secondaryHex: "#451A03",
                    accentHex: "#F59E0B",
                    symbolName: "crown.fill",
                    editionLabel: "VIP"
                )
            ),
            AcctSampleNotificationItem(
                id: "notif-sync-4",
                title: "Đồng bộ ghi chú đa thiết bị",
                body: "Kiểm tra hàng đợi đồng bộ và chính sách giữ cả hai bản sửa giữa iPhone và iPad thử.",
                timeAgoLabel: "Hôm nay",
                destinationBadge: "Điểm vào: Trung tâm Đồng bộ & Xung đột (F17)",
                targetKind: .syncConflictCenter,
                targetBookID: nil,
                targetPlanID: nil,
                cover: AcctCoverPalette(
                    primaryHex: "#3730A3",
                    secondaryHex: "#1E1B4B",
                    accentHex: "#818CF8",
                    symbolName: "arrow.triangle.2.circlepath",
                    editionLabel: "Đồng bộ"
                )
            )
        ]
    }

    // MARK: - Persistence Operations

    func persistToDisk() {
        settings.lastPersistedAt = Date()
        let snapshot = AcctPersistentSnapshot(
            activeAccountID: activeAccountID,
            accounts: accounts,
            isNetworkOnline: isNetworkOnline,
            pendingSyncOps: pendingSyncOps,
            processedIdempotencyKeys: processedIdempotencyKeys,
            activeConflicts: activeConflicts,
            noteRevisionArchive: noteRevisionArchive,
            syncAuditEvents: syncAuditEvents,
            settings: settings,
            notificationRouteLogs: notificationRouteLogs,
            transactions: transactions,
            completedPaymentIdempotencyKeys: completedPaymentIdempotencyKeys,
            redeemedGiftCodesByCode: redeemedGiftCodesByCode,
            generatedGiftVouchers: generatedGiftVouchers,
            lastIsolationReport: lastIsolationReport,
            simulatedAppRelaunchCount: simulatedAppRelaunchCount
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
        if let prefsData = try? encoder.encode(settings.readerPreferences) {
            UserDefaults.standard.set(prefsData, forKey: Self.sharedReaderPrefsKey)
        }
    }

    private static func loadFromDisk() -> AcctPersistentSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AcctPersistentSnapshot.self, from: data)
    }

    func simulateCloseAndRelaunchFromDisk() {
        persistToDisk()
        guard let reloaded = Self.loadFromDisk() else {
            showBanner("Không đọc được bản lưu thử nghiệm.", hex: "#EF4444")
            return
        }
        activeCheckout = nil
        activeAccountID = reloaded.activeAccountID
        accounts = reloaded.accounts
        isNetworkOnline = reloaded.isNetworkOnline
        pendingSyncOps = reloaded.pendingSyncOps
        processedIdempotencyKeys = reloaded.processedIdempotencyKeys
        activeConflicts = reloaded.activeConflicts
        noteRevisionArchive = reloaded.noteRevisionArchive
        syncAuditEvents = reloaded.syncAuditEvents
        settings = reloaded.settings
        notificationRouteLogs = reloaded.notificationRouteLogs
        transactions = reloaded.transactions
        completedPaymentIdempotencyKeys = reloaded.completedPaymentIdempotencyKeys
        redeemedGiftCodesByCode = reloaded.redeemedGiftCodesByCode
        generatedGiftVouchers = reloaded.generatedGiftVouchers
        lastIsolationReport = reloaded.lastIsolationReport
        simulatedAppRelaunchCount = reloaded.simulatedAppRelaunchCount + 1
        syncSelectedNoteDrafts()
        persistToDisk()

        showBanner(
            "Đã đóng & nạp lại từ bộ nhớ bền vững (#\(simulatedAppRelaunchCount)). Quyền thông báo: \(settings.notificationPermission.title), cỡ chữ \(Int(settings.readerPreferences.fontSize))pt.",
            hex: "#00A88F"
        )
    }

    func resetAllMockDataToFactory() {
        let fresh = Self.makeDefaultSnapshot()
        activeAccountID = fresh.activeAccountID
        accounts = fresh.accounts
        isNetworkOnline = fresh.isNetworkOnline
        pendingSyncOps = fresh.pendingSyncOps
        processedIdempotencyKeys = fresh.processedIdempotencyKeys
        activeConflicts = fresh.activeConflicts
        noteRevisionArchive = fresh.noteRevisionArchive
        syncAuditEvents = fresh.syncAuditEvents
        settings = fresh.settings
        notificationRouteLogs = fresh.notificationRouteLogs
        transactions = fresh.transactions
        completedPaymentIdempotencyKeys = fresh.completedPaymentIdempotencyKeys
        redeemedGiftCodesByCode = fresh.redeemedGiftCodesByCode
        generatedGiftVouchers = fresh.generatedGiftVouchers
        lastIsolationReport = nil
        simulatedAppRelaunchCount = 0
        highlightedVIPPlanID = nil
        activeCheckout = nil
        audioPreview = Self.makeInitialAudioPreview()
        syncSelectedNoteDrafts()
        persistToDisk()
        showBanner("Đã khôi phục toàn bộ dữ liệu mẫu ban đầu.", hex: "#00A88F")
    }

    func showBanner(_ message: String, hex: String = "#00A88F") {
        statusBannerText = message
        statusBannerToneHex = hex
    }

    // MARK: - F16 Account Switching, OTP, QR, Devices & Isolation Verification

    func switchAccount(to targetID: String, methodNote: String) {
        guard accounts.contains(where: { $0.id == targetID }) else { return }
        if targetID != activeAccountID {
            audioPreview = Self.makeInitialAudioPreview()
            giftCodeInput = ""
            giftRedeemBanner = nil
            giftRedeemIsError = false
            otpTypedCode = ""
            otpGeneratedCode = nil
            otpFeedbackMessage = nil
        }
        activeAccountID = targetID
        highlightedVIPPlanID = nil
        activeCheckout = nil
        lastDevice1Op = nil
        lastDevice2Op = nil
        syncSelectedNoteDrafts()
        appendHistoryToActiveAccount(
            title: "Chuyển phiên sang \(activeAccount.fullName)",
            detail: methodNote,
            iconName: "person.crop.circle.badge.checkmark"
        )
        persistToDisk()
        showBanner("Đang dùng \(activeAccount.shortSlotLabel): \(activeAccount.fullName) (\(activeAccount.role.displayTitle))", hex: "#00A88F")
    }

    func requestMockOTP(for targetID: String) {
        otpTargetAccountID = targetID
        let deterministicDigits = String(format: "%06d", abs(targetID.hashValue % 900_000) + 100_000)
        otpGeneratedCode = deterministicDigits
        otpTypedCode = ""
        otpFeedbackIsError = false
        otpFeedbackMessage = "Mã OTP dữ liệu thử nội bộ: \(deterministicDigits) (Không gửi SMS hoặc mạng thật)."
    }

    func autofillMockOTP() {
        guard let code = otpGeneratedCode else { return }
        otpTypedCode = code
    }

    @discardableResult
    func verifyMockOTPAndSignIn() -> Bool {
        guard let expected = otpGeneratedCode else {
            otpFeedbackIsError = true
            otpFeedbackMessage = "Vui lòng bấm 'Nhận mã OTP thử' trước khi xác nhận."
            return false
        }
        let cleaned = otpTypedCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned == expected else {
            otpFeedbackIsError = true
            otpFeedbackMessage = "Mã OTP không khớp dữ liệu thử (\(expected)). Phiên tài khoản hiện tại được giữ nguyên."
            return false
        }
        otpFeedbackIsError = false
        otpFeedbackMessage = "Xác thực OTP thử thành công!"
        switchAccount(to: otpTargetAccountID, methodNote: "Đăng nhập bằng OTP dữ liệu thử (\(expected))")
        otpGeneratedCode = nil
        otpTypedCode = ""
        return true
    }

    func refreshMockQRToken() {
        let suffix = Int.random(in: 100_000...999_999)
        qrTokenSeed = "WAKA-QR-LOCAL-\(suffix)"
    }

    func signInViaMockQR(targetAccountID: String) {
        let tokenUsed = qrTokenSeed
        refreshMockQRToken()
        switchAccount(
            to: targetAccountID,
            methodNote: "Quét mã QR dữ liệu thử (\(tokenUsed))"
        )
    }

    func linkMockCompanionDevice(deviceName: String, platform: String, method: String) {
        guard let idx = activeAccountIndex else { return }
        if accounts[idx].role == .guest {
            showBanner("Chế độ Khách không liên kết thiết bị cố định. Hãy chọn Người dùng A hoặc B.", hex: "#F59E0B")
            return
        }
        if accounts[idx].devices.count >= 4 {
            showBanner("Đã đạt giới hạn 4 thiết bị thử trên một tài khoản. Hãy gỡ bớt thiết bị cũ.", hex: "#F59E0B")
            return
        }
        let session = AcctDeviceSession(
            id: "dev-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            deviceName: deviceName,
            platformSummary: platform,
            authMethodLabel: method,
            isCurrentDevice: false,
            lastActiveAt: Date()
        )
        accounts[idx].devices.append(session)
        appendHistoryToActiveAccount(
            title: "Liên kết thiết bị thử: \(deviceName)",
            detail: "\(platform) • \(method)",
            iconName: "ipad.and.iphone"
        )
        persistToDisk()
        showBanner("Đã thêm thiết bị '\(deviceName)' cho riêng \(accounts[idx].fullName).", hex: "#00A88F")
    }

    func unlinkDevice(deviceID: String) {
        guard let idx = activeAccountIndex else { return }
        guard let target = accounts[idx].devices.first(where: { $0.id == deviceID }), !target.isCurrentDevice else {
            showBanner("Không thể gỡ thiết bị đang cầm trên tay.", hex: "#F59E0B")
            return
        }
        accounts[idx].devices.removeAll { $0.id == deviceID }
        appendHistoryToActiveAccount(
            title: "Gỡ thiết bị: \(target.deviceName)",
            detail: "Thu hồi phiên cục bộ an toàn",
            iconName: "iphone.slash"
        )
        persistToDisk()
        showBanner("Đã gỡ thiết bị '\(target.deviceName)'.", hex: "#00A88F")
    }

    func addNoteForCurrentAccount(bookTitle: String, chapterLabel: String, quote: String, noteBody: String, color: HighlightColorOption) {
        guard let idx = activeAccountIndex else { return }
        let trimmedNote = noteBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedQuote = quote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedNote.isEmpty else { return }

        let note = AcctNoteRecord(
            id: "note-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            bookID: "book-custom-\(activeAccountID)",
            bookTitle: bookTitle.isEmpty ? "Hương Thời Gian" : bookTitle,
            chapterLabel: chapterLabel.isEmpty ? "Chương 1 • Đoạn 4" : chapterLabel,
            highlightedText: trimmedQuote.isEmpty ? "Đoạn trích đánh dấu riêng trên tài khoản \(accounts[idx].fullName)." : trimmedQuote,
            noteText: trimmedNote,
            color: color,
            deviceName: accounts[idx].devices.first?.deviceName ?? "iPhone 15 Pro",
            revision: 1,
            updatedAt: Date()
        )
        accounts[idx].notes.insert(note, at: 0)
        selectedSyncNoteID = note.id
        syncSelectedNoteDrafts()
        appendHistoryToActiveAccount(
            title: "Tạo ghi chú mới trong \(note.bookTitle)",
            detail: "Chỉ lưu trong phân vùng \(accounts[idx].fullName)",
            iconName: "highlighter"
        )
        persistToDisk()
        showBanner("Đã lưu ghi chú riêng cho \(accounts[idx].fullName).", hex: "#00A88F")
    }

    func runAutomatedABAIsolationAudit() {
        let originalProfile = activeAccountID
        guard let idxA = accounts.firstIndex(where: { $0.id == "acct-user-a" }),
              let idxB = accounts.firstIndex(where: { $0.id == "acct-user-b" }) else {
            return
        }

        // Step 1: Switch to User A and capture baseline fingerprint
        activeAccountID = "acct-user-a"
        let baselineA = accounts[idxA]
        let shelfIDsABefore = baselineA.shelfBooks.map(\.id)
        let noteSignaturesA = baselineA.notes.map { "\($0.id):\($0.revision):\($0.noteText)" }
        let entitlementsABefore = "\(baselineA.role.rawValue)|\(baselineA.purchasedBookIDs.sorted().joined(separator: ","))"
        let historyIDsABefore = baselineA.history.map(\.id)

        // Step 2: Switch to User B and verify complete partition separation
        activeAccountID = "acct-user-b"
        let activeB = accounts[idxB]
        let shelfOwnedOnlyByB = activeB.shelfBooks.allSatisfy { $0.accountID == "acct-user-b" }
            && Set(activeB.shelfBooks.map(\.id)).isDisjoint(with: Set(shelfIDsABefore))
        let notesOwnedOnlyByB = activeB.notes.allSatisfy { $0.accountID == "acct-user-b" }
            && Set(activeB.notes.map(\.id)).isDisjoint(with: Set(baselineA.notes.map(\.id)))
        let entitlementsDistinctB = activeB.id == "acct-user-b"
            && "\(activeB.role.rawValue)|\(activeB.purchasedBookIDs.sorted().joined(separator: ","))" != entitlementsABefore
        let historyOwnedOnlyByB = activeB.history.allSatisfy { $0.accountID == "acct-user-b" }
            && Set(activeB.history.map(\.id)).isDisjoint(with: Set(historyIDsABefore))

        // Step 3: Switch back to User A and verify zero loss / zero contamination
        activeAccountID = "acct-user-a"
        let restoredA = activeAccount
        let shelfRestoredExact = restoredA.shelfBooks.map(\.id) == shelfIDsABefore
            && restoredA.shelfBooks.allSatisfy { $0.accountID == "acct-user-a" }
        let notesRestoredExact = restoredA.notes.map { "\($0.id):\($0.revision):\($0.noteText)" } == noteSignaturesA
            && restoredA.notes.allSatisfy { $0.accountID == "acct-user-a" }
        let entitlementsRestoredExact = "\(restoredA.role.rawValue)|\(restoredA.purchasedBookIDs.sorted().joined(separator: ","))" == entitlementsABefore
        let historyRestoredExact = restoredA.history.map(\.id) == historyIDsABefore

        let rows: [AcctIsolationCheckRow] = [
            AcctIsolationCheckRow(
                id: "iso-shelf",
                dimension: "Tủ sách & Tiến độ",
                summaryAInitial: "A: \(baselineA.shelfBooks.count) cuốn",
                summaryBDuringSwitch: "B: \(activeB.shelfBooks.count) cuốn riêng",
                summaryARestored: "A khôi phục: \(restoredA.shelfBooks.count) cuốn khớp 100%",
                passed: shelfOwnedOnlyByB && shelfRestoredExact
            ),
            AcctIsolationCheckRow(
                id: "iso-notes",
                dimension: "Ghi chú & Đánh dấu",
                summaryAInitial: "A: \(baselineA.notes.count) ghi chú",
                summaryBDuringSwitch: "B: \(activeB.notes.count) ghi chú riêng",
                summaryARestored: "A khôi phục: \(restoredA.notes.count) ghi chú nguyên vẹn",
                passed: notesOwnedOnlyByB && notesRestoredExact
            ),
            AcctIsolationCheckRow(
                id: "iso-rights",
                dimension: "Quyền đọc & Gói mua",
                summaryAInitial: "\(baselineA.role.displayTitle) (\(baselineA.purchasedBookIDs.count) mua lẻ)",
                summaryBDuringSwitch: "\(activeB.role.displayTitle) (\(activeB.purchasedBookIDs.count) mua lẻ)",
                summaryARestored: "\(restoredA.role.displayTitle) giữ nguyên",
                passed: entitlementsDistinctB && entitlementsRestoredExact
            ),
            AcctIsolationCheckRow(
                id: "iso-history",
                dimension: "Lịch sử hoạt động",
                summaryAInitial: "A: \(baselineA.history.count) mục",
                summaryBDuringSwitch: "B: \(activeB.history.count) mục riêng",
                summaryARestored: "A khôi phục: \(restoredA.history.count) mục khớp 100%",
                passed: historyOwnedOnlyByB && historyRestoredExact
            )
        ]

        let allOK = rows.allSatisfy(\.passed)
        lastIsolationReport = AcctIsolationAuditReport(
            verifiedAt: Date(),
            stepsSummary: "Đã chuyển Người dùng A (Minh Anh) → Người dùng B (Quốc Bảo) → Người dùng A trên dịch vụ thử cục bộ.",
            rows: rows,
            allPassed: allOK
        )
        activeAccountID = originalProfile
        syncSelectedNoteDrafts()
        persistToDisk()
        showBanner(
            allOK
                ? "Đối soát F16 đạt 4/4 hạng mục: Không lẫn tủ sách, ghi chú, quyền hay lịch sử khi đổi A → B → A."
                : "Phát hiện sai lệch trong kiểm thử phân vùng.",
            hex: allOK ? "#00A88F" : "#EF4444"
        )
    }

    func accessSummary(for tier: BookAccessTier, bookID: String) -> (badge: String, allowed: Bool, detail: String) {
        let user = activeAccount
        let ownsBook = user.purchasedBookIDs.contains(bookID)
        switch tier {
        case .free:
            return ("Đọc toàn bộ (Miễn phí)", true, "Mở đầy đủ mọi chương cho cả Khách và tài khoản thường.")
        case .vipIncluded:
            switch user.role {
            case .vipMember:
                return ("Mở toàn bộ (Quyền VIP)", true, "Hội viên VIP còn hạn mở toàn bộ các chương.")
            case .expiredMember:
                return ("Chỉ đọc thử • Cần gia hạn VIP", false, "Tài khoản hết hạn VIP: Mở chương mẫu, chặn chương khóa.")
            case .guest:
                return ("Đọc thử • Yêu cầu đăng nhập & VIP", false, "Khách chỉ xem chương mẫu công khai.")
            case .trialReader, .purchasedOnly:
                return ("Đọc thử • Yêu cầu nâng cấp VIP", false, "Chưa có gói VIP nên không mở nhầm chương khóa.")
            }
        case .retailOnly:
            if ownsBook {
                return ("Đã sở hữu mua lẻ", true, "Tài khoản này đã mua lẻ sách, mở toàn bộ vĩnh viễn.")
            }
            return ("Đọc thử • Yêu cầu Mua lẻ", false, "Sách bán lẻ riêng (kể cả VIP cũng cần mua lẻ trừ khi đã sở hữu).")
        case .vipOrRetail:
            if ownsBook {
                return ("Đã sở hữu mua lẻ", true, "Mở toàn bộ nhờ quyền mua lẻ trên tài khoản này.")
            }
            if user.role == .vipMember {
                return ("Mở toàn bộ (Quyền VIP)", true, "Mở toàn bộ nhờ gói Hội viên VIP đang hoạt động.")
            }
            if user.role == .expiredMember {
                return ("Hết hạn VIP • Chỉ đọc thử", false, "Cần gia hạn VIP hoặc mua lẻ để đọc tiếp sau chương mẫu.")
            }
            return ("Chỉ đọc thử chương đầu", false, "Cần đăng ký VIP hoặc mua lẻ trên dữ liệu mẫu.")
        }
    }

    // MARK: - F17 Offline Multi-Device Sync, Deduplication & Conflict Preservation

    func syncSelectedNoteDrafts() {
        let notes = activeAccount.notes
        if !notes.contains(where: { $0.id == selectedSyncNoteID }) {
            selectedSyncNoteID = notes.first?.id ?? ""
        }
        if let current = selectedSyncNote {
            device1DraftText = current.noteText + " [Bổ sung trên iPhone: phân tích nhịp điệu đoạn kết]"
            device2DraftText = current.noteText + " [Ghi chú từ iPad: đối chiếu tư liệu lịch sử chương 4]"
        } else {
            device1DraftText = ""
            device2DraftText = ""
        }
    }

    func selectNoteForSyncLab(_ noteID: String) {
        selectedSyncNoteID = noteID
        if let current = selectedSyncNote {
            device1DraftText = current.noteText + " [iPhone sửa ngoại tuyến]"
            device2DraftText = current.noteText + " [iPad sửa ngoại tuyến]"
        }
    }

    func setSimulatedNetwork(online: Bool) {
        isNetworkOnline = online
        persistToDisk()
        if online {
            showBanner("Đã bật lại kết nối mạng mô phỏng. Bạn có thể bấm 'Đồng bộ hàng đợi ngay'.", hex: "#00A88F")
        } else {
            showBanner("Đang ở chế độ Mất mạng (Offline). Mọi thao tác sửa ghi chú sẽ xếp vào hàng đợi cục bộ.", hex: "#F59E0B")
        }
    }

    func queueDeviceEdit(isDeviceOne: Bool) {
        guard let note = selectedSyncNote else {
            showBanner("Tài khoản hiện tại chưa có ghi chú. Hãy tạo 1 ghi chú trước.", hex: "#F59E0B")
            return
        }
        let rawDraft = (isDeviceOne ? device1DraftText : device2DraftText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawDraft.isEmpty else {
            showBanner("Nội dung ghi chú sửa đổi không được để trống.", hex: "#EF4444")
            return
        }

        let deviceLabel = isDeviceOne ? "Thiết bị thử #1 (iPhone 15 Pro)" : "Thiết bị thử #2 (iPad Air Phòng đọc)"
        let opID = "OP-\(isDeviceOne ? "IPHONE" : "IPAD")-\(UUID().uuidString.prefix(6).uppercased())"
        let digest = NoteSyncIdentity.digest(rawDraft)
        let idempotencyKey = "\(activeAccountID)|\(note.id)|rev:\(note.revision)|\(isDeviceOne ? "D1" : "D2")|\(digest)"

        let op = AcctSyncOperation(
            id: UUID().uuidString,
            opID: opID,
            idempotencyKey: idempotencyKey,
            accountID: activeAccountID,
            noteID: note.id,
            bookTitle: note.bookTitle,
            deviceName: deviceLabel,
            baseRevision: note.revision,
            proposedNoteText: rawDraft,
            attemptNumber: 1,
            queuedAt: Date()
        )
        pendingSyncOps.append(op)
        if isDeviceOne {
            lastDevice1Op = op
        } else {
            lastDevice2Op = op
        }

        recordSyncAudit(
            kind: .queuedOffline,
            title: "Xếp hàng thao tác \(op.opID) (\(deviceLabel))",
            detail: "Base rev #\(note.revision) • Trạng thái mạng: \(isNetworkOnline ? "Trực tuyến" : "Ngoại tuyến")"
        )
        persistToDisk()
        showBanner("Đã đưa bản sửa của \(deviceLabel) vào hàng đợi đồng bộ (Base rev #\(note.revision)).", hex: "#00A88F")
    }

    func resendLastOperationTwice(isDeviceOne: Bool) {
        guard let sourceOp = isDeviceOne ? lastDevice1Op : lastDevice2Op else {
            showBanner("Hãy tạo thao tác sửa ghi chú trên thiết bị này trước khi thử gửi lặp.", hex: "#F59E0B")
            return
        }
        let replayPacket = AcctSyncOperation(
            id: UUID().uuidString,
            opID: sourceOp.opID,
            idempotencyKey: sourceOp.idempotencyKey,
            accountID: sourceOp.accountID,
            noteID: sourceOp.noteID,
            bookTitle: sourceOp.bookTitle,
            deviceName: sourceOp.deviceName,
            baseRevision: sourceOp.baseRevision,
            proposedNoteText: sourceOp.proposedNoteText,
            attemptNumber: sourceOp.attemptNumber + 1,
            queuedAt: Date()
        )
        pendingSyncOps.append(replayPacket)
        recordSyncAudit(
            kind: .queuedOffline,
            title: "Gửi lặp lần #\(replayPacket.attemptNumber) cùng thao tác \(sourceOp.opID)",
            detail: "Cùng khóa Idempotency để kiểm thử không nhân đôi thao tác"
        )
        persistToDisk()
        showBanner("Đã xếp bản gửi lại lần #\(replayPacket.attemptNumber) cho cùng mã thao tác \(sourceOp.opID).", hex: "#F59E0B")
    }

    func processSyncQueueNow() {
        guard isNetworkOnline else {
            showBanner("Không thể đồng bộ khi đang Mất mạng. Hãy gạt sang 'Trực tuyến' để gửi hàng đợi.", hex: "#EF4444")
            return
        }
        guard let acctIdx = activeAccountIndex else { return }

        let opsForAccount = pendingSyncOps.filter { $0.accountID == activeAccountID }
        guard !opsForAccount.isEmpty else {
            showBanner("Hàng đợi đồng bộ của \(activeAccount.fullName) đang trống.", hex: "#64748B")
            return
        }

        pendingSyncOps.removeAll { $0.accountID == activeAccountID }

        var appliedCount = 0
        var duplicateBlockedCount = 0
        var deferredCount = 0
        var conflictsCreatedCount = 0

        for op in opsForAccount {
            // 1. Idempotency / duplicate check: never apply repeated operation twice
            let scopedID = NoteSyncIdentity.scoped(account: op.accountID, note: op.noteID, key: op.idempotencyKey)
            if processedIdempotencyKeys.contains(scopedID) ||
                (op.idempotencyKey.hasPrefix(op.accountID + "|" + op.noteID + "|") && processedIdempotencyKeys.contains(op.idempotencyKey)) {
                duplicateBlockedCount += 1
                recordSyncAudit(
                    kind: .duplicateSuppressed,
                    title: "Chặn thao tác trùng \(op.opID) (Lần gửi #\(op.attemptNumber))",
                    detail: "Khóa Idempotency đã xử lý trước đó — không nhân đôi ghi chú hoặc tăng revision lần 2."
                )
                continue
            }

            guard let noteIdx = accounts[acctIdx].notes.firstIndex(where: {
                $0.id == op.noteID && $0.accountID == op.accountID
            }), accounts[acctIdx].notes[noteIdx].revision >= op.baseRevision else {
                pendingSyncOps.append(op)
                deferredCount += 1
                continue
            }
            let existingNote = accounts[acctIdx].notes[noteIdx]
            processedIdempotencyKeys.append(scopedID)
            if activeConflicts.contains(where: {
                $0.accountID == op.accountID && $0.noteID == op.noteID &&
                $0.baseRevision == op.baseRevision && $0.deviceBText == op.proposedNoteText
            }) {
                duplicateBlockedCount += 1
                continue
            }
            // 2. Check concurrent edit conflict on same baseRevision
            if existingNote.revision > op.baseRevision {
                if existingNote.noteText == op.proposedNoteText {
                    duplicateBlockedCount += 1
                    recordSyncAudit(
                        kind: .duplicateSuppressed,
                        title: "Nội dung đồng nhất trên \(op.opID)",
                        detail: "Bản sửa trùng khớp nội dung hiện tại, bỏ qua ghi đè thừa."
                    )
                    continue
                }

                // Archive BOTH versions immediately so zero data can ever be lost
                archiveNoteSnapshot(
                    note: existingNote,
                    reason: "Bản đã lưu từ \(existingNote.deviceName) trước khi đối chiếu xung đột"
                )
                let incomingShadow = AcctNoteRecord(
                    id: existingNote.id,
                    accountID: existingNote.accountID,
                    bookID: existingNote.bookID,
                    bookTitle: existingNote.bookTitle,
                    chapterLabel: existingNote.chapterLabel,
                    highlightedText: existingNote.highlightedText,
                    noteText: op.proposedNoteText,
                    color: existingNote.color,
                    deviceName: op.deviceName,
                    revision: op.baseRevision + 1,
                    updatedAt: op.queuedAt
                )
                archiveNoteSnapshot(
                    note: incomingShadow,
                    reason: "Bản sửa đồng thời từ \(op.deviceName) (Base rev #\(op.baseRevision))"
                )

                let conflict = AcctNoteConflict(
                    id: "conf-\(UUID().uuidString.prefix(8))",
                    accountID: activeAccountID,
                    noteID: existingNote.id,
                    bookTitle: existingNote.bookTitle,
                    chapterLabel: existingNote.chapterLabel,
                    highlightedText: existingNote.highlightedText,
                    baseRevision: op.baseRevision,
                    deviceAName: existingNote.deviceName,
                    deviceAText: existingNote.noteText,
                    deviceATimestamp: existingNote.updatedAt,
                    deviceAOpID: "REV-\(existingNote.revision)",
                    deviceBName: op.deviceName,
                    deviceBText: op.proposedNoteText,
                    deviceBTimestamp: op.queuedAt,
                    deviceBOpID: op.opID,
                    detectedAt: Date()
                )
                activeConflicts.insert(conflict, at: 0)
                conflictsCreatedCount += 1

                recordSyncAudit(
                    kind: .conflictPreservedBoth,
                    title: "Phát hiện xung đột ghi chú '\(existingNote.bookTitle)' (Base rev #\(op.baseRevision))",
                    detail: "Đã bảo toàn cả bản của \(existingNote.deviceName) lẫn bản của \(op.deviceName) để hợp nhất."
                )
            } else {
                // Clean baseRevision match -> archive old state and advance revision by 1
                archiveNoteSnapshot(
                    note: existingNote,
                    reason: "Trước khi áp dụng \(op.opID) từ \(op.deviceName)"
                )
                accounts[acctIdx].notes[noteIdx].noteText = op.proposedNoteText
                accounts[acctIdx].notes[noteIdx].deviceName = op.deviceName
                accounts[acctIdx].notes[noteIdx].revision = existingNote.revision + 1
                accounts[acctIdx].notes[noteIdx].updatedAt = Date()
                appliedCount += 1

                recordSyncAudit(
                    kind: .appliedCleanly,
                    title: "Đồng bộ thành công \(op.opID) → Rev #\(existingNote.revision + 1)",
                    detail: "\(op.deviceName) cập nhật ghi chú '\(existingNote.bookTitle)'."
                )
            }
        }

        persistToDisk()
        showBanner(
            "Chờ dữ liệu \(deferredCount) · Áp dụng \(appliedCount), Giữ an toàn \(conflictsCreatedCount) xung đột, Chặn \(duplicateBlockedCount) bản gửi trùng.",
            hex: conflictsCreatedCount > 0 ? "#F59E0B" : "#00A88F"
        )
    }

    func runGuidedF17FullScenario() {
        if activeAccount.notes.isEmpty {
            addNoteForCurrentAccount(
                bookTitle: "Hương Thời Gian",
                chapterLabel: "Chương 2 • Đoạn 5",
                quote: "Mùi trà sen sớm mai giữ lại nhịp thở chậm rãi của phố thị.",
                noteBody: "Ghi chú gốc trước khi hai máy mất mạng.",
                color: .teal
            )
        }
        guard let targetNote = activeAccount.notes.first else { return }
        selectedSyncNoteID = targetNote.id

        // 1. Go offline
        isNetworkOnline = false
        device1DraftText = "\(targetNote.noteText) — [iPhone 15 Pro sửa khi mất mạng: nhấn mạnh chi tiết hương trà]"
        device2DraftText = "\(targetNote.noteText) — [iPad Air sửa khi mất mạng: liên hệ ký ức mùa thu Hà Nội]"

        // 2. Both devices edit the same baseRevision while offline
        queueDeviceEdit(isDeviceOne: true)
        queueDeviceEdit(isDeviceOne: false)

        // 3. Re-send the exact same operation twice on both devices to verify idempotency
        resendLastOperationTwice(isDeviceOne: true)
        resendLastOperationTwice(isDeviceOne: false)

        // 4. Reconnect and run sync queue
        isNetworkOnline = true
        processSyncQueueNow()
    }

    func resolveConflict(_ conflictID: String, strategy: AcctConflictResolutionStrategy) {
        guard let confIdx = activeConflicts.firstIndex(where: { $0.id == conflictID && $0.accountID == activeAccountID }),
              let acctIdx = activeAccountIndex else {
            return
        }
        let conflict = activeConflicts[confIdx]
        guard let noteIdx = accounts[acctIdx].notes.firstIndex(where: {
            $0.id == conflict.noteID && $0.accountID == conflict.accountID
        }), accounts[acctIdx].notes[noteIdx].noteText == conflict.deviceAText else {
            showBanner("Ghi chú đã thay đổi hoặc chưa tải xong. Hai bản sửa vẫn được giữ lại.", hex: "#F59E0B")
            return
        }

        let currentRev = accounts[acctIdx].notes[noteIdx].revision

        switch strategy {
        case .mergeKeepBoth:
            let merged = "[\(conflict.deviceAName)]: \(conflict.deviceAText)\n\n[\(conflict.deviceBName)]: \(conflict.deviceBText)"
            accounts[acctIdx].notes[noteIdx].noteText = merged
            accounts[acctIdx].notes[noteIdx].deviceName = "Hợp nhất 2 thiết bị"
            accounts[acctIdx].notes[noteIdx].revision = currentRev + 1
            accounts[acctIdx].notes[noteIdx].updatedAt = Date()

        case .splitDuplicateNote:
            accounts[acctIdx].notes[noteIdx].noteText = conflict.deviceAText
            accounts[acctIdx].notes[noteIdx].deviceName = conflict.deviceAName
            accounts[acctIdx].notes[noteIdx].revision = currentRev + 1
            accounts[acctIdx].notes[noteIdx].updatedAt = Date()

            let companionCopy = AcctNoteRecord(
                id: "note-fork-\(UUID().uuidString.prefix(6))",
                accountID: activeAccountID,
                bookID: accounts[acctIdx].notes[noteIdx].bookID,
                bookTitle: conflict.bookTitle,
                chapterLabel: "\(conflict.chapterLabel) • Bản đối chiếu",
                highlightedText: conflict.highlightedText,
                noteText: conflict.deviceBText,
                color: .amber,
                deviceName: conflict.deviceBName,
                revision: 1,
                updatedAt: Date()
            )
            accounts[acctIdx].notes.insert(companionCopy, at: noteIdx + 1)

        case .keepDeviceAArchiveB:
            accounts[acctIdx].notes[noteIdx].noteText = conflict.deviceAText
            accounts[acctIdx].notes[noteIdx].deviceName = conflict.deviceAName
            accounts[acctIdx].notes[noteIdx].revision = currentRev + 1
            accounts[acctIdx].notes[noteIdx].updatedAt = Date()

        case .keepDeviceBArchiveA:
            accounts[acctIdx].notes[noteIdx].noteText = conflict.deviceBText
            accounts[acctIdx].notes[noteIdx].deviceName = conflict.deviceBName
            accounts[acctIdx].notes[noteIdx].revision = currentRev + 1
            accounts[acctIdx].notes[noteIdx].updatedAt = Date()
        }

        activeConflicts.remove(at: confIdx)
        recordSyncAudit(
            kind: .conflictResolved,
            title: "Đã xử lý xung đột '\(conflict.bookTitle)'",
            detail: "Chính sách áp dụng: \(strategy.title). Không mất dữ liệu nào."
        )
        syncSelectedNoteDrafts()
        persistToDisk()
        showBanner("Đã giải quyết xung đột theo lựa chọn: \(strategy.title).", hex: "#00A88F")
    }

    func restoreArchivedNoteVersion(_ snapshot: AcctNoteRevisionSnapshot) {
        guard let acctIdx = activeAccountIndex,
              let noteIdx = accounts[acctIdx].notes.firstIndex(where: { $0.id == snapshot.noteID }) else {
            showBanner("Không tìm thấy ghi chú gốc để khôi phục.", hex: "#EF4444")
            return
        }
        let current = accounts[acctIdx].notes[noteIdx]
        archiveNoteSnapshot(note: current, reason: "Lưu tự động trước khi khôi phục bản rev #\(snapshot.revision)")
        accounts[acctIdx].notes[noteIdx].noteText = snapshot.noteText
        accounts[acctIdx].notes[noteIdx].deviceName = "\(snapshot.deviceName) (Khôi phục)"
        accounts[acctIdx].notes[noteIdx].revision = current.revision + 1
        accounts[acctIdx].notes[noteIdx].updatedAt = Date()
        syncSelectedNoteDrafts()
        persistToDisk()
        showBanner("Đã khôi phục nội dung phiên bản rev #\(snapshot.revision).", hex: "#00A88F")
    }

    private func archiveNoteSnapshot(note: AcctNoteRecord, reason: String) {
        let entry = AcctNoteRevisionSnapshot(
            id: "arch-\(UUID().uuidString.prefix(8))",
            accountID: note.accountID,
            noteID: note.id,
            bookTitle: note.bookTitle,
            noteText: note.noteText,
            deviceName: note.deviceName,
            revision: note.revision,
            reasonLabel: reason,
            archivedAt: Date()
        )
        noteRevisionArchive.insert(entry, at: 0)
    }

    private func recordSyncAudit(kind: AcctSyncAuditKind, title: String, detail: String) {
        let event = AcctSyncAuditEvent(
            id: UUID().uuidString,
            accountID: activeAccountID,
            kind: kind,
            title: title,
            detail: detail,
            timestamp: Date()
        )
        syncAuditEvents.insert(event, at: 0)
    }

    // MARK: - F19 Profile, Settings & Sample Notifications Routing

    func updateActiveProfile(fullName: String, bio: String, avatarHex: String, avatarSymbol: String, dailyGoal: Int, categories: [BookCategory]) {
        guard let idx = activeAccountIndex else { return }
        let cleanName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty {
            accounts[idx].fullName = cleanName
        }
        accounts[idx].bio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        accounts[idx].avatarHex = avatarHex
        accounts[idx].avatarSymbol = avatarSymbol
        accounts[idx].dailyGoalMinutes = dailyGoal
        accounts[idx].favoriteCategories = categories
        appendHistoryToActiveAccount(
            title: "Cập nhật hồ sơ cá nhân",
            detail: "Mục tiêu đọc \(dailyGoal) phút/ngày",
            iconName: "person.text.rectangle"
        )
        persistToDisk()
        showBanner("Đã lưu hồ sơ của \(accounts[idx].fullName) vào bộ nhớ cục bộ.", hex: "#00A88F")
    }

    func setNotificationPermission(_ state: AcctNotificationPermissionState) {
        settings.notificationPermission = state
        persistToDisk()
        switch state {
        case .authorized:
            showBanner("Đã cấp quyền thông báo mẫu. Nhấn thông báo mẫu sẽ đi thẳng tới đúng điểm vào.", hex: "#00A88F")
        case .denied:
            showBanner("Đã từ chối quyền thông báo. Trạng thái từ chối được lưu bền vững sau khi đóng & mở lại app.", hex: "#EF4444")
        case .notDetermined:
            showBanner("Đã đặt quyền thông báo về trạng thái 'Chưa cấp quyền'.", hex: "#F59E0B")
        }
    }

    func handleSampleNotificationTap(_ item: AcctSampleNotificationItem, onOpenModal: (AcctModalSheet) -> Void) {
        guard settings.notificationPermission == .authorized else {
            let log = AcctNotificationRouteLog(
                id: UUID().uuidString,
            accountID: activeAccountID,
                notificationTitle: item.title,
                destinationSummary: "Đã chặn mở điểm vào do quyền thông báo = \(settings.notificationPermission.title)",
                entrySourceLabel: DetailEntrySource.notification.rawValue,
                wasAllowed: false,
                timestamp: Date()
            )
            notificationRouteLogs.insert(log, at: 0)
            persistToDisk()
            showBanner(
                "Quyền thông báo đang là '\(settings.notificationPermission.title)'. Hãy bật 'Đã cho phép' để mở điểm vào thông báo mẫu.",
                hex: "#EF4444"
            )
            return
        }

        let routeDescription: String
        switch item.targetKind {
        case .bookDetailFromNotification:
            guard let bookID = item.targetBookID, !bookID.isEmpty else {
                showBanner("Thông báo thiếu mã sách.", hex: "#EF4444")
                return
            }
            let route = AppRoute.bookDetail(bookID: bookID, source: .notification)
            routeDescription = "Mở Chi tiết sách (\(route.id)) • Nguồn: \(DetailEntrySource.notification.rawValue)"
            onOpenModal(.bookNotificationLanding(item))

        case .audiobookResumePlayer:
            routeDescription = "Mở Trình phát Sách nói #181818 • Nghệ Thuật Tỉnh Thức • Chương 3 @ 08:42"
            audioPreview = AcctMiniAudioPreviewState(
                isActive: true,
                isPlaying: true,
                bookID: "book-nghe-thuat-tinh-thuc",
                bookTitle: "Nghệ Thuật Tỉnh Thức",
                authorAndNarrator: "TS. Lê Hoàng Lan • Giọng đọc Minh Châu",
                chapterTitle: "Chương 3: Khoảng dừng ba giây",
                currentSeconds: 522,
                durationSeconds: 1455,
                playbackRate: settings.defaultPlaybackSpeed,
                entrySource: .notification,
                cover: item.cover
            )
            onOpenModal(.audioPlayerFull)

        case .vipPlanHighlight:
            guard let planID = item.targetPlanID, vipOfferings.contains(where: { $0.id == planID }) else {
                showBanner("Gói trong thông báo không còn khả dụng.", hex: "#EF4444")
                return
            }
            highlightedVIPPlanID = planID
            selectedSection = .vipCommerce
            routeDescription = "Mở tab VIP & Mua lẻ → Nổi bật gói \(highlightedVIPPlanID ?? "vip-3m")"

        case .syncConflictCenter:
            selectedSection = .syncConflicts
            routeDescription = "Mở tab Đồng bộ & Xung đột (F17)"
        }

        let log = AcctNotificationRouteLog(
            id: UUID().uuidString,
            accountID: activeAccountID,
            notificationTitle: item.title,
            destinationSummary: routeDescription,
            entrySourceLabel: DetailEntrySource.notification.rawValue,
            wasAllowed: true,
            timestamp: Date()
        )
        notificationRouteLogs.insert(log, at: 0)
        persistToDisk()
        showBanner("Điều hướng từ thông báo mẫu thành công: \(item.destinationBadge)", hex: "#00A88F")
    }

    func tickAudioPreview() {
        guard audioPreview.isActive && audioPreview.isPlaying else { return }
        let next = audioPreview.currentSeconds + audioPreview.playbackRate
        if next >= audioPreview.durationSeconds {
            audioPreview.currentSeconds = audioPreview.durationSeconds
            audioPreview.isPlaying = false
        } else {
            audioPreview.currentSeconds = next
        }
    }

    // MARK: - F20 VIP, Retail Purchases, Gift Vouchers & Idempotent Sandbox Checkout

    func startVIPCheckout(_ plan: AcctVIPPlanOffering) {
        if activeAccount.role == .guest {
            showBanner("Tài khoản Khách cần đăng nhập (Người dùng A/B/C/D) trước khi mua gói thử.", hex: "#F59E0B")
            return
        }
        let idem = "IDEM-VIP-\(UUID().uuidString.uppercased())"
        activeCheckout = AcctCheckoutSheetModel(
            id: UUID().uuidString,
            ownerID: activeAccountID,
            idempotencyKey: idem,
            kind: .vipSubscription,
            targetItemID: plan.id,
            itemTitle: plan.title,
            itemSubtitle: "\(plan.durationDays) ngày quyền Hội viên VIP • Tài khoản: \(activeAccount.fullName)",
            priceVND: plan.priceVND,
            durationDays: plan.durationDays,
            stage: .ready,
            statusMessage: "Sẵn sàng kiểm thử: Bạn có thể Hủy, Thử lỗi thanh toán rồi Thử lại thành công, hoặc Gửi trùng.",
            attemptCount: 0,
            duplicateBlockedCount: 0,
            receiptCode: nil,
            generatedGiftCode: nil
        )
    }

    func startRetailBookCheckout(_ book: AcctRetailBookOffering) {
        if activeAccount.role == .guest {
            showBanner("Khách chưa đăng nhập không thể mua lẻ. Hãy chọn Người dùng A/B/C/D.", hex: "#F59E0B")
            return
        }
        if activeAccount.purchasedBookIDs.contains(book.id) {
            showBanner("Tài khoản \(activeAccount.fullName) đã sở hữu cuốn '\(book.title)' — không mua trùng.", hex: "#00A88F")
            return
        }
        let idem = "IDEM-BOOK-\(UUID().uuidString.uppercased())"
        activeCheckout = AcctCheckoutSheetModel(
            id: UUID().uuidString,
            ownerID: activeAccountID,
            idempotencyKey: idem,
            kind: .retailBook,
            targetItemID: book.id,
            itemTitle: "Mua lẻ: \(book.title)",
            itemSubtitle: "\(book.format.shortLabel) • \(book.author) • Tài khoản: \(activeAccount.fullName)",
            priceVND: book.priceVND,
            durationDays: 0,
            stage: .ready,
            statusMessage: "Giao dịch mô phỏng nội bộ — Không phát sinh thanh toán tiền thật.",
            attemptCount: 0,
            duplicateBlockedCount: 0,
            receiptCode: nil,
            generatedGiftCode: nil
        )
    }

    func startGiftVoucherPurchaseCheckout() {
        if activeAccount.role == .guest {
            showBanner("Vui lòng chọn tài khoản đăng nhập trước khi tạo mã quà tặng thử.", hex: "#F59E0B")
            return
        }
        let idem = "IDEM-GIFT-\(UUID().uuidString.uppercased())"
        activeCheckout = AcctCheckoutSheetModel(
            id: UUID().uuidString,
            ownerID: activeAccountID,
            idempotencyKey: idem,
            kind: .giftVoucherPurchase,
            targetItemID: "gift-vip-14d",
            itemTitle: "Phiếu Quà tặng VIP 14 Ngày (Tặng bạn bè)",
            itemSubtitle: "Sinh mã quà tặng dùng 1 lần để đổi trên tài khoản khác (VD: Người dùng B)",
            priceVND: 29_000,
            durationDays: 14,
            stage: .ready,
            statusMessage: "Thanh toán mô phỏng cục bộ — không trừ tiền thật.",
            attemptCount: 0,
            duplicateBlockedCount: 0,
            receiptCode: nil,
            generatedGiftCode: nil
        )
    }

    func cancelActiveCheckout(eventID: String) {
        guard var checkout = activeCheckout,
              CheckoutScope.accepts(owner: checkout.ownerID, account: activeAccountID, current: checkout.id, event: eventID),
              checkout.stage != .cancelledClosed, checkout.stage != .succeededCompleted else { return }
        checkout.stage = .cancelledClosed
        checkout.statusMessage = "Bạn đã hủy giao dịch. Hệ thống KHÔNG ghi nhận mua, quyền tài khoản giữ nguyên."

        let record = AcctTransactionRecord(
            id: "tx-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            idempotencyKey: checkout.idempotencyKey,
            itemTitle: checkout.itemTitle,
            amountVND: checkout.priceVND,
            status: .cancelled,
            note: "Người dùng hủy giao dịch — không cấp quyền, không phát sinh biên lai.",
            receiptCode: nil,
            createdAt: Date()
        )
        transactions.insert(record, at: 0)
        activeCheckout = nil
        persistToDisk()
        showBanner("Đã hủy giao dịch '\(checkout.itemTitle)'. Không ghi nhận mua khi hủy.", hex: "#64748B")
    }

    func simulateCheckoutFailure(eventID: String) {
        guard var checkout = activeCheckout,
              CheckoutScope.accepts(owner: checkout.ownerID, account: activeAccountID, current: checkout.id, event: eventID),
              checkout.stage != .cancelledClosed else { return }
        if checkout.stage == .succeededCompleted {
            showBanner("Giao dịch này đã hoàn tất. Dùng nút 'Gửi lặp callback' để kiểm thử chống trùng.", hex: "#F59E0B")
            return
        }
        checkout.attemptCount += 1
        checkout.stage = .failedRetryable
        checkout.statusMessage = "Thanh toán thử thất bại (Lần #\(checkout.attemptCount) • Mã lỗi MOCK_GATEWAY_TIMEOUT). Chưa cấp quyền — bạn có thể nhấn 'Thử thanh toán lại (Thành công)'."
        activeCheckout = checkout

        let record = AcctTransactionRecord(
            id: "tx-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            idempotencyKey: checkout.idempotencyKey,
            itemTitle: checkout.itemTitle,
            amountVND: checkout.priceVND,
            status: .failed,
            note: "Lỗi cổng thanh toán mô phỏng (Lần thử #\(checkout.attemptCount)) — chưa mở quyền.",
            receiptCode: nil,
            createdAt: Date()
        )
        transactions.insert(record, at: 0)
        persistToDisk()
    }

    func completeCheckoutSuccessOrReplay(eventID: String) {
        guard var checkout = activeCheckout, let acctIdx = activeAccountIndex,
              CheckoutScope.accepts(owner: checkout.ownerID, account: activeAccountID, current: checkout.id, event: eventID),
              checkout.stage != .cancelledClosed else { return }
        checkout.attemptCount += 1

        // Strict Idempotency Guard: process duplicate transaction token ONLY ONCE
        if checkout.stage == .succeededCompleted || completedPaymentIdempotencyKeys.contains(checkout.idempotencyKey) {
            checkout.duplicateBlockedCount += 1
            checkout.statusMessage = "Phát hiện gửi trùng mã đối soát \(checkout.idempotencyKey) (Chặn lần #\(checkout.duplicateBlockedCount)). Hệ thống chỉ ghi nhận giao dịch đúng 1 lần duy nhất!"
            activeCheckout = checkout

            let dupRecord = AcctTransactionRecord(
                id: "tx-\(UUID().uuidString.prefix(8))",
                accountID: activeAccountID,
                idempotencyKey: checkout.idempotencyKey,
                itemTitle: checkout.itemTitle,
                amountVND: checkout.priceVND,
                status: .duplicateIgnored,
                note: "Bỏ qua callback thanh toán trùng mã \(checkout.idempotencyKey) — không cộng dồn quyền lần 2.",
                receiptCode: checkout.receiptCode,
                createdAt: Date()
            )
            transactions.insert(dupRecord, at: 0)
            persistToDisk()
            showBanner("Đã chặn xử lý trùng mã \(checkout.idempotencyKey): Quyền chỉ được cấp đúng 1 lần.", hex: "#F59E0B")
            return
        }

        // Also guard retail book already purchased
        if checkout.kind == .retailBook && accounts[acctIdx].purchasedBookIDs.contains(checkout.targetItemID) {
            checkout.duplicateBlockedCount += 1
            checkout.stage = .succeededCompleted
            checkout.statusMessage = "Sách này đã được ghi nhận sở hữu trên tài khoản — không mua trùng lần 2."
            activeCheckout = checkout
            persistToDisk()
            return
        }

        // First & only valid completion for this idempotencyKey
        completedPaymentIdempotencyKeys.append(checkout.idempotencyKey)
        let receipt = "RCPT-\(Int.random(in: 100_000...999_999))"
        var issuedGift: String? = nil

        switch checkout.kind {
        case .vipSubscription:
            let now = Date()
            let baseDate: Date
            if let existing = accounts[acctIdx].vipExpiryDate, existing > now {
                baseDate = existing
            } else {
                baseDate = now
            }
            let newExpiry = Calendar.current.date(byAdding: .day, value: checkout.durationDays, to: baseDate) ?? now.addingTimeInterval(Double(checkout.durationDays) * 86_400)
            accounts[acctIdx].role = .vipMember
            accounts[acctIdx].vipExpiryDate = newExpiry

        case .retailBook:
            accounts[acctIdx].purchasedBookIDs.append(checkout.targetItemID)
            if accounts[acctIdx].role == .trialReader {
                accounts[acctIdx].role = .purchasedOnly
            }
            if let book = retailOfferings.first(where: { $0.id == checkout.targetItemID }),
               !accounts[acctIdx].shelfBooks.contains(where: { $0.bookID == book.id }) {
                let addedShelf = AcctShelfBook(
                    id: "shelf-\(UUID().uuidString.prefix(6))",
                    accountID: activeAccountID,
                    bookID: book.id,
                    title: book.title,
                    author: book.author,
                    format: book.format,
                    category: book.category,
                    accessTier: book.accessTier,
                    progressLabel: "Mới mua lẻ • Sẵn sàng đọc",
                    completionFraction: 0.02,
                    lastOpenedAt: Date(),
                    cover: book.cover
                )
                accounts[acctIdx].shelfBooks.insert(addedShelf, at: 0)
            }

        case .giftVoucherPurchase:
            let code = "WAKA-TANG-\(UUID().uuidString)"
            issuedGift = code
            let voucher = AcctGeneratedGiftVoucher(
                id: UUID().uuidString,
                code: code,
                title: "Quà tặng VIP 14 Ngày",
                durationDaysVIP: checkout.durationDays,
                createdByAccountID: activeAccountID,
                redeemedByAccountID: nil,
                createdAt: Date()
            )
            generatedGiftVouchers.insert(voucher, at: 0)
        }

        checkout.stage = .succeededCompleted
        checkout.receiptCode = receipt
        checkout.generatedGiftCode = issuedGift
        checkout.statusMessage = checkout.attemptCount > 1
            ? "Thanh toán lại thành công ở lần thử #\(checkout.attemptCount)! Biên lai thử: \(receipt)."
            : "Thanh toán mô phỏng thành công! Biên lai thử: \(receipt)."
        activeCheckout = checkout

        let record = AcctTransactionRecord(
            id: "tx-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            idempotencyKey: checkout.idempotencyKey,
            itemTitle: checkout.itemTitle,
            amountVND: checkout.priceVND,
            status: .succeeded,
            note: checkout.attemptCount > 1
                ? "Thành công sau khi thử lại (Lần #\(checkout.attemptCount)) • Không thu tiền thật."
                : "Hoàn tất giao dịch thử nghiệm lần đầu • Không thu tiền thật.",
            receiptCode: receipt,
            createdAt: Date()
        )
        transactions.insert(record, at: 0)

        appendHistoryToActiveAccount(
            title: "Hoàn tất giao dịch thử: \(checkout.itemTitle)",
            detail: "Mã biên lai \(receipt) • \(acctFormatVND(checkout.priceVND))",
            iconName: "checkmark.seal.fill"
        )
        persistToDisk()
        showBanner("Đã kích hoạt '\(checkout.itemTitle)' cho \(accounts[acctIdx].fullName).", hex: "#00A88F")
    }

    func redeemMockGiftCode() {
        guard let acctIdx = activeAccountIndex else { return }
        if accounts[acctIdx].role == .guest {
            giftRedeemIsError = true
            giftRedeemBanner = "Khách cần đăng nhập tài khoản trước khi kích hoạt mã quà tặng."
            return
        }

        let normalized = giftCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else {
            giftRedeemIsError = true
            giftRedeemBanner = "Vui lòng nhập hoặc chọn một mã quà tặng thử nghiệm."
            return
        }

        if normalized == "WAKA-HET-HAN" {
            giftRedeemIsError = true
            giftRedeemBanner = "Mã 'WAKA-HET-HAN' đã quá hạn sử dụng trên dữ liệu thử — không cấp quyền."
            return
        }

        if let usedBy = redeemedGiftCodesByCode[normalized] {
            giftRedeemIsError = true
            giftRedeemBanner = "Mã '\(normalized)' đã được sử dụng trước đó (bởi \(usedBy)). Mỗi mã chỉ kích hoạt đúng 1 lần!"
            let dupRecord = AcctTransactionRecord(
                id: "tx-\(UUID().uuidString.prefix(8))",
                accountID: activeAccountID,
                idempotencyKey: "GIFT-\(normalized)",
                itemTitle: "Đổi mã quà tặng \(normalized)",
                amountVND: 0,
                status: .duplicateIgnored,
                note: "Từ chối đổi lại mã quà tặng đã kích hoạt.",
                receiptCode: nil,
                createdAt: Date()
            )
            transactions.insert(dupRecord, at: 0)
            persistToDisk()
            return
        }

        var grantSummary: String? = nil

        if normalized == "WAKA-VIP7-THU" {
            grantVIPDays(7, accountIndex: acctIdx)
            grantSummary = "Đã cộng 7 ngày Hội viên VIP thử nghiệm"
        } else if normalized == "WAKA-SACH-2026" {
            let giftBookID = "book-ban-do-tu-duy-viet"
            if !accounts[acctIdx].purchasedBookIDs.contains(giftBookID) {
                accounts[acctIdx].purchasedBookIDs.append(giftBookID)
            }
            if accounts[acctIdx].role == .trialReader {
                accounts[acctIdx].role = .purchasedOnly
            }
            grantSummary = "Đã mở khóa sách mua lẻ 'Bản Đồ Tư Duy Việt'"
        } else if let genIdx = generatedGiftVouchers.firstIndex(where: { $0.code.uppercased() == normalized }) {
            let days = generatedGiftVouchers[genIdx].durationDaysVIP
            generatedGiftVouchers[genIdx].redeemedByAccountID = activeAccountID
            grantVIPDays(days, accountIndex: acctIdx)
            grantSummary = "Đã kích hoạt Phiếu quà tặng +\(days) ngày VIP"
        }

        guard let summary = grantSummary else {
            giftRedeemIsError = true
            giftRedeemBanner = "Mã '\(normalized)' không tồn tại trong kho mã thử cục bộ."
            return
        }

        redeemedGiftCodesByCode[normalized] = accounts[acctIdx].fullName
        giftRedeemIsError = false
        giftRedeemBanner = "Kích hoạt thành công mã \(normalized): \(summary) cho \(accounts[acctIdx].fullName)!"
        giftCodeInput = ""

        let tx = AcctTransactionRecord(
            id: "tx-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            idempotencyKey: "GIFT-\(normalized)",
            itemTitle: "Mã quà tặng \(normalized)",
            amountVND: 0,
            status: .giftRedeemed,
            note: summary,
            receiptCode: "GIFT-\(normalized)",
            createdAt: Date()
        )
        transactions.insert(tx, at: 0)
        appendHistoryToActiveAccount(
            title: "Đổi mã quà tặng \(normalized)",
            detail: summary,
            iconName: "gift.fill"
        )
        persistToDisk()
        showBanner("\(summary)!", hex: "#00A88F")
    }

    private func grantVIPDays(_ days: Int, accountIndex: Int) {
        let now = Date()
        let base = (accounts[accountIndex].vipExpiryDate ?? now) > now ? (accounts[accountIndex].vipExpiryDate ?? now) : now
        accounts[accountIndex].vipExpiryDate = Calendar.current.date(byAdding: .day, value: days, to: base)
        accounts[accountIndex].role = .vipMember
    }

    private func appendHistoryToActiveAccount(title: String, detail: String, iconName: String) {
        guard let idx = activeAccountIndex else { return }
        let entry = AcctHistoryEntry(
            id: "hist-\(UUID().uuidString.prefix(8))",
            accountID: activeAccountID,
            title: title,
            detail: detail,
            iconName: iconName,
            timestamp: Date()
        )
        accounts[idx].history.insert(entry, at: 0)
    }

    // MARK: - Default Seed Data Builder

    private static func makeInitialAudioPreview() -> AcctMiniAudioPreviewState {
        AcctMiniAudioPreviewState(
            isActive: false,
            isPlaying: false,
            bookID: "book-nghe-thuat-tinh-thuc",
            bookTitle: "Nghệ Thuật Tỉnh Thức",
            authorAndNarrator: "TS. Lê Hoàng Lan • Giọng đọc Minh Châu",
            chapterTitle: "Chương 3: Khoảng dừng ba giây",
            currentSeconds: 522,
            durationSeconds: 1455,
            playbackRate: 1.0,
            entrySource: .notification,
            cover: AcctCoverPalette(
                primaryHex: "#1E3A5F",
                secondaryHex: "#0F172A",
                accentHex: "#38BDF8",
                symbolName: "headphones",
                editionLabel: "Sách nói"
            )
        )
    }

    private static func makeDefaultSnapshot() -> AcctPersistentSnapshot {
        let now = Date()

        let userA = AcctUserRecord(
            id: "acct-user-a",
            shortSlotLabel: "Người dùng A",
            fullName: "Nguyễn Minh Anh",
            phoneOrEmail: "0912 345 678 • minhanh@wakalocal.vn",
            bio: "Yêu văn học Việt đương đại, kiến trúc di sản và sách nói buổi tối.",
            avatarHex: "#00A88F",
            avatarSymbol: "crown.fill",
            role: .vipMember,
            vipExpiryDate: Calendar.current.date(byAdding: .day, value: 45, to: now),
            dailyGoalMinutes: 45,
            favoriteCategories: [.literature, .heritage, .skills],
            purchasedBookIDs: ["book-di-san-pho-co"],
            shelfBooks: [
                AcctShelfBook(
                    id: "shelf-a-1",
                    accountID: "acct-user-a",
                    bookID: "book-huong-thoi-gian",
                    title: "Hương Thời Gian",
                    author: "Nguyễn Nhật Minh",
                    format: .epub,
                    category: .literature,
                    accessTier: .vipIncluded,
                    progressLabel: "Chương 4/12 • Đoạn 14",
                    completionFraction: 0.38,
                    lastOpenedAt: now.addingTimeInterval(-1_800),
                    cover: AcctCoverPalette(
                        primaryHex: "#0A7B6A",
                        secondaryHex: "#062C26",
                        accentHex: "#14C8AC",
                        symbolName: "book.pages.fill",
                        editionLabel: "EPUB"
                    )
                ),
                AcctShelfBook(
                    id: "shelf-a-2",
                    accountID: "acct-user-a",
                    bookID: "book-nghe-thuat-tinh-thuc",
                    title: "Nghệ Thuật Tỉnh Thức",
                    author: "TS. Lê Hoàng Lan",
                    format: .audiobook,
                    category: .skills,
                    accessTier: .vipOrRetail,
                    progressLabel: "Chương 3/9 • 08:42",
                    completionFraction: 0.44,
                    lastOpenedAt: now.addingTimeInterval(-7_200),
                    cover: AcctCoverPalette(
                        primaryHex: "#1E3A5F",
                        secondaryHex: "#0F172A",
                        accentHex: "#38BDF8",
                        symbolName: "headphones",
                        editionLabel: "Sách nói"
                    )
                ),
                AcctShelfBook(
                    id: "shelf-a-3",
                    accountID: "acct-user-a",
                    bookID: "book-di-san-pho-co",
                    title: "Di Sản Phố Cổ Hà Nội",
                    author: "Nguyễn Bảo Châu",
                    format: .pdf,
                    category: .heritage,
                    accessTier: .vipOrRetail,
                    progressLabel: "Trang 18/54 • Khung 125%",
                    completionFraction: 0.33,
                    lastOpenedAt: now.addingTimeInterval(-26_000),
                    cover: AcctCoverPalette(
                        primaryHex: "#6B3E26",
                        secondaryHex: "#2C1810",
                        accentHex: "#F59E0B",
                        symbolName: "building.columns.fill",
                        editionLabel: "PDF"
                    )
                )
            ],
            notes: [
                AcctNoteRecord(
                    id: "note-a-1",
                    accountID: "acct-user-a",
                    bookID: "book-huong-thoi-gian",
                    bookTitle: "Hương Thời Gian",
                    chapterLabel: "Chương 2 • Đoạn 5",
                    highlightedText: "Mùi trà sen sớm mai giữ lại nhịp thở chậm rãi của phố thị giữa những đổi thay dồn dập.",
                    noteText: "Hình ảnh ẩn dụ rất tinh tế về ký ức Hà Nội, cần đọc đối chiếu với chương kết.",
                    color: .teal,
                    deviceName: "iPhone 15 Pro",
                    revision: 2,
                    updatedAt: now.addingTimeInterval(-3_600)
                ),
                AcctNoteRecord(
                    id: "note-a-2",
                    accountID: "acct-user-a",
                    bookID: "book-nghe-thuat-tinh-thuc",
                    bookTitle: "Nghệ Thuật Tỉnh Thức",
                    chapterLabel: "Chương 3 • Đoạn 2",
                    highlightedText: "Khoảng dừng ba giây trước khi phản ứng là ranh giới giữa thói quen và sự tự chủ.",
                    noteText: "Thực hành kỹ thuật 3 giây này trong các buổi họp nhóm đầu tuần.",
                    color: .amber,
                    deviceName: "iPad Air Phòng đọc",
                    revision: 1,
                    updatedAt: now.addingTimeInterval(-14_000)
                ),
                AcctNoteRecord(
                    id: "note-a-3",
                    accountID: "acct-user-a",
                    bookID: "book-di-san-pho-co",
                    bookTitle: "Di Sản Phố Cổ Hà Nội",
                    chapterLabel: "Trang 18 • Mặt cắt hiên",
                    highlightedText: "Tỷ lệ hiên nhà và sân trong tạo vùng đệm vi khí hậu tự nhiên cho mùa nồm ẩm.",
                    noteText: "Tư liệu quý cho bài viết về kiến trúc bản địa đồng bằng Bắc Bộ.",
                    color: .violet,
                    deviceName: "iPhone 15 Pro",
                    revision: 1,
                    updatedAt: now.addingTimeInterval(-42_000)
                )
            ],
            devices: [
                AcctDeviceSession(
                    id: "dev-a-1",
                    accountID: "acct-user-a",
                    deviceName: "iPhone 15 Pro (Thiết bị này)",
                    platformSummary: "iOS 17 • Phiên chính cục bộ",
                    authMethodLabel: "Khởi tạo mặc định",
                    isCurrentDevice: true,
                    lastActiveAt: now
                ),
                AcctDeviceSession(
                    id: "dev-a-2",
                    accountID: "acct-user-a",
                    deviceName: "iPad Air M2 — Phòng đọc",
                    platformSummary: "iPadOS 17 • Đồng bộ thử nghiệm",
                    authMethodLabel: "Mã QR dữ liệu thử",
                    isCurrentDevice: false,
                    lastActiveAt: now.addingTimeInterval(-5_400)
                )
            ],
            history: [
                AcctHistoryEntry(
                    id: "hist-a-1",
                    accountID: "acct-user-a",
                    title: "Đọc Chương 4 — Hương Thời Gian",
                    detail: "Lưu vị trí chuẩn tại Đoạn 14 • 18 phút đọc",
                    iconName: "book.fill",
                    timestamp: now.addingTimeInterval(-1_800)
                ),
                AcctHistoryEntry(
                    id: "hist-a-2",
                    accountID: "acct-user-a",
                    title: "Nghe Chương 3 — Nghệ Thuật Tỉnh Thức",
                    detail: "Dừng tại 08:42 • Tốc độ 1.0x",
                    iconName: "headphones",
                    timestamp: now.addingTimeInterval(-7_200)
                ),
                AcctHistoryEntry(
                    id: "hist-a-3",
                    accountID: "acct-user-a",
                    title: "Sở hữu mua lẻ: Di Sản Phố Cổ Hà Nội",
                    detail: "Quyền mở vĩnh viễn trên Người dùng A",
                    iconName: "bag.fill",
                    timestamp: now.addingTimeInterval(-86_400)
                )
            ]
        )

        let userB = AcctUserRecord(
            id: "acct-user-b",
            shortSlotLabel: "Người dùng B",
            fullName: "Trần Quốc Bảo",
            phoneOrEmail: "0987 654 321 • quocbao@wakalocal.vn",
            bio: "Tập trung nghiên cứu quản trị doanh nghiệp và truyện tranh lịch sử Việt.",
            avatarHex: "#6366F1",
            avatarSymbol: "briefcase.fill",
            role: .purchasedOnly,
            vipExpiryDate: nil,
            dailyGoalMinutes: 30,
            favoriteCategories: [.business, .comicArt],
            purchasedBookIDs: ["book-quan-tri-bien-dong"],
            shelfBooks: [
                AcctShelfBook(
                    id: "shelf-b-1",
                    accountID: "acct-user-b",
                    bookID: "book-quan-tri-bien-dong",
                    title: "Quản Trị Trong Biến Động",
                    author: "Đỗ Quang Huy",
                    format: .epub,
                    category: .business,
                    accessTier: .retailOnly,
                    progressLabel: "Chương 7/10 • Đoạn 8",
                    completionFraction: 0.72,
                    lastOpenedAt: now.addingTimeInterval(-2_400),
                    cover: AcctCoverPalette(
                        primaryHex: "#1D3557",
                        secondaryHex: "#0B132B",
                        accentHex: "#38BDF8",
                        symbolName: "chart.line.uptrend.xyaxis",
                        editionLabel: "Mua lẻ"
                    )
                ),
                AcctShelfBook(
                    id: "shelf-b-2",
                    accountID: "acct-user-b",
                    bookID: "book-dem-hoi-long-thanh",
                    title: "Đêm Hội Long Thành",
                    author: "Nhóm Họa Sĩ Sông Hồng",
                    format: .comic,
                    category: .comicArt,
                    accessTier: .free,
                    progressLabel: "Chương 2/5 • Khung tranh 11",
                    completionFraction: 0.40,
                    lastOpenedAt: now.addingTimeInterval(-19_000),
                    cover: AcctCoverPalette(
                        primaryHex: "#7C2D12",
                        secondaryHex: "#3B0764",
                        accentHex: "#FB923C",
                        symbolName: "photo.stack.fill",
                        editionLabel: "Truyện tranh"
                    )
                )
            ],
            notes: [
                AcctNoteRecord(
                    id: "note-b-1",
                    accountID: "acct-user-b",
                    bookID: "book-quan-tri-bien-dong",
                    bookTitle: "Quản Trị Trong Biến Động",
                    chapterLabel: "Chương 7 • Đoạn 8",
                    highlightedText: "Thanh khoản dự phòng không phải chi phí nhàn rỗi, mà là quyền tự quyết khi chu kỳ đổi chiều.",
                    noteText: "Ghi chú riêng của Quốc Bảo: Đưa nguyên tắc dự phòng 6 tháng vào kế hoạch năm.",
                    color: .coral,
                    deviceName: "iPhone 14 — Quốc Bảo",
                    revision: 1,
                    updatedAt: now.addingTimeInterval(-4_500)
                ),
                AcctNoteRecord(
                    id: "note-b-2",
                    accountID: "acct-user-b",
                    bookID: "book-dem-hoi-long-thanh",
                    bookTitle: "Đêm Hội Long Thành",
                    chapterLabel: "Chương 2 • Khung 11",
                    highlightedText: "Ánh đuốc phản chiếu trên mặt nước bến Đông Bộ Đầu.",
                    noteText: "Phối màu tương phản nóng - lạnh rất ấn tượng.",
                    color: .amber,
                    deviceName: "iPhone 14 — Quốc Bảo",
                    revision: 1,
                    updatedAt: now.addingTimeInterval(-20_000)
                )
            ],
            devices: [
                AcctDeviceSession(
                    id: "dev-b-1",
                    accountID: "acct-user-b",
                    deviceName: "iPhone 14 — Máy Quốc Bảo (Thiết bị này)",
                    platformSummary: "iOS 17 • TP. Hồ Chí Minh",
                    authMethodLabel: "OTP dữ liệu thử",
                    isCurrentDevice: true,
                    lastActiveAt: now.addingTimeInterval(-900)
                )
            ],
            history: [
                AcctHistoryEntry(
                    id: "hist-b-1",
                    accountID: "acct-user-b",
                    title: "Đọc Chương 7 — Quản Trị Trong Biến Động",
                    detail: "Tiến độ 72% trên tài khoản Quốc Bảo",
                    iconName: "chart.bar.doc.horizontal",
                    timestamp: now.addingTimeInterval(-2_400)
                ),
                AcctHistoryEntry(
                    id: "hist-b-2",
                    accountID: "acct-user-b",
                    title: "Xem Truyện tranh — Đêm Hội Long Thành",
                    detail: "Khung tranh 11 • Cuộn dọc mượt",
                    iconName: "photo.on.rectangle",
                    timestamp: now.addingTimeInterval(-19_000)
                )
            ]
        )

        let userC = AcctUserRecord(
            id: "acct-user-c",
            shortSlotLabel: "Hết hạn VIP",
            fullName: "Lê Thu Hà",
            phoneOrEmail: "0903 112 233 • thuha@wakalocal.vn",
            bio: "Tài khoản mẫu dùng để kiểm thử trạng thái Hội viên VIP đã hết hạn (F05/F16/F20).",
            avatarHex: "#F59E0B",
            avatarSymbol: "clock.badge.exclamationmark.fill",
            role: .expiredMember,
            vipExpiryDate: Calendar.current.date(byAdding: .day, value: -10, to: now),
            dailyGoalMinutes: 20,
            favoriteCategories: [.literature, .skills],
            purchasedBookIDs: [],
            shelfBooks: [
                AcctShelfBook(
                    id: "shelf-c-1",
                    accountID: "acct-user-c",
                    bookID: "book-huong-thoi-gian",
                    title: "Hương Thời Gian",
                    author: "Nguyễn Nhật Minh",
                    format: .epub,
                    category: .literature,
                    accessTier: .vipIncluded,
                    progressLabel: "Chương 1/12 (Đọc thử • Cần gia hạn VIP)",
                    completionFraction: 0.12,
                    lastOpenedAt: now.addingTimeInterval(-120_000),
                    cover: AcctCoverPalette(
                        primaryHex: "#0A7B6A",
                        secondaryHex: "#062C26",
                        accentHex: "#14C8AC",
                        symbolName: "book.pages.fill",
                        editionLabel: "EPUB"
                    )
                )
            ],
            notes: [
                AcctNoteRecord(
                    id: "note-c-1",
                    accountID: "acct-user-c",
                    bookID: "book-huong-thoi-gian",
                    bookTitle: "Hương Thời Gian",
                    chapterLabel: "Chương 1 • Đoạn 2",
                    highlightedText: "Những con ngõ nhỏ lưu giữ mùa thu rất lâu.",
                    noteText: "Ghi chú của Thu Hà vẫn giữ nguyên dù gói VIP đã hết hạn.",
                    color: .violet,
                    deviceName: "iPhone 13 mini",
                    revision: 1,
                    updatedAt: now.addingTimeInterval(-150_000)
                )
            ],
            devices: [
                AcctDeviceSession(
                    id: "dev-c-1",
                    accountID: "acct-user-c",
                    deviceName: "iPhone 13 mini (Thiết bị này)",
                    platformSummary: "iOS 17 • Đà Nẵng",
                    authMethodLabel: "OTP dữ liệu thử",
                    isCurrentDevice: true,
                    lastActiveAt: now.addingTimeInterval(-80_000)
                )
            ],
            history: [
                AcctHistoryEntry(
                    id: "hist-c-1",
                    accountID: "acct-user-c",
                    title: "Gói Hội viên VIP hết hạn",
                    detail: "Chuyển về quyền đọc chương mẫu, bảo toàn toàn bộ ghi chú cũ",
                    iconName: "exclamationmark.triangle.fill",
                    timestamp: now.addingTimeInterval(-864_000)
                )
            ]
        )

        let userD = AcctUserRecord(
            id: "acct-user-d",
            shortSlotLabel: "Đọc thử",
            fullName: "Phạm Hoàng Nam",
            phoneOrEmail: "0938 998 877 • hoangnam@wakalocal.vn",
            bio: "Tài khoản thành viên mới dùng kiểm thử trạng thái Đọc thử miễn phí.",
            avatarHex: "#14C8AC",
            avatarSymbol: "sparkles",
            role: .trialReader,
            vipExpiryDate: nil,
            dailyGoalMinutes: 15,
            favoriteCategories: [.skills, .children],
            purchasedBookIDs: [],
            shelfBooks: [],
            notes: [],
            devices: [
                AcctDeviceSession(
                    id: "dev-d-1",
                    accountID: "acct-user-d",
                    deviceName: "iPad Gen 10 (Thiết bị này)",
                    platformSummary: "iPadOS 17 • Cần Thơ",
                    authMethodLabel: "Đăng ký thử",
                    isCurrentDevice: true,
                    lastActiveAt: now
                )
            ],
            history: [
                AcctHistoryEntry(
                    id: "hist-d-1",
                    accountID: "acct-user-d",
                    title: "Khởi tạo tài khoản Đọc thử",
                    detail: "Mở các sách miễn phí và chương mẫu công khai",
                    iconName: "sparkles",
                    timestamp: now.addingTimeInterval(-3_600)
                )
            ]
        )

        let guestUser = AcctUserRecord(
            id: "acct-guest",
            shortSlotLabel: "Khách",
            fullName: "Khách tham quan",
            phoneOrEmail: "Chưa đăng nhập • Phiên khách cục bộ",
            bio: "Trạng thái Khách (F05/F16): Không mở nhầm sách khóa, yêu cầu đăng nhập trước khi mua gói.",
            avatarHex: "#64748B",
            avatarSymbol: "person.crop.circle.badge.questionmark",
            role: .guest,
            vipExpiryDate: nil,
            dailyGoalMinutes: 15,
            favoriteCategories: [.all],
            purchasedBookIDs: [],
            shelfBooks: [],
            notes: [],
            devices: [],
            history: []
        )

        let seedTransactions: [AcctTransactionRecord] = [
            AcctTransactionRecord(
                id: "tx-seed-a1",
                accountID: "acct-user-a",
                idempotencyKey: "SEED-A-VIP3M",
                itemTitle: "Hội viên VIP 3 Tháng",
                amountVND: 99_000,
                status: .succeeded,
                note: "Dữ liệu mẫu ban đầu của Người dùng A • Không giao dịch tiền thật.",
                receiptCode: "RCPT-104829",
                createdAt: now.addingTimeInterval(-380_000)
            ),
            AcctTransactionRecord(
                id: "tx-seed-b1",
                accountID: "acct-user-b",
                idempotencyKey: "SEED-B-BOOK1",
                itemTitle: "Mua lẻ: Quản Trị Trong Biến Động",
                amountVND: 85_000,
                status: .succeeded,
                note: "Dữ liệu mẫu ban đầu của Người dùng B • Không giao dịch tiền thật.",
                receiptCode: "RCPT-208512",
                createdAt: now.addingTimeInterval(-250_000)
            )
        ]

        return AcctPersistentSnapshot(
            activeAccountID: "acct-user-a",
            accounts: [userA, userB, userC, userD, guestUser],
            isNetworkOnline: true,
            pendingSyncOps: [],
            processedIdempotencyKeys: ["SEED-A-VIP3M", "SEED-B-BOOK1"],
            activeConflicts: [],
            noteRevisionArchive: [],
            syncAuditEvents: [],
            settings: AcctAppSettings(
                readerPreferences: ReaderPreferences(),
                wifiOnlyDownload: true,
                autoCleanupFinishedDownloads: false,
                audioQuality: .high128,
                autoplayNextChapter: true,
                defaultPlaybackSpeed: 1.0,
                highContrastMode: false,
                reduceMotionEffects: false,
                notificationPermission: .authorized,
                notifyDailyReadingReminder: true,
                notifyNewReleases: true,
                notifyVIPOffers: true,
                notifySyncConflicts: true,
                reminderHour: 21,
                reminderMinute: 0,
                lastPersistedAt: now
            ),
            notificationRouteLogs: [],
            transactions: seedTransactions,
            completedPaymentIdempotencyKeys: ["SEED-A-VIP3M", "SEED-B-BOOK1"],
            redeemedGiftCodesByCode: [:],
            generatedGiftVouchers: [],
            lastIsolationReport: nil,
            simulatedAppRelaunchCount: 0
        )
    }
}

// MARK: - Public Module Entry View

enum ProfileLink {
    static let ids = ["acct-user-a": "userA", "acct-user-b": "userB",
                      "acct-user-c": "userExpired", "acct-user-d": "userTrial",
                      "acct-guest": "guest"]
    static func local(_ core: String) -> String? {
        ids.first(where: { $0.value == core })?.key
    }
}

struct AccountView: View {
    @EnvironmentObject private var session: AppState

    private func alignProfile(_ core: String) {
        guard let local = ProfileLink.local(core), local != controller.activeAccountID else { return }
        controller.switchAccount(to: local, methodNote: "Đồng bộ hồ sơ ứng dụng")
    }
    @StateObject private var controller = AcctController()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var activeModal: AcctModalSheet? = nil
    @State private var showFactoryResetConfirmation: Bool = false

    private let audioTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    init() {}

    private var isRegularWidth: Bool {
        horizontalSizeClass == .regular
    }

    private var shouldReduceMotion: Bool {
        systemReduceMotion || controller.settings.reduceMotionEffects
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            WakaTheme.pageBackground
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    topNavigationHeader
                    if let banner = controller.statusBannerText {
                        AcctToastBannerView(
                            message: banner,
                            accentHex: controller.statusBannerToneHex,
                            onDismiss: { controller.statusBannerText = nil }
                        )
                    }
                    activeAccountHeroCard
                    sectionSelectorBar
                    activeSectionContent
                }
                .padding(.horizontal, isRegularWidth ? 28 : 16)
                .padding(.top, 12)
                .padding(.bottom, controller.audioPreview.isActive ? 112 : 36)
                .frame(maxWidth: 1120)
                .frame(maxWidth: .infinity)
            }
            .clipped()

            if controller.audioPreview.isActive {
                AcctDarkMiniPlayerBar(
                    state: controller.audioPreview,
                    onTogglePlay: {
                        controller.audioPreview.isPlaying.toggle()
                    },
                    onOpenFull: {
                        activeModal = .audioPlayerFull
                    },
                    onClose: {
                        controller.audioPreview.isPlaying = false
                        controller.audioPreview.isActive = false
                    }
                )
                .padding(.horizontal, isRegularWidth ? 28 : 12)
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(shouldReduceMotion ? nil : .easeInOut(duration: 0.22), value: controller.selectedSection)
        .animation(shouldReduceMotion ? nil : .easeInOut(duration: 0.22), value: controller.audioPreview.isActive)
        .onAppear { alignProfile(session.activeAccountID) }
        .onChange(of: session.activeAccountID) { _, id in
            alignProfile(id)
        }
        .onChange(of: controller.activeAccountID) { _, id in
            guard let core = ProfileLink.ids[id], core != session.activeAccountID else { return }
            session.switchAccount(to: core)
        }
        .onReceive(audioTimer) { _ in
            controller.tickAudioPreview()
        }
        .sheet(item: $activeModal) { modal in
            switch modal {
            case let .authSwitcher(initialTab):
                AcctAuthSwitcherSheet(controller: controller, initialTab: initialTab)
            case .profileEditor:
                AcctProfileEditorSheet(controller: controller)
            case .addNoteComposer:
                AcctAddNoteSheet(controller: controller)
            case let .bookNotificationLanding(item):
                AcctNotificationBookLandingSheet(controller: controller, item: item)
            case .audioPlayerFull:
                AcctDarkFullAudioPlayerSheet(controller: controller)
            }
        }
        .sheet(item: $controller.activeCheckout) { checkout in
            AcctSandboxCheckoutSheet(controller: controller, checkout: checkout)
        }
        .alert("Khôi phục dữ liệu thử ban đầu?", isPresented: $showFactoryResetConfirmation) {
            Button("Hủy", role: .cancel) {}
            Button("Khôi phục mặc định", role: .destructive) {
                controller.resetAllMockDataToFactory()
            }
        } message: {
            Text("Toàn bộ tài khoản A/B, hàng đợi đồng bộ, cài đặt và lịch sử giao dịch thử sẽ trở về trạng thái chuẩn ban đầu.")
        }
    }

    // MARK: - Top Header & Hero Card

    private var topNavigationHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Tài khoản & Trung tâm Cá nhân")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Text("CỤC BỘ")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(WakaTheme.teal.opacity(0.16))
                        .foregroundStyle(WakaTheme.teal)
                        .clipShape(Capsule())
                }
                Text("Dữ liệu & thanh toán mô phỏng nội bộ • Không kết nối dịch vụ thật")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
            }

            Spacer(minLength: 8)

            Button {
                controller.setSimulatedNetwork(online: !controller.isNetworkOnline)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: controller.isNetworkOnline ? "wifi" : "wifi.slash")
                        .font(.caption.weight(.semibold))
                    Text(controller.isNetworkOnline ? "Trực tuyến" : "Mất mạng")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    (controller.isNetworkOnline ? WakaTheme.teal : WakaTheme.coral)
                        .opacity(0.15)
                )
                .foregroundStyle(controller.isNetworkOnline ? WakaTheme.teal : WakaTheme.coral)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(controller.isNetworkOnline ? "Trạng thái mạng mô phỏng: Trực tuyến" : "Trạng thái mạng mô phỏng: Mất mạng")
            .accessibilityHint("Chạm để chuyển đổi chế độ mạng phục vụ kiểm thử đồng bộ")

            Menu {
                Button {
                    controller.simulateCloseAndRelaunchFromDisk()
                } label: {
                    Label("Mô phỏng đóng & mở lại app", systemImage: "arrow.clockwise.circle")
                }
                Button {
                    controller.runAutomatedABAIsolationAudit()
                    controller.selectedSection = .accountDevices
                } label: {
                    Label("Chạy kiểm thử A → B → A (F16)", systemImage: "checkmark.shield")
                }
                Button {
                    controller.runGuidedF17FullScenario()
                    controller.selectedSection = .syncConflicts
                } label: {
                    Label("Chạy kịch bản xung đột & gửi trùng (F17)", systemImage: "arrow.triangle.branch")
                }
                Divider()
                Button(role: .destructive) {
                    showFactoryResetConfirmation = true
                } label: {
                    Label("Khôi phục dữ liệu mẫu ban đầu", systemImage: "arrow.counterclockwise")
                }
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.title3)
                    .foregroundStyle(WakaTheme.teal)
                    .frame(width: 38, height: 38)
            }
            .accessibilityLabel("Tác vụ kiểm thử nhanh")
        }
    }

    private var activeAccountHeroCard: some View {
        let account = controller.activeAccount
        let isVIP = account.role == .vipMember

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: account.avatarHex), WakaTheme.playerDark],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 60, height: 60)
                        .overlay(
                            Circle()
                                .strokeBorder(isVIP ? WakaTheme.vipGold : Color.white.opacity(0.28), lineWidth: 2)
                        )
                    Image(systemName: account.avatarSymbol)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(account.shortSlotLabel.uppercased())
                            .font(.caption2.weight(.heavy))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.16))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())

                        AcctRoleBadgeView(role: account.role)
                    }

                    Text(account.fullName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)

                    Text(account.phoneOrEmail)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.82))

                    if let expiry = account.vipExpiryDate {
                        Text(
                            account.role == .expiredMember
                                ? "Hội viên VIP đã hết hạn ngày \(acctFormatDayOnly(expiry))"
                                : "Hạn Hội viên VIP: \(acctFormatDayOnly(expiry))"
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(account.role == .expiredMember ? Color(hex: "#FCA5A5") : WakaTheme.vipGold)
                    }
                }

                Spacer(minLength: 4)
            }

            if !account.bio.isEmpty {
                Text(account.bio)
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineLimit(2)
            }

            // Live per-account partition metrics (F16 immediate visual proof)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: isRegularWidth ? 4 : 2),
                spacing: 8
            ) {
                AcctHeroMetricTile(
                    title: "Tủ sách riêng",
                    value: "\(account.shelfBooks.count) cuốn",
                    icon: "books.vertical.fill"
                )
                AcctHeroMetricTile(
                    title: "Ghi chú riêng",
                    value: "\(account.notes.count) mục",
                    icon: "highlighter"
                )
                AcctHeroMetricTile(
                    title: "Mua lẻ & Thiết bị",
                    value: "\(account.purchasedBookIDs.count) sách • \(account.devices.count) máy",
                    icon: "checkmark.Lock.fill".replacingOccurrences(of: "Lock", with: "shield")
                )
                AcctHeroMetricTile(
                    title: "Lịch sử riêng",
                    value: "\(account.history.count) hoạt động",
                    icon: "clock.arrow.circlepath"
                )
            }

            HStack(spacing: 10) {
                Button {
                    activeModal = .authSwitcher(initialTab: 0)
                } label: {
                    Label("Đổi tài khoản / OTP / QR", systemImage: "arrow.left.arrow.right.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(WakaTheme.teal)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    activeModal = .profileEditor
                } label: {
                    Label("Sửa hồ sơ", systemImage: "square.and.pencil")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.14))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                if account.role != .vipMember {
                    Button {
                        controller.selectedSection = .vipCommerce
                    } label: {
                        Label("Gói VIP", systemImage: "crown.fill")
                            .font(.footnote.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(WakaTheme.vipGold)
                            .foregroundStyle(Color(hex: "#1A1A1A"))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [
                    WakaTheme.playerDark,
                    Color(hex: "#123832"),
                    WakaTheme.playerElevated
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(isVIP ? WakaTheme.vipGold.opacity(0.55) : WakaTheme.playerBorder, lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var sectionSelectorBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(AcctSectionTab.allCases) { section in
                        let isSelected = controller.selectedSection == section
                        let badgeCount = sectionBadgeCount(for: section)

                        Button {
                            controller.selectedSection = section
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: section.iconName)
                                    .font(.subheadline.weight(.semibold))
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 5) {
                                        Text(section.title)
                                            .font(.subheadline.weight(.bold))
                                            .lineLimit(1)
                                        if badgeCount > 0 {
                                            Text("\(badgeCount)")
                                                .font(.caption2.weight(.heavy))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(isSelected ? Color.white.opacity(0.24) : WakaTheme.coral)
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(section.subtitleCode)
                                        .font(.caption2)
                                        .opacity(0.82)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(isSelected ? WakaTheme.teal : WakaTheme.cardBackground)
                            .foregroundStyle(isSelected ? Color.white : WakaTheme.primaryText)
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? WakaTheme.tealBright : Color.primary.opacity(0.08),
                                        lineWidth: 1
                                    )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                        .accessibilityIdentifier(section.accessibilityIdentifier)
                        .id(section)
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear {
                if controller.selectedSection != .accountDevices {
                    proxy.scrollTo(controller.selectedSection, anchor: .center)
                }
            }
            .onChange(of: controller.selectedSection) { _, newSection in
                if shouldReduceMotion {
                    proxy.scrollTo(newSection, anchor: .center)
                } else {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(newSection, anchor: .center)
                    }
                }
            }
        }
    }

    private func sectionBadgeCount(for tab: AcctSectionTab) -> Int {
        switch tab {
        case .accountDevices:
            return 0
        case .syncConflicts:
            return controller.currentAccountConflicts.count + controller.currentAccountPendingOps.count
        case .profileSettings:
            return controller.settings.notificationPermission == .denied ? 1 : 0
        case .vipCommerce:
            return 0
        }
    }

    @ViewBuilder
    private var activeSectionContent: some View {
        switch controller.selectedSection {
        case .accountDevices:
            AcctF16AccountDevicesSection(
                controller: controller,
                isRegularWidth: isRegularWidth,
                onOpenModal: { activeModal = $0 }
            )
        case .syncConflicts:
            AcctF17SyncConflictSection(
                controller: controller,
                isRegularWidth: isRegularWidth,
                onOpenAddNote: { activeModal = .addNoteComposer }
            )
        case .profileSettings:
            AcctF19ProfileSettingsSection(
                controller: controller,
                isRegularWidth: isRegularWidth,
                onOpenModal: { activeModal = $0 }
            )
        case .vipCommerce:
            AcctF20VIPCommerceSection(
                controller: controller,
                isRegularWidth: isRegularWidth
            )
        }
    }
}

// MARK: - F16 Section View: Accounts, Devices, QR/OTP & Partition Isolation

fileprivate struct AcctF16AccountDevicesSection: View {
    @ObservedObject var controller: AcctController
    let isRegularWidth: Bool
    let onOpenModal: (AcctModalSheet) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            quickAccountSwitcherCard
            isolationAuditCard
            partitionedShelfAndNotesCard
            accessMatrixCard
            devicesAndHistoryCard
        }
    }

    private var quickAccountSwitcherCard: some View {
        AcctCardContainer(
            title: "Chuyển đổi Người dùng & Trạng thái Quyền (F16 / F05)",
            subtitle: "Đổi Người dùng A → Người dùng B → Người dùng A trên dữ liệu thử. Tủ sách, ghi chú, quyền và lịch sử tách biệt tuyệt đối.",
            iconName: "person.2.crop.square.stack.fill",
            accent: WakaTheme.teal
        ) {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: isRegularWidth ? 3 : 1),
                    spacing: 10
                ) {
                    ForEach(controller.accounts) { acct in
                        let isCurrent = acct.id == controller.activeAccountID
                        Button {
                            controller.switchAccount(
                                to: acct.id,
                                methodNote: "Chuyển nhanh trên bảng điều khiển F16"
                            )
                        } label: {
                            HStack(spacing: 11) {
                                Circle()
                                    .fill(Color(hex: acct.avatarHex))
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Image(systemName: acct.avatarSymbol)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(acct.shortSlotLabel)
                                            .font(.caption2.weight(.heavy))
                                            .foregroundStyle(WakaTheme.teal)
                                        Text("• \(acct.role.displayTitle)")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Text(acct.fullName)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                        .lineLimit(1)
                                    Text("Tủ sách: \(acct.shelfBooks.count) • Ghi chú: \(acct.notes.count) • Mua: \(acct.purchasedBookIDs.count)")
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }

                                Spacer(minLength: 4)

                                Image(systemName: isCurrent ? "checkmark.circle.fill" : "arrow.right.circle")
                                    .font(.title3)
                                    .foregroundStyle(isCurrent ? WakaTheme.teal : WakaTheme.secondaryText.opacity(0.6))
                            }
                            .padding(11)
                            .background(isCurrent ? WakaTheme.teal.opacity(0.11) : WakaTheme.pageBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(isCurrent ? WakaTheme.teal : Color.primary.opacity(0.08), lineWidth: isCurrent ? 1.5 : 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(acct.shortSlotLabel) \(acct.fullName), vai trò \(acct.role.displayTitle)")
                        .accessibilityValue(isCurrent ? "Đang hoạt động" : "Chạm để chuyển sang tài khoản này")
                        .accessibilityIdentifier("acct-switch-" + acct.id)
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        onOpenModal(.authSwitcher(initialTab: 1))
                    } label: {
                        Label("Đăng nhập OTP thử", systemImage: "number.square.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(WakaTheme.teal.opacity(0.14))
                            .foregroundStyle(WakaTheme.teal)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        onOpenModal(.authSwitcher(initialTab: 2))
                    } label: {
                        Label("Mã QR dữ liệu thử", systemImage: "qrcode.viewfinder")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(WakaTheme.indigo.opacity(0.14))
                            .foregroundStyle(WakaTheme.indigo)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var isolationAuditCard: some View {
        AcctCardContainer(
            title: "Đối soát Cô lập Dữ liệu A → B → A",
            subtitle: "Kiểm chứng tự động hoặc thủ công việc chuyển từ Người dùng A sang Người dùng B rồi quay lại Người dùng A.",
            iconName: "checkmark.shield.fill",
            accent: WakaTheme.tealDeep
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    controller.runAutomatedABAIsolationAudit()
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Chạy kiểm chứng tự động: Người dùng A → Người dùng B → Người dùng A")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(WakaTheme.teal)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)

                if let report = controller.lastIsolationReport {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: report.allPassed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                                .foregroundStyle(report.allPassed ? WakaTheme.teal : WakaTheme.coral)
                            Text(report.allPassed ? "ĐẠT CHUẨN F16: Không rò rỉ dữ liệu giữa A và B" : "Cảnh báo sai lệch phân vùng")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                            Spacer()
                            Text(acctFormatDateShort(report.verifiedAt))
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }

                        ForEach(report.rows) { row in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(row.dimension)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Spacer()
                                    Text(row.passed ? "KHỚP 100%" : "LỖI")
                                        .font(.caption2.weight(.heavy))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background((row.passed ? WakaTheme.teal : WakaTheme.coral).opacity(0.16))
                                        .foregroundStyle(row.passed ? WakaTheme.teal : WakaTheme.coral)
                                        .clipShape(Capsule())
                                }
                                Text("\(row.summaryAInitial)  →  \(row.summaryBDuringSwitch)  →  \(row.summaryARestored)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            .padding(9)
                            .background(WakaTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                } else {
                    Text("Chưa chạy biên bản tự động trong phiên này. Bạn có thể bấm nút trên hoặc tự chuyển đổi qua lại giữa các thẻ tài khoản để kiểm tra trực quan bên dưới.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
            }
        }
    }

    private var partitionedShelfAndNotesCard: some View {
        let user = controller.activeAccount

        return AcctCardContainer(
            title: "Tủ sách & Ghi chú riêng của \(user.fullName)",
            subtitle: "Mọi mục dưới đây gắn chặt với mã định danh '\(user.id)'. Thêm ghi chú mới ở đây sẽ chỉ thuộc về \(user.fullName).",
            iconName: "books.vertical.circle.fill",
            accent: WakaTheme.teal
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Tủ sách đang đọc (\(user.shelfBooks.count))")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Spacer()
                }

                if user.shelfBooks.isEmpty {
                    AcctEmptyHintBox(
                        icon: "books.vertical",
                        text: "\(user.fullName) hiện chưa lưu đầu sách nào trong tủ sách riêng."
                    )
                } else {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: isRegularWidth ? 2 : 1),
                        spacing: 10
                    ) {
                        ForEach(user.shelfBooks) { item in
                            HStack(spacing: 12) {
                                AcctMiniBookCoverView(
                                    title: item.title,
                                    palette: item.cover,
                                    width: 52,
                                    height: 74
                                )
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(item.format.shortLabel)
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(WakaTheme.teal.opacity(0.14))
                                            .foregroundStyle(WakaTheme.teal)
                                            .clipShape(Capsule())
                                        Text(item.accessTier.badgeTitle)
                                            .font(.caption2)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Text(item.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                        .lineLimit(1)
                                    Text(item.progressLabel)
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                    ProgressView(value: item.completionFraction)
                                        .tint(WakaTheme.teal)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(10)
                            .background(WakaTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }

                Divider()

                HStack {
                    Text("Ghi chú & Đánh dấu riêng (\(user.notes.count))")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Spacer()
                    Button {
                        onOpenModal(.addNoteComposer)
                    } label: {
                        Label("Thêm ghi chú riêng", systemImage: "plus.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                    }
                    .buttonStyle(.plain)
                }

                if user.notes.isEmpty {
                    AcctEmptyHintBox(
                        icon: "highlighter",
                        text: "Chưa có ghi chú nào cho \(user.fullName). Nhấn 'Thêm ghi chú riêng' để kiểm thử tính cô lập giữa các tài khoản."
                    )
                } else {
                    ForEach(user.notes) { note in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Circle()
                                    .fill(Color(hex: note.color.hex))
                                    .frame(width: 9, height: 9)
                                Text("\(note.bookTitle) • \(note.chapterLabel)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Spacer()
                                Text("Rev #\(note.revision) • \(note.deviceName)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            Text("“\(note.highlightedText)”")
                                .font(.caption)
                                .italic()
                                .foregroundStyle(WakaTheme.secondaryText)
                            Text(note.noteText)
                                .font(.footnote)
                                .foregroundStyle(WakaTheme.primaryText)
                        }
                        .padding(11)
                        .background(WakaTheme.pageBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Color(hex: note.color.hex).opacity(0.35), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
            }
        }
    }

    private var accessMatrixCard: some View {
        let sampleChecks: [(String, String, BookAccessTier)] = [
            ("Đêm Hội Long Thành", "book-dem-hoi-long-thanh", .free),
            ("Hương Thời Gian", "book-huong-thoi-gian", .vipIncluded),
            ("Quản Trị Trong Biến Động", "book-quan-tri-bien-dong", .retailOnly),
            ("Di Sản Phố Cổ Hà Nội", "book-di-san-pho-co", .vipOrRetail)
        ]

        return AcctCardContainer(
            title: "Ma trận Đích đến Quyền đọc theo Tài khoản hiện tại (F05 / F16)",
            subtitle: "Vai trò hiện tại: \(controller.activeAccount.role.displayTitle). Không mở nhầm nội dung ngoài quyền (Mô phỏng cục bộ).",
            iconName: "lock.open.display",
            accent: WakaTheme.vipGold
        ) {
            VStack(spacing: 8) {
                ForEach(sampleChecks, id: \.1) { item in
                    let decision = controller.accessSummary(for: item.2, bookID: item.1)
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: decision.allowed ? "checkmark.circle.fill" : "lock.circle.fill")
                            .font(.title3)
                            .foregroundStyle(decision.allowed ? WakaTheme.teal : WakaTheme.vipGold)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(item.0)
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Text(item.2.badgeTitle)
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.primary.opacity(0.07))
                                    .clipShape(Capsule())
                            }
                            Text(decision.badge)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(decision.allowed ? WakaTheme.teal : WakaTheme.vipGold)
                            Text(decision.detail)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .background(WakaTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private var devicesAndHistoryCard: some View {
        let user = controller.activeAccount

        return AcctCardContainer(
            title: "Thiết bị Đăng nhập & Lịch sử Hoạt động Riêng",
            subtitle: "Quản lý phiên thiết bị thử và lịch sử đọc độc lập của \(user.fullName).",
            iconName: "ipad.and.iphone",
            accent: WakaTheme.indigo
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Thiết bị đã liên kết (\(user.devices.count)/4)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Spacer()
                    Button {
                        controller.linkMockCompanionDevice(
                            deviceName: "iPad Mini Thử nghiệm #\(user.devices.count + 1)",
                            platform: "iPadOS 17 • Mạng nội bộ",
                            method: "Liên kết QR dữ liệu thử"
                        )
                    } label: {
                        Label("Thêm máy thử", systemImage: "plus.rectangle.on.rectangle")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.indigo)
                    }
                    .buttonStyle(.plain)
                }

                if user.devices.isEmpty {
                    AcctEmptyHintBox(
                        icon: "iphone.slash",
                        text: "Phiên Khách không lưu danh sách thiết bị đăng nhập."
                    )
                } else {
                    ForEach(user.devices) { dev in
                        HStack(spacing: 10) {
                            Image(systemName: dev.deviceName.lowercased().contains("ipad") ? "ipad.landscape" : "iphone")
                                .font(.title3)
                                .foregroundStyle(dev.isCurrentDevice ? WakaTheme.teal : WakaTheme.indigo)
                                .frame(width: 30)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(dev.deviceName)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    if dev.isCurrentDevice {
                                        Text("Máy này")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1)
                                            .background(WakaTheme.teal.opacity(0.16))
                                            .foregroundStyle(WakaTheme.teal)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("\(dev.platformSummary) • \(dev.authMethodLabel)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }

                            Spacer()

                            if !dev.isCurrentDevice {
                                Button(role: .destructive) {
                                    controller.unlinkDevice(deviceID: dev.id)
                                } label: {
                                    Text("Gỡ")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(WakaTheme.coral.opacity(0.14))
                                        .foregroundStyle(WakaTheme.coral)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(10)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }

                Divider()

                Text("Lịch sử riêng gần đây (\(user.history.count))")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)

                if user.history.isEmpty {
                    AcctEmptyHintBox(
                        icon: "clock",
                        text: "Chưa có mục lịch sử nào trên phiên tài khoản này."
                    )
                } else {
                    ForEach(user.history.prefix(5)) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.iconName)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(WakaTheme.teal)
                                .frame(width: 26, height: 26)
                                .background(WakaTheme.teal.opacity(0.12))
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Text(item.detail)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            Spacer()
                            Text(acctFormatDateShort(item.timestamp))
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }
}

// MARK: - F17 Section View: Multi-Device Offline Sync, Deduplication & Conflict Resolution

fileprivate struct AcctF17SyncConflictSection: View {
    @ObservedObject var controller: AcctController
    let isRegularWidth: Bool
    let onOpenAddNote: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            localPolicyDisclosureCard
            dualDeviceSimulatorCard
            if !controller.currentAccountConflicts.isEmpty {
                activeConflictsResolutionCard
            }
            syncQueueAndAuditCard
            if !controller.currentAccountRevisionArchive.isEmpty {
                revisionArchiveCard
            }
        }
    }

    private var localPolicyDisclosureCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(WakaTheme.vipGold)
                Text("Chính sách Đồng bộ Cục bộ — Chưa xác minh với máy chủ Waka thực tế")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)
            }
            Text("1. Bảo toàn đôi (Zero-Loss Conflict Fork): Khi hai thiết bị cùng sửa một ghi chú từ cùng Base Revision lúc mất mạng, hệ thống tuyệt đối KHÔNG ghi đè âm thầm (không dùng Last-Write-Wins làm mất chữ) mà lưu giữ cả hai bản sửa vào danh sách Xung đột & Kho lịch sử phiên bản.\n2. Chống nhân đôi (Idempotent Replay): Mọi thao tác mang khóa định danh (opID + chữ ký nội dung). Gửi lại cùng thao tác 2 lần trở lên chỉ áp dụng đúng 1 lần duy nhất.")
                .font(.caption)
                .foregroundStyle(WakaTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(WakaTheme.vipGold.opacity(0.11))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(WakaTheme.vipGold.opacity(0.45), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var dualDeviceSimulatorCard: some View {
        let notes = controller.activeAccount.notes

        return AcctCardContainer(
            title: "Phòng Thử nghiệm 2 Thiết bị Ngoại tuyến & Gửi lặp (F17)",
            subtitle: "Mô phỏng iPhone và iPad cùng sửa một ghi chú khi mất mạng và gửi lại cùng thao tác hai lần.",
            iconName: "arrow.triangle.2.circlepath.circle.fill",
            accent: WakaTheme.teal
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // One-tap full scenario runner
                Button {
                    controller.runGuidedF17FullScenario()
                } label: {
                    HStack {
                        Image(systemName: "bolt.horizontal.circle.fill")
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Chạy trọn bộ kịch bản chuẩn F17 (1 chạm)")
                                .font(.subheadline.weight(.bold))
                            Text("Ngắt mạng → 2 máy cùng sửa 1 ghi chú → Gửi lặp mỗi máy 2 lần → Bật mạng & Đồng bộ")
                                .font(.caption2)
                                .opacity(0.9)
                        }
                        Spacer()
                        Image(systemName: "play.fill")
                    }
                    .padding(12)
                    .background(WakaTheme.teal)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                // Network bar + Sync button
                HStack(spacing: 10) {
                    Toggle(isOn: Binding(
                        get: { controller.isNetworkOnline },
                        set: { controller.setSimulatedNetwork(online: $0) }
                    )) {
                        HStack(spacing: 6) {
                            Image(systemName: controller.isNetworkOnline ? "wifi" : "wifi.slash")
                                .foregroundStyle(controller.isNetworkOnline ? WakaTheme.teal : WakaTheme.coral)
                            Text(controller.isNetworkOnline ? "Mạng thử: Trực tuyến" : "Mạng thử: Mất mạng (Offline)")
                                .font(.footnote.weight(.bold))
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(WakaTheme.teal)

                    Button {
                        controller.processSyncQueueNow()
                    } label: {
                        Label("Đồng bộ ngay (\(controller.currentAccountPendingOps.count))", systemImage: "arrow.up.arrow.down.circle.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(controller.isNetworkOnline ? WakaTheme.indigo : Color.gray.opacity(0.3))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if notes.isEmpty {
                    HStack {
                        Text("Tài khoản \(controller.activeAccount.fullName) chưa có ghi chú mẫu.")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Spacer()
                        Button("Tạo ghi chú mẫu") {
                            onOpenAddNote()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Chọn ghi chú mục tiêu:")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.secondaryText)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(notes) { note in
                                    let selected = controller.selectedSyncNote?.id == note.id
                                    Button {
                                        controller.selectNoteForSyncLab(note.id)
                                    } label: {
                                        Text("\(note.bookTitle) (Rev #\(note.revision))")
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 11)
                                            .padding(.vertical, 7)
                                            .background(selected ? WakaTheme.teal : WakaTheme.pageBackground)
                                            .foregroundStyle(selected ? .white : WakaTheme.primaryText)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if let currentNote = controller.selectedSyncNote {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Bản đang lưu hiện tại (Base Revision #\(currentNote.revision) • \(currentNote.deviceName)):")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Text(currentNote.noteText)
                                .font(.caption)
                                .foregroundStyle(WakaTheme.primaryText)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: isRegularWidth ? 2 : 1),
                            spacing: 12
                        ) {
                            deviceEditorBox(
                                title: "Thiết bị thử #1 • iPhone 15 Pro",
                                icon: "iphone",
                                accent: WakaTheme.teal,
                                text: $controller.device1DraftText,
                                lastOp: controller.lastDevice1Op,
                                onQueue: { controller.queueDeviceEdit(isDeviceOne: true) },
                                onResendTwice: { controller.resendLastOperationTwice(isDeviceOne: true) }
                            )

                            deviceEditorBox(
                                title: "Thiết bị thử #2 • iPad Air Phòng đọc",
                                icon: "ipad.landscape",
                                accent: WakaTheme.indigo,
                                text: $controller.device2DraftText,
                                lastOp: controller.lastDevice2Op,
                                onQueue: { controller.queueDeviceEdit(isDeviceOne: false) },
                                onResendTwice: { controller.resendLastOperationTwice(isDeviceOne: false) }
                            )
                        }
                    }
                }
            }
        }
    }

    private func deviceEditorBox(
        title: String,
        icon: String,
        accent: Color,
        text: Binding<String>,
        lastOp: AcctSyncOperation?,
        onQueue: @escaping () -> Void,
        onResendTwice: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(accent)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)
                Spacer()
            }

            TextField("Nhập nội dung sửa ghi chú...", text: text, axis: .vertical)
                .lineLimit(3...5)
                .font(.caption)
                .padding(8)
                .background(WakaTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack(spacing: 8) {
                Button(action: onQueue) {
                    Text("Lưu vào hàng đợi")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(accent)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onResendTwice) {
                    Text("Gửi lại lần 2 (Cùng opID)")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(accent.opacity(0.14))
                        .foregroundStyle(accent)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if let op = lastOp {
                Text("Mã thao tác gần nhất: \(op.opID) (Base rev #\(op.baseRevision))")
                    .font(.caption2)
                    .foregroundStyle(WakaTheme.secondaryText)
            }
        }
        .padding(11)
        .background(WakaTheme.pageBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(accent.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var activeConflictsResolutionCard: some View {
        AcctCardContainer(
            title: "Xung đột Ghi chú Đang Chờ Duyệt (\(controller.currentAccountConflicts.count))",
            subtitle: "Cả hai bản sửa đều được giữ nguyên vẹn. Chọn cách hợp nhất hoặc tách bản đối chiếu.",
            iconName: "exclamationmark.triangle.fill",
            accent: WakaTheme.coral
        ) {
            VStack(spacing: 14) {
                ForEach(controller.currentAccountConflicts) { conflict in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("\(conflict.bookTitle) • \(conflict.chapterLabel)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                            Spacer()
                            Text("Cùng Base Rev #\(conflict.baseRevision)")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(WakaTheme.coral.opacity(0.16))
                                .foregroundStyle(WakaTheme.coral)
                                .clipShape(Capsule())
                        }

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: isRegularWidth ? 2 : 1),
                            spacing: 10
                        ) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("BẢN SỬA 1 • \(conflict.deviceAName)")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(WakaTheme.teal)
                                Text(conflict.deviceAText)
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.primaryText)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(WakaTheme.teal.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text("BẢN SỬA 2 • \(conflict.deviceBName) (\(conflict.deviceBOpID))")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(WakaTheme.indigo)
                                Text(conflict.deviceBText)
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.primaryText)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(WakaTheme.indigo.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(AcctConflictResolutionStrategy.allCases) { strategy in
                                Button {
                                    controller.resolveConflict(conflict.id, strategy: strategy)
                                } label: {
                                    HStack {
                                        Image(systemName: strategy == .mergeKeepBoth ? "checkmark.seal.fill" : "arrow.turn.down.right")
                                        Text(strategy.title)
                                            .font(.caption.weight(.bold))
                                        Spacer()
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 8)
                                    .background(strategy == .mergeKeepBoth ? WakaTheme.teal : WakaTheme.cardBackground)
                                    .foregroundStyle(strategy == .mergeKeepBoth ? .white : WakaTheme.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(12)
                    .background(WakaTheme.pageBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(WakaTheme.coral.opacity(0.4), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var syncQueueAndAuditCard: some View {
        AcctCardContainer(
            title: "Hàng đợi Ngoại tuyến & Nhật ký Khử trùng Thao tác",
            subtitle: "Theo dõi trực tiếp các gói tin chờ gửi và số lần thao tác gửi trùng bị chặn.",
            iconName: "list.bullet.clipboard.fill",
            accent: WakaTheme.indigo
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hàng đợi đang chờ (\(controller.currentAccountPendingOps.count))")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)

                if controller.currentAccountPendingOps.isEmpty {
                    AcctEmptyHintBox(
                        icon: "tray",
                        text: "Không có thao tác nào đang chờ gửi."
                    )
                } else {
                    ForEach(controller.currentAccountPendingOps) { op in
                        HStack(alignment: .top, spacing: 10) {
                            Text("#\(op.attemptNumber)")
                                .font(.caption2.weight(.heavy))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background((op.attemptNumber > 1 ? WakaTheme.vipGold : WakaTheme.teal).opacity(0.18))
                                .foregroundStyle(op.attemptNumber > 1 ? WakaTheme.vipGold : WakaTheme.teal)
                                .clipShape(Capsule())

                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(op.opID) • \(op.deviceName) • Base rev #\(op.baseRevision)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Text(op.proposedNoteText)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }
                        .padding(9)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }

                Divider()

                Text("Nhật ký Đồng bộ & Chống nhân đôi (\(controller.currentAccountSyncEvents.count))")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)

                if controller.currentAccountSyncEvents.isEmpty {
                    AcctEmptyHintBox(
                        icon: "checkmark.circle",
                        text: "Chưa có sự kiện đồng bộ mới. Bấm 'Chạy trọn bộ kịch bản chuẩn F17' ở trên để kiểm thử tức thì."
                    )
                } else {
                    ForEach(controller.currentAccountSyncEvents.prefix(8)) { event in
                        HStack(alignment: .top, spacing: 9) {
                            Image(systemName: auditIcon(for: event.kind))
                                .foregroundStyle(auditColor(for: event.kind))
                                .font(.footnote.weight(.bold))
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(event.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Text(event.detail)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
    }

    private var revisionArchiveCard: some View {
        AcctCardContainer(
            title: "Kho Lưu trữ Lịch sử Phiên bản Ghi chú (\(controller.currentAccountRevisionArchive.count))",
            subtitle: "Bằng chứng không mất bản sửa: Mọi phiên bản trước xung đột đều có thể khôi phục bằng 1 chạm.",
            iconName: "clock.arrow.2.circlepath",
            accent: WakaTheme.tealDeep
        ) {
            VStack(spacing: 8) {
                ForEach(controller.currentAccountRevisionArchive.prefix(6)) { snap in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(snap.bookTitle) • Rev #\(snap.revision) • \(snap.deviceName)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                            Text(snap.reasonLabel)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.teal)
                            Text(snap.noteText)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                                .lineLimit(2)
                        }
                        Spacer()
                        Button {
                            controller.restoreArchivedNoteVersion(snap)
                        } label: {
                            Text("Khôi phục")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(WakaTheme.teal.opacity(0.15))
                                .foregroundStyle(WakaTheme.teal)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(9)
                    .background(WakaTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
        }
    }

    private func auditIcon(for kind: AcctSyncAuditKind) -> String {
        switch kind {
        case .queuedOffline: return "clock.badge"
        case .appliedCleanly: return "checkmark.circle.fill"
        case .duplicateSuppressed: return "shield.lefthalf.filled.badge.checkmark"
        case .conflictPreservedBoth: return "exclamationmark.triangle.fill"
        case .conflictResolved: return "arrow.triangle.merge"
        }
    }

    private func auditColor(for kind: AcctSyncAuditKind) -> Color {
        switch kind {
        case .queuedOffline: return WakaTheme.indigo
        case .appliedCleanly, .conflictResolved: return WakaTheme.teal
        case .duplicateSuppressed: return WakaTheme.vipGold
        case .conflictPreservedBoth: return WakaTheme.coral
        }
    }
}

// MARK: - F19 Section View: Profile, Persistent App/Reader Settings & Sample Notifications

fileprivate struct AcctF19ProfileSettingsSection: View {
    @ObservedObject var controller: AcctController
    let isRegularWidth: Bool
    let onOpenModal: (AcctModalSheet) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            persistenceVerificationCard
            notificationPermissionAndSamplesCard
            readerPreferencesCard
            audioDownloadAccessibilitySettingsCard
        }
    }

    private var persistenceVerificationCard: some View {
        AcctCardContainer(
            title: "Độ Bền Lưu trữ Hồ sơ & Cài đặt (F19)",
            subtitle: "Đổi tùy chọn, từ chối quyền thông báo, đóng và mở lại ứng dụng: Không mất bất kỳ cài đặt nào đã lưu.",
            iconName: "externaldrive.fill.badge.checkmark",
            accent: WakaTheme.teal
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lần lưu bền vững gần nhất: \(acctFormatDateShort(controller.settings.lastPersistedAt))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.primaryText)
                        Text("Số lần mô phỏng Đóng & Nạp lại từ ổ đĩa: \(controller.simulatedAppRelaunchCount)")
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.secondaryText)
                    }
                    Spacer()
                    Button {
                        onOpenModal(.profileEditor)
                    } label: {
                        Text("Sửa hồ sơ")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(WakaTheme.teal.opacity(0.14))
                            .foregroundStyle(WakaTheme.teal)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    controller.simulateCloseAndRelaunchFromDisk()
                } label: {
                    HStack {
                        Image(systemName: "arrow.clockwise.icloud.fill")
                        Text("Mô phỏng Đóng hẳn & Mở lại App (Đọc lại toàn bộ từ UserDefaults)")
                            .font(.footnote.weight(.bold))
                        Spacer()
                    }
                    .padding(11)
                    .background(WakaTheme.teal)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var notificationPermissionAndSamplesCard: some View {
        let perm = controller.settings.notificationPermission

        return AcctCardContainer(
            title: "Quyền Thông báo & Kiểm thử Điểm vào Thông báo Mẫu",
            subtitle: "Từ chối quyền sẽ chặn điều hướng thông báo và được ghi nhớ sau khi mở lại. Khi đã cấp quyền, nhấn thông báo mở đúng điểm vào.",
            iconName: perm.iconName,
            accent: Color(hex: perm.badgeHex)
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text("Trạng thái quyền hiện tại:")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.secondaryText)
                    Text(perm.title)
                        .font(.caption.weight(.heavy))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Color(hex: perm.badgeHex).opacity(0.18))
                        .foregroundStyle(Color(hex: perm.badgeHex))
                        .clipShape(Capsule())
                    Spacer()
                }

                HStack(spacing: 8) {
                    ForEach(AcctNotificationPermissionState.allCases) { option in
                        let selected = perm == option
                        Button {
                            controller.setNotificationPermission(option)
                        } label: {
                            Text(option.title)
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(selected ? Color(hex: option.badgeHex) : WakaTheme.pageBackground)
                                .foregroundStyle(selected ? .white : WakaTheme.primaryText)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(spacing: 8) {
                    Toggle("Nhắc lịch đọc sách hằng ngày (\(String(format: "%02d:%02d", controller.settings.reminderHour, controller.settings.reminderMinute)))", isOn: Binding(
                        get: { controller.settings.notifyDailyReadingReminder },
                        set: {
                            controller.settings.notifyDailyReadingReminder = $0
                            controller.persistToDisk()
                        }
                    ))
                    .font(.caption)
                    .tint(WakaTheme.teal)

                    Toggle("Thông báo chương mới & sách nói mới", isOn: Binding(
                        get: { controller.settings.notifyNewReleases },
                        set: {
                            controller.settings.notifyNewReleases = $0
                            controller.persistToDisk()
                        }
                    ))
                    .font(.caption)
                    .tint(WakaTheme.teal)

                    Toggle("Ưu đãi Hội viên VIP & Mã quà tặng thử", isOn: Binding(
                        get: { controller.settings.notifyVIPOffers },
                        set: {
                            controller.settings.notifyVIPOffers = $0
                            controller.persistToDisk()
                        }
                    ))
                    .font(.caption)
                    .tint(WakaTheme.teal)
                }
                .padding(10)
                .background(WakaTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Divider()

                Text("Danh sách Thông báo Mẫu (Chạm để kiểm thử điều hướng điểm vào):")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: isRegularWidth ? 2 : 1),
                    spacing: 10
                ) {
                    ForEach(controller.sampleNotifications) { item in
                        Button {
                            controller.handleSampleNotificationTap(item, onOpenModal: onOpenModal)
                        } label: {
                            HStack(alignment: .top, spacing: 11) {
                                AcctNotificationThumbnailView(
                                    kind: item.targetKind,
                                    palette: item.cover,
                                    width: 44,
                                    height: 52
                                )

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(item.destinationBadge)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(WakaTheme.teal)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.timeAgoLabel)
                                            .font(.caption2)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Text(item.title)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                        .multilineTextAlignment(.leading)
                                    Text(item.body)
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(WakaTheme.pageBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        perm == .authorized ? WakaTheme.teal.opacity(0.32) : WakaTheme.coral.opacity(0.28),
                                        lineWidth: 1
                                    )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                let visibleLogs = controller.notificationRouteLogs.filter { $0.accountID == controller.activeAccountID }
                if !visibleLogs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nhật ký Điều hướng Điểm vào Thông báo gần nhất:")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.secondaryText)

                        ForEach(visibleLogs.prefix(3)) { log in
                            HStack(spacing: 8) {
                                Image(systemName: log.wasAllowed ? "arrow.up.right.circle.fill" : "hand.raised.circle.fill")
                                    .foregroundStyle(log.wasAllowed ? WakaTheme.teal : WakaTheme.coral)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(log.notificationTitle)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Text(log.destinationSummary)
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                Spacer()
                            }
                            .padding(8)
                            .background(WakaTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var readerPreferencesCard: some View {
        let prefs = controller.settings.readerPreferences

        return AcctCardContainer(
            title: "Tùy chọn Trình đọc Mặc định",
            subtitle: "Đồng bộ trực tiếp với cấu hình ReaderPreferences (nền đọc, phông chữ, cỡ chữ, giãn dòng).",
            iconName: "textformat.size",
            accent: WakaTheme.tealDeep
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Live Vietnamese sample preview
                VStack(alignment: .leading, spacing: 6) {
                    Text("Xem trước hiển thị tiếng Việt chuẩn dấu:")
                        .font(.caption2.weight(.semibold))
                        .opacity(0.75)
                    Text("“Tiếng chuông chiều buông nhẹ trên mặt hồ Tây, gợi lại những trang ký ức trong trẻo và bình yên.”")
                        .font(.system(size: prefs.fontSize, design: prefs.fontFamily.fontDesign))
                        .lineSpacing(prefs.lineSpacing)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: prefs.theme.backgroundHex))
                .foregroundStyle(Color(hex: prefs.theme.foregroundHex))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack(spacing: 8) {
                    ForEach(ReaderThemeMode.allCases) { mode in
                        let selected = prefs.theme == mode
                        Button {
                            controller.settings.readerPreferences.theme = mode
                            controller.persistToDisk()
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(hex: mode.backgroundHex))
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().strokeBorder(Color.gray.opacity(0.4), lineWidth: 1))
                                Text(mode.title)
                                    .font(.caption.weight(.bold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(selected ? WakaTheme.teal : WakaTheme.pageBackground)
                            .foregroundStyle(selected ? .white : WakaTheme.primaryText)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    ForEach(ReaderFontFamily.allCases) { family in
                        let selected = prefs.fontFamily == family
                        Button {
                            controller.settings.readerPreferences.fontFamily = family
                            controller.persistToDisk()
                        } label: {
                            Text(family.title)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(selected ? WakaTheme.indigo : WakaTheme.pageBackground)
                                .foregroundStyle(selected ? .white : WakaTheme.primaryText)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Cỡ chữ đọc sách")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("\(Int(prefs.fontSize)) pt")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                    }
                    Slider(
                        value: Binding(
                            get: { controller.settings.readerPreferences.fontSize },
                            set: {
                                controller.settings.readerPreferences.fontSize = $0
                                controller.persistToDisk()
                            }
                        ),
                        in: 14...28,
                        step: 1
                    )
                    .tint(WakaTheme.teal)
                }

                Toggle("Hiển thị thước căn dòng khi đọc (Reading Ruler)", isOn: Binding(
                    get: { controller.settings.readerPreferences.showReadingRuler },
                    set: {
                        controller.settings.readerPreferences.showReadingRuler = $0
                        controller.persistToDisk()
                    }
                ))
                .font(.caption)
                .tint(WakaTheme.teal)
            }
        }
    }

    private var audioDownloadAccessibilitySettingsCard: some View {
        AcctCardContainer(
            title: "Tải Ngoại tuyến, Âm thanh & Trợ năng",
            subtitle: "Tất cả tùy chọn được ghi ngay xuống đĩa khi thay đổi.",
            iconName: "slider.horizontal.3",
            accent: WakaTheme.indigo
        ) {
            VStack(alignment: .leading, spacing: 11) {
                Toggle("Chỉ tải sách & sách nói qua Wi-Fi", isOn: Binding(
                    get: { controller.settings.wifiOnlyDownload },
                    set: {
                        controller.settings.wifiOnlyDownload = $0
                        controller.persistToDisk()
                    }
                ))
                .font(.footnote)
                .tint(WakaTheme.teal)

                Toggle("Tự động phát chương kế tiếp (Sách nói)", isOn: Binding(
                    get: { controller.settings.autoplayNextChapter },
                    set: {
                        controller.settings.autoplayNextChapter = $0
                        controller.persistToDisk()
                    }
                ))
                .font(.footnote)
                .tint(WakaTheme.teal)

                HStack {
                    Text("Tốc độ nghe mặc định")
                        .font(.footnote)
                    Spacer()
                    Picker("Tốc độ nghe", selection: Binding(
                        get: { controller.settings.defaultPlaybackSpeed },
                        set: {
                            controller.settings.defaultPlaybackSpeed = $0
                            controller.audioPreview.playbackRate = $0
                            controller.persistToDisk()
                        }
                    )) {
                        Text("0.75x").tag(0.75)
                        Text("1.0x").tag(1.0)
                        Text("1.25x").tag(1.25)
                        Text("1.5x").tag(1.5)
                        Text("2.0x").tag(2.0)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 260)
                }

                Picker("Chất lượng âm thanh tải về", selection: Binding(
                    get: { controller.settings.audioQuality },
                    set: {
                        controller.settings.audioQuality = $0
                        controller.persistToDisk()
                    }
                )) {
                    ForEach(AcctAudioQualityOption.allCases) { q in
                        Text(q.rawValue).tag(q)
                    }
                }
                .font(.footnote)

                Divider()

                Toggle("Tăng độ tương phản huy hiệu & nhãn quyền (Trợ năng)", isOn: Binding(
                    get: { controller.settings.highContrastMode },
                    set: {
                        controller.settings.highContrastMode = $0
                        controller.persistToDisk()
                    }
                ))
                .font(.footnote)
                .tint(WakaTheme.teal)

                Toggle("Giảm hiệu ứng chuyển cảnh", isOn: Binding(
                    get: { controller.settings.reduceMotionEffects },
                    set: {
                        controller.settings.reduceMotionEffects = $0
                        controller.persistToDisk()
                    }
                ))
                .font(.footnote)
                .tint(WakaTheme.teal)
            }
        }
    }
}

// MARK: - F20 Section View: VIP Packages, Retail Single Purchases, Gift Codes & Idempotent Sandbox

fileprivate struct AcctF20VIPCommerceSection: View {
    @ObservedObject var controller: AcctController
    let isRegularWidth: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            sandboxSafetyDisclosure
            vipPackagesCard
            retailBooksStoreCard
            giftVoucherCard
            transactionAuditHistoryCard
        }
    }

    private var sandboxSafetyDisclosure: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "shield.checkered")
                .font(.title3)
                .foregroundStyle(WakaTheme.teal)
            VStack(alignment: .leading, spacing: 3) {
                Text("Môi trường Mô phỏng Thanh toán Cục bộ (F20 — Không giao dịch tiền thật)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WakaTheme.primaryText)
                Text("Hỗ trợ kiểm thử đầy đủ: Xem gói • Hủy giao dịch (không ghi nhận mua) • Thanh toán thử lỗi rồi thử lại thành công • Xử lý chống trùng Idempotency-Key đúng 1 lần.")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(WakaTheme.teal.opacity(0.10))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(WakaTheme.teal.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var vipPackagesCard: some View {
        AcctCardContainer(
            title: "Gói Hội viên WakaLocal VIP (Mô phỏng)",
            subtitle: "Tài khoản đang chọn: \(controller.activeAccount.fullName) (\(controller.activeAccount.role.displayTitle)).",
            iconName: "crown.fill",
            accent: WakaTheme.vipGold
        ) {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: isRegularWidth ? 3 : 1),
                spacing: 12
            ) {
                ForEach(controller.vipOfferings) { plan in
                    let isHighlighted = controller.highlightedVIPPlanID == plan.id

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(plan.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                            Spacer()
                            if let tag = plan.highlightTag {
                                Text(tag)
                                    .font(.caption2.weight(.heavy))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(WakaTheme.vipGold)
                                    .foregroundStyle(Color(hex: "#1A1A1A"))
                                    .clipShape(Capsule())
                            }
                        }

                        Text(acctFormatVND(plan.priceVND))
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(WakaTheme.teal)

                        Text(plan.subtitle)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(plan.perks, id: \.self) { perk in
                                HStack(alignment: .top, spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.teal)
                                        .padding(.top, 2)
                                    Text(perk)
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                            }
                        }

                        Spacer(minLength: 4)

                        Button {
                            controller.startVIPCheckout(plan)
                        } label: {
                            Text("Chọn gói thử nghiệm")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(WakaTheme.vipGold)
                                .foregroundStyle(Color(hex: "#1A1A1A"))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(13)
                    .background(isHighlighted ? WakaTheme.vipGold.opacity(0.12) : WakaTheme.pageBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(
                                isHighlighted ? WakaTheme.vipGold : Color.primary.opacity(0.10),
                                lineWidth: isHighlighted ? 2 : 1
                            )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
            }
        }
    }

    private var retailBooksStoreCard: some View {
        AcctCardContainer(
            title: "Mua lẻ Đầu sách & Sách nói",
            subtitle: "Quyền sở hữu mua lẻ gắn riêng với tài khoản đang đăng nhập (\(controller.activeAccount.fullName)).",
            iconName: "bag.badge.plus",
            accent: WakaTheme.teal
        ) {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: isRegularWidth ? 2 : 1),
                spacing: 12
            ) {
                ForEach(controller.retailOfferings) { book in
                    let isOwned = controller.activeAccount.purchasedBookIDs.contains(book.id)

                    HStack(alignment: .top, spacing: 12) {
                        AcctMiniBookCoverView(
                            title: book.title,
                            palette: book.cover,
                            width: 62,
                            height: 88
                        )

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(book.format.shortLabel)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(WakaTheme.teal.opacity(0.15))
                                    .foregroundStyle(WakaTheme.teal)
                                    .clipShape(Capsule())
                                Text(book.accessTier.badgeTitle)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }

                            Text(book.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)

                            Text(book.author)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)

                            Text(book.synopsis)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                                .lineLimit(2)

                            HStack {
                                Text(acctFormatVND(book.priceVND))
                                    .font(.footnote.weight(.heavy))
                                    .foregroundStyle(WakaTheme.teal)
                                Spacer()
                                Button {
                                    controller.startRetailBookCheckout(book)
                                } label: {
                                    Text(isOwned ? "Đã sở hữu" : "Mua lẻ thử")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(isOwned ? WakaTheme.teal.opacity(0.16) : WakaTheme.teal)
                                        .foregroundStyle(isOwned ? WakaTheme.teal : .white)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(12)
                    .background(WakaTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var giftVoucherCard: some View {
        let sampleCodes: [(String, String)] = [
            ("WAKA-VIP7-THU", "+7 ngày VIP"),
            ("WAKA-SACH-2026", "Tặng sách Tư Duy"),
            ("WAKA-HET-HAN", "Mã hết hạn (Thử lỗi)")
        ]

        return AcctCardContainer(
            title: "Quà tặng & Mã Kích hoạt Dùng 1 Lần",
            subtitle: "Mua phiếu quà tặng cho bạn bè hoặc nhập mã quà tặng mẫu. Đổi lại cùng một mã lần thứ 2 sẽ bị chặn.",
            iconName: "gift.fill",
            accent: WakaTheme.indigo
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    TextField("Nhập mã quà tặng (VD: WAKA-VIP7-THU)", text: $controller.giftCodeInput)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.footnote.weight(.semibold))
                        .padding(10)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    Button {
                        controller.redeemMockGiftCode()
                    } label: {
                        Text("Kích hoạt")
                            .font(.footnote.weight(.bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(WakaTheme.indigo)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(sampleCodes, id: \.0) { pair in
                            Button {
                                controller.giftCodeInput = pair.0
                            } label: {
                                Text("\(pair.0) (\(pair.1))")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(WakaTheme.indigo.opacity(0.13))
                                    .foregroundStyle(WakaTheme.indigo)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let banner = controller.giftRedeemBanner {
                    Text(banner)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(controller.giftRedeemIsError ? WakaTheme.coral : WakaTheme.teal)
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background((controller.giftRedeemIsError ? WakaTheme.coral : WakaTheme.teal).opacity(0.11))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tạo Phiếu quà tặng VIP 14 Ngày cho tài khoản khác")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.primaryText)
                        Text("Mua trên Người dùng A rồi chuyển sang Người dùng B (F16) để đổi mã thử.")
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.secondaryText)
                    }
                    Spacer()
                    Button {
                        controller.startGiftVoucherPurchaseCheckout()
                    } label: {
                        Label("Mua phiếu quà (29.000 đ)", systemImage: "gift.circle.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(WakaTheme.teal)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                let ownedVouchers = controller.generatedGiftVouchers.filter { $0.createdByAccountID == controller.activeAccountID }
            if !ownedVouchers.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mã quà tặng đã phát hành cục bộ:")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(WakaTheme.secondaryText)
                        ForEach(ownedVouchers) { voucher in
                            HStack {
                                Text(voucher.code)
                                    .font(.caption.monospaced().weight(.bold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                Text("• +\(voucher.durationDaysVIP) ngày VIP")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Spacer()
                                if voucher.redeemedByAccountID != nil {
                                    Text("Đã đổi")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(WakaTheme.secondaryText)
                                } else {
                                    Button("Điền mã này") {
                                        controller.giftCodeInput = voucher.code
                                    }
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                                }
                            }
                            .padding(8)
                            .background(WakaTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var transactionAuditHistoryCard: some View {
        let records = controller.currentAccountTransactions

        return AcctCardContainer(
            title: "Nhật ký Giao dịch & Đối soát Chống trùng (\(records.count))",
            subtitle: "Hiển thị riêng lịch sử giao dịch thử của \(controller.activeAccount.fullName).",
            iconName: "doc.text.magnifyingglass",
            accent: WakaTheme.tealDeep
        ) {
            if records.isEmpty {
                AcctEmptyHintBox(
                    icon: "receipt",
                    text: "Chưa có giao dịch thử nào trên tài khoản này."
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(records.prefix(10)) { tx in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(tx.itemTitle)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Text(tx.status.title)
                                        .font(.caption2.weight(.heavy))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Color(hex: tx.status.badgeHex).opacity(0.17))
                                        .foregroundStyle(Color(hex: tx.status.badgeHex))
                                        .clipShape(Capsule())
                                }
                                Text(tx.note)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Text("Khóa đối soát: \(tx.idempotencyKey) • \(acctFormatDateShort(tx.createdAt))")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(WakaTheme.secondaryText.opacity(0.85))
                            }
                            Spacer()
                            Text(acctFormatVND(tx.amountVND))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                        }
                        .padding(10)
                        .background(WakaTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }
}

// MARK: - Modal Sheet: Sandbox Checkout (Cancel / Fail -> Retry Success / Duplicate Replay)

fileprivate struct AcctSandboxCheckoutSheet: View {
    @ObservedObject var controller: AcctController
    let checkout: AcctCheckoutSheetModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let liveModel = controller.activeCheckout ?? checkout

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Cổng Thanh toán Thử Cục bộ (F20)")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(WakaTheme.primaryText)
                        Text("Không thu tiền thật • Không gọi StoreKit / Ngân hàng")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.teal)
                    }
                    Spacer()
                    if liveModel.stage == .succeededCompleted {
                        Button("Đóng") {
                guard controller.activeCheckout?.id == checkout.id else { return }
                            controller.activeCheckout = nil
                            dismiss()
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(liveModel.itemTitle)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Text(liveModel.itemSubtitle)
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                    Divider()
                    HStack {
                        Text("Số tiền mô phỏng")
                            .font(.footnote)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Spacer()
                        Text(acctFormatVND(liveModel.priceVND))
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(WakaTheme.teal)
                    }
                    HStack {
                        Text("Mã đối soát Idempotency-Key")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Spacer()
                        Text(liveModel.idempotencyKey)
                            .font(.caption.monospaced().weight(.bold))
                            .foregroundStyle(WakaTheme.primaryText)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                // Live status box
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: stageIcon(liveModel.stage))
                        .font(.title3)
                        .foregroundStyle(stageColor(liveModel.stage))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(liveModel.statusMessage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(WakaTheme.primaryText)
                        if let receipt = liveModel.receiptCode {
                            Text("Mã biên lai nội bộ: \(receipt)")
                                .font(.caption.monospaced().weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                        }
                        if let gift = liveModel.generatedGiftCode {
                            Text("Mã quà tặng vừa sinh: \(gift)")
                                .font(.caption.monospaced().weight(.heavy))
                                .foregroundStyle(WakaTheme.indigo)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(13)
                .background(stageColor(liveModel.stage).opacity(0.11))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if liveModel.stage != .succeededCompleted {
                    VStack(spacing: 10) {
                        Button {
                            controller.simulateCheckoutFailure(eventID: checkout.id)
                        } label: {
                            HStack {
                                Image(systemName: "wifi.exclamationmark")
                                Text("Bước 1: Mô phỏng Thanh toán Thử Báo Lỗi")
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                            }
                            .padding(13)
                            .background(WakaTheme.coral.opacity(0.15))
                            .foregroundStyle(WakaTheme.coral)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            controller.completeCheckoutSuccessOrReplay(eventID: checkout.id)
                        } label: {
                            HStack {
                                Image(systemName: "checkmark.seal.fill")
                                Text(
                                    liveModel.stage == .failedRetryable
                                        ? "Bước 2: Thử Thanh toán Lại → Thành công"
                                        : "Thanh toán Thử Thành công Ngay"
                                )
                                .font(.subheadline.weight(.bold))
                                Spacer()
                            }
                            .padding(13)
                            .background(WakaTheme.teal)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            controller.cancelActiveCheckout(eventID: checkout.id)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "xmark.circle.fill")
                                Text("Hủy giao dịch (Không ghi nhận mua)")
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                            }
                            .padding(13)
                            .background(Color.gray.opacity(0.15))
                            .foregroundStyle(WakaTheme.primaryText)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    VStack(spacing: 10) {
                        Button {
                            controller.completeCheckoutSuccessOrReplay(eventID: checkout.id)
                        } label: {
                            HStack {
                                Image(systemName: "repeat.circle.fill")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Gửi lặp callback thanh toán lần 2 (Kiểm thử chống trùng)")
                                        .font(.footnote.weight(.bold))
                                    Text("Gửi lại cùng mã \(liveModel.idempotencyKey) — xác minh chỉ cộng quyền đúng 1 lần")
                                        .font(.caption2)
                                }
                                Spacer()
                            }
                            .padding(13)
                            .background(WakaTheme.vipGold.opacity(0.18))
                            .foregroundStyle(WakaTheme.primaryText)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                guard controller.activeCheckout?.id == checkout.id else { return }
                            controller.activeCheckout = nil
                            dismiss()
                        } label: {
                            Text("Hoàn tất & Quay về Tài khoản")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(13)
                                .background(WakaTheme.teal)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .background(WakaTheme.pageBackground)
        .presentationDetents([.medium, .large])
    }

    private func stageIcon(_ stage: AcctCheckoutStage) -> String {
        switch stage {
        case .ready: return "creditcard.and.123"
        case .failedRetryable: return "exclamationmark.octagon.fill"
        case .succeededCompleted: return "checkmark.seal.fill"
        case .cancelledClosed: return "xmark.circle.fill"
        }
    }

    private func stageColor(_ stage: AcctCheckoutStage) -> Color {
        switch stage {
        case .ready: return WakaTheme.indigo
        case .failedRetryable: return WakaTheme.coral
        case .succeededCompleted: return WakaTheme.teal
        case .cancelledClosed: return Color.gray
        }
    }
}

// MARK: - Modal Sheet: Account Switcher, Mock OTP & Native QR Canvas (F16)

fileprivate struct AcctAuthSwitcherSheet: View {
    @ObservedObject var controller: AcctController
    let initialTab: Int
    @Environment(\.dismiss) private var dismiss
    @State private var modeIndex: Int = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Đổi Người dùng • OTP & QR Dữ liệu Thử")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Spacer()
                    Button("Đóng") { dismiss() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                }

                Picker("Phương thức", selection: $modeIndex) {
                    Text("Chọn nhanh").tag(0)
                    Text("OTP thử").tag(1)
                    Text("Mã QR thử").tag(2)
                }
                .pickerStyle(.segmented)

                if modeIndex == 0 {
                    VStack(spacing: 10) {
                        ForEach(controller.accounts) { acct in
                            Button {
                                controller.switchAccount(to: acct.id, methodNote: "Chọn trực tiếp từ hộp thoại Đổi tài khoản")
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(Color(hex: acct.avatarHex))
                                        .frame(width: 42, height: 42)
                                        .overlay(
                                            Image(systemName: acct.avatarSymbol)
                                                .foregroundStyle(.white)
                                        )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(acct.shortSlotLabel): \(acct.fullName)")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(WakaTheme.primaryText)
                                        Text("\(acct.role.displayTitle) • \(acct.shelfBooks.count) sách • \(acct.notes.count) ghi chú")
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Spacer()
                                    if acct.id == controller.activeAccountID {
                                        Text("Đang dùng")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(WakaTheme.teal.opacity(0.16))
                                            .foregroundStyle(WakaTheme.teal)
                                            .clipShape(Capsule())
                                    }
                                }
                                .padding(12)
                                .background(WakaTheme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else if modeIndex == 1 {
                    otpMockView
                } else {
                    qrMockView
                }
            }
            .padding(20)
        }
        .background(WakaTheme.pageBackground)
        .onAppear {
            modeIndex = initialTab
        }
    }

    private var otpMockView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chỉ sử dụng mã OTP sinh cục bộ trong bộ nhớ để kiểm thử luồng xác thực — tuyệt đối không gửi SMS hay kết nối mạng.")
                .font(.caption)
                .foregroundStyle(WakaTheme.secondaryText)

            Picker("Tài khoản đích", selection: $controller.otpTargetAccountID) {
                ForEach(controller.accounts.filter { $0.role != .guest }) { acct in
                    Text("\(acct.shortSlotLabel) — \(acct.fullName)").tag(acct.id)
                }
            }
            .pickerStyle(.menu)

            Button {
                controller.requestMockOTP(for: controller.otpTargetAccountID)
            } label: {
                Label("Nhận mã OTP dữ liệu thử", systemImage: "message.badge.filled.fill")
                    .font(.footnote.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(11)
                    .background(WakaTheme.teal.opacity(0.16))
                    .foregroundStyle(WakaTheme.teal)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

            if let msg = controller.otpFeedbackMessage {
                Text(msg)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(controller.otpFeedbackIsError ? WakaTheme.coral : WakaTheme.teal)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background((controller.otpFeedbackIsError ? WakaTheme.coral : WakaTheme.teal).opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 8) {
                TextField("Nhập 6 chữ số OTP thử...", text: $controller.otpTypedCode)
                    .keyboardType(.numberPad)
                    .font(.body.monospaced().weight(.bold))
                    .padding(10)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if controller.otpGeneratedCode != nil {
                    Button("Điền nhanh") {
                        controller.autofillMockOTP()
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .background(WakaTheme.indigo.opacity(0.14))
                    .foregroundStyle(WakaTheme.indigo)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            Button {
                if controller.verifyMockOTPAndSignIn() {
                    dismiss()
                }
            } label: {
                Text("Xác nhận OTP & Chuyển tài khoản")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(12)
                    .background(WakaTheme.teal)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(WakaTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var qrMockView: some View {
        VStack(spacing: 14) {
            Text("Mã QR Dữ liệu Thử Nội bộ (Không phát sinh phiên máy chủ)")
                .font(.footnote.weight(.bold))
                .foregroundStyle(WakaTheme.primaryText)

            AcctMockQRMatrixView(seed: controller.qrTokenSeed)
                .frame(width: 176, height: 176)
                .padding(14)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color.black.opacity(0.08), radius: 6, y: 3)
                .accessibilityLabel("Mã QR dữ liệu thử \(controller.qrTokenSeed)")

            Text(controller.qrTokenSeed)
                .font(.caption.monospaced().weight(.bold))
                .foregroundStyle(WakaTheme.teal)

            Button {
                controller.refreshMockQRToken()
            } label: {
                Label("Làm mới mã QR thử", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WakaTheme.indigo)
            }
            .buttonStyle(.plain)

            VStack(spacing: 8) {
                Button {
                    controller.signInViaMockQR(targetAccountID: "acct-user-a")
                    dismiss()
                } label: {
                    Text("Mô phỏng quét QR → Đăng nhập Người dùng A (Minh Anh)")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(11)
                        .background(WakaTheme.teal)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    controller.signInViaMockQR(targetAccountID: "acct-user-b")
                    dismiss()
                } label: {
                    Text("Mô phỏng quét QR → Đăng nhập Người dùng B (Quốc Bảo)")
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(11)
                        .background(WakaTheme.indigo)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(WakaTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Modal Sheet: Profile Editor & Note Composer

fileprivate struct AcctProfileEditorSheet: View {
    @ObservedObject var controller: AcctController
    @Environment(\.dismiss) private var dismiss

    @State private var fullName: String = ""
    @State private var bio: String = ""
    @State private var avatarHex: String = "#00A88F"
    @State private var avatarSymbol: String = "crown.fill"
    @State private var dailyGoal: Int = 30
    @State private var selectedCategories: Set<BookCategory> = []

    private let colorChoices = ["#00A88F", "#6366F1", "#F59E0B", "#EF4444", "#0A7B6A", "#3B82F6"]
    private let symbolChoices = ["crown.fill", "book.pages.fill", "headphones", "sparkles", "leaf.fill", "building.columns.fill"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Chỉnh sửa Hồ sơ Người đọc (F19)")
                        .font(.headline.weight(.bold))
                    Spacer()
                    Button("Hủy") { dismiss() }
                        .foregroundStyle(WakaTheme.secondaryText)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Họ và tên hiển thị")
                        .font(.caption.weight(.bold))
                    TextField("Nhập tên hiển thị", text: $fullName)
                        .padding(10)
                        .background(WakaTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Giới thiệu / Châm ngôn đọc sách")
                        .font(.caption.weight(.bold))
                    TextField("Giới thiệu ngắn...", text: $bio, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(10)
                        .background(WakaTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Màu đại diện & Biểu tượng")
                        .font(.caption.weight(.bold))
                    HStack(spacing: 10) {
                        ForEach(colorChoices, id: \.self) { hex in
                            Button {
                                avatarHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white, lineWidth: avatarHex == hex ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack(spacing: 10) {
                        ForEach(symbolChoices, id: \.self) { sym in
                            Button {
                                avatarSymbol = sym
                            } label: {
                                Image(systemName: sym)
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 36, height: 36)
                                    .background(avatarSymbol == sym ? WakaTheme.teal : WakaTheme.cardBackground)
                                    .foregroundStyle(avatarSymbol == sym ? .white : WakaTheme.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Stepper("Mục tiêu đọc mỗi ngày: \(dailyGoal) phút", value: $dailyGoal, in: 10...180, step: 5)
                    .font(.footnote.weight(.semibold))

                VStack(alignment: .leading, spacing: 6) {
                    Text("Chuyên mục yêu thích")
                        .font(.caption.weight(.bold))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(BookCategory.allCases.filter { $0 != .all }) { cat in
                            let chosen = selectedCategories.contains(cat)
                            Button {
                                if chosen {
                                    selectedCategories.remove(cat)
                                } else {
                                    selectedCategories.insert(cat)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: cat.iconName)
                                        .font(.caption2)
                                    Text(cat.rawValue)
                                        .font(.caption2.weight(.semibold))
                                        .lineLimit(1)
                                    Spacer()
                                }
                                .padding(8)
                                .background(chosen ? WakaTheme.teal.opacity(0.18) : WakaTheme.cardBackground)
                                .foregroundStyle(chosen ? WakaTheme.teal : WakaTheme.primaryText)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    controller.updateActiveProfile(
                        fullName: fullName,
                        bio: bio,
                        avatarHex: avatarHex,
                        avatarSymbol: avatarSymbol,
                        dailyGoal: dailyGoal,
                        categories: Array(selectedCategories)
                    )
                    dismiss()
                } label: {
                    Text("Lưu Hồ sơ Bền vững")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(WakaTheme.teal)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(WakaTheme.pageBackground)
        .onAppear {
            let user = controller.activeAccount
            fullName = user.fullName
            bio = user.bio
            avatarHex = user.avatarHex
            avatarSymbol = user.avatarSymbol
            dailyGoal = user.dailyGoalMinutes
            selectedCategories = Set(user.favoriteCategories)
        }
    }
}

fileprivate struct AcctAddNoteSheet: View {
    @ObservedObject var controller: AcctController
    @Environment(\.dismiss) private var dismiss

    @State private var bookTitle: String = "Hương Thời Gian"
    @State private var chapterLabel: String = "Chương 4 • Đoạn 9"
    @State private var quote: String = "Ánh nắng xuyên qua tán sấu già đầu phố Phan Đình Phùng."
    @State private var noteBody: String = ""
    @State private var color: HighlightColorOption = .teal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Tạo Ghi chú Riêng cho \(controller.activeAccount.fullName)")
                        .font(.headline.weight(.bold))
                    Spacer()
                    Button("Đóng") { dismiss() }
                        .foregroundStyle(WakaTheme.secondaryText)
                }

                TextField("Tên sách", text: $bookTitle)
                    .padding(10)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                TextField("Vị trí chương / đoạn", text: $chapterLabel)
                    .padding(10)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                TextField("Đoạn văn tô sáng", text: $quote, axis: .vertical)
                    .lineLimit(2...3)
                    .padding(10)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                TextField("Nhập nội dung ghi chú cá nhân...", text: $noteBody, axis: .vertical)
                    .lineLimit(3...5)
                    .padding(10)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack(spacing: 10) {
                    ForEach(HighlightColorOption.allCases) { opt in
                        Button {
                            color = opt
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(Color(hex: opt.hex))
                                    .frame(width: 12, height: 12)
                                Text(opt.title)
                                    .font(.caption.weight(.bold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(color == opt ? Color(hex: opt.hex).opacity(0.22) : WakaTheme.cardBackground)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    controller.addNoteForCurrentAccount(
                        bookTitle: bookTitle,
                        chapterLabel: chapterLabel,
                        quote: quote,
                        noteBody: noteBody.isEmpty ? "Ghi chú kiểm thử phân vùng của \(controller.activeAccount.fullName)" : noteBody,
                        color: color
                    )
                    dismiss()
                } label: {
                    Text("Lưu Ghi chú vào Phân vùng \(controller.activeAccount.shortSlotLabel)")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(WakaTheme.teal)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(WakaTheme.pageBackground)
    }
}

// MARK: - Modal Sheet: Notification Deep-Link Book Detail Destination & Dark #181818 Audio Player

fileprivate struct AcctNotificationBookLandingSheet: View {
    @ObservedObject var controller: AcctController
    let item: AcctSampleNotificationItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let decision = controller.accessSummary(
            for: .vipIncluded,
            bookID: item.targetBookID ?? "book-huong-thoi-gian"
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Nguồn vào: \(DetailEntrySource.notification.rawValue)", systemImage: "bell.badge.fill")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(WakaTheme.teal.opacity(0.16))
                        .foregroundStyle(WakaTheme.teal)
                        .clipShape(Capsule())
                    Spacer()
                    Button("Quay lại") { dismiss() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                }

                HStack(alignment: .top, spacing: 14) {
                    AcctMiniBookCoverView(
                        title: "Hương Thời Gian",
                        palette: item.cover,
                        width: 96,
                        height: 136
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Hương Thời Gian")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(WakaTheme.primaryText)
                        Text("Tác giả: Nguyễn Nhật Minh • NXB Văn Học")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Text("Đích đến thông báo F19: AppRoute.bookDetail(bookID: \"book-huong-thoi-gian\", source: .notification)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(WakaTheme.teal)
                        Text(decision.badge)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background((decision.allowed ? WakaTheme.teal : WakaTheme.vipGold).opacity(0.16))
                            .foregroundStyle(decision.allowed ? WakaTheme.teal : WakaTheme.vipGold)
                            .clipShape(Capsule())
                    }
                }

                Text("Tóm tắt Chương 5 vừa phát hành: Buổi sớm mùa thu bên hiên phố cổ mở ra bức thư tay đã nằm yên suốt ba thập kỷ trong ngăn kéo gỗ lim.")
                    .font(.footnote)
                    .foregroundStyle(WakaTheme.primaryText)
                    .padding(12)
                    .background(WakaTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if !decision.allowed {
                    Button {
                        dismiss()
                        controller.selectedSection = .vipCommerce
                    } label: {
                        Text("Tài khoản chưa đủ quyền mở Chương 5 → Xem gói VIP (F20)")
                            .font(.footnote.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(WakaTheme.vipGold)
                            .foregroundStyle(Color(hex: "#1A1A1A"))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .background(WakaTheme.pageBackground)
        .presentationDetents([.medium, .large])
    }
}

fileprivate struct AcctDarkFullAudioPlayerSheet: View {
    @ObservedObject var controller: AcctController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let state = controller.audioPreview

        VStack(spacing: 20) {
            HStack {
                Label("Nguồn mở: \(state.entrySource.rawValue)", systemImage: "bell.and.waves.left.and.right.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WakaTheme.tealBright)
                Spacer()
                Button("Thu nhỏ") { dismiss() }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
            }

            Spacer(minLength: 4)

            AcctMiniBookCoverView(
                title: state.bookTitle,
                palette: state.cover,
                width: 170,
                height: 230
            )
            .shadow(color: Color.black.opacity(0.45), radius: 16, y: 8)

            VStack(spacing: 6) {
                Text(state.bookTitle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text(state.authorAndNarrator)
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.72))
                Text(state.chapterTitle)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WakaTheme.tealBright)
            }

            VStack(spacing: 6) {
                Slider(
                    value: Binding(
                        get: { controller.audioPreview.currentSeconds },
                        set: { controller.audioPreview.currentSeconds = $0 }
                    ),
                    in: 0...max(state.durationSeconds, 1)
                )
                .tint(WakaTheme.teal)

                HStack {
                    Text(acctFormatClock(state.currentSeconds))
                    Spacer()
                    Text(acctFormatClock(state.durationSeconds))
                }
                .font(.caption2.monospaced())
                .foregroundStyle(Color.white.opacity(0.75))
            }

            HStack(spacing: 28) {
                Button {
                    controller.audioPreview.currentSeconds = max(0, state.currentSeconds - 15)
                } label: {
                    Image(systemName: "gobackward.15")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Lùi 15 giây")

                Button {
                    controller.audioPreview.isPlaying.toggle()
                } label: {
                    Image(systemName: state.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(WakaTheme.teal)
                }
                .accessibilityLabel(state.isPlaying ? "Tạm dừng sách nói" : "Phát sách nói")

                Button {
                    controller.audioPreview.currentSeconds = min(state.durationSeconds, state.currentSeconds + 15)
                } label: {
                    Image(systemName: "goforward.15")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Tiến 15 giây")
            }

            HStack(spacing: 10) {
                ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                    Button {
                        controller.audioPreview.playbackRate = rate
                    } label: {
                        Text(String(format: "%.2gx", rate))
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(state.playbackRate == rate ? WakaTheme.teal : WakaTheme.playerElevated)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WakaTheme.playerDark.ignoresSafeArea())
        .presentationDetents([.large])
    }
}

// MARK: - Reusable Polished Waka UI Components

fileprivate struct AcctDarkMiniPlayerBar: View {
    let state: AcctMiniAudioPreviewState
    let onTogglePlay: () -> Void
    let onOpenFull: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let fraction = state.durationSeconds > 0 ? min(1, max(0, state.currentSeconds / state.durationSeconds)) : 0
                ZStack(alignment: .leading) {
                    Rectangle().fill(WakaTheme.playerBorder)
                    Rectangle()
                        .fill(WakaTheme.teal)
                        .frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: 3)

            HStack(spacing: 10) {
                Button(action: onOpenFull) {
                    HStack(spacing: 10) {
                        AcctMiniBookCoverView(
                            title: state.bookTitle,
                            palette: state.cover,
                            width: 36,
                            height: 48
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.bookTitle)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(state.chapterTitle) • \(acctFormatClock(state.currentSeconds))")
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.tealBright)
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                Button(action: onTogglePlay) {
                    Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(WakaTheme.teal)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.isPlaying ? "Tạm dừng" : "Tiếp tục phát")

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white.opacity(0.75))
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng thanh phát thu nhỏ")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .background(WakaTheme.playerDark)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(WakaTheme.playerBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: Color.black.opacity(0.32), radius: 10, y: 4)
    }
}

fileprivate struct AcctMiniBookCoverView: View {
    let title: String
    let palette: AcctCoverPalette
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [Color(hex: palette.primaryHex), Color(hex: palette.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Book spine crease
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: max(3, width * 0.06))
                Rectangle()
                    .fill(Color.black.opacity(0.22))
                    .frame(width: 1)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Spacer()
                    Image(systemName: palette.symbolName)
                        .font(.system(size: max(11, width * 0.22), weight: .semibold))
                        .foregroundStyle(Color(hex: palette.accentHex))
                }
                Spacer(minLength: 2)
                Text(title)
                    .font(.system(size: max(8, width * 0.14), weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(palette.editionLabel)
                    .font(.system(size: max(6.5, width * 0.11), weight: .heavy))
                    .foregroundStyle(Color(hex: palette.accentHex))
                    .lineLimit(1)
            }
            .padding(max(5, width * 0.10))
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: max(6, width * 0.11), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: max(6, width * 0.11), style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
        )
        .accessibilityHidden(true)
    }
}

fileprivate struct AcctNotificationThumbnailView: View {
    let kind: AcctSampleNotificationTargetKind
    let palette: AcctCoverPalette
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: palette.primaryHex), Color(hex: palette.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 4) {
                Image(systemName: kind.thumbnailSymbolName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                Text(kind.thumbnailCaption)
                    .font(.system(size: 7.5, weight: .heavy))
                    .tracking(0.3)
                    .foregroundStyle(Color(hex: palette.accentHex))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .allowsTightening(true)
            }
            .padding(.horizontal, 3)
            .padding(.vertical, 5)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(hex: palette.accentHex).opacity(0.4), lineWidth: 1)
        )
        .accessibilityHidden(true)
    }
}

fileprivate struct AcctMockQRMatrixView: View {
    let seed: String

    var body: some View {
        Canvas { context, size in
            let gridCount = 21
            let cell = min(size.width, size.height) / CGFloat(gridCount)
            let bytes = Array(seed.utf8)

            for row in 0..<gridCount {
                for col in 0..<gridCount {
                    if isFinderModule(row: row, col: col, total: gridCount) || isDataModule(row: row, col: col, bytes: bytes) {
                        let rect = CGRect(
                            x: CGFloat(col) * cell,
                            y: CGFloat(row) * cell,
                            width: cell * 0.94,
                            height: cell * 0.94
                        )
                        context.fill(Path(rect), with: .color(Color(hex: "#181818")))
                    }
                }
            }
        }
    }

    private func isFinderModule(row: Int, col: Int, total: Int) -> Bool {
        let origins = [(0, 0), (0, total - 7), (total - 7, 0)]
        for (r0, c0) in origins {
            let dr = row - r0
            let dc = col - c0
            if dr >= 0 && dr < 7 && dc >= 0 && dc < 7 {
                if dr == 0 || dr == 6 || dc == 0 || dc == 6 {
                    return true
                }
                if dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4 {
                    return true
                }
                return false
            }
        }
        return false
    }

    private func isDataModule(row: Int, col: Int, bytes: [UInt8]) -> Bool {
        if (row < 8 && col < 8) || (row < 8 && col > 12) || (row > 12 && col < 8) {
            return false
        }
        guard !bytes.isEmpty else { return (row + col) % 2 == 0 }
        let idx = (row * 21 + col) % bytes.count
        let mixed = Int(bytes[idx]) ^ (row * 13 + col * 7)
        return (mixed & 1) == 1
    }
}

fileprivate struct AcctCardContainer<Content: View>: View {
    let title: String
    let subtitle: String
    let iconName: String
    let accent: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: iconName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(accent)
                    .frame(width: 32, height: 32)
                    .background(accent.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                Spacer(minLength: 0)
            }

            content()
        }
        .padding(15)
        .background(WakaTheme.cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

fileprivate struct AcctHeroMetricTile: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(WakaTheme.tealBright)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.72))
                Text(value)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

fileprivate struct AcctRoleBadgeView: View {
    let role: AccountRoleState

    var body: some View {
        Text(role.displayTitle)
            .font(.caption2.weight(.heavy))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(badgeBackground)
            .foregroundStyle(badgeForeground)
            .clipShape(Capsule())
    }

    private var badgeBackground: Color {
        switch role {
        case .vipMember: return WakaTheme.vipGold
        case .purchasedOnly: return WakaTheme.indigo
        case .trialReader: return WakaTheme.teal
        case .expiredMember: return WakaTheme.coral
        case .guest: return Color.white.opacity(0.22)
        }
    }

    private var badgeForeground: Color {
        switch role {
        case .vipMember: return Color(hex: "#1A1A1A")
        default: return .white
        }
    }
}

fileprivate struct AcctToastBannerView: View {
    let message: String
    let accentHex: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(Color(hex: accentHex))
                .padding(.top, 1)
            Text(message)
                .font(.caption.weight(.semibold))
                .foregroundStyle(WakaTheme.primaryText)
            Spacer(minLength: 4)
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(WakaTheme.secondaryText)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(12)
        .background(WakaTheme.cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color(hex: accentHex).opacity(0.55), lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

fileprivate struct AcctEmptyHintBox: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(WakaTheme.secondaryText)
            Text(text)
                .font(.caption)
                .foregroundStyle(WakaTheme.secondaryText)
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(WakaTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

enum NoteSyncIdentity {
    static func digest(_ text: String) -> String {
        Data(SHA256.hash(data: Data(text.precomposedStringWithCanonicalMapping.utf8))).base64EncodedString()
    }
    static func scoped(account: String, note: String, key: String) -> String {
        "sync2:" + [account, note, key].map { Data($0.utf8).base64EncodedString() }.joined(separator: ".")
    }
}
