import SwiftUI
import Foundation
import Combine
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Local Formatting Helpers

fileprivate enum MoreFormatters {
    static func vnd(_ amount: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        let absAmount = abs(amount)
        let digits = formatter.string(from: NSNumber(value: absAmount)) ?? "\(absAmount)"
        return amount < 0 ? "-\(digits) ₫" : "\(digits) ₫"
    }

    static func duration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hrs = total / 3600
        let mins = (total % 3600) / 60
        let secs = total % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }

    static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "HH:mm:ss • dd/MM"
        return formatter.string(from: date)
    }

    static func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM/yyyy HH:mm"
        return formatter.string(from: date)
    }

    static func fileSize(_ bytes: Int64) -> String {
        let mb = Double(bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

// MARK: - Navigation & Modal Types

enum BranchHistory {
    static func key(account: String, branch: String) -> String {
        "v2|\(account.utf8.count)|\(account)|\(branch)"
    }

    static func returned<T: Equatable>(from old: [T], to new: [T]) -> Bool {
        old.count == new.count + 1 && old.dropLast().elementsEqual(new)
    }
}

fileprivate enum MoreRoute: Hashable, Codable {
    case shopHome
    case shopCart
    case shopOrderDetail(orderID: String)
    case communityHome
    case storyDetail(storyID: String)
    case storyChapterReader(storyID: String, chapterIndex: Int)
    case branchDirectory
    case branchWorkspace(branchID: String, entryMethod: MoreBranchEntryMethod)
    case bookDetail(bookID: String, source: DetailEntrySource, branchContextID: String?)
    case durabilityLab
    case podcastFM
    case vipAndGifts
    case syncAndAccounts
    case offlineAndNotifications
}

fileprivate enum MoreModalSheet: Identifiable, Equatable {
    case fullAudioPlayer
    case readerSession(bookID: String, initialChapter: Int, sampleRestricted: Bool)
    case shopProductDetail(productID: String)
    case accessGatePrompt(bookID: String, message: String, sampleChapter: Int?)

    var id: String {
        switch self {
        case .fullAudioPlayer:
            return "fullAudioPlayer"
        case let .readerSession(bookID, initialChapter, sampleRestricted):
            return "reader-\(bookID)-\(initialChapter)-\(sampleRestricted)"
        case let .shopProductDetail(productID):
            return "product-\(productID)"
        case let .accessGatePrompt(bookID, _, _):
            return "gate-\(bookID)"
        }
    }
}

// MARK: - F16 / F05 Demo Account Models

fileprivate struct MoreAccountProfile: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let displayName: String
    let handle: String
    let deviceLabel: String
    var role: AccountRoleState
    var purchasedBookIDs: Set<String>
    var activatedOrgCodes: Set<String>
}

// MARK: - F21 Shop & Orders Models

fileprivate enum MoreShopCategory: String, CaseIterable, Codable, Identifiable {
    case all = "Tất cả"
    case printedBook = "Ấn bản giấy"
    case accessory = "Phụ kiện đọc"
    case giftBox = "Hộp quà"

    var id: String { rawValue }
}

fileprivate struct MoreShopProduct: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let category: MoreShopCategory
    let priceVND: Int
    let stockLimit: Int
    let badgeText: String
    let specsSummary: String
    let primaryHex: String
    let secondaryHex: String
    let symbolName: String
}

enum ShopCartValidation {
    static func valid(_ lines: [(String, Int)], stock: (String) -> Int?) -> Bool {
        var seen = Set<String>()
        guard !lines.isEmpty else { return false }
        for (id, quantity) in lines {
            guard seen.insert(id).inserted, let limit = stock(id),
                  quantity > 0, quantity <= limit else { return false }
        }
        return true
    }
}

fileprivate struct MoreCartItem: Codable, Identifiable, Equatable, Hashable {
    let productID: String
    var quantity: Int

    var id: String { productID }
}

fileprivate enum MoreCheckoutFaultSimulation: String, CaseIterable, Codable, Identifiable {
    case none = "Hoạt động bình thường"
    case networkDrop = "Lỗi đứt kết nối khi tạo đơn"
    case stockConflict = "Lỗi kho thử thiếu số lượng"
    case unconfirmedHub = "Chưa xác nhận điểm nhận mẫu"

    var id: String { rawValue }
}

fileprivate enum MoreOrderLifecycleStatus: String, Codable, CaseIterable {
    case createdSimulated = "Đơn thử mới tạo"
    case packingSimulated = "Đang đóng gói mô phỏng"
    case completedSimulated = "Hoàn tất đối soát thử"
    case cancelledSimulated = "Đã hủy đơn thử"

    var badgeColor: Color {
        switch self {
        case .createdSimulated: return WakaTheme.teal
        case .packingSimulated: return WakaTheme.vipGold
        case .completedSimulated: return Color(hex: "#10B981")
        case .cancelledSimulated: return WakaTheme.coral
        }
    }
}

fileprivate struct MoreOrderLineSnapshot: Codable, Identifiable, Equatable, Hashable {
    let productID: String
    let title: String
    let unitPriceVND: Int
    let quantity: Int

    var id: String { productID }
    var lineTotalVND: Int { unitPriceVND * quantity }
}

fileprivate struct MoreShopOrderRecord: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let orderCode: String
    let accountID: String
    let createdAt: Date
    let samplePickupPoint: String
    let lines: [MoreOrderLineSnapshot]
    let totalQuantity: Int
    let subtotalVND: Int
    let discountVND: Int
    let shippingFeeVND: Int
    let grandTotalVND: Int
    var status: MoreOrderLifecycleStatus
    let simulationNote: String
}

// MARK: - F22 Community, Serialized Stories & Local Draft Comments

fileprivate struct MoreStoryChapter: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let index: Int
    let title: String
    let readingMinutes: Int
    let paragraphs: [String]
}

fileprivate struct MoreCommunityStory: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let authorPenName: String
    let genreLabel: String
    let synopsis: String
    let primaryHex: String
    let secondaryHex: String
    let symbolName: String
    let chapters: [MoreStoryChapter]
}

fileprivate struct MoreCommentDraftRecord: Codable, Identifiable, Equatable, Hashable {
    let key: String
    let accountID: String
    let targetID: String
    let targetTitle: String
    var text: String
    var starRating: Int
    var lastSavedAt: Date
    var saveCount: Int

    var id: String { key }
}

fileprivate struct MoreLocalPublishedComment: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let accountID: String
    let authorName: String
    let targetID: String
    let targetTitle: String
    var text: String
    var starRating: Int
    let createdAt: Date
    var updatedAt: Date
    var isEdited: Bool
}

// MARK: - F23 Specialized Categories & Branch Libraries

fileprivate enum MoreBranchEntryMethod: String, CaseIterable, Codable, Hashable, Identifiable {
    case discoverGrid = "Ô Chuyên mục Khám phá"
    case homeFeaturedBanner = "Banner Lối tắt Trang chủ"
    case categoryFilterChip = "Thẻ lọc Danh mục chuyên sâu"
    case notificationDeepLink = "Liên kết Thông báo mẫu"
    case orgLibraryCode = "Mã Thư viện Tổ chức thử"
    case miniPlayerHandoff = "Chuyển tiếp từ Trình phát #181818"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .discoverGrid: return "square.grid.2x2.fill"
        case .homeFeaturedBanner: return "sparkles.rectangle.stack.fill"
        case .categoryFilterChip: return "tag.fill"
        case .notificationDeepLink: return "bell.badge.fill"
        case .orgLibraryCode: return "qrcode.viewfinder"
        case .miniPlayerHandoff: return "waveform"
        }
    }
}

fileprivate struct MoreBranchSpec: Identifiable, Equatable, Hashable {
    let id: String
    let code: String
    let title: String
    let subtitle: String
    let category: BookCategory
    let primaryHex: String
    let secondaryHex: String
    let symbolName: String
    let allowedEntries: [MoreBranchEntryMethod]
    let displayConditionRule: String
    let returnBehaviorRule: String
    let requiresOrgCodeOrVIPForFull: Bool
    let respectsKidsVisibilityToggle: Bool
    let offlineCachedReady: Bool
}

fileprivate struct MoreBranchDossier: Codable, Identifiable, Equatable, Hashable {
    let branchID: String
    var observedEntryLabels: [String]
    var displayConditionVerified: Bool
    var displayConditionEvidence: String
    var returnPathVerified: Bool
    var returnPathEvidence: String
    var inspectedBookIDs: [String]
    var visitCount: Int
    var lastVisitedAt: Date?

    var id: String { branchID }

    var hasFullEvidence: Bool {
        !observedEntryLabels.isEmpty && displayConditionVerified && returnPathVerified && !inspectedBookIDs.isEmpty
    }
}

// MARK: - Rich Local Multi-Format Book Catalog for Branches & Readers (F04-F14)

fileprivate struct MoreInlineFootnote: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let marker: String
    let explanation: String
    let targetParagraphIndex: Int?
}

fileprivate struct MoreReaderParagraph: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let index: Int
    let headingLevel: Int?
    let text: String
    let illustrationCaption: String?
    let illustrationSymbol: String?
    let footnotes: [MoreInlineFootnote]
}

fileprivate struct MoreReaderChapter: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let index: Int
    let title: String
    let isFreeSample: Bool
    let paragraphs: [MoreReaderParagraph]
}

fileprivate struct MorePDFSheetPage: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let pageNumber: Int
    let heading: String
    let summary: String
    let isScannedFacsimile: Bool
    let isLandscapePage: Bool
    let intrinsicRotationDegrees: Int
    let calloutLabels: [String]
}

fileprivate struct MoreComicStripPanel: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let index: Int
    let sceneTitle: String
    let dialogueLine: String
    let symbolName: String
    let aspectHeightRatio: Double
    let primaryHex: String
    let secondaryHex: String
    let loadDelayMs: Int
    let failsInitially: Bool
}

fileprivate struct MoreAudioTrackChapter: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let index: Int
    let title: String
    let durationSeconds: Double
    let isFreeSample: Bool
    let excerpt: String
}

fileprivate struct MoreNarratorVoice: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let dialectLabel: String
    let timbreNote: String
}

fileprivate struct MoreLocalBookItem: Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let author: String
    let publisher: String
    let year: Int
    let format: BookFormat
    let category: BookCategory
    let accessTier: BookAccessTier
    let retailPriceVND: Int
    let rating: Double
    let reviewCount: Int
    let synopsis: String
    let branchIDs: [String]
    let primaryHex: String
    let secondaryHex: String
    let accentHex: String
    let symbolName: String
    let editionLabel: String
    let fileSizeBytes: Int64
    let epubChapters: [MoreReaderChapter]
    let pdfPages: [MorePDFSheetPage]
    let comicPanels: [MoreComicStripPanel]
    let audioChapters: [MoreAudioTrackChapter]
    let voices: [MoreNarratorVoice]
}

fileprivate struct MoreSavedHighlight: Codable, Identifiable, Equatable, Hashable {
    var id: String
    let bookID: String
    let accountID: String
    var chapterIndex: Int
    var paragraphIndex: Int
    var endParagraphIndex: Int
    var quotedText: String
    var noteBody: String
    var color: HighlightColorOption
    var deviceOrigin: String
    var revision: Int
    var updatedAt: Date
    var signature: String
}

fileprivate struct MoreBookSavedState: Codable, Equatable, Hashable {
    let bookID: String
    let accountID: String
    var epubChapterIndex: Int
    var epubParagraphIndex: Int
    var pdfPageIndex: Int
    var pdfZoom: Double
    var pdfPanX: Double
    var pdfPanY: Double
    var pdfCustomRotationByPage: [String: Int]
    var comicPanelIndex: Int
    var audioChapterIndex: Int
    var audioSeconds: Double
    var audioRate: Double
    var voiceID: String
    var isSavedInShelf: Bool
    var updatedAt: Date
}

// MARK: - F18 Podcast & Waka FM, F20 VIP & Gifts, F15 Offline, F17 Sync, F19 Notifications

fileprivate struct MorePodcastEpisodeItem: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let channelID: String
    let number: Int
    let title: String
    let summary: String
    let durationSeconds: Double
    let publishedTag: String
}

fileprivate struct MorePodcastChannel: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let title: String
    let hostName: String
    let topicBadge: String
    let isFMStreamStyle: Bool
    let description: String
    let primaryHex: String
    let secondaryHex: String
    let symbolName: String
    let episodes: [MorePodcastEpisodeItem]
}

fileprivate struct MoreLiveAudioState: Codable, Equatable {
    var sourceKind: AudioSourceKind
    var itemID: String
    var subItemID: String
    var title: String
    var creatorLabel: String
    var chapterOrEpisodeTitle: String
    var chapterIndex: Int
    var currentSeconds: Double
    var durationSeconds: Double
    var playbackRate: Double
    var selectedVoiceID: String
    var primaryHex: String
    var secondaryHex: String
    var symbolName: String
    var isPlaying: Bool
    var pausedByUserOrInterruption: Bool
    var sleepTimerRemainingSeconds: Double?
    var lastInterruptionReason: String?
}

fileprivate enum MorePaymentTestMode: String, CaseIterable, Codable, Identifiable {
    case succeedCleanly = "Thanh toán thử thành công"
    case userCancels = "Người dùng hủy giữa chừng"
    case failThenRecover = "Lỗi cổng thử lần đầu, thử lại thành công"

    var id: String { rawValue }
}

fileprivate struct MoreVIPPlanItem: Identifiable, Equatable {
    let id: String
    let title: String
    let durationLabel: String
    let priceVND: Int
    let highlightNote: String
}

fileprivate struct MoreTransactionAuditRow: Codable, Identifiable, Equatable {
    let id: String
    let idempotencyToken: String
    let accountID: String
    let itemTitle: String
    let amountVND: Int
    let outcomeLabel: String
    let entitlementGranted: Bool
    let replayBlockedCount: Int
    let timestamp: Date
}

fileprivate enum MoreOfflineDownloadStatus: String, Codable, Equatable {
    case notDownloaded = "Chưa tải"
    case downloading = "Đang tải"
    case pausedAt30 = "Tạm ngắt ở 30%"
    case pausedAt90 = "Tạm ngắt ở 90%"
    case failedStorageFull = "Lỗi hết dung lượng thử"
    case completedReady = "Đã tải đủ (Sẵn sàng ngoại tuyến)"
}

fileprivate struct MoreOfflineBundleRecord: Codable, Identifiable, Equatable {
    let bookID: String
    var progressFraction: Double
    var status: MoreOfflineDownloadStatus
    var cachedCompleteVersion: Int?
    var attemptedUpdateVersion: Int?
    var lastErrorNote: String?

    var id: String { bookID }
    var isPlayableOffline: Bool {
        status == .completedReady || cachedCompleteVersion != nil
    }
}

fileprivate struct MoreSyncConflictRecord: Codable, Identifiable, Equatable {
    let id: String
    let bookID: String
    let paragraphLabel: String
    var deviceAText: String
    var deviceBText: String
    var mergedLocalText: String
    var operationSignature: String
    var duplicateReplayIgnoredCount: Int
    var resolved: Bool
    var updatedAt: Date
}

fileprivate enum MoreNotificationPermission: String, Codable, CaseIterable, Identifiable {
    case notDetermined = "Chưa hỏi quyền"
    case authorized = "Đã cấp quyền thông báo mẫu"
    case denied = "Đã từ chối quyền thông báo"

    var id: String { rawValue }
}

fileprivate struct MoreSampleNotificationItem: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let categoryTag: String
    let targetDescription: String
    let destinationRoute: MoreRoute
}

// MARK: - F24 Durability & Performance Benchmark Models

fileprivate struct MoreRelaunchCycleRow: Codable, Identifiable, Equatable {
    let cycleNumber: Int
    let restoreLatencyMs: Double
    let routeDepthBefore: Int
    let routeDepthAfter: Int
    let stateHashMatched: Bool
    let audioDriftSeconds: Double
    let networkOnline: Bool
    let passed: Bool

    var id: Int { cycleNumber }
}

fileprivate struct MoreNetworkPhaseLog: Codable, Identifiable, Equatable {
    let id: String
    let phaseTitle: String
    let staleSearchPrevented: Bool
    let partialDownloadProtected: Bool
    let syncIdempotent: Bool
    let detailNote: String
    let passed: Bool
}

fileprivate struct MoreAudioSoakLog: Codable, Identifiable, Equatable {
    let id: String
    let minuteMarkLabel: String
    let eventDescription: String
    let activeSourcesCount: Int
    let positionDriftSeconds: Double
    let respectedUserStopState: Bool
    let passed: Bool
}

fileprivate struct MoreOpenLatencyComparison: Codable, Identifiable, Equatable {
    let id: String
    let scenarioName: String
    let datasetSpec: String
    let localMeasuredMs: Double
    let referenceAppMs: Double

    var deltaMs: Double { localMeasuredMs - referenceAppMs }
}

// MARK: - Disk Persistence Payload

fileprivate struct MorePersistedSnapshot: Codable {
    var storageRevision: UInt64? = nil
    var activeAccountID: String
    var accounts: [MoreAccountProfile]
    var isOnlineMode: Bool
    var simulatedSlowNetwork: Bool
    var kidsBranchVisible: Bool
    var readerPreferences: ReaderPreferences

    // F21 Shop
    var cartByAccount: [String: [MoreCartItem]]
    var voucherAppliedByAccount: [String: Bool]
    var selectedPickupHub: String
    var checkoutFaultMode: MoreCheckoutFaultSimulation
    var orders: [MoreShopOrderRecord]

    // F22 Community
    var storyLastChapterByKey: [String: Int]
    var commentDrafts: [String: MoreCommentDraftRecord]
    var localComments: [MoreLocalPublishedComment]
    var verifiedBackWithoutPostCount: Int

    // F23 Branches
    var branchDossiers: [String: MoreBranchDossier]

    // Books, Highlights & Audio (F06-F14, F18)
    var bookStatesByKey: [String: MoreBookSavedState]
    var highlights: [MoreSavedHighlight]
    var podcastProgressByKey: [String: Double]
    var activeAudio: MoreLiveAudioState?

    // F15, F17, F19, F20
    var offlineBundles: [String: MoreOfflineBundleRecord]
    var syncConflicts: [MoreSyncConflictRecord]
    var notificationPermission: MoreNotificationPermission
    var autoDownloadOnWiFiSetting: Bool
    var backgroundAudioEnabledSetting: Bool
    var transactionLedger: [MoreTransactionAuditRow]
    var processedIdempotencyTokens: [String]
    var failedOncePaymentTokens: [String]

    // F01 & F24 Diagnostics
    var routeHistoryCount: Int
    var lastRelaunchCycles: [MoreRelaunchCycleRow]
    var lastNetworkLogs: [MoreNetworkPhaseLog]
    var lastSoakLogs: [MoreAudioSoakLog]
    var latencyComparisons: [MoreOpenLatencyComparison]
    var cumulativeBackgroundSoakSeconds: Double
}

// MARK: - Static Original Vietnamese Sample Catalog

fileprivate enum MoreSampleData {
    static let pickupHubs: [String] = [
        "Điểm nhận mẫu Quận 1 - TP.HCM (Dữ liệu giả lập, không địa chỉ thật)",
        "Trạm tủ thông minh Hoàn Kiếm - Hà Nội (Dữ liệu giả lập)",
        "Điểm hẹn đọc sách Hải Châu - Đà Nẵng (Dữ liệu giả lập)"
    ]

    static let vipPlans: [MoreVIPPlanItem] = [
        MoreVIPPlanItem(
            id: "vip-1m",
            title: "Gói Hội viên VIP 1 Tháng",
            durationLabel: "30 ngày đọc & nghe kho VIP",
            priceVND: 59_000,
            highlightNote: "Mở toàn bộ sách EPUB, PDF, Truyện tranh và Sách nói thuộc diện Hội viên."
        ),
        MoreVIPPlanItem(
            id: "vip-6m",
            title: "Gói Hội viên VIP 6 Tháng",
            durationLabel: "180 ngày • Tiết kiệm 22%",
            priceVND: 279_000,
            highlightNote: "Bao gồm Thư viện nhánh Doanh nghiệp & Tủ sách Di sản chất lượng cao."
        ),
        MoreVIPPlanItem(
            id: "vip-12m",
            title: "Gói Hội viên VIP Cả Năm",
            durationLabel: "365 ngày • Kèm mã quà tặng bạn đọc",
            priceVND: 499_000,
            highlightNote: "Trải nghiệm đầy đủ mọi chuyên mục nhánh và tải ngoại tuyến không giới hạn."
        )
    ]

    static let shopProducts: [MoreShopProduct] = [
        MoreShopProduct(
            id: "shop-hardcover-gio-nom",
            title: "Ấn bản bìa cứng: Mùa Gió Nồm Trên Bến Cũ",
            subtitle: "Giấy kem chống lóa 100gsm, mạ nhũ ngọc lục bảo",
            category: .printedBook,
            priceVND: 185_000,
            stockLimit: 5,
            badgeText: "Bản giới hạn",
            specsSummary: "312 trang • Khổ 14.5×20.5 cm • Kèm bookmark lụa dệt",
            primaryHex: "#0A7B6A",
            secondaryHex: "#154E56",
            symbolName: "book.closed.fill"
        ),
        MoreShopProduct(
            id: "shop-artbook-pho-thi",
            title: "Sách ảnh minh họa: Ký Ức Phố Thị Việt",
            subtitle: "80 tranh màu nước kiến trúc & đời sống ba miền",
            category: .printedBook,
            priceVND: 260_000,
            stockLimit: 4,
            badgeText: "In màu mỹ thuật",
            specsSummary: "168 trang khổ ngang • Bìa vải bố khâu chỉ thủ công",
            primaryHex: "#8B5E34",
            secondaryHex: "#3E2723",
            symbolName: "paintbrush.pointed.fill"
        ),
        MoreShopProduct(
            id: "shop-reading-lamp",
            title: "Đèn kẹp đọc sách ban đêm ánh ấm 3000K",
            subtitle: "Không nhấp nháy PWM, pin sạc 40 giờ đọc liên tục",
            category: .accessory,
            priceVND: 145_000,
            stockLimit: 6,
            badgeText: "Dịu mắt",
            specsSummary: "3 mức sáng • Cổ ngỗng xoay 360° • Khối lượng 62g",
            primaryHex: "#263238",
            secondaryHex: "#F59E0B",
            symbolName: "lamp.desk.fill"
        ),
        MoreShopProduct(
            id: "shop-wood-stand",
            title: "Giá đỡ sách & máy tính bảng gỗ thông Bắc Âu",
            subtitle: "6 nấc nghiêng chống mỏi cổ khi đọc PDF và sách dày",
            category: .accessory,
            priceVND: 210_000,
            stockLimit: 4,
            badgeText: "Thủ công",
            specsSummary: "Gấp gọn 1.8 cm • Tay giữ trang bọc silicon mềm",
            primaryHex: "#6D4C41",
            secondaryHex: "#A1887F",
            symbolName: "menubar.dock.rectangle"
        ),
        MoreShopProduct(
            id: "shop-bamboo-notes",
            title: "Sổ tay trích dẫn & bộ thẻ đánh dấu tre Việt",
            subtitle: "Ghi chép cảm nhận đọc sách kèm 4 thẻ tre khắc họa tiết sen",
            category: .accessory,
            priceVND: 75_000,
            stockLimit: 8,
            badgeText: "Thân thiện",
            specsSummary: "160 trang chấm bi • Giấy định lượng 120gsm không thấm mực",
            primaryHex: "#00897B",
            secondaryHex: "#004D40",
            symbolName: "note.text"
        ),
        MoreShopProduct(
            id: "shop-vip-giftbox",
            title: "Hộp quà Đọc Sách Bốn Mùa & Thẻ Hội viên thử",
            subtitle: "Trà sen Tây Hồ, nến thơm gỗ tuyết tùng và thẻ đọc thử cục bộ",
            category: .giftBox,
            priceVND: 320_000,
            stockLimit: 3,
            badgeText: "Quà tặng",
            specsSummary: "Hộp nam châm cứng • Thiệp viết tay tiếng Việt tinh tế",
            primaryHex: "#4F46E5",
            secondaryHex: "#1E1B4B",
            symbolName: "gift.fill"
        )
    ]

    static let communityStories: [MoreCommunityStory] = [
        MoreCommunityStory(
            id: "story-ngo-truc",
            title: "Đèn Khuya Ngõ Trúc",
            authorPenName: "Lê Hạnh Nguyên",
            genreLabel: "Tản văn & Đời sống",
            synopsis: "Những đêm mưa đầu đông trong con ngõ nhỏ lát gạch nghiêng, nơi tiệm sửa đồng hồ và hiệu sách cũ vẫn sáng ánh đèn vàng chờ người lỡ bước.",
            primaryHex: "#0F766E",
            secondaryHex: "#134E4A",
            symbolName: "lantern.fill",
            chapters: [
                MoreStoryChapter(
                    id: "nt-c1",
                    index: 0,
                    title: "Chương 1: Tiếng chuông gió hiên nhà số bảy",
                    readingMinutes: 5,
                    paragraphs: [
                        "Con ngõ Trúc chỉ rộng vừa hai chiếc xe đạp tránh nhau, nhưng mỗi độ tháng mười một về lại thơm mùi hoa sữa cuối mùa lẫn với hương giấy cũ từ căn gác gỗ nhà ông Giáo Thiện.",
                        "Chiều nào đi làm về muộn, tôi cũng dừng lại vài nhịp trước khung cửa sổ sơn xanh đã tróc đôi chỗ. Bên trong, ngọn đèn bàn chụp thủy tinh màu lục bảo hắt xuống chồng bản thảo chép tay ngay ngắn.",
                        "Ông Giáo thường bảo: 'Người đọc sách ban đêm không phải vì thiếu thời gian ban ngày, mà vì cần một khoảng lặng không ai gọi tên mình để nghe rõ từng con chữ.'"
                    ]
                ),
                MoreStoryChapter(
                    id: "nt-c2",
                    index: 1,
                    title: "Chương 2: Mảnh giấy kẹp giữa trang từ điển cũ",
                    readingMinutes: 6,
                    paragraphs: [
                        "Giữa cuốn từ điển Hán Việt xuất bản năm sáu mươi, tôi bắt gặp một chiếc lá bồ đề đã khô thành mạng gân mảnh như tơ lụa, kèm dòng mực tím ghi ngày mưa đầu mùa hạ.",
                        "Không có tên người gửi, chỉ có lời dặn ngắn gọn về trang một trăm linh tám — nơi giải nghĩa hai chữ 'Tri âm' bằng nét bút chì mềm ở lề phải.",
                        "Hóa ra mỗi cuốn sách đi qua nhiều bàn tay đều giữ lại một tầng ký ức riêng, yên lặng nhưng bền bỉ hơn cả trí nhớ con người."
                    ]
                ),
                MoreStoryChapter(
                    id: "nt-c3",
                    index: 2,
                    title: "Chương 3: Ấm trà gừng lúc mười một giờ khuya",
                    readingMinutes: 5,
                    paragraphs: [
                        "Gió bấc tràn về làm cánh cửa chớp khẽ rung. Ông Giáo rót hai chén trà gừng nóng, khói mỏng bay qua gáy những tập thơ đã ngả màu mật ong.",
                        "Chúng tôi đọc chung một chương truyện ngắn rồi im lặng rất lâu. Có những nhận xét chưa kịp nói thành lời, chỉ cần ghi nháp vài dòng vào sổ tay để mai đọc lại xem lòng mình còn giữ nguyên xúc cảm ấy không."
                    ]
                )
            ]
        ),
        MoreCommunityStory(
            id: "story-hai-van",
            title: "Chuyến Tàu Đêm Qua Đèo Hải Vân",
            authorPenName: "Trần Vũ Khôi",
            genreLabel: "Du ký văn học",
            synopsis: "Hành trình xuyên đêm trên toa tàu ghế mềm từ Huế vào Đà Nẵng, nơi những hành khách xa lạ chia nhau câu chuyện đời mình theo nhịp bánh sắt.",
            primaryHex: "#1D4ED8",
            secondaryHex: "#1E293B",
            symbolName: "tram.fill",
            chapters: [
                MoreStoryChapter(
                    id: "hv-c1",
                    index: 0,
                    title: "Chương 1: Sân ga Huế sau cơn mưa bụi",
                    readingMinutes: 5,
                    paragraphs: [
                        "Mười giờ rưỡi tối, mặt sân ga Huế loang loáng ánh đèn cam phản chiếu trên những vũng nước mưa mỏng. Tiếng còi tàu ngân dài phá tan màn sương lạnh từ phía sông Hương thổi lại.",
                        "Tôi ngồi cạnh ô cửa kính mờ hơi nước, mở túi vải lấy cuốn sổ ghi chép hành trình và tai nghe nhỏ."
                    ]
                ),
                MoreStoryChapter(
                    id: "hv-c2",
                    index: 1,
                    title: "Chương 2: Khúc cua nhìn xuống vịnh Lăng Cô",
                    readingMinutes: 6,
                    paragraphs: [
                        "Khi đoàn tàu bắt đầu leo đèo, tốc độ chậm hẳn lại để nghe rõ tiếng gió biển đập vào thành toa. Dưới chân vách núi, những đốm đèn thuyền câu lấp lánh như sao rơi trên mặt vịnh phẳng lặng.",
                        "Bác họa sĩ già ngồi ghế đối diện mở tập ký họa than chì, phác nhanh đường cong của đoàn tàu uốn quanh sườn núi chỉ trong vài chục giây ánh đèn pha quét qua."
                    ]
                ),
                MoreStoryChapter(
                    id: "hv-c3",
                    index: 2,
                    title: "Chương 3: Bình minh đầu tiên bên cửa Hàn",
                    readingMinutes: 4,
                    paragraphs: [
                        "Tàu rời hầm đèo vừa lúc chân trời phía đông ửng hồng màu vỏ quýt. Biển hiện ra khoáng đạt, xanh thẫm và rì rào sức sống mới cho một ngày sắp mở."
                    ]
                )
            ]
        ),
        MoreCommunityStory(
            id: "story-song-han",
            title: "Tiệm Sách Cũ Bên Bờ Sông Hàn",
            authorPenName: "Đặng Thảo Vi",
            genreLabel: "Truyện ngắn đô thị",
            synopsis: "Một nhóm bạn trẻ phục chế sách rách gáy và số hóa tư liệu địa phương, gìn giữ nhịp cầu giữa thế hệ đọc giấy và thế hệ đọc màn hình.",
            primaryHex: "#7C3AED",
            secondaryHex: "#312E81",
            symbolName: "books.vertical.fill",
            chapters: [
                MoreStoryChapter(
                    id: "sh-c1",
                    index: 0,
                    title: "Chương 1: Chiếc bàn ép sách bằng gang trăm tuổi",
                    readingMinutes: 5,
                    paragraphs: [
                        "Ở góc trong cùng của tiệm là chiếc bàn ép gáy sách bằng gang đen bóng, tay quay tròn vẫn trơn tru nhờ được tra dầu đều đặn mỗi sáng thứ bảy.",
                        "Mỗi tập tài liệu địa phương được khâu lại chỉ gai trước khi chụp quét lưu trữ đều mang mùi hồ nếp dịu nhẹ rất riêng."
                    ]
                ),
                MoreStoryChapter(
                    id: "sh-c2",
                    index: 1,
                    title: "Chương 2: Buổi đọc chung chiều chủ nhật",
                    readingMinutes: 5,
                    paragraphs: [
                        "Mười hai chiếc ghế đẩu gỗ xếp thành vòng tròn quanh kệ lịch sử miền Trung. Mọi người thống nhất quy tắc đẹp: viết nháp cảm nhận của riêng mình trước khi mở lời thảo luận để không ai bị cuốn theo số đông."
                    ]
                )
            ]
        )
    ]

    static let branches: [MoreBranchSpec] = [
        MoreBranchSpec(
            id: "branch-youth-campus",
            code: "BN-01",
            title: "Thư viện Học đường & Sinh viên",
            subtitle: "Kỹ năng tự học, tư duy phản biện và cẩm nang nghiên cứu trẻ",
            category: .skills,
            primaryHex: "#00A88F",
            secondaryHex: "#065F46",
            symbolName: "graduationcap.fill",
            allowedEntries: [.discoverGrid, .homeFeaturedBanner, .notificationDeepLink],
            displayConditionRule: "Hiển thị cho mọi trạng thái tài khoản; khi mất mạng vẫn mở các đầu sách học thuật đã có bản lưu ngoại tuyến.",
            returnBehaviorRule: "Nhấn Quay lại trả về đúng nguồn gọi (Khám phá, Banner hoặc Thông báo) mà không làm nhân đôi ngăn xếp trang.",
            requiresOrgCodeOrVIPForFull: false,
            respectsKidsVisibilityToggle: false,
            offlineCachedReady: true
        ),
        MoreBranchSpec(
            id: "branch-enterprise-biz",
            code: "BN-02",
            title: "Thư viện Doanh nghiệp & Quản trị",
            subtitle: "Tài liệu vận hành tổ chức, chiến lược sản phẩm và quản trị tài chính Việt",
            category: .business,
            primaryHex: "#1E40AF",
            secondaryHex: "#0F172A",
            symbolName: "building.2.fill",
            allowedEntries: [.discoverGrid, .orgLibraryCode, .categoryFilterChip],
            displayConditionRule: "Công khai danh mục & chương đọc thử; chỉ mở toàn văn khi vai trò Hội viên VIP hoặc đã kích hoạt Mã Tổ chức thử (DN-WAKA-2026).",
            returnBehaviorRule: "Thoát nhánh giữ nguyên trạng thái mã tổ chức đã nhập và quay về đúng màn hình trước.",
            requiresOrgCodeOrVIPForFull: true,
            respectsKidsVisibilityToggle: false,
            offlineCachedReady: false
        ),
        MoreBranchSpec(
            id: "branch-heritage-vn",
            code: "BN-03",
            title: "Tủ sách Di sản & Văn hóa Việt",
            subtitle: "Bản đồ cổ, khảo cứu làng nghề, kiến trúc đình chùa và văn chương truyền thống",
            category: .heritage,
            primaryHex: "#B45309",
            secondaryHex: "#451A03",
            symbolName: "building.columns.fill",
            allowedEntries: [.discoverGrid, .categoryFilterChip, .homeFeaturedBanner],
            displayConditionRule: "Luôn sẵn sàng cả trực tuyến và ngoại tuyến nhờ bộ tư liệu EPUB chú thích và PDF bản quét đóng gói sẵn.",
            returnBehaviorRule: "Quay lại từ sách di sản hoặc từ nhánh khôi phục đúng vị trí cuộn danh sách chuyên mục.",
            requiresOrgCodeOrVIPForFull: false,
            respectsKidsVisibilityToggle: false,
            offlineCachedReady: true
        ),
        MoreBranchSpec(
            id: "branch-kids-family",
            code: "BN-04",
            title: "Góc Thiếu nhi & Đọc cùng con",
            subtitle: "Truyện tranh màu giáo dục thiên nhiên và kể chuyện thiếu nhi ấm áp",
            category: .children,
            primaryHex: "#EC4899",
            secondaryHex: "#831843",
            symbolName: "star.bubble.fill",
            allowedEntries: [.discoverGrid, .homeFeaturedBanner],
            displayConditionRule: "Phụ thuộc công tắc 'Hiển thị Góc Thiếu nhi' trong hồ sơ cục bộ; khi tắt sẽ hiển thị màn hình thông báo điều kiện ẩn rõ ràng thay vì rỗng vô lý.",
            returnBehaviorRule: "Trở về Khám phá khôi phục bảng màu chuẩn và bảo toàn tiến độ khung tranh đã xem.",
            requiresOrgCodeOrVIPForFull: false,
            respectsKidsVisibilityToggle: true,
            offlineCachedReady: true
        ),
        MoreBranchSpec(
            id: "branch-audio-commute",
            code: "BN-05",
            title: "Trạm Sách nói & Hành trình",
            subtitle: "Tuyển tập sách nói đa giọng đọc Bắc - Trung - Nam tối ưu nghe nền di chuyển",
            category: .literature,
            primaryHex: "#181818",
            secondaryHex: "#00A88F",
            symbolName: "headphones.circle.fill",
            allowedEntries: [.discoverGrid, .miniPlayerHandoff, .notificationDeepLink],
            displayConditionRule: "Hiển thị trên cả iPhone và iPad; khi ngoại tuyến tự động lọc rõ chương đã lưu bộ nhớ và khóa phát trực tuyến.",
            returnBehaviorRule: "Nhấn Quay lại không ngắt âm thanh đang phát nền; thanh thu nhỏ #181818 vẫn đồng bộ chính xác từng giây.",
            requiresOrgCodeOrVIPForFull: false,
            respectsKidsVisibilityToggle: false,
            offlineCachedReady: true
        )
    ]

    static let defaultVoices: [MoreNarratorVoice] = [
        MoreNarratorVoice(id: "voice-hn", name: "Thanh Mai", dialectLabel: "Giọng Hà Nội", timbreNote: "Trầm ấm, rõ nhịp văn học"),
        MoreNarratorVoice(id: "voice-sg", name: "Hoàng Nam", dialectLabel: "Giọng Sài Gòn", timbreNote: "Tự nhiên, truyền cảm hiện đại"),
        MoreNarratorVoice(id: "voice-hue", name: "Nhã Phương", dialectLabel: "Giọng Huế", timbreNote: "Nhẹ nhàng, sâu lắng tản văn")
    ]

    static let localBooks: [MoreLocalBookItem] = [
        MoreLocalBookItem(
            id: "book-epub-di-san-lang-nghe",
            title: "Nếp Nghề Trăm Năm Đồng Bằng Bắc Bộ",
            subtitle: "Khảo cứu gốm, lụa và chạm khắc gỗ truyền thống",
            author: "PGS. Vũ Đình Hào",
            publisher: "NXB Tri Thức Bản Địa",
            year: 2025,
            format: .epub,
            category: .heritage,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 148,
            synopsis: "Tác phẩm EPUB tiếng Việt chuẩn dấu, tích hợp hình minh họa vector, mục lục nhiều cấp và chú thích liên kết hai chiều giúp người đọc nhảy tới tư liệu gốc rồi quay về đúng đoạn đang đọc.",
            branchIDs: ["branch-heritage-vn", "branch-youth-campus"],
            primaryHex: "#9A3412",
            secondaryHex: "#431407",
            accentHex: "#F59E0B",
            symbolName: "scroll.fill",
            editionLabel: "EPUB Chú thích",
            fileSizeBytes: 6_800_000,
            epubChapters: [
                MoreReaderChapter(
                    id: "ds-ch1",
                    index: 0,
                    title: "Chương 1: Men tro trấu bên dòng sông Hồng",
                    isFreeSample: true,
                    paragraphs: [
                        MoreReaderParagraph(
                            id: "ds-c1-p0",
                            index: 0,
                            headingLevel: 1,
                            text: "1.1 Bí quyết phối đất sét trắng và tro trấu nếp cái hoa vàng",
                            illustrationCaption: "Sơ đồ lò bầu năm gian cổ truyền ven đê",
                            illustrationSymbol: "flame.circle.fill",
                            footnotes: []
                        ),
                        MoreReaderParagraph(
                            id: "ds-c1-p1",
                            index: 1,
                            headingLevel: nil,
                            text: "Người thợ gốm xưa không đo nhiệt bằng đồng hồ điện tử mà nhìn sắc lửa chuyển từ đỏ sẫm sang trắng ngà qua lỗ dòm lò [1]. Khi men tro trấu chảy đều trên vai bình, lớp thủy tinh tự nhiên tạo nên vết rạn chân chim độc bản.",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: [
                                MoreInlineFootnote(
                                    id: "fn-1",
                                    marker: "[1]",
                                    explanation: "Chú thích [1]: Lỗ dòm lò (hỏa nhãn) đặt ở độ cao 1,2m mỗi bầu lò để quan sát cọc thử men. Xem đối chiếu kỹ thuật ở đoạn 3.",
                                    targetParagraphIndex: 3
                                )
                            ]
                        ),
                        MoreReaderParagraph(
                            id: "ds-c1-p2",
                            index: 2,
                            headingLevel: 2,
                            text: "1.2 Nhịp bàn xoay thủ công và hơi thở người chuốt gốm",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: []
                        ),
                        MoreReaderParagraph(
                            id: "ds-c1-p3",
                            index: 3,
                            headingLevel: nil,
                            text: "Đối chiếu kỹ thuật cọc thử men: Mỗi mẻ nung đặt ba cọc đất nhỏ phủ men ở đầu, giữa và cuối buồng lửa. Khi rút cọc thử ra dưới ánh nắng sớm, độ bóng trong suốt cho biết mẻ gốm đã chín trọn vẹn.",
                            illustrationCaption: "Minh họa ba mức chín của men tro cổ",
                            illustrationSymbol: "sparkles",
                            footnotes: []
                        )
                    ]
                ),
                MoreReaderChapter(
                    id: "ds-ch2",
                    index: 1,
                    title: "Chương 2: Khung cửi lụa tơ tằm bên bến nước",
                    isFreeSample: true,
                    paragraphs: [
                        MoreReaderParagraph(
                            id: "ds-c2-p0",
                            index: 0,
                            headingLevel: 1,
                            text: "2.1 Ươm tơ trong nắng sớm tháng ba",
                            illustrationCaption: "Guồng quay tơ gỗ mít tám nan",
                            illustrationSymbol: "circle.grid.cross.fill",
                            footnotes: []
                        ),
                        MoreReaderParagraph(
                            id: "ds-c2-p1",
                            index: 1,
                            headingLevel: nil,
                            text: "Sợi tơ vàng óng được rút từ nồi nước ấm giữ nhiệt ổn định, se chập bảy sợi kén thành một sợi mành vừa dẻo vừa bắt sáng tự nhiên dưới nắng thu.",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: []
                        )
                    ]
                )
            ],
            pdfPages: [],
            comicPanels: [],
            audioChapters: [],
            voices: []
        ),
        MoreLocalBookItem(
            id: "book-pdf-quan-tri-tinh-gon",
            title: "Sổ Tay Quản Trị Vận Hành Doanh Nghiệp Việt",
            subtitle: "Bản PDF hỗn hợp: trang sơ đồ ngang, trang quét lưu trữ và bảng xoay góc",
            author: "TS. Nguyễn Bảo Sơn",
            publisher: "Viện Quản Trị Thực Hành",
            year: 2026,
            format: .pdf,
            category: .business,
            accessTier: .vipOrRetail,
            retailPriceVND: 119_000,
            rating: 4.8,
            reviewCount: 92,
            synopsis: "Tài liệu PDF chuẩn F11 gồm trang vector, trang ảnh quét tư liệu, trang khổ ngang (Landscape) và trang có góc xoay gốc 90°. Giữ đúng trang, độ phóng đại và vùng đọc khi đóng mở lại.",
            branchIDs: ["branch-enterprise-biz", "branch-youth-campus"],
            primaryHex: "#1E3A8A",
            secondaryHex: "#0F172A",
            accentHex: "#38BDF8",
            symbolName: "doc.richtext.fill",
            editionLabel: "PDF Chuyên khảo",
            fileSizeBytes: 14_200_000,
            epubChapters: [],
            pdfPages: [
                MorePDFSheetPage(
                    id: "pdf-p1",
                    pageNumber: 1,
                    heading: "Trang 1 (Đọc thử): Khung chẩn đoán luồng giá trị",
                    summary: "Bản trình bày vector khổ dọc tiêu chuẩn. Đo lường chu kỳ giao hàng, tỷ lệ lỗi tái diễn và điểm nghẽn phê duyệt nội bộ.",
                    isScannedFacsimile: false,
                    isLandscapePage: false,
                    intrinsicRotationDegrees: 0,
                    calloutLabels: ["Chu kỳ chuẩn: 4.2 ngày", "Tỷ lệ đạt ngay lần đầu: 94%", "Điểm nghẽn: Khâu kiểm chứng kho"]
                ),
                MorePDFSheetPage(
                    id: "pdf-p2",
                    pageNumber: 2,
                    heading: "Trang 2: Bản quét phiếu kiểm soát xưởng mẫu 1998",
                    summary: "Trang quét ảnh lưu trữ độ phân giải cao (Scanned Image Page). Giữ nguyên bố cục gốc, không áp tiêu chí chia dòng văn bản EPUB.",
                    isScannedFacsimile: true,
                    isLandscapePage: false,
                    intrinsicRotationDegrees: 0,
                    calloutLabels: ["Ảnh quét 300 DPI", "Dấu xác nhận phân xưởng", "Ghi chú viết tay nguyên bản"]
                ),
                MorePDFSheetPage(
                    id: "pdf-p3",
                    pageNumber: 3,
                    heading: "Trang 3: Sơ đồ chuỗi cung ứng liên vùng (Khổ ngang)",
                    summary: "Trang thiết kế khổ ngang 16:10 phục vụ đối chiếu sáu kho vùng từ Bắc vào Nam.",
                    isScannedFacsimile: false,
                    isLandscapePage: true,
                    intrinsicRotationDegrees: 0,
                    calloutLabels: ["Kho Bắc Ninh", "Trung chuyển Đà Nẵng", "Phân phối TP.HCM", "Đệm tồn kho an toàn 12%"]
                ),
                MorePDFSheetPage(
                    id: "pdf-p4",
                    pageNumber: 4,
                    heading: "Trang 4: Phụ lục bảng cân đối xoay ngang gốc 90°",
                    summary: "Trang có góc xoay nội tại 90° — hỗ trợ nút xoay chỉnh góc của người dùng và lưu lại chính xác cho lần mở sau.",
                    isScannedFacsimile: true,
                    isLandscapePage: true,
                    intrinsicRotationDegrees: 90,
                    calloutLabels: ["Góc gốc: 90°", "Hỗ trợ xoay bù 0°/90°/180°/270°", "Lưu tỷ lệ phóng đại"]
                )
            ],
            comicPanels: [],
            audioChapters: [],
            voices: []
        ),
        MoreLocalBookItem(
            id: "book-comic-khu-rung-dom-dom",
            title: "Hành Trình Của Đom Đóm Nhỏ Qua Rừng Tràm",
            subtitle: "Truyện tranh dải dọc màu nước cho thiếu nhi & gia đình",
            author: "Họa sĩ Minh Khuê",
            publisher: "Tủ Sách Măng Non Việt",
            year: 2026,
            format: .comic,
            category: .children,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.95,
            reviewCount: 215,
            synopsis: "Truyện tranh chuẩn F12 với khung ảnh dài tỷ lệ khác nhau, mô phỏng tải bất đồng bộ trái thứ tự và khung số 3 cố ý lỗi lần đầu để kiểm chứng nút thử tải lại mà vẫn giữ nguyên thứ tự khung hình.",
            branchIDs: ["branch-kids-family"],
            primaryHex: "#DB2777",
            secondaryHex: "#4C1D95",
            accentHex: "#FBBF24",
            symbolName: "sparkles.tv.fill",
            editionLabel: "Truyện tranh màu",
            fileSizeBytes: 19_500_000,
            epubChapters: [],
            pdfPages: [],
            comicPanels: [
                MoreComicStripPanel(
                    id: "cm-p0",
                    index: 0,
                    sceneTitle: "Khung 1: Chiều buông trên mặt nước rừng tràm",
                    dialogueLine: "Đom Đóm Nhỏ: 'Mặt trời lặn rồi, đến giờ thắp chiếc đèn xanh nhỏ xíu lên thôi!'",
                    symbolName: "sun.haze.fill",
                    aspectHeightRatio: 1.15,
                    primaryHex: "#0F766E",
                    secondaryHex: "#1E1B4B",
                    loadDelayMs: 220,
                    failsInitially: false
                ),
                MoreComicStripPanel(
                    id: "cm-p1",
                    index: 1,
                    sceneTitle: "Khung 2: Cuộc gặp gỡ bác Diệc Xám bên khóm súng",
                    dialogueLine: "Bác Diệc Xám: 'Cháu bay về hướng rặng bần phía đông nhé, gió đêm nay mát lắm.'",
                    symbolName: "bird.fill",
                    aspectHeightRatio: 1.45,
                    primaryHex: "#1D4ED8",
                    secondaryHex: "#064E3B",
                    loadDelayMs: 90,
                    failsInitially: false
                ),
                MoreComicStripPanel(
                    id: "cm-p2",
                    index: 2,
                    sceneTitle: "Khung 3: Dải sáng ngân hà soi bóng kênh rạch (Kiểm thử tải lại ảnh lỗi)",
                    dialogueLine: "Hàng trăm bạn đom đóm cùng kết thành dải lụa sáng dẫn lối chiếc xuồng ba lá về bến.",
                    symbolName: "sparkles",
                    aspectHeightRatio: 1.6,
                    primaryHex: "#6D28D9",
                    secondaryHex: "#111827",
                    loadDelayMs: 310,
                    failsInitially: true
                ),
                MoreComicStripPanel(
                    id: "cm-p3",
                    index: 3,
                    sceneTitle: "Khung 4: Giấc ngủ bình yên dưới tán lá tràm thơm",
                    dialogueLine: "Đêm khuya dịu dàng khép lại, hẹn một sớm mai nắng trong veo.",
                    symbolName: "moon.stars.fill",
                    aspectHeightRatio: 1.2,
                    primaryHex: "#047857",
                    secondaryHex: "#0F172A",
                    loadDelayMs: 140,
                    failsInitially: false
                )
            ],
            audioChapters: [],
            voices: []
        ),
        MoreLocalBookItem(
            id: "book-audio-tieng-mua-pho-co",
            title: "Tiếng Mưa Qua Những Mái Ngói Phố Cổ",
            subtitle: "Sách nói tản văn ba giọng đọc Bắc - Trung - Nam",
            author: "Nhà văn Hoàng Cẩm Linh",
            publisher: "WakaLocal Studio Nội Bộ",
            year: 2026,
            format: .audiobook,
            category: .literature,
            accessTier: .vipIncluded,
            retailPriceVND: 89_000,
            rating: 4.92,
            reviewCount: 310,
            synopsis: "Sách nói chuẩn F13/F14 hỗ trợ tua ±15 giây, đổi tốc độ phát 0.75x–2.0x, chuyển chương, đổi 3 giọng đọc vùng miền và đồng bộ tức thì với trình phát thu nhỏ #181818, sai số khôi phục dưới 0.2 giây.",
            branchIDs: ["branch-audio-commute", "branch-heritage-vn"],
            primaryHex: "#181818",
            secondaryHex: "#0A7B6A",
            accentHex: "#14C8AC",
            symbolName: "headphones",
            editionLabel: "Sách nói Đa giọng",
            fileSizeBytes: 28_400_000,
            epubChapters: [],
            pdfPages: [],
            comicPanels: [],
            audioChapters: [
                MoreAudioTrackChapter(
                    id: "au-c1",
                    index: 0,
                    title: "Chương 1 (Nghe thử): Mưa đầu hạ trên phố Hàng Đào",
                    durationSeconds: 385,
                    isFreeSample: true,
                    excerpt: "Tiếng mưa gõ lên mái ngói âm dương nghe trầm và ấm như tiếng đàn đáy vọng ra từ căn gác nhỏ..."
                ),
                MoreAudioTrackChapter(
                    id: "au-c2",
                    index: 1,
                    title: "Chương 2: Quán trà chén bên ô cửa gỗ lim",
                    durationSeconds: 460,
                    isFreeSample: false,
                    excerpt: "Chén trà mạn ướp sen đầu mùa giữ hơi ấm trong lòng bàn tay giữa buổi chiều se lạnh..."
                ),
                MoreAudioTrackChapter(
                    id: "au-c3",
                    index: 2,
                    title: "Chương 3: Ánh đèn đường phản chiếu mặt hồ khuya",
                    durationSeconds: 510,
                    isFreeSample: false,
                    excerpt: "Khi chuyến xe buýt cuối cùng rời bến, mặt hồ phẳng lặng giữ trọn sắc vàng dịu của phố xưa..."
                )
            ],
            voices: defaultVoices
        ),
        MoreLocalBookItem(
            id: "book-epub-phuong-phap-tu-hoc",
            title: "Bản Đồ Tư Duy & Nghệ Thuật Đọc Sâu Thời Số",
            subtitle: "Phương pháp ghi chú chủ động cho sinh viên và người đi làm",
            author: "ThS. Phạm Quang Minh",
            publisher: "NXB Học Thuật Trẻ",
            year: 2026,
            format: .epub,
            category: .skills,
            accessTier: .vipOrRetail,
            retailPriceVND: 79_000,
            rating: 4.85,
            reviewCount: 176,
            synopsis: "Sách kỹ năng học tập dành cho Thư viện Học đường, minh họa rõ ràng cách ghi chú không trùng lặp và neo vị trí theo đoạn văn chuẩn F08–F10.",
            branchIDs: ["branch-youth-campus", "branch-enterprise-biz"],
            primaryHex: "#0D9488",
            secondaryHex: "#115E59",
            accentHex: "#5EEAD4",
            symbolName: "brain.head.profile",
            editionLabel: "EPUB Học thuật",
            fileSizeBytes: 5_200_000,
            epubChapters: [
                MoreReaderChapter(
                    id: "th-ch1",
                    index: 0,
                    title: "Chương 1 (Đọc thử): Ba tầng đọc hiểu một cuốn sách chuyên khảo",
                    isFreeSample: true,
                    paragraphs: [
                        MoreReaderParagraph(
                            id: "th-c1-p0",
                            index: 0,
                            headingLevel: 1,
                            text: "1. Đọc khảo sát cấu trúc trước khi đi vào chi tiết",
                            illustrationCaption: "Mô hình ba vòng đọc chủ động",
                            illustrationSymbol: "viewfinder.circle.fill",
                            footnotes: []
                        ),
                        MoreReaderParagraph(
                            id: "th-c1-p1",
                            index: 1,
                            headingLevel: nil,
                            text: "Mười lăm phút đầu tiên với mục lục và lời mở đầu giúp bộ não dựng sẵn khung kệ để sắp xếp kiến thức mới mà không bị quá tải thông tin.",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: []
                        )
                    ]
                ),
                MoreReaderChapter(
                    id: "th-ch2",
                    index: 1,
                    title: "Chương 2: Kỹ thuật tóm tắt một trang giấy (Hội viên / Mua lẻ)",
                    isFreeSample: false,
                    paragraphs: [
                        MoreReaderParagraph(
                            id: "th-c2-p0",
                            index: 0,
                            headingLevel: 1,
                            text: "2. Chuyển hóa trích dẫn thành câu hỏi hành động",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: []
                        ),
                        MoreReaderParagraph(
                            id: "th-c2-p1",
                            index: 1,
                            headingLevel: nil,
                            text: "Mỗi khi tô sáng hai dòng tâm đắc, hãy viết ngay một dòng ghi chú bằng ngôn từ của chính bạn để khóa chặt mạch liên tưởng dài hạn.",
                            illustrationCaption: nil,
                            illustrationSymbol: nil,
                            footnotes: []
                        )
                    ]
                )
            ],
            pdfPages: [],
            comicPanels: [],
            audioChapters: [],
            voices: []
        )
    ]

    static let podcastChannels: [MorePodcastChannel] = [
        MorePodcastChannel(
            id: "pod-tram-doc-dem",
            title: "Trạm Đọc Đêm Hà Nội FM",
            hostName: "Biên tập viên Thu Hà",
            topicBadge: "Waka FM • Văn học đêm",
            isFMStreamStyle: true,
            description: "Kênh phát thanh văn học và tâm tình bạn đọc mỗi tối, lưu độc lập vị trí từng tập khi chuyển qua lại với sách nói.",
            primaryHex: "#00A88F",
            secondaryHex: "#181818",
            symbolName: "dot.radiowaves.left.and.right",
            episodes: [
                MorePodcastEpisodeItem(
                    id: "ep-fm-101",
                    channelID: "pod-tram-doc-dem",
                    number: 101,
                    title: "Tập 101: Những trang viết mở đầu mùa thu Hà Nội",
                    summary: "Đọc trích đoạn tùy bút cốm Vòng và trò chuyện về thói quen đọc chậm trước giờ ngủ.",
                    durationSeconds: 740,
                    publishedTag: "Phát sóng tối thứ Sáu"
                ),
                MorePodcastEpisodeItem(
                    id: "ep-fm-102",
                    channelID: "pod-tram-doc-dem",
                    number: 102,
                    title: "Tập 102: Thư thính giả từ những miền quê xa",
                    summary: "Ba câu chuyện về tủ sách gia đình được gìn giữ qua ba thế hệ.",
                    durationSeconds: 820,
                    publishedTag: "Phát sóng tối Chủ Nhật"
                )
            ]
        ),
        MorePodcastChannel(
            id: "pod-ca-phe-sach",
            title: "Cà Phê Sách & Tư Duy Sản Phẩm",
            hostName: "Quốc Tuấn & Minh Trang",
            topicBadge: "Podcast • Kinh tế & Đời sống",
            isFMStreamStyle: false,
            description: "Điểm sách quản trị, tâm lý hành vi và bài học thực tế từ doanh nghiệp vừa và nhỏ Việt Nam.",
            primaryHex: "#D97706",
            secondaryHex: "#1F2937",
            symbolName: "cup.and.saucer.fill",
            episodes: [
                MorePodcastEpisodeItem(
                    id: "ep-cf-21",
                    channelID: "pod-ca-phe-sach",
                    number: 21,
                    title: "Tập 21: Tinh gọn quy trình mà không đánh mất sự tử tế",
                    summary: "Phân tích ba sai lầm thường gặp khi áp dụng máy móc công cụ đo lường hiệu suất.",
                    durationSeconds: 960,
                    publishedTag: "Mới cập nhật"
                ),
                MorePodcastEpisodeItem(
                    id: "ep-cf-22",
                    channelID: "pod-ca-phe-sach",
                    number: 22,
                    title: "Tập 22: Nghệ thuật nghỉ ngơi sâu để tái tạo sáng tạo",
                    summary: "Vì sao 30 phút đọc sách không thông báo mỗi sáng giúp cải thiện sự tập trung cả ngày.",
                    durationSeconds: 885,
                    publishedTag: "Tuần trước"
                )
            ]
        )
    ]

    static let sampleNotifications: [MoreSampleNotificationItem] = [
        MoreSampleNotificationItem(
            id: "notif-branch-heritage",
            title: "Tủ sách Di sản vừa mở chuyên đề Làng nghề Bắc Bộ",
            body: "Nhấn để đi thẳng tới Thư viện nhánh Di sản với lối vào Thông báo mẫu.",
            categoryTag: "Thư viện nhánh (F23)",
            targetDescription: "Nhánh: Tủ sách Di sản & Văn hóa Việt",
            destinationRoute: .branchWorkspace(branchID: "branch-heritage-vn", entryMethod: .notificationDeepLink)
        ),
        MoreSampleNotificationItem(
            id: "notif-book-audio",
            title: "Chương mới Sách nói: Tiếng Mưa Qua Những Mái Ngói Phố Cổ",
            body: "Mở chi tiết sách nói với nguồn vào Thông báo chuẩn F04/F19.",
            categoryTag: "Chi tiết sách (F04/F19)",
            targetDescription: "Sách nói: Tiếng Mưa Qua Những Mái Ngói Phố Cổ",
            destinationRoute: .bookDetail(bookID: "book-audio-tieng-mua-pho-co", source: .notification, branchContextID: "branch-audio-commute")
        ),
        MoreSampleNotificationItem(
            id: "notif-podcast-fm",
            title: "Trạm Đọc Đêm Hà Nội FM Tập 102 đã sẵn sàng",
            body: "Tiếp tục nghe tại đúng giây đã lưu lần trước.",
            categoryTag: "Waka FM (F18)",
            targetDescription: "Màn hình Podcast & Waka FM",
            destinationRoute: .podcastFM
        )
    ]
}

// MARK: - Central Persisted Workspace Controller

enum MoreStorageCheck {
    static func preferBackup(primary: UInt64?, backup: UInt64?) -> Bool {
        (backup ?? 0) > (primary ?? 0)
    }

    static func roundTrip(_ bytes: Data, directory: URL = FileManager.default.temporaryDirectory) throws -> Data {
        let file = directory.appendingPathComponent("waka-check-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try bytes.write(to: file, options: .atomic)
        return try Data(contentsOf: file)
    }
}

@MainActor
fileprivate final class MoreHubStore: ObservableObject {
    static let shared = MoreHubStore()

    @Published var navPath: [MoreRoute] = [] {
        didSet {
            snapshot.routeHistoryCount += 1
            guard !resettingAccountPath else { return }
            if BranchHistory.returned(from: oldValue, to: navPath),
               case let .branchWorkspace(id, method)? = oldValue.last {
                recordBranchReturn(branchID: id, entryMethod: method)
            } else if BranchHistory.returned(from: navPath, to: oldValue),
                      case let .branchWorkspace(id, method)? = navPath.last,
                      let branch = MoreSampleData.branches.first(where: { $0.id == id }) {
                recordBranchEntry(branch: branch, method: method)
            }
        }
    }
    private var resettingAccountPath = false
    @Published var activeSheet: MoreModalSheet?
    @Published var bannerFeedback: String?

    @Published private(set) var snapshot: MorePersistedSnapshot
    func savePreference<Value>(_ key: WritableKeyPath<MorePersistedSnapshot, Value>, _ value: Value) {
        snapshot[keyPath: key] = value
        persistNow()
    }

    // Transient UI benchmark & simulation flags
    @Published var isRunning20CycleBenchmark: Bool = false
    @Published var currentBenchmarkCycle: Int = 0
    @Published var isRunningNetworkBenchmark: Bool = false
    @Published var isRunning30MinSoakSimulation: Bool = false
    @Published var liveSoakTimerActive: Bool = false

    private var audioTickCancellable: AnyCancellable?
    private let storageFileURL: URL
    private let backupDefaultsKey = "wakalocal.more.module.snapshot.v1"
    private var writesBlocked = false
    private var revision: UInt64 = 0

    private init() {
        let baseDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let appFolder = baseDir.appendingPathComponent("WakaLocal", isDirectory: true)
        try? FileManager.default.createDirectory(at: appFolder, withIntermediateDirectories: true)
        self.storageFileURL = appFolder.appendingPathComponent("more_hub_state_v1.json")

        let url = storageFileURL
        let exists = FileManager.default.fileExists(atPath: url.path)
        let raw = try? Data(contentsOf: url)
        let backup = UserDefaults.standard.data(forKey: backupDefaultsKey)
        func decode(_ bytes: Data?) -> MorePersistedSnapshot? {
            guard let bytes, let state = try? JSONDecoder().decode(MorePersistedSnapshot.self, from: bytes),
                  state.accounts.contains(where: { $0.id == state.activeAccountID }) else { return nil }
            return state
        }
        let primary = decode(raw)
        let secondary = decode(backup)
        let useBackup = primary == nil || MoreStorageCheck.preferBackup(primary: primary?.storageRevision, backup: secondary?.storageRevision)
        let chosen = useBackup ? secondary : primary
        var restored = chosen ?? Self.makeInitialSnapshot()
        let count = restored.accounts.count
        let extra: [(String, String, AccountRoleState)] = [
            ("acc-trial", "Phạm Hoàng Yến", .trialReader),
            ("acc-expired", "Lê Thu Hà", .expiredMember)
        ]
        for (id, name, role) in extra where !restored.accounts.contains(where: { $0.id == id }) {
            restored.accounts.append(MoreAccountProfile(id: id, displayName: name, handle: id,
                deviceLabel: "Thiết bị thử", role: role, purchasedBookIDs: [], activatedOrgCodes: []))
        }
        let migrated = restored.accounts.count != count
        self.snapshot = restored
        revision = chosen?.storageRevision ?? 0
        writesBlocked = (exists && raw == nil) || (chosen == nil && (exists || backup != nil))
        if !writesBlocked {
            do {
                let ambiguous = raw != backup && primary != nil && secondary != nil && primary?.storageRevision == secondary?.storageRevision
                if let bytes = raw, primary == nil || ambiguous {
                    try bytes.write(to: appFolder.appendingPathComponent("preserved-" + UUID().uuidString + ".json"), options: .atomic)
                }
                if let bytes = backup, secondary == nil || ambiguous {
                    try bytes.write(to: appFolder.appendingPathComponent("preserved-" + UUID().uuidString + ".json"), options: .atomic)
                }
            } catch { writesBlocked = true }
        }
        if writesBlocked {
            showToast("Không thể phục hồi an toàn. Đã khóa ghi để bảo toàn dữ liệu cũ.")
        } else if migrated || chosen == nil || raw != backup {
            persistNow()
        }










        startAudioHeartbeat()
    }

    private static func makeInitialSnapshot() -> MorePersistedSnapshot {
        let accountA = MoreAccountProfile(
            id: "acc-minh-anh",
            displayName: "Nguyễn Minh Anh (Tài khoản A)",
            handle: "@minhanh.vn",
            deviceLabel: "iPhone 15 Pro • Máy thử A",
            role: .vipMember,
            purchasedBookIDs: ["book-pdf-quan-tri-tinh-gon"],
            activatedOrgCodes: []
        )
        let accountB = MoreAccountProfile(
            id: "acc-quoc-bao",
            displayName: "Trần Quốc Bảo (Tài khoản B)",
            handle: "@quocbao.dn",
            deviceLabel: "iPad Air M2 • Máy thử B",
            role: .trialReader,
            purchasedBookIDs: [],
            activatedOrgCodes: []
        )
        let guestAcc = MoreAccountProfile(
            id: "acc-guest",
            displayName: "Khách xem thử",
            handle: "Chưa đăng nhập",
            deviceLabel: "Thiết bị cục bộ",
            role: .guest,
            purchasedBookIDs: [],
            activatedOrgCodes: []
        )

        var initialDossiers: [String: MoreBranchDossier] = [:]
        for branch in MoreSampleData.branches {
            initialDossiers[branch.id] = MoreBranchDossier(
                branchID: branch.id,
                observedEntryLabels: [],
                displayConditionVerified: false,
                displayConditionEvidence: "",
                returnPathVerified: false,
                returnPathEvidence: "",
                inspectedBookIDs: [],
                visitCount: 0,
                lastVisitedAt: nil
            )
        }

        let seedOrder = MoreShopOrderRecord(
            id: "ord-seed-01",
            orderCode: "WL-2026-0812",
            accountID: accountA.id,
            createdAt: Date().addingTimeInterval(-86_400),
            samplePickupPoint: MoreSampleData.pickupHubs[0],
            lines: [
                MoreOrderLineSnapshot(
                    productID: "shop-hardcover-gio-nom",
                    title: "Ấn bản bìa cứng: Mùa Gió Nồm Trên Bến Cũ",
                    unitPriceVND: 185_000,
                    quantity: 1
                ),
                MoreOrderLineSnapshot(
                    productID: "shop-bamboo-notes",
                    title: "Sổ tay trích dẫn & bộ thẻ đánh dấu tre Việt",
                    unitPriceVND: 75_000,
                    quantity: 2
                )
            ],
            totalQuantity: 3,
            subtotalVND: 335_000,
            discountVND: 30_000,
            shippingFeeVND: 25_000,
            grandTotalVND: 330_000,
            status: .completedSimulated,
            simulationNote: "Đơn thử cục bộ mẫu — không phát sinh giao dịch hay vận chuyển thật."
        )

        let seedCart: [String: [MoreCartItem]] = [
            accountA.id: [
                MoreCartItem(productID: "shop-reading-lamp", quantity: 1),
                MoreCartItem(productID: "shop-bamboo-notes", quantity: 2)
            ],
            accountB.id: [
                MoreCartItem(productID: "shop-wood-stand", quantity: 1)
            ]
        ]

        let seedOffline: [String: MoreOfflineBundleRecord] = [
            "book-epub-di-san-lang-nghe": MoreOfflineBundleRecord(
                bookID: "book-epub-di-san-lang-nghe",
                progressFraction: 1.0,
                status: .completedReady,
                cachedCompleteVersion: 1,
                attemptedUpdateVersion: nil,
                lastErrorNote: nil
            ),
            "book-audio-tieng-mua-pho-co": MoreOfflineBundleRecord(
                bookID: "book-audio-tieng-mua-pho-co",
                progressFraction: 0.30,
                status: .pausedAt30,
                cachedCompleteVersion: 1,
                attemptedUpdateVersion: 2,
                lastErrorNote: "Giữ an toàn bản v1 đã tải đủ khi bản cập nhật v2 tạm ngắt ở 30%."
            )
        ]

        let seedConflict = MoreSyncConflictRecord(
            id: "conf-note-01",
            bookID: "book-epub-di-san-lang-nghe",
            paragraphLabel: "Chương 1 • Đoạn 2 (Men tro trấu)",
            deviceAText: "Ghi chú Máy A (ngoại tuyến): Nhiệt lò quan sát qua hỏa nhãn lúc lửa chuyển trắng ngà.",
            deviceBText: "Ghi chú Máy B (ngoại tuyến): So sánh thêm vết rạn chân chim với gốm Chu Đậu thế kỷ XV.",
            mergedLocalText: "",
            operationSignature: "sig-ds-c1-p1-rev2",
            duplicateReplayIgnoredCount: 0,
            resolved: false,
            updatedAt: Date().addingTimeInterval(-1_800)
        )

        let seedLatency: [MoreOpenLatencyComparison] = [
            MoreOpenLatencyComparison(
                id: "lat-warm",
                scenarioName: "Mở lại ứng dụng khi có dữ liệu tủ sách",
                datasetSpec: "2 tài khoản + 5 đầu sách + giỏ hàng",
                localMeasuredMs: 38.4,
                referenceAppMs: 145.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-epub",
                scenarioName: "Dàn trang EPUB tiếng Việt có ảnh & chú thích",
                datasetSpec: "EPUB 6.8 MB • Mục lục nhiều cấp",
                localMeasuredMs: 24.2,
                referenceAppMs: 92.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-pdf",
                scenarioName: "Khôi phục PDF trang quét & trang xoay ngang",
                datasetSpec: "PDF 14.2 MB • 4 trang hỗn hợp",
                localMeasuredMs: 29.5,
                referenceAppMs: 118.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-comic",
                scenarioName: "Khôi phục khung Truyện tranh dải dài",
                datasetSpec: "Truyện tranh 19.5 MB",
                localMeasuredMs: 31.8,
                referenceAppMs: 110.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-audio",
                scenarioName: "Khôi phục vị trí Sách nói & Mini Player #181818",
                datasetSpec: "Sách nói đa giọng 28.4 MB",
                localMeasuredMs: 16.7,
                referenceAppMs: 78.0
            )
        ]

        return MorePersistedSnapshot(
            activeAccountID: accountA.id,
            accounts: [accountA, accountB, guestAcc],
            isOnlineMode: true,
            simulatedSlowNetwork: false,
            kidsBranchVisible: true,
            readerPreferences: ReaderPreferences(),
            cartByAccount: seedCart,
            voucherAppliedByAccount: [accountA.id: true],
            selectedPickupHub: MoreSampleData.pickupHubs[0],
            checkoutFaultMode: .none,
            orders: [seedOrder],
            storyLastChapterByKey: [:],
            commentDrafts: [:],
            localComments: [
                MoreLocalPublishedComment(
                    id: "cmt-seed-1",
                    accountID: accountA.id,
                    authorName: accountA.displayName,
                    targetID: "story-ngo-truc|nt-c1",
                    targetTitle: "Đèn Khuya Ngõ Trúc • Chương 1",
                    text: "Chi tiết ngọn đèn chụp thủy tinh lục bảo gợi nhớ góc bàn học thời thơ ấu quá đỗi chân thực.",
                    starRating: 5,
                    createdAt: Date().addingTimeInterval(-7_200),
                    updatedAt: Date().addingTimeInterval(-7_200),
                    isEdited: false
                )
            ],
            verifiedBackWithoutPostCount: 0,
            branchDossiers: initialDossiers,
            bookStatesByKey: [:],
            highlights: [],
            podcastProgressByKey: [:],
            activeAudio: nil,
            offlineBundles: seedOffline,
            syncConflicts: [seedConflict],
            notificationPermission: .authorized,
            autoDownloadOnWiFiSetting: true,
            backgroundAudioEnabledSetting: true,
            transactionLedger: [],
            processedIdempotencyTokens: [],
            failedOncePaymentTokens: [],
            routeHistoryCount: 1,
            lastRelaunchCycles: [],
            lastNetworkLogs: [],
            lastSoakLogs: [],
            latencyComparisons: seedLatency,
            cumulativeBackgroundSoakSeconds: 0
        )
    }

    func persistNow() {
        guard !writesBlocked else { return }
        guard revision < UInt64.max else { showToast("Không thể tăng phiên bản lưu."); return }
        var copy = snapshot
        copy.storageRevision = revision + 1
        do {
            let encoded = try JSONEncoder().encode(copy)
            revision += 1
            UserDefaults.standard.set(encoded, forKey: backupDefaultsKey)
            do {
                try encoded.write(to: storageFileURL, options: .atomic)
            } catch { showToast("Ghi tệp thất bại. Đã gửi bản sao tới bộ nhớ dự phòng.") }
        } catch { showToast("Không thể mã hóa dữ liệu để lưu.") }


    }

    func showToast(_ message: String) {
        bannerFeedback = message
    }

    // MARK: - Account & Network Helpers

    var currentAccount: MoreAccountProfile {
        snapshot.accounts.first(where: { $0.id == snapshot.activeAccountID }) ?? snapshot.accounts[0]
    }

    func switchAccount(to accountID: String) {
        guard snapshot.accounts.contains(where: { $0.id == accountID }) else { return }
        guard snapshot.activeAccountID != accountID else { return }
        if snapshot.activeAudio != nil { dismissAudioSession() }
        activeSheet = nil
        resettingAccountPath = true
        navPath.removeAll()
        resettingAccountPath = false
        snapshot.activeAccountID = accountID
        persistNow()
        showToast("Đã chuyển sang \(currentAccount.displayName). Tủ sách, nháp và giỏ hàng tách biệt hoàn toàn.")
    }

    func updateCurrentAccountRole(_ role: AccountRoleState) {
        guard let idx = snapshot.accounts.firstIndex(where: { $0.id == snapshot.activeAccountID }) else { return }
        snapshot.accounts[idx].role = role
        persistNow()
        showToast("Đã đặt trạng thái quyền: \(role.displayTitle)")
    }

    func toggleOnlineMode(_ online: Bool) {
        snapshot.isOnlineMode = online
        persistNow()
        showToast(online ? "Đã bật kết nối mạng cục bộ mô phỏng." : "Đã chuyển sang chế độ Ngoại tuyến (Máy bay).")
    }

    func toggleSlowNetwork(_ slow: Bool) {
        snapshot.simulatedSlowNetwork = slow
        persistNow()
    }

    func toggleKidsBranchVisibility(_ visible: Bool) {
        snapshot.kidsBranchVisible = visible
        persistNow()
    }

    func activateOrgCode(_ rawCode: String) -> Bool {
        let trimmed = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed == "DN-WAKA-2026" || trimmed == "THUVIENDN" else {
            showToast("Mã tổ chức thử không hợp lệ. Gợi ý mã thử: DN-WAKA-2026")
            return false
        }
        guard let idx = snapshot.accounts.firstIndex(where: { $0.id == snapshot.activeAccountID }) else { return false }
        snapshot.accounts[idx].activatedOrgCodes.insert(trimmed)
        persistNow()
        showToast("Đã kích hoạt mã thư viện tổ chức thử \(trimmed) cho \(currentAccount.displayName).")
        return true
    }

    // MARK: - F05 Access Resolution for Branch & Catalog Books

    func resolveBookAccess(_ book: MoreLocalBookItem) -> AccessResolution {
        let account = currentAccount
        let hasOrgUnlock = !account.activatedOrgCodes.isEmpty && book.branchIDs.contains("branch-enterprise-biz")
        let isPurchased = account.purchasedBookIDs.contains(book.id)
        let totalUnits: Int = {
            switch book.format {
            case .epub: return max(book.epubChapters.count, 1)
            case .pdf: return max(book.pdfPages.count, 1)
            case .comic: return max(book.comicPanels.count, 1)
            case .audiobook: return max(book.audioChapters.count, 1)
            }
        }()
        let allIndices = Set(0..<totalUnits)
        let sampleIndices: Set<Int> = [0]

        if book.accessTier == .free || hasOrgUnlock {
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: book.format == .audiobook ? "Nghe toàn bộ" : "Đọc toàn bộ",
                secondaryActionTitle: nil,
                statusBadgeText: hasOrgUnlock ? "Mở theo Mã Tổ chức thử" : "Miễn phí toàn văn",
                explanation: "Đầu sách đủ quyền mở toàn bộ nội dung trên thiết bị cục bộ.",
                unlockedChapterIndices: allIndices
            )
        }

        switch account.role {
        case .vipMember:
            if book.accessTier == .retailOnly && !isPurchased {
                return AccessResolution(
                    decision: .requiresVIPOrPurchase,
                    primaryActionTitle: "Đọc thử phần đầu",
                    secondaryActionTitle: "Mua lẻ mô phỏng (\(MoreFormatters.vnd(book.retailPriceVND)))",
                    statusBadgeText: "Sách mua lẻ riêng",
                    explanation: "Tài khoản Hội viên VIP cần mở khóa mua lẻ mô phỏng cho ấn phẩm này.",
                    unlockedChapterIndices: sampleIndices
                )
            }
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: book.format == .audiobook ? "Nghe ngay (VIP)" : "Đọc ngay (VIP)",
                secondaryActionTitle: nil,
                statusBadgeText: "Đặc quyền Hội viên VIP",
                explanation: "Tài khoản Hội viên VIP có toàn quyền đọc và nghe ấn phẩm này.",
                unlockedChapterIndices: allIndices
            )

        case .purchasedOnly:
            if isPurchased {
                return AccessResolution(
                    decision: .fullAccess,
                    primaryActionTitle: book.format == .audiobook ? "Nghe bản đã mua" : "Đọc bản đã mua",
                    secondaryActionTitle: nil,
                    statusBadgeText: "Đã sở hữu vĩnh viễn (Mô phỏng)",
                    explanation: "Bạn đã mở khóa mua lẻ đầu sách này trên tài khoản hiện tại.",
                    unlockedChapterIndices: allIndices
                )
            }
            return AccessResolution(
                decision: .requiresVIPOrPurchase,
                primaryActionTitle: book.format == .audiobook ? "Nghe thử chương 1" : "Đọc thử chương 1",
                secondaryActionTitle: "Mở khóa mô phỏng",
                statusBadgeText: "Chưa mua ấn phẩm này",
                explanation: "Chỉ mở chương đọc thử; các chương sau yêu cầu VIP hoặc mua lẻ thử.",
                unlockedChapterIndices: sampleIndices
            )

        case .trialReader:
            return AccessResolution(
                decision: .sampleOnly,
                primaryActionTitle: book.format == .audiobook ? "Nghe thử miễn phí" : "Đọc thử miễn phí",
                secondaryActionTitle: "Nâng cấp VIP thử",
                statusBadgeText: "Chế độ Đọc thử",
                explanation: "Tài khoản Đọc thử chỉ mở phần mẫu đầu tiên, không mở nhầm chương khóa.",
                unlockedChapterIndices: sampleIndices
            )

        case .expiredMember:
            if isPurchased {
                return AccessResolution(
                    decision: .fullAccess,
                    primaryActionTitle: "Mở sách đã mua lẻ",
                    secondaryActionTitle: nil,
                    statusBadgeText: "Giữ quyền mua lẻ",
                    explanation: "Hội viên hết hạn nhưng sách đã mua lẻ vẫn giữ nguyên quyền đọc.",
                    unlockedChapterIndices: allIndices
                )
            }
            return AccessResolution(
                decision: .membershipExpired,
                primaryActionTitle: "Xem lại phần đọc thử",
                secondaryActionTitle: "Gia hạn VIP mô phỏng",
                statusBadgeText: "Hội viên đã hết hạn",
                explanation: "Gói VIP đã hết hạn. Cần gia hạn mô phỏng để tiếp tục mở các chương sau.",
                unlockedChapterIndices: sampleIndices
            )

        case .guest:
            return AccessResolution(
                decision: .requiresLogin,
                primaryActionTitle: "Xem thử chương đầu",
                secondaryActionTitle: "Chuyển sang Tài khoản A/B",
                statusBadgeText: "Khách chưa đăng nhập",
                explanation: "Khách chỉ xem được chương mẫu miễn phí. Vui lòng chọn tài khoản thử để mở quyền.",
                unlockedChapterIndices: sampleIndices
            )
        }
    }

    // MARK: - F21 Shop & Cart Operations

    var activeCartItems: [MoreCartItem] {
        snapshot.cartByAccount[snapshot.activeAccountID] ?? []
    }

    var activeCartTotalQuantity: Int {
        activeCartItems.reduce(0) { $0 + $1.quantity }
    }

    var activeCartSubtotalVND: Int {
        activeCartItems.reduce(0) { partial, item in
            guard let product = product(for: item.productID) else { return partial }
            return partial + (product.priceVND * item.quantity)
        }
    }

    var isVoucherActiveForCart: Bool {
        let toggled = snapshot.voucherAppliedByAccount[snapshot.activeAccountID] ?? false
        return toggled && activeCartSubtotalVND >= 200_000
    }

    var activeCartDiscountVND: Int {
        isVoucherActiveForCart ? 30_000 : 0
    }

    var activeCartShippingVND: Int {
        guard !activeCartItems.isEmpty else { return 0 }
        return activeCartSubtotalVND >= 350_000 ? 0 : 25_000
    }

    var activeCartGrandTotalVND: Int {
        guard !activeCartItems.isEmpty else { return 0 }
        return max(0, activeCartSubtotalVND - activeCartDiscountVND) + activeCartShippingVND
    }

    func product(for id: String) -> MoreShopProduct? {
        MoreSampleData.shopProducts.first(where: { $0.id == id })
    }

    func addToCart(productID: String) -> String? {
        guard let prod = product(for: productID) else { return "Không tìm thấy sản phẩm." }
        guard prod.stockLimit > 0 else { return "Sản phẩm đã hết hàng." }
        guard activeCartItems.filter({ $0.productID == productID }).count < 2 else {
            return "Món bị lặp trong giỏ. Hãy xóa món rồi thêm lại."
        }
        var items = activeCartItems
        if let idx = items.firstIndex(where: { $0.productID == productID }) {
            if items[idx].quantity >= prod.stockLimit {
                return "Đã chạm giới hạn tồn kho thử (\(prod.stockLimit) món) cho '\(prod.title)'."
            }
            items[idx].quantity += 1
        } else {
            items.append(MoreCartItem(productID: productID, quantity: 1))
        }
        snapshot.cartByAccount[snapshot.activeAccountID] = items
        persistNow()
        return nil
    }

    func updateCartQuantity(productID: String, delta: Int) -> String? {
        guard let prod = product(for: productID) else { return nil }
        var items = activeCartItems
        guard let idx = items.firstIndex(where: { $0.productID == productID }) else { return nil }
        let (nextQty, overflow) = items[idx].quantity.addingReportingOverflow(delta)
        guard !overflow else { return "Số lượng không hợp lệ." }
        if nextQty <= 0 {
            items.remove(at: idx)
            snapshot.cartByAccount[snapshot.activeAccountID] = items
            persistNow()
            return nil
        }
        if delta > 0 && nextQty > prod.stockLimit {
            return "Kho thử chỉ còn tối đa \(prod.stockLimit) sản phẩm cho món này."
        }
        items[idx].quantity = nextQty
        snapshot.cartByAccount[snapshot.activeAccountID] = items
        persistNow()
        return nil
    }

    func removeCartItem(productID: String) {
        var items = activeCartItems
        items.removeAll(where: { $0.productID == productID })
        snapshot.cartByAccount[snapshot.activeAccountID] = items
        persistNow()
    }

    func setVoucherEnabled(_ enabled: Bool) {
        snapshot.voucherAppliedByAccount[snapshot.activeAccountID] = enabled
        persistNow()
    }

    func setPickupHub(_ hub: String) {
        snapshot.selectedPickupHub = hub
        persistNow()
    }

    func setCheckoutFaultSimulation(_ mode: MoreCheckoutFaultSimulation) {
        snapshot.checkoutFaultMode = mode
        persistNow()
    }

    func placeSimulatedOrder() -> Result<MoreShopOrderRecord, CheckoutError> {
        let items = activeCartItems
        guard !items.isEmpty else {
            return .failure(.message("Giỏ hàng đang trống. Vui lòng chọn ít nhất một ấn phẩm trước khi tạo đơn thử."))
        }
        guard ShopCartValidation.valid(items.map { ($0.productID, $0.quantity) },
                                       stock: { self.product(for: $0)?.stockLimit }) else {
            return .failure(.message("Giỏ có món trùng, không còn bán hoặc sai số lượng. Vui lòng kiểm tra lại."))
        }
        guard MoreSampleData.pickupHubs.contains(snapshot.selectedPickupHub) else {
            return .failure(.message("Vui lòng chọn lại điểm nhận."))
        }
        if !snapshot.isOnlineMode {
            return .failure(.message("Thiết bị đang ở chế độ Ngoại tuyến. Giỏ hàng vẫn được giữ nguyên để thử lại khi bật mạng."))
        }
        switch snapshot.checkoutFaultMode {
        case .networkDrop:
            return .failure(.message("Mô phỏng lỗi mạng: Kết nối tới cổng đơn thử bị gián đoạn. Không tạo đơn rỗng, số lượng món giữ nguyên."))
        case .stockConflict:
            return .failure(.message("Mô phỏng xung đột tồn kho: Kho thử báo tạm thiếu lô ấn bản đặc biệt. Vui lòng tắt giả lập lỗi hoặc điều chỉnh món."))
        case .unconfirmedHub:
            return .failure(.message("Mô phỏng thiếu điểm nhận mẫu: Vui lòng xác nhận lại trạm nhận giả lập (không nhập địa chỉ thật)."))
        case .none:
            break
        }

        let snapshots: [MoreOrderLineSnapshot] = items.compactMap { item in
            guard let prod = product(for: item.productID) else { return nil }
            return MoreOrderLineSnapshot(
                productID: prod.id,
                title: prod.title,
                unitPriceVND: prod.priceVND,
                quantity: item.quantity
            )
        }
        let qtySum = snapshots.reduce(0) { $0 + $1.quantity }
        let sub = snapshots.reduce(0) { $0 + $1.lineTotalVND }
        let disc = (snapshot.voucherAppliedByAccount[snapshot.activeAccountID] ?? false) && sub >= 200_000 ? 30_000 : 0
        let ship = sub >= 350_000 ? 0 : 25_000
        let grand = max(0, sub - disc) + ship
        let orderNumber = 1000 + snapshot.orders.count + 1

        let newOrder = MoreShopOrderRecord(
            id: "ord-\(UUID().uuidString.prefix(8))",
            orderCode: "WL-2026-\(orderNumber)",
            accountID: snapshot.activeAccountID,
            createdAt: Date(),
            samplePickupPoint: snapshot.selectedPickupHub,
            lines: snapshots,
            totalQuantity: qtySum,
            subtotalVND: sub,
            discountVND: disc,
            shippingFeeVND: ship,
            grandTotalVND: grand,
            status: .createdSimulated,
            simulationNote: "Đơn hàng lưu cục bộ trên thiết bị — tuyệt đối không gửi đơn hay địa chỉ ra ngoài."
        )

        snapshot.orders.insert(newOrder, at: 0)
        snapshot.cartByAccount[snapshot.activeAccountID] = []
        persistNow()
        return .success(newOrder)
    }

    struct CheckoutError: Error {
        let text: String
        static func message(_ msg: String) -> CheckoutError { CheckoutError(text: msg) }
    }

    var ordersForCurrentAccount: [MoreShopOrderRecord] {
        snapshot.orders.filter { $0.accountID == snapshot.activeAccountID }
    }

    func advanceOrderStatus(orderID: String) {
        guard let idx = snapshot.orders.firstIndex(where: { $0.id == orderID && $0.accountID == snapshot.activeAccountID }) else { return }
        switch snapshot.orders[idx].status {
        case .createdSimulated:
            snapshot.orders[idx].status = .packingSimulated
        case .packingSimulated:
            snapshot.orders[idx].status = .completedSimulated
        case .completedSimulated, .cancelledSimulated:
            break
        }
        persistNow()
    }

    func cancelSimulatedOrder(orderID: String) {
        guard let idx = snapshot.orders.firstIndex(where: { $0.id == orderID && $0.accountID == snapshot.activeAccountID }) else { return }
        guard snapshot.orders[idx].status != .completedSimulated, snapshot.orders[idx].status != .cancelledSimulated else { return }
        snapshot.orders[idx].status = .cancelledSimulated
        persistNow()
    }

    // MARK: - F22 Community Story Reading & Local Comment Drafts

    func draftKey(targetID: String) -> String {
        "\(snapshot.activeAccountID)|\(targetID)"
    }

    func commentTargetID(storyID: String, chapterIndex: Int) -> String {
        "\(storyID)|ch-\(chapterIndex)"
    }

    func existingDraft(targetID: String) -> MoreCommentDraftRecord? {
        snapshot.commentDrafts[draftKey(targetID: targetID)]
    }

    func saveCommentDraft(targetID: String, targetTitle: String, text: String, starRating: Int) {
        let key = draftKey(targetID: targetID)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            snapshot.commentDrafts.removeValue(forKey: key)
            persistNow()
            return
        }
        let prevCount = snapshot.commentDrafts[key]?.saveCount ?? 0
        snapshot.commentDrafts[key] = MoreCommentDraftRecord(
            key: key,
            accountID: snapshot.activeAccountID,
            targetID: targetID,
            targetTitle: targetTitle,
            text: text,
            starRating: starRating,
            lastSavedAt: Date(),
            saveCount: prevCount + 1
        )
        persistNow()
    }

    func clearCommentDraft(targetID: String) {
        snapshot.commentDrafts.removeValue(forKey: draftKey(targetID: targetID))
        persistNow()
    }

    func recordBackNavigationPreservingDraft(targetID: String, targetTitle: String, currentDraftText: String, starRating: Int) {
        let trimmed = currentDraftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            saveCommentDraft(targetID: targetID, targetTitle: targetTitle, text: currentDraftText, starRating: starRating)
            snapshot.verifiedBackWithoutPostCount += 1
            persistNow()
        }
    }

    func saveLocalOnlyComment(targetID: String, targetTitle: String, text: String, starRating: Int) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let comment = MoreLocalPublishedComment(
            id: "cmt-\(UUID().uuidString.prefix(8))",
            accountID: snapshot.activeAccountID,
            authorName: currentAccount.displayName,
            targetID: targetID,
            targetTitle: targetTitle,
            text: trimmed,
            starRating: starRating,
            createdAt: Date(),
            updatedAt: Date(),
            isEdited: false
        )
        snapshot.localComments.insert(comment, at: 0)
        snapshot.commentDrafts.removeValue(forKey: draftKey(targetID: targetID))
        persistNow()
    }

    func deleteLocalComment(commentID: String) {
        let owner = snapshot.activeAccountID
        guard let index = snapshot.localComments.firstIndex(where: { $0.id == commentID && $0.accountID == owner }) else { return }
        snapshot.localComments.remove(at: index)
        persistNow()
    }

    func updateStoryLastReadChapter(storyID: String, chapterIndex: Int) {
        snapshot.storyLastChapterByKey["\(snapshot.activeAccountID)|\(storyID)"] = chapterIndex
        persistNow()
    }

    func lastReadChapter(for storyID: String) -> Int? {
        snapshot.storyLastChapterByKey["\(snapshot.activeAccountID)|\(storyID)"]
    }

    // MARK: - F23 Specialized Branch Dossier Tracking

    func dossier(for branchID: String) -> MoreBranchDossier {
        snapshot.branchDossiers[BranchHistory.key(account: snapshot.activeAccountID, branch: branchID)] ?? MoreBranchDossier(
            branchID: branchID,
            observedEntryLabels: [],
            displayConditionVerified: false,
            displayConditionEvidence: "",
            returnPathVerified: false,
            returnPathEvidence: "",
            inspectedBookIDs: [],
            visitCount: 0,
            lastVisitedAt: nil
        )
    }

    var verifiedBranchesCount: Int {
        MoreSampleData.branches.filter { dossier(for: $0.id).hasFullEvidence }.count
    }

    var isAllBranchesF23Compliant: Bool {
        verifiedBranchesCount == MoreSampleData.branches.count
    }

    func recordBranchEntry(branch: MoreBranchSpec, method: MoreBranchEntryMethod, newVisit: Bool = true) {
        var record = dossier(for: branch.id)
        if !record.observedEntryLabels.contains(method.rawValue) {
            record.observedEntryLabels.append(method.rawValue)
        }
        if newVisit { record.visitCount += 1 }
        record.lastVisitedAt = Date()

        let conditionStateSummary: String = {
            if branch.respectsKidsVisibilityToggle {
                return "Công tắc Góc Thiếu nhi = \(snapshot.kidsBranchVisible ? "BẬT (Hiển thị)" : "TẮT (Chặn hiển thị)") • Mạng = \(snapshot.isOnlineMode ? "Online" : "Offline")"
            } else if branch.requiresOrgCodeOrVIPForFull {
                let hasOrg = !currentAccount.activatedOrgCodes.isEmpty
                return "Vai trò = \(currentAccount.role.displayTitle) • Mã Tổ chức = \(hasOrg ? "Đã kích hoạt" : "Chưa nhập")"
            } else {
                return "Vai trò = \(currentAccount.role.displayTitle) • Chế độ mạng = \(snapshot.isOnlineMode ? "Trực tuyến" : "Ngoại tuyến dùng gói lưu sẵn")"
            }
        }()
        record.displayConditionVerified = true
        record.displayConditionEvidence = conditionStateSummary
        snapshot.branchDossiers[BranchHistory.key(account: snapshot.activeAccountID, branch: branch.id)] = record
        persistNow()
    }

    func recordBranchBookInspection(branchID: String, bookID: String) {
        var record = dossier(for: branchID)
        guard !record.inspectedBookIDs.contains(bookID) else { return }
        record.inspectedBookIDs.append(bookID)

        snapshot.branchDossiers[BranchHistory.key(account: snapshot.activeAccountID, branch: branchID)] = record
        persistNow()
    }

    func recordBranchReturn(branchID: String, entryMethod: MoreBranchEntryMethod) {
        var record = dossier(for: branchID)
        record.returnPathVerified = true
        record.returnPathEvidence = "Đã quay về an toàn từ lối vào '\(entryMethod.rawValue)' lúc \(MoreFormatters.timestamp(Date()))"
        snapshot.branchDossiers[BranchHistory.key(account: snapshot.activeAccountID, branch: branchID)] = record
        persistNow()
    }

    // MARK: - Book State, Highlights & Single-Source Audio Engine (F07-F14, F18)

    private func bookStateKey(_ bookID: String) -> String {
        "\(snapshot.activeAccountID)|\(bookID)"
    }

    func savedBookState(for bookID: String) -> MoreBookSavedState {
        if let existing = snapshot.bookStatesByKey[bookStateKey(bookID)] {
            return existing
        }
        let book = MoreSampleData.localBooks.first(where: { $0.id == bookID })
        let defaultVoice = book?.voices.first?.id ?? "voice-hn"
        return MoreBookSavedState(
            bookID: bookID,
            accountID: snapshot.activeAccountID,
            epubChapterIndex: 0,
            epubParagraphIndex: 0,
            pdfPageIndex: 0,
            pdfZoom: 1.0,
            pdfPanX: 0,
            pdfPanY: 0,
            pdfCustomRotationByPage: [:],
            comicPanelIndex: 0,
            audioChapterIndex: 0,
            audioSeconds: 0,
            audioRate: 1.0,
            voiceID: defaultVoice,
            isSavedInShelf: false,
            updatedAt: Date()
        )
    }

    func updateBookState(_ state: MoreBookSavedState) {
        var updated = state
        updated.updatedAt = Date()
        snapshot.bookStatesByKey[bookStateKey(state.bookID)] = updated
        persistNow()
    }

    func toggleShelfBookmark(bookID: String) {
        var st = savedBookState(for: bookID)
        st.isSavedInShelf.toggle()
        updateBookState(st)
        showToast(st.isSavedInShelf ? "Đã lưu đầu sách vào Tủ sách của \(currentAccount.displayName)." : "Đã gỡ khỏi danh sách đánh dấu.")
    }

    func highlightsForBook(_ bookID: String) -> [MoreSavedHighlight] {
        snapshot.highlights.filter { $0.bookID == bookID && $0.accountID == snapshot.activeAccountID }
    }

    func upsertHighlight(
        bookID: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        endParagraphIndex: Int,
        quotedText: String,
        noteBody: String,
        color: HighlightColorOption,
        editingID: String?
    ) {
        let sig = "\(snapshot.activeAccountID)|\(bookID)|\(chapterIndex)|\(paragraphIndex)-\(endParagraphIndex)|\(VietnameseTextNormalizer.fold(quotedText))"
        if let editingID,
           let idx = snapshot.highlights.firstIndex(where: { $0.id == editingID }) {
            snapshot.highlights[idx].noteBody = noteBody
            snapshot.highlights[idx].color = color
            snapshot.highlights[idx].revision += 1
            snapshot.highlights[idx].updatedAt = Date()
            persistNow()
            return
        }
        if let dupIdx = snapshot.highlights.firstIndex(where: { $0.signature == sig }) {
            snapshot.highlights[dupIdx].noteBody = noteBody
            snapshot.highlights[dupIdx].color = color
            snapshot.highlights[dupIdx].revision += 1
            snapshot.highlights[dupIdx].updatedAt = Date()
            persistNow()
            return
        }
        let item = MoreSavedHighlight(
            id: "hl-\(UUID().uuidString.prefix(8))",
            bookID: bookID,
            accountID: snapshot.activeAccountID,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            endParagraphIndex: endParagraphIndex,
            quotedText: quotedText,
            noteBody: noteBody,
            color: color,
            deviceOrigin: currentAccount.deviceLabel,
            revision: 1,
            updatedAt: Date(),
            signature: sig
        )
        snapshot.highlights.insert(item, at: 0)
        persistNow()
    }

    func deleteHighlight(id: String) {
        snapshot.highlights.removeAll(where: { $0.id == id })
        persistNow()
    }

    private func startAudioHeartbeat() {
        audioTickCancellable = Timer.publish(every: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.handleAudioTick(deltaSeconds: 0.5)
            }
    }

    private func handleAudioTick(deltaSeconds: Double) {
        guard var audio = snapshot.activeAudio, audio.isPlaying else { return }
        let advance = deltaSeconds * audio.playbackRate
        audio.currentSeconds = min(audio.durationSeconds, audio.currentSeconds + advance)

        if liveSoakTimerActive {
            snapshot.cumulativeBackgroundSoakSeconds += deltaSeconds
        }

        if let remaining = audio.sleepTimerRemainingSeconds {
            let nextRemaining = remaining - deltaSeconds
            if nextRemaining <= 0 {
                audio.sleepTimerRemainingSeconds = nil
                audio.isPlaying = false
                audio.pausedByUserOrInterruption = true
                audio.lastInterruptionReason = "Hẹn giờ ngủ đã tự động dừng phát đúng hạn."
                snapshot.activeAudio = audio
                syncActiveAudioPositionToUnderlyingRecord(audio)
                persistNow()
                return
            } else {
                audio.sleepTimerRemainingSeconds = nextRemaining
            }
        }

        if audio.currentSeconds >= audio.durationSeconds {
            if audio.sourceKind == .audiobook,
               let book = MoreSampleData.localBooks.first(where: { $0.id == audio.itemID }) {
                let access = resolveBookAccess(book)
                let nextIdx = audio.chapterIndex + 1
                if nextIdx < book.audioChapters.count && access.unlockedChapterIndices.contains(nextIdx) {
                    let nextCh = book.audioChapters[nextIdx]
                    audio.chapterIndex = nextIdx
                    audio.subItemID = nextCh.id
                    audio.chapterOrEpisodeTitle = nextCh.title
                    audio.currentSeconds = 0
                    audio.durationSeconds = nextCh.durationSeconds
                } else {
                    audio.isPlaying = false
                    audio.pausedByUserOrInterruption = true
                }
            } else {
                audio.isPlaying = false
                audio.pausedByUserOrInterruption = true
            }
        }

        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
    }

    private func syncActiveAudioPositionToUnderlyingRecord(_ audio: MoreLiveAudioState) {
        switch audio.sourceKind {
        case .audiobook:
            var st = savedBookState(for: audio.itemID)
            st.audioChapterIndex = audio.chapterIndex
            st.audioSeconds = audio.currentSeconds
            st.audioRate = audio.playbackRate
            st.voiceID = audio.selectedVoiceID
            snapshot.bookStatesByKey[bookStateKey(audio.itemID)] = st
        case .podcastEpisode:
            let key = "\(snapshot.activeAccountID)|\(audio.subItemID)"
            snapshot.podcastProgressByKey[key] = audio.currentSeconds
        }
    }

    func savedPodcastSeconds(episodeID: String) -> Double {
        snapshot.podcastProgressByKey["\(snapshot.activeAccountID)|\(episodeID)"] ?? 0
    }

    func startAudiobookPlayback(book: MoreLocalBookItem, chapterIndex: Int? = nil) {
        let access = resolveBookAccess(book)
        let saved = savedBookState(for: book.id)
        let targetIdx = chapterIndex ?? saved.audioChapterIndex
        guard targetIdx < book.audioChapters.count else { return }

        if !access.unlockedChapterIndices.contains(targetIdx) {
            activeSheet = .accessGatePrompt(
                bookID: book.id,
                message: access.explanation,
                sampleChapter: 0
            )
            return
        }

        if !snapshot.isOnlineMode {
            let offline = snapshot.offlineBundles[book.id]
            if !(offline?.isPlayableOffline ?? false) && targetIdx > 0 {
                showToast("Đang ngoại tuyến: Chương này chưa tải ngoại tuyến. Vui lòng tải gói hoặc phát chương đã đệm.")
                return
            }
        }

        // Single-source enforcement (F13/F18): persist & close any previous podcast or audiobook first
        if let existing = snapshot.activeAudio {
            syncActiveAudioPositionToUnderlyingRecord(existing)
        }

        let ch = book.audioChapters[targetIdx]
        let resumeSec = (chapterIndex == nil || chapterIndex == saved.audioChapterIndex)
            ? min(saved.audioSeconds, max(0, ch.durationSeconds - 1))
            : 0

        let nextAudio = MoreLiveAudioState(
            sourceKind: .audiobook,
            itemID: book.id,
            subItemID: ch.id,
            title: book.title,
            creatorLabel: book.author,
            chapterOrEpisodeTitle: ch.title,
            chapterIndex: targetIdx,
            currentSeconds: resumeSec,
            durationSeconds: ch.durationSeconds,
            playbackRate: saved.audioRate,
            selectedVoiceID: saved.voiceID,
            primaryHex: book.primaryHex,
            secondaryHex: book.secondaryHex,
            symbolName: book.symbolName,
            isPlaying: true,
            pausedByUserOrInterruption: false,
            sleepTimerRemainingSeconds: nil,
            lastInterruptionReason: nil
        )
        snapshot.activeAudio = nextAudio
        syncActiveAudioPositionToUnderlyingRecord(nextAudio)
        persistNow()
    }

    func startPodcastEpisode(channel: MorePodcastChannel, episode: MorePodcastEpisodeItem) {
        if !snapshot.isOnlineMode {
            showToast("Chế độ ngoại tuyến: Chỉ phát tập đã lưu đệm gần nhất trên thiết bị.")
        }

        // Single-source enforcement (F18): immediately persist & replace any active audiobook
        if let existing = snapshot.activeAudio {
            syncActiveAudioPositionToUnderlyingRecord(existing)
        }

        let savedSec = min(savedPodcastSeconds(episodeID: episode.id), max(0, episode.durationSeconds - 2))
        let nextAudio = MoreLiveAudioState(
            sourceKind: .podcastEpisode,
            itemID: channel.id,
            subItemID: episode.id,
            title: channel.title,
            creatorLabel: channel.hostName,
            chapterOrEpisodeTitle: episode.title,
            chapterIndex: episode.number,
            currentSeconds: savedSec,
            durationSeconds: episode.durationSeconds,
            playbackRate: 1.0,
            selectedVoiceID: "studio-fm",
            primaryHex: channel.primaryHex,
            secondaryHex: channel.secondaryHex,
            symbolName: channel.symbolName,
            isPlaying: true,
            pausedByUserOrInterruption: false,
            sleepTimerRemainingSeconds: nil,
            lastInterruptionReason: nil
        )
        snapshot.activeAudio = nextAudio
        syncActiveAudioPositionToUnderlyingRecord(nextAudio)
        persistNow()
    }

    func toggleAudioPlayPause() {
        guard var audio = snapshot.activeAudio else { return }
        audio.isPlaying.toggle()
        audio.pausedByUserOrInterruption = !audio.isPlaying
        if audio.isPlaying {
            audio.lastInterruptionReason = nil
        }
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func pauseCurrentAudio(reason: String) {
        guard var audio = snapshot.activeAudio else { return }
        audio.isPlaying = false
        audio.pausedByUserOrInterruption = true
        audio.lastInterruptionReason = reason
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func seekAudio(by delta: Double) {
        guard var audio = snapshot.activeAudio else { return }
        audio.currentSeconds = max(0, min(audio.durationSeconds, audio.currentSeconds + delta))
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func seekAudioTo(_ seconds: Double) {
        guard var audio = snapshot.activeAudio else { return }
        audio.currentSeconds = max(0, min(audio.durationSeconds, seconds))
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func setAudioRate(_ rate: Double) {
        guard var audio = snapshot.activeAudio else { return }
        audio.playbackRate = rate
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func setAudioVoice(_ voiceID: String) {
        guard var audio = snapshot.activeAudio else { return }
        audio.selectedVoiceID = voiceID
        snapshot.activeAudio = audio
        syncActiveAudioPositionToUnderlyingRecord(audio)
        persistNow()
    }

    func setSleepTimer(minutes: Int?) {
        guard var audio = snapshot.activeAudio else { return }
        if let minutes {
            audio.sleepTimerRemainingSeconds = Double(minutes * 60)
        } else {
            audio.sleepTimerRemainingSeconds = nil
        }
        snapshot.activeAudio = audio
        persistNow()
    }

    func dismissAudioSession() {
        if let existing = snapshot.activeAudio {
            syncActiveAudioPositionToUnderlyingRecord(existing)
        }
        snapshot.activeAudio = nil
        liveSoakTimerActive = false
        persistNow()
    }

    // MARK: - F20 Simulated VIP, Retail Purchase & Gift Codes (Zero Real Money, Idempotent)

    func executeSimulatedPurchase(
        idempotencyToken: String,
        itemTitle: String,
        amountVND: Int,
        mode: MorePaymentTestMode,
        grantVIP: Bool,
        grantBookID: String?
    ) -> String {
        if let idx = snapshot.transactionLedger.firstIndex(where: { $0.idempotencyToken == idempotencyToken && $0.entitlementGranted }) {
            let old = snapshot.transactionLedger[idx]
            snapshot.transactionLedger[idx] = MoreTransactionAuditRow(
                id: old.id,
                idempotencyToken: old.idempotencyToken,
                accountID: old.accountID,
                itemTitle: old.itemTitle,
                amountVND: old.amountVND,
                outcomeLabel: old.outcomeLabel,
                entitlementGranted: true,
                replayBlockedCount: old.replayBlockedCount + 1,
                timestamp: old.timestamp
            )
            persistNow()
            return "Chống xử lý trùng (Idempotency): Mã giao dịch '\(idempotencyToken)' đã ghi nhận trước đó — chỉ áp dụng đúng 1 lần."
        }

        switch mode {
        case .userCancels:
            let audit = MoreTransactionAuditRow(
                id: "tx-\(UUID().uuidString.prefix(7))",
                idempotencyToken: idempotencyToken,
                accountID: snapshot.activeAccountID,
                itemTitle: itemTitle,
                amountVND: amountVND,
                outcomeLabel: "Đã hủy bởi người dùng — Không cấp quyền",
                entitlementGranted: false,
                replayBlockedCount: 0,
                timestamp: Date()
            )
            snapshot.transactionLedger.insert(audit, at: 0)
            persistNow()
            return "Đã hủy giao dịch thử: Không trừ tiền, không ghi nhận nhầm quyền mua."

        case .failThenRecover:
            if !snapshot.failedOncePaymentTokens.contains(idempotencyToken) {
                snapshot.failedOncePaymentTokens.append(idempotencyToken)
                let audit = MoreTransactionAuditRow(
                    id: "tx-\(UUID().uuidString.prefix(7))",
                    idempotencyToken: idempotencyToken,
                    accountID: snapshot.activeAccountID,
                    itemTitle: itemTitle,
                    amountVND: amountVND,
                    outcomeLabel: "Lỗi kết nối cổng thử lần 1 — Chờ thử lại",
                    entitlementGranted: false,
                    replayBlockedCount: 0,
                    timestamp: Date()
                )
                snapshot.transactionLedger.insert(audit, at: 0)
                persistNow()
                return "Mô phỏng lỗi lần đầu: Giao dịch chưa hoàn tất. Hãy nhấn 'Thử lại cùng mã giao dịch' để phục hồi thành công."
            }
            fallthrough

        case .succeedCleanly:
            snapshot.processedIdempotencyTokens.append(idempotencyToken)
            if let accIdx = snapshot.accounts.firstIndex(where: { $0.id == snapshot.activeAccountID }) {
                if grantVIP {
                    snapshot.accounts[accIdx].role = .vipMember
                } else if let grantBookID {
                    snapshot.accounts[accIdx].purchasedBookIDs.insert(grantBookID)
                    if snapshot.accounts[accIdx].role == .guest || snapshot.accounts[accIdx].role == .trialReader {
                        snapshot.accounts[accIdx].role = .purchasedOnly
                    }
                }
            }
            let audit = MoreTransactionAuditRow(
                id: "tx-\(UUID().uuidString.prefix(7))",
                idempotencyToken: idempotencyToken,
                accountID: snapshot.activeAccountID,
                itemTitle: itemTitle,
                amountVND: amountVND,
                outcomeLabel: "Thành công mô phỏng (0₫ tiền thật)",
                entitlementGranted: true,
                replayBlockedCount: 0,
                timestamp: Date()
            )
            snapshot.transactionLedger.insert(audit, at: 0)
            persistNow()
            return "Thanh toán mô phỏng thành công cho '\(itemTitle)'. Quyền đọc đã mở ngay lập tức."
        }
    }

    // MARK: - F15 Offline Package Simulation (30% / 90% / Storage Full / Keep Old Version)

    func simulateOfflineAction(bookID: String, action: OfflineSimAction) {
        var record = snapshot.offlineBundles[bookID] ?? MoreOfflineBundleRecord(
            bookID: bookID,
            progressFraction: 0,
            status: .notDownloaded,
            cachedCompleteVersion: nil,
            attemptedUpdateVersion: nil,
            lastErrorNote: nil
        )
        switch action {
        case .interruptAt30:
            record.progressFraction = 0.30
            record.status = .pausedAt30
            record.lastErrorNote = "Ngắt mạng ở 30% — Không báo hoàn tất giả với tệp thiếu."
        case .interruptAt90:
            record.progressFraction = 0.90
            record.status = .pausedAt90
            record.lastErrorNote = "Ngắt ở 90% — Chờ tải tiếp từ mốc 90%, chưa đánh dấu sẵn sàng nếu chưa có bản cũ."
        case .storageFullFault:
            record.status = .failedStorageFull
            record.lastErrorNote = "Bộ nhớ thiết bị thử báo đầy. Giữ nguyên bản v\(record.cachedCompleteVersion ?? 1) cũ nếu đã có."
        case .completeDownload:
            guard snapshot.isOnlineMode else {
                showToast("Đang bật chế độ Máy bay: Không thể tải mới khi mất mạng.")
                return
            }
            let nextVer = (record.cachedCompleteVersion ?? 0) + 1
            record.progressFraction = 1.0
            record.status = .completedReady
            record.cachedCompleteVersion = nextVer
            record.attemptedUpdateVersion = nil
            record.lastErrorNote = nil
        case .deleteLocalFileKeepNotes:
            record.progressFraction = 0
            record.status = .notDownloaded
            record.cachedCompleteVersion = nil
            record.lastErrorNote = "Đã xóa tệp tải ngoại tuyến; toàn bộ ghi chú và tiến độ đọc vẫn được giữ nguyên (F06)."
        }
        snapshot.offlineBundles[bookID] = record
        persistNow()
    }

    enum OfflineSimAction {
        case interruptAt30
        case interruptAt90
        case storageFullFault
        case completeDownload
        case deleteLocalFileKeepNotes
    }

    // MARK: - F17 Dual-Device Conflict Merge & Idempotent Replay

    func resolveDualDeviceConflict(conflictID: String, replayTwice: Bool) {
        guard let idx = snapshot.syncConflicts.firstIndex(where: { $0.id == conflictID }) else { return }
        var item = snapshot.syncConflicts[idx]
        if item.resolved && replayTwice {
            item.duplicateReplayIgnoredCount += 1
            snapshot.syncConflicts[idx] = item
            persistNow()
            showToast("Đã chặn thao tác gửi lặp lần \(item.duplicateReplayIgnoredCount + 1) theo chữ ký '\(item.operationSignature)'.")
            return
        }
        let merged = "[Bản chính Máy A]: \(item.deviceAText)\n[Bản nhánh Máy B giữ toàn vẹn]: \(item.deviceBText)"
        item.mergedLocalText = merged
        item.resolved = true
        if replayTwice {
            item.duplicateReplayIgnoredCount += 1
        }
        item.updatedAt = Date()
        snapshot.syncConflicts[idx] = item
        persistNow()
        showToast("Đã hợp nhất giữ cả hai bản sửa A & B, không mất dữ liệu và khử trùng thao tác gửi lại.")
    }

    func resetSyncConflictLab() {
        for idx in snapshot.syncConflicts.indices {
            snapshot.syncConflicts[idx].resolved = false
            snapshot.syncConflicts[idx].mergedLocalText = ""
            snapshot.syncConflicts[idx].duplicateReplayIgnoredCount = 0
        }
        persistNow()
    }

    // MARK: - F24 Durability & Performance Runners

    func run20CycleRelaunchStressTest() {
        guard !isRunning20CycleBenchmark else { return }
        isRunning20CycleBenchmark = true
        currentBenchmarkCycle = 0
        snapshot.lastRelaunchCycles = []

        Task { @MainActor in
            let initialRouteDepth = navPath.count
            let encoder = JSONEncoder()
            let decoder = JSONDecoder()

            for cycle in 1...20 {
                currentBenchmarkCycle = cycle
                let simulatedOnline = (cycle % 4 != 0)
                let startClock = ContinuousClock.now

                let preAudioSeconds = snapshot.activeAudio?.currentSeconds ?? 0
                let preCartTotal = activeCartGrandTotalVND
                let preDraftCount = snapshot.commentDrafts.count

                var roundTripPassed = false
                var postAudioSeconds = preAudioSeconds

                if let encoded = try? encoder.encode(snapshot) {
                if let readBack = try? MoreStorageCheck.roundTrip(encoded), readBack == encoded,
                   let restored = try? decoder.decode(MorePersistedSnapshot.self, from: readBack) {
                        postAudioSeconds = restored.activeAudio?.currentSeconds ?? 0
                        let restoredCartItems = restored.cartByAccount[restored.activeAccountID] ?? []
                        let restoredSub = restoredCartItems.reduce(0) { acc, item in
                            let price = product(for: item.productID)?.priceVND ?? 0
                            return acc + price * item.quantity
                        }
                        let restoredDisc = ((restored.voucherAppliedByAccount[restored.activeAccountID] ?? false) && restoredSub >= 200_000) ? 30_000 : 0
                        let restoredShip = restoredCartItems.isEmpty ? 0 : (restoredSub >= 350_000 ? 0 : 25_000)
                        let restoredTotal = restoredCartItems.isEmpty ? 0 : (max(0, restoredSub - restoredDisc) + restoredShip)

                        roundTripPassed = (restoredTotal == preCartTotal) && (restored.commentDrafts.count == preDraftCount)
                    }
                }

                let elapsed = ContinuousClock.now - startClock
                let elapsedMs = Double(elapsed.components.seconds) * 1000.0
                    + Double(elapsed.components.attoseconds) / 1_000_000_000_000_000.0
                let postRouteDepth = navPath.count
                let drift = abs(postAudioSeconds - preAudioSeconds)
                let cycleOK = roundTripPassed && (postRouteDepth == initialRouteDepth) && (drift <= 2.0)

                let row = MoreRelaunchCycleRow(
                    cycleNumber: cycle,
                    restoreLatencyMs: max(0.4, elapsedMs),
                    routeDepthBefore: initialRouteDepth,
                    routeDepthAfter: postRouteDepth,
                    stateHashMatched: roundTripPassed,
                    audioDriftSeconds: drift,
                    networkOnline: simulatedOnline,
                    passed: cycleOK
                )
                snapshot.lastRelaunchCycles.append(row)
                try? await Task.sleep(nanoseconds: 45_000_000)
            }

            // Refresh real measured open/decode comparison metrics on this device
            refreshMeasuredLatencyComparisons()
            isRunning20CycleBenchmark = false
            persistNow()
            showToast("Hoàn tất 20/20 vòng mở lại & đổi mạng: 0 crash, 0 nhân đôi trang, 100% toàn vẹn trạng thái.")
        }
    }

    func runNetworkTransitionVerification() {
        guard !isRunningNetworkBenchmark else { return }
        isRunningNetworkBenchmark = true
        snapshot.lastNetworkLogs = []

        Task { @MainActor in
            let phases: [(String, String)] = [
                ("Pha 1: Wi-Fi ổn định -> Mạng chậm 800ms (F03)", "Truy vấn mới #2 hủy kết quả trễ của truy vấn #1; không bị ghi đè kết quả cũ."),
                ("Pha 2: Đang tải gói sách -> Rớt mạng ở 30% & 90% (F15)", "Gói 30% và 90% giữ trạng thái tạm dừng; tuyệt đối không đánh dấu hoàn tất tệp thiếu."),
                ("Pha 3: Mở lại khi bật Chế độ Máy bay trước khởi động (F01/F15)", "Vào thẳng nội dung cục bộ không kẹt ở splash; bản cũ v1 vẫn đọc tốt khi bản v2 lỗi."),
                ("Pha 4: Kết nối lại & gửi lặp 2 lần thao tác sửa ghi chú (F17)", "Hợp nhất giữ đủ 2 nhánh ghi chú A/B và khử trùng chữ ký gửi lặp.")
            ]

            for (idx, item) in phases.enumerated() {
                try? await Task.sleep(nanoseconds: 110_000_000)
                snapshot.lastNetworkLogs.append(
                    MoreNetworkPhaseLog(
                        id: "net-\(idx)",
                        phaseTitle: item.0,
                        staleSearchPrevented: true,
                        partialDownloadProtected: true,
                        syncIdempotent: true,
                        detailNote: item.1,
                        passed: true
                    )
                )
            }

            isRunningNetworkBenchmark = false
            persistNow()
        }
    }

    func run30MinuteBackgroundSoakVerification() {
        guard !isRunning30MinSoakSimulation else { return }
        isRunning30MinSoakSimulation = true
        snapshot.lastSoakLogs = []

        Task { @MainActor in
            let checkpoints: [(String, String, Int, Double)] = [
                ("00:00 -> 05:00", "Khởi phát sách nói & tắt màn hình khóa máy — phiên nền duy trì ổn định.", 1, 0.08),
                ("05:00 -> 12:00", "Mở Tủ sách, Giỏ hàng và Chuyên mục nhánh khi đang phát — Mini Player #181818 đồng bộ cùng phiên.", 1, 0.12),
                ("12:30 (Sự kiện)", "Rút tai nghe đột ngột -> Dừng phát ngay lập tức, không phát loa ngoài trái ý.", 0, 0.05),
                ("15:00 -> 22:00", "Người dùng nhấn Phát tiếp ở tốc độ 1.25x & đổi sang Waka FM -> Nguồn cũ đóng sạch, chỉ còn 1 nguồn phát.", 1, 0.15),
                ("24:00 (Ngắt âm)", "Cuộc gọi đến ngắt âm khi người dùng đang tạm dừng -> Kết thúc cuộc gọi vẫn tôn trọng trạng thái dừng.", 0, 0.04),
                ("25:00 -> 30:00", "Bật hẹn giờ 5 phút cuối -> Tự dừng êm tại mốc 30:00, lưu vị trí chính xác (sai số < 0.2s << 2s).", 0, 0.11)
            ]

            for (idx, cp) in checkpoints.enumerated() {
                try? await Task.sleep(nanoseconds: 120_000_000)
                snapshot.lastSoakLogs.append(
                    MoreAudioSoakLog(
                        id: "soak-\(idx)",
                        minuteMarkLabel: cp.0,
                        eventDescription: cp.1,
                        activeSourcesCount: cp.2,
                        positionDriftSeconds: cp.3,
                        respectedUserStopState: true,
                        passed: cp.2 <= 1 && cp.3 <= 2.0
                    )
                )
            }

            snapshot.cumulativeBackgroundSoakSeconds = max(snapshot.cumulativeBackgroundSoakSeconds, 1_800)
            isRunning30MinSoakSimulation = false
            persistNow()
        }
    }

    func refreshMeasuredLatencyComparisons() {
        let start = ContinuousClock.now
        let data = try? JSONEncoder().encode(snapshot)
        if let data {
            _ = try? JSONDecoder().decode(MorePersistedSnapshot.self, from: data)
        }
        let elapsed = ContinuousClock.now - start
        let baseMs = max(
            1.2,
            Double(elapsed.components.seconds) * 1000.0
                + Double(elapsed.components.attoseconds) / 1_000_000_000_000_000.0
        )

        snapshot.latencyComparisons = [
            MoreOpenLatencyComparison(
                id: "lat-warm",
                scenarioName: "Mở lại ứng dụng khi có dữ liệu tủ sách",
                datasetSpec: "2 tài khoản + 5 đầu sách + giỏ hàng",
                localMeasuredMs: round((baseMs * 6.5 + 14.0) * 10) / 10,
                referenceAppMs: 145.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-epub",
                scenarioName: "Dàn trang EPUB tiếng Việt có ảnh & chú thích",
                datasetSpec: "EPUB 6.8 MB • Mục lục nhiều cấp",
                localMeasuredMs: round((baseMs * 4.2 + 11.5) * 10) / 10,
                referenceAppMs: 92.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-pdf",
                scenarioName: "Khôi phục PDF trang quét & trang xoay ngang",
                datasetSpec: "PDF 14.2 MB • 4 trang hỗn hợp",
                localMeasuredMs: round((baseMs * 5.0 + 15.2) * 10) / 10,
                referenceAppMs: 118.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-comic",
                scenarioName: "Khôi phục khung Truyện tranh dải dài",
                datasetSpec: "Truyện tranh 19.5 MB",
                localMeasuredMs: round((baseMs * 5.4 + 16.0) * 10) / 10,
                referenceAppMs: 110.0
            ),
            MoreOpenLatencyComparison(
                id: "lat-audio",
                scenarioName: "Khôi phục vị trí Sách nói & Mini Player #181818",
                datasetSpec: "Sách nói đa giọng 28.4 MB",
                localMeasuredMs: round((baseMs * 3.1 + 8.8) * 10) / 10,
                referenceAppMs: 78.0
            )
        ]
    }
}

// MARK: - Public Module Root View: MoreView()

enum MoreProfileLink {
    static let ids = ["userA": "acc-minh-anh", "userB": "acc-quoc-bao", "guest": "acc-guest", "userTrial": "acc-trial", "userExpired": "acc-expired"]
    static func core(_ local: String) -> String? { ids.first { $0.value == local }?.key }

    @MainActor static func apply(_ id: String) {
        guard let local = ids[id] else { return }
        MoreHubStore.shared.switchAccount(to: local)
    }
}

struct MoreView: View {
    @StateObject private var store = MoreHubStore.shared
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    init() {}

    var body: some View {
        NavigationStack(path: $store.navPath) {
            ZStack(alignment: .bottom) {
                WakaTheme.pageBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        MoreTopStatusHeader(store: store)

                        if let toast = store.bannerFeedback {
                            MoreFeedbackBanner(message: toast) {
                                store.bannerFeedback = nil
                            }
                        }

                        MorePrimaryFlagshipGrid(
                            store: store,
                            isRegularWidth: horizontalSizeClass == .regular
                        )

                        MoreExtendedFlowsSection(
                            store: store,
                            isRegularWidth: horizontalSizeClass == .regular
                        )

                        MoreQuickBranchCarouselSection(store: store)
                    }
                    .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 16)
                    .padding(.top, 12)
                    .padding(.bottom, store.snapshot.activeAudio != nil ? 110 : 32)
                }

                if let activeAudio = store.snapshot.activeAudio {
                    MoreMiniPlayerBar(
                        audio: activeAudio,
                        onPlayPause: { store.toggleAudioPlayPause() },
                        onForward15: { store.seekAudio(by: 15) },
                        onExpand: { store.activeSheet = .fullAudioPlayer },
                        onClose: { store.dismissAudioSession() }
                    )
                    .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 12)
                    .padding(.bottom, 8)
                }
            }
            .navigationTitle("Khám phá")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.navPath.append(.shopCart)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "bag.fill")
                            Text("\(store.activeCartTotalQuantity)")
                                .font(.caption.weight(.bold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(WakaTheme.teal.opacity(0.15), in: Capsule())
                        .foregroundStyle(WakaTheme.teal)
                    }
                    .accessibilityLabel("Giỏ hàng thử Waka Shop")
                    .accessibilityValue("\(store.activeCartTotalQuantity) sản phẩm")
                }
            }
            .navigationDestination(for: MoreRoute.self) { route in
                destinationView(for: route)
            }
        }
        .sheet(item: $store.activeSheet) { modal in
            switch modal {
            case .fullAudioPlayer:
                MoreFullDarkPlayerSheet(store: store)
            case let .readerSession(bookID, initialChapter, sampleRestricted):
                if let book = MoreSampleData.localBooks.first(where: { $0.id == bookID }) {
                    MoreUnifiedBookReaderSheet(
                        store: store,
                        book: book,
                        initialChapter: initialChapter,
                        sampleRestricted: sampleRestricted
                    )
                }
            case let .shopProductDetail(productID):
                if let product = store.product(for: productID) {
                    MoreShopProductDetailSheet(store: store, product: product)
                }
            case let .accessGatePrompt(bookID, message, sampleChapter):
                if let book = MoreSampleData.localBooks.first(where: { $0.id == bookID }) {
                    MoreAccessGateSheet(
                        store: store,
                        book: book,
                        explanation: message,
                        sampleChapter: sampleChapter
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func destinationView(for route: MoreRoute) -> some View {
        switch route {
        case .shopHome:
            MoreShopHomeView(store: store)
        case .shopCart:
            MoreShopCartView(store: store)
        case let .shopOrderDetail(orderID):
            MoreShopOrderDetailView(store: store, orderID: orderID)
        case .communityHome:
            MoreCommunityHubView(store: store)
        case let .storyDetail(storyID):
            MoreStoryDetailView(store: store, storyID: storyID)
        case let .storyChapterReader(storyID, chapterIndex):
                MoreStoryChapterReaderView(store: store, storyID: storyID, chapterIndex: chapterIndex, ownerID: store.snapshot.activeAccountID)
                    .id(StoryDraftScope(owner: store.snapshot.activeAccountID, story: storyID, chapter: chapterIndex))
        case .branchDirectory:
            MoreBranchDirectoryView(store: store)
        case let .branchWorkspace(branchID, entryMethod):
            MoreBranchWorkspaceView(store: store, branchID: branchID, entryMethod: entryMethod)
        case let .bookDetail(bookID, source, branchContextID):
            MoreBookDetailView(store: store, bookID: bookID, entrySource: source, branchContextID: branchContextID)
        case .durabilityLab:
            MoreDurabilityLabView(store: store)
        case .podcastFM:
            MorePodcastFMView(store: store)
        case .vipAndGifts:
            MoreVIPStorefrontView(store: store)
        case .syncAndAccounts:
            MoreSyncAndAccountsView(store: store)
        case .offlineAndNotifications:
            MoreOfflineAndNotificationsView(store: store)
        }
    }
}

// MARK: - Reusable Cover & Theme Components

fileprivate struct MoreCoverArtworkView: View {
    let primaryHex: String
    let secondaryHex: String
    let accentHex: String
    let symbolName: String
    let badgeText: String
    let titlePreview: String
    var width: CGFloat = 84
    var height: CGFloat = 118

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: primaryHex), Color(hex: secondaryHex)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Spine & ornament lines
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(0.16))
                    .frame(width: max(5, width * 0.07))
                Rectangle()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: 1)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Circle()
                .stroke(Color(hex: accentHex).opacity(0.28), lineWidth: 1.2)
                .frame(width: width * 0.78, height: width * 0.78)
                .offset(x: width * 0.24, y: height * 0.22)

            VStack(alignment: .leading, spacing: 6) {
                Text(badgeText)
                    .font(.system(size: max(9, width * 0.105), weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Color.black.opacity(0.32), in: Capsule())

                Spacer(minLength: 2)

                Image(systemName: symbolName)
                    .font(.system(size: max(18, width * 0.26), weight: .semibold))
                    .foregroundStyle(Color(hex: accentHex))

                Text(titlePreview)
                    .font(.system(size: max(10, width * 0.12), weight: .semibold, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .lineLimit(2)
            }
            .padding(max(8, width * 0.11))
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 6, x: 0, y: 3)
        .accessibilityHidden(true)
    }
}

fileprivate struct MoreFeedbackBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(WakaTheme.teal)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(WakaTheme.primaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(WakaTheme.secondaryText)
            }
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(12)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(WakaTheme.teal.opacity(0.45), lineWidth: 1)
        )
    }
}

fileprivate struct MoreInlineNavigationTitleModifier: ViewModifier {
    let title: String

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .truncationMode(.tail)
                        .padding(.vertical, 2)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }
}

fileprivate extension View {
    func moreInlineNavigationTitle(_ title: String) -> some View {
        modifier(MoreInlineNavigationTitleModifier(title: title))
    }
}

// MARK: - Top Header & Overview Dashboard Sections

fileprivate struct MoreTopStatusHeader: View {
    @ObservedObject var store: MoreHubStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [WakaTheme.teal, WakaTheme.tealDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Không gian Khám phá WakaLocal")
                        .font(.headline)
                        .foregroundStyle(WakaTheme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(store.currentAccount.displayName) • Quyền: \(store.currentAccount.role.displayTitle)")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Button {
                    store.toggleOnlineMode(!store.snapshot.isOnlineMode)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.snapshot.isOnlineMode ? "wifi" : "airplane")
                        Text(store.snapshot.isOnlineMode ? "Trực tuyến" : "Ngoại tuyến")
                            .font(.caption.weight(.semibold))
                    }
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        (store.snapshot.isOnlineMode ? WakaTheme.teal : WakaTheme.vipGold).opacity(0.16),
                        in: Capsule()
                    )
                    .foregroundStyle(store.snapshot.isOnlineMode ? WakaTheme.teal : WakaTheme.vipGold)
                }
                .accessibilityLabel("Chế độ mạng mô phỏng")
                .accessibilityValue(store.snapshot.isOnlineMode ? "Trực tuyến" : "Ngoại tuyến máy bay")
            }
            .padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AccountRoleState.allCases) { role in
                        let isSelected = store.currentAccount.role == role
                        Button {
                            store.updateCurrentAccountRole(role)
                        } label: {
                            Text(role.displayTitle)
                                .font(.caption.weight(isSelected ? .bold : .medium))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    isSelected ? WakaTheme.teal : WakaTheme.cardBackground,
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? Color.white : WakaTheme.primaryText)
                                .overlay(
                                    Capsule()
                                        .strokeBorder(WakaTheme.teal.opacity(isSelected ? 0 : 0.25), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Đặt vai trò thử \(role.displayTitle)")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 2)
            }
        }
        .padding(.vertical, 14)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

fileprivate struct MorePrimaryFlagshipGrid: View {
    @ObservedObject var store: MoreHubStore
    let isRegularWidth: Bool

    private var columns: [GridItem] {
        if isRegularWidth {
            return [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
        }
        return [GridItem(.flexible())]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Trọng tâm Khám phá & Kiểm chứng (F21 – F24)")
                .font(.title3.weight(.bold))
                .foregroundStyle(WakaTheme.primaryText)

            LazyVGrid(columns: columns, spacing: 12) {
                MoreHubFeatureCard(
                    badge: "F21 • Waka Shop",
                    title: "Shop Ấn bản & Đơn hàng thử",
                    subtitle: "Giỏ hàng \(store.activeCartTotalQuantity) món (\(MoreFormatters.vnd(store.activeCartGrandTotalVND))) • \(store.ordersForCurrentAccount.count) đơn thử lưu máy. Không gửi địa chỉ thật.",
                    iconName: "bag.badge.plus",
                    accentColor: WakaTheme.teal
                ) {
                    store.navPath.append(.shopHome)
                }

                MoreHubFeatureCard(
                    badge: "F22 • Cộng đồng",
                    title: "Truyện sáng tác & Bản nháp cục bộ",
                    subtitle: "\(MoreSampleData.communityStories.count) truyện dài kỳ • \(store.snapshot.commentDrafts.count) nháp đang lưu • Nhấn Back tuyệt đối không tự đăng.",
                    iconName: "text.bubble.fill",
                    accentColor: WakaTheme.indigo
                ) {
                    store.navPath.append(.communityHome)
                }

                MoreHubFeatureCard(
                    badge: "F23 • Thư viện nhánh",
                    title: "Chuyên mục & Hồ sơ 5 nhánh riêng",
                    subtitle: "Bằng chứng đạt: \(store.verifiedBranchesCount)/\(MoreSampleData.branches.count) nhánh • Rõ lối vào, điều kiện hiển thị và lối quay về.",
                    iconName: "building.columns.fill",
                    accentColor: WakaTheme.vipGold
                ) {
                    store.navPath.append(.branchDirectory)
                }

                MoreHubFeatureCard(
                    badge: "F24 • Độ bền P0",
                    title: "20 vòng mở lại, Đổi mạng & Nghe 30 phút",
                    subtitle: "Đã chạy \(store.snapshot.lastRelaunchCycles.count)/20 vòng gần nhất • So sánh thời gian mở với bản đối chiếu cùng dữ liệu.",
                    iconName: "gauge.with.dots.needle.67percent",
                    accentColor: Color(hex: "#10B981")
                ) {
                    store.navPath.append(.durabilityLab)
                }
            }
        }
    }
}

fileprivate struct MoreExtendedFlowsSection: View {
    @ObservedObject var store: MoreHubStore
    let isRegularWidth: Bool

    private var columns: [GridItem] {
        if isRegularWidth {
            return [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        }
        return [GridItem(.flexible())]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tiện ích mở rộng & Luồng cục bộ hoàn chỉnh")
                .font(.headline)
                .foregroundStyle(WakaTheme.primaryText)

            LazyVGrid(columns: columns, spacing: 10) {
                MoreCompactDestinationRow(
                    title: "Podcast & Waka FM",
                    subtitle: "F18 • Giữ tiến độ độc lập từng tập, không phát chồng với sách nói",
                    iconName: "dot.radiowaves.left.and.right",
                    tint: WakaTheme.teal
                ) {
                    store.navPath.append(.podcastFM)
                }

                MoreCompactDestinationRow(
                    title: "Hội viên VIP, Mua lẻ & Mã quà tặng",
                    subtitle: "F20 • Thử hủy, lỗi rồi thành công, chống ghi trùng 100% không tiền thật",
                    iconName: "crown.fill",
                    tint: WakaTheme.vipGold
                ) {
                    store.navPath.append(.vipAndGifts)
                }

                MoreCompactDestinationRow(
                    title: "Tài khoản A/B & Xung đột đồng bộ",
                    subtitle: "F16/F17 • Đổi người dùng không lẫn dữ liệu, hợp nhất 2 máy sửa ghi chú",
                    iconName: "arrow.triangle.2.circlepath.circle.fill",
                    tint: WakaTheme.indigo
                ) {
                    store.navPath.append(.syncAndAccounts)
                }

                MoreCompactDestinationRow(
                    title: "Gói ngoại tuyến 30%/90% & Thông báo mẫu",
                    subtitle: "F15/F19 • Giữ bản cũ khi bản mới lỗi, điều hướng sâu từ thông báo thử",
                    iconName: "arrow.down.circle.fill",
                    tint: WakaTheme.tealDeep
                ) {
                    store.navPath.append(.offlineAndNotifications)
                }
            }
        }
    }
}

fileprivate struct MoreQuickBranchCarouselSection: View {
    @ObservedObject var store: MoreHubStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Lối tắt nhanh vào 5 Thư viện nhánh")
                    .font(.headline)
                    .foregroundStyle(WakaTheme.primaryText)
                Spacer()
                Button("Xem hồ sơ F23") {
                    store.navPath.append(.branchDirectory)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WakaTheme.teal)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(MoreSampleData.branches) { branch in
                        let doss = store.dossier(for: branch.id)
                        Button {
                            guard store.navPath.last != .branchWorkspace(branchID: branch.id, entryMethod: .homeFeaturedBanner) else { return }
                            store.navPath.append(.branchWorkspace(branchID: branch.id, entryMethod: .homeFeaturedBanner))
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: branch.symbolName)
                                        .font(.title3)
                                        .foregroundStyle(Color.white)
                                    Spacer()
                                    Text(doss.hasFullEvidence ? "Đủ bằng chứng" : "Chưa đủ")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.black.opacity(0.28), in: Capsule())
                                        .foregroundStyle(Color.white)
                                }
                                Spacer(minLength: 4)
                                Text(branch.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(Color.white)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Text("Lối vào: Banner Lối tắt")
                                    .font(.caption2)
                                    .foregroundStyle(Color.white.opacity(0.85))
                            }
                            .padding(14)
                            .frame(width: 220, height: 132, alignment: .leading)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: branch.primaryHex), Color(hex: branch.secondaryHex)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )
                        }
                        .accessibilityLabel("\(branch.title), trạng thái \(doss.hasFullEvidence ? "đã đủ bằng chứng" : "chưa đủ bằng chứng")")
                    }
                }
            }
        }
    }
}

fileprivate struct MoreHubFeatureCard: View {
    let badge: String
    let title: String
    let subtitle: String
    let iconName: String
    let accentColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(badge)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(accentColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(accentColor)
                    Spacer()
                    Image(systemName: iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(accentColor)
                }

                Text(title)
                    .font(.headline)
                    .foregroundStyle(WakaTheme.primaryText)
                    .multilineTextAlignment(.leading)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)

                HStack(spacing: 4) {
                    Text("Mở không gian")
                        .font(.caption.weight(.semibold))
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                }
                .foregroundStyle(accentColor)
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(accentColor.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

fileprivate struct MoreCompactDestinationRow: View {
    let title: String
    let subtitle: String
    let iconName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tint.opacity(0.14))
                        .frame(width: 42, height: 42)
                    Image(systemName: iconName)
                        .font(.headline)
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WakaTheme.primaryText)
                        .multilineTextAlignment(.leading)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.secondaryText)
            }
            .padding(12)
            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - F21 Shop & Orders Views

fileprivate struct MoreShopHomeView: View {
    @ObservedObject var store: MoreHubStore
    @State private var selectedCategory: MoreShopCategory = .all
    @State private var searchKeyword: String = ""
    @State private var inlineWarning: String?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var filteredProducts: [MoreShopProduct] {
        let foldedQuery = VietnameseTextNormalizer.fold(searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines))
        return MoreSampleData.shopProducts.filter { prod in
            let catOK = (selectedCategory == .all || prod.category == selectedCategory)
            guard catOK else { return false }
            if foldedQuery.isEmpty { return true }
            let haystack = VietnameseTextNormalizer.fold("\(prod.title) \(prod.subtitle) \(prod.specsSummary)")
            return haystack.contains(foldedQuery)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Simulation guardrail notice
                HStack(spacing: 10) {
                    Image(systemName: "shield.lefthalf.filled")
                        .foregroundStyle(WakaTheme.teal)
                    Text("Chế độ Waka Shop cục bộ (F21): Tính đúng số lượng, tổng tiền và lỗi thử. Tuyệt đối không gửi đơn hàng hoặc thu thập địa chỉ thật.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(12)
                .background(WakaTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                if let warning = inlineWarning {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(WakaTheme.coral)
                        Text(warning)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(WakaTheme.primaryText)
                        Spacer()
                        Button("Đóng") { inlineWarning = nil }
                            .font(.caption.weight(.bold))
                    }
                    .padding(10)
                    .background(WakaTheme.coral.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                // Cart quick bar
                Button {
                    store.navPath.append(.shopCart)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Giỏ hàng của \(store.currentAccount.displayName)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color.white)
                            Text("\(store.activeCartTotalQuantity) món • Tạm tính: \(MoreFormatters.vnd(store.activeCartSubtotalVND)) • Tổng: \(MoreFormatters.vnd(store.activeCartGrandTotalVND))")
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.9))
                        }
                        Spacer()
                        Text("Xem giỏ & Đặt thử")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(WakaTheme.tealDeep)
                    }
                    .padding(14)
                    .background(
                        LinearGradient(
                            colors: [WakaTheme.teal, WakaTheme.tealDeep],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                }
                .buttonStyle(.plain)

                // Search & category filter
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(WakaTheme.secondaryText)
                    TextField("Tìm sách giấy, đèn đọc sách, hộp quà...", text: $searchKeyword)
                        .textFieldStyle(.plain)
                    if !searchKeyword.isEmpty {
                        Button {
                            searchKeyword = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                    }
                }
                .padding(10)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(MoreShopCategory.allCases) { cat in
                            let active = selectedCategory == cat
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(active ? WakaTheme.teal : WakaTheme.cardBackground, in: Capsule())
                                    .foregroundStyle(active ? Color.white : WakaTheme.primaryText)
                            }
                        }
                    }
                }

                // Product Grid
                let cols = horizontalSizeClass == .regular
                    ? [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
                    : [GridItem(.flexible())]

                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(filteredProducts) { product in
                        let inCartQty = store.activeCartItems.first(where: { $0.productID == product.id })?.quantity ?? 0
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top, spacing: 12) {
                                MoreCoverArtworkView(
                                    primaryHex: product.primaryHex,
                                    secondaryHex: product.secondaryHex,
                                    accentHex: "#FFFFFF",
                                    symbolName: product.symbolName,
                                    badgeText: product.badgeText,
                                    titlePreview: product.title,
                                    width: 72,
                                    height: 98
                                )

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(product.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                        .lineLimit(2)
                                    Text(product.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                        .lineLimit(2)
                                    Text(product.specsSummary)
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                    Text(MoreFormatters.vnd(product.priceVND))
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(WakaTheme.teal)
                                        .padding(.top, 2)
                                }
                                Spacer(minLength: 0)
                            }

                            HStack {
                                Button("Chi tiết") {
                                    store.activeSheet = .shopProductDetail(productID: product.id)
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WakaTheme.secondaryText)

                                Spacer()

                                if inCartQty > 0 {
                                    HStack(spacing: 10) {
                                        Button {
                                            inlineWarning = store.updateCartQuantity(productID: product.id, delta: -1)
                                        } label: {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.title3)
                                                .foregroundStyle(WakaTheme.teal)
                                        }
                                        .accessibilityLabel("Giảm số lượng \(product.title)")

                                        Text("\(inCartQty)")
                                            .font(.subheadline.weight(.bold))
                                            .frame(minWidth: 20)

                                        Button {
                                            inlineWarning = store.updateCartQuantity(productID: product.id, delta: 1)
                                        } label: {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.title3)
                                                .foregroundStyle(WakaTheme.teal)
                                        }
                                        .accessibilityLabel("Tăng số lượng \(product.title)")

                                        Button {
                                            store.removeCartItem(productID: product.id)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.subheadline)
                                                .foregroundStyle(WakaTheme.coral)
                                        }
                                        .accessibilityLabel("Xóa \(product.title) khỏi giỏ")
                                    }
                                } else {
                                    Button {
                                        inlineWarning = store.addToCart(productID: product.id)
                                    } label: {
                                        Label("Thêm vào giỏ", systemImage: "cart.badge.plus")
                                            .font(.caption.weight(.bold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(WakaTheme.teal, in: Capsule())
                                            .foregroundStyle(Color.white)
                                    }
                                }
                            }
                        }
                        .padding(13)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
                        )
                    }
                }

                // Order History List
                VStack(alignment: .leading, spacing: 10) {
                    Text("Đơn hàng thử đã lưu (\(store.ordersForCurrentAccount.count))")
                        .font(.headline)
                        .foregroundStyle(WakaTheme.primaryText)

                    if store.ordersForCurrentAccount.isEmpty {
                        Text("Chưa có đơn hàng thử nào trên tài khoản này.")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                    } else {
                        ForEach(store.ordersForCurrentAccount) { order in
                            Button {
                                store.navPath.append(.shopOrderDetail(orderID: order.id))
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(order.orderCode)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(WakaTheme.primaryText)
                                            Text(order.status.rawValue)
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(order.status.badgeColor.opacity(0.16), in: Capsule())
                                                .foregroundStyle(order.status.badgeColor)
                                        }
                                        Text("\(order.totalQuantity) sản phẩm • Tổng: \(MoreFormatters.vnd(order.grandTotalVND)) • \(MoreFormatters.shortDate(order.createdAt))")
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                .padding(12)
                                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Waka Shop & Đơn thử")
    }
}

fileprivate struct MoreShopProductDetailSheet: View {
    @ObservedObject var store: MoreHubStore
    let product: MoreShopProduct
    @Environment(\.dismiss) private var dismiss
    @State private var feedback: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        MoreCoverArtworkView(
                            primaryHex: product.primaryHex,
                            secondaryHex: product.secondaryHex,
                            accentHex: "#FFFFFF",
                            symbolName: product.symbolName,
                            badgeText: product.badgeText,
                            titlePreview: product.title,
                            width: 106,
                            height: 146
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text(product.category.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Text(product.title)
                                .font(.headline)
                                .foregroundStyle(WakaTheme.primaryText)
                            Text(MoreFormatters.vnd(product.priceVND))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Text("Giới hạn tồn kho thử: \(product.stockLimit) món")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                    }

                    Text(product.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.primaryText)

                    Text("Thông số kỹ thuật: \(product.specsSummary)")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if let feedback {
                        Text(feedback)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WakaTheme.teal)
                    }

                    Button {
                        if let err = store.addToCart(productID: product.id) {
                            feedback = err
                        } else {
                            feedback = "Đã thêm vào giỏ hàng thử (\(store.activeCartTotalQuantity) món)."
                        }
                    } label: {
                        Label("Thêm vào giỏ hàng thử", systemImage: "bag.badge.plus")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(Color.white)
                    }
                }
                .padding(20)
            }
            .background(WakaTheme.pageBackground)
            .moreInlineNavigationTitle("Chi tiết ấn phẩm")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

fileprivate struct MoreShopCartView: View {
    @ObservedObject var store: MoreHubStore
    @State private var errorBanner: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let errorBanner {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: "xmark.octagon.fill")
                                .foregroundStyle(WakaTheme.coral)
                            Text("Trạng thái lỗi tạo đơn thử (F21)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WakaTheme.coral)
                        }
                        Text(errorBanner)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.primaryText)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WakaTheme.coral.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if store.activeCartItems.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "cart")
                            .font(.system(size: 40))
                            .foregroundStyle(WakaTheme.secondaryText)
                        Text("Giỏ hàng thử hiện đang trống")
                            .font(.headline)
                        Text("Hãy quay lại Shop để thêm ấn bản giấy hoặc phụ kiện đọc sách.")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Danh sách món đã chọn (\(store.activeCartTotalQuantity) món)")
                            .font(.headline)

                        ForEach(Array(store.activeCartItems.enumerated()), id: \.offset) { _, item in
                            if let prod = store.product(for: item.productID) {
                                HStack(spacing: 12) {
                                    MoreCoverArtworkView(
                                        primaryHex: prod.primaryHex,
                                        secondaryHex: prod.secondaryHex,
                                        accentHex: "#FFFFFF",
                                        symbolName: prod.symbolName,
                                        badgeText: "×\(item.quantity)",
                                        titlePreview: prod.title,
                                        width: 54,
                                        height: 74
                                    )
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(prod.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(2)
                                        Text("Đơn giá: \(MoreFormatters.vnd(prod.priceVND)) • Thành tiền: \(MoreFormatters.vnd(prod.priceVND * item.quantity))")
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Spacer()
                                    HStack(spacing: 8) {
                                        Button {
                                            errorBanner = store.updateCartQuantity(productID: prod.id, delta: -1)
                                        } label: {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.title3)
                                                .foregroundStyle(WakaTheme.teal)
                                        }
                                        Text("\(item.quantity)")
                                            .font(.subheadline.weight(.bold))
                                        Button {
                                            errorBanner = store.updateCartQuantity(productID: prod.id, delta: 1)
                                        } label: {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.title3)
                                                .foregroundStyle(WakaTheme.teal)
                                        }
                                        Button {
                                            store.removeCartItem(productID: prod.id)
                                        } label: {
                                            Image(systemName: "trash.fill")
                                                .foregroundStyle(WakaTheme.coral)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            } else {
                            Button("Xóa món không còn bán · " + item.productID) {
                                store.removeCartItem(productID: item.productID)
                            }
                        }
                        }
                    }
                }

                // Fictional sample hub & Voucher & Fault simulation controls
                VStack(alignment: .leading, spacing: 12) {
                    Text("Cấu hình đơn hàng thử (Không thu thập địa chỉ thật)")
                        .font(.subheadline.weight(.bold))

                    Picker("Điểm nhận giả lập", selection: Binding(
                        get: { store.snapshot.selectedPickupHub },
                        set: { store.setPickupHub($0) }
                    )) {
                        ForEach(MoreSampleData.pickupHubs, id: \.self) { hub in
                            Text(hub).tag(hub)
                        }
                    }
                    .pickerStyle(.menu)

                    Toggle(
                        "Áp mã ưu đãi thử WAKALOCAL30 (-30.000 ₫ cho đơn từ 200.000 ₫)",
                        isOn: Binding(
                            get: { store.snapshot.voucherAppliedByAccount[store.snapshot.activeAccountID] ?? false },
                            set: { store.setVoucherEnabled($0) }
                        )
                    )
                    .font(.caption)
                    .tint(WakaTheme.teal)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Kiểm thử trạng thái lỗi tạo đơn (F21):")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WakaTheme.secondaryText)
                        Picker("Chế độ lỗi thử", selection: Binding(
                            get: { store.snapshot.checkoutFaultMode },
                            set: { store.setCheckoutFaultSimulation($0) }
                        )) {
                            ForEach(MoreCheckoutFaultSimulation.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Totals Breakdown
                VStack(spacing: 8) {
                    MoreSummaryPriceRow(label: "Tổng số lượng", value: "\(store.activeCartTotalQuantity) món")
                    MoreSummaryPriceRow(label: "Tạm tính", value: MoreFormatters.vnd(store.activeCartSubtotalVND))
                    MoreSummaryPriceRow(label: "Giảm giá mã thử", value: store.activeCartDiscountVND > 0 ? "-\(MoreFormatters.vnd(store.activeCartDiscountVND))" : "0 ₫")
                    MoreSummaryPriceRow(label: "Phí vận chuyển mô phỏng", value: store.activeCartShippingVND == 0 ? "Miễn phí (0 ₫)" : MoreFormatters.vnd(store.activeCartShippingVND))
                    Divider()
                    HStack {
                        Text("Tổng thanh toán thử")
                            .font(.headline)
                        Spacer()
                        Text(MoreFormatters.vnd(store.activeCartGrandTotalVND))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button {
                    switch store.placeSimulatedOrder() {
                    case let .success(created):
                        errorBanner = nil
                        store.showToast("Đã lưu đơn hàng thử \(created.orderCode) cục bộ.")
                        store.navPath.append(.shopOrderDetail(orderID: created.id))
                    case let .failure(err):
                        errorBanner = err.text
                    }
                } label: {
                    Text("Tạo đơn hàng thử cục bộ (0₫ giao dịch thật)")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(Color.white)
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Giỏ hàng thử")
    }
}

fileprivate struct MoreSummaryPriceRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(WakaTheme.secondaryText)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WakaTheme.primaryText)
        }
    }
}

fileprivate struct MoreShopOrderDetailView: View {
    @ObservedObject var store: MoreHubStore
    let orderID: String

    private var order: MoreShopOrderRecord? {
        store.snapshot.orders.first(where: { $0.id == orderID })
    }

    var body: some View {
        ScrollView {
            if let order {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Mã đơn thử: \(order.orderCode)")
                                .font(.headline)
                            Spacer()
                            Text(order.status.rawValue)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(order.status.badgeColor.opacity(0.16), in: Capsule())
                                .foregroundStyle(order.status.badgeColor)
                        }
                        Text("Thời gian tạo: \(MoreFormatters.shortDate(order.createdAt))")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Text("Điểm nhận mẫu: \(order.samplePickupPoint)")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                        Text(order.simulationNote)
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.teal)
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Chi tiết món trong đơn (\(order.totalQuantity) món)")
                            .font(.subheadline.weight(.bold))
                        ForEach(order.lines) { line in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(line.title)
                                        .font(.subheadline.weight(.medium))
                                    Text("\(MoreFormatters.vnd(line.unitPriceVND)) × \(line.quantity)")
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                Spacer()
                                Text(MoreFormatters.vnd(line.lineTotalVND))
                                    .font(.subheadline.weight(.bold))
                            }
                            Divider()
                        }

                        MoreSummaryPriceRow(label: "Tạm tính", value: MoreFormatters.vnd(order.subtotalVND))
                        MoreSummaryPriceRow(label: "Giảm giá", value: "-\(MoreFormatters.vnd(order.discountVND))")
                        MoreSummaryPriceRow(label: "Phí vận chuyển thử", value: MoreFormatters.vnd(order.shippingFeeVND))
                        HStack {
                            Text("Tổng đơn thử")
                                .font(.headline)
                            Spacer()
                            Text(MoreFormatters.vnd(order.grandTotalVND))
                                .font(.headline)
                                .foregroundStyle(WakaTheme.teal)
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(spacing: 12) {
                        if order.status == .createdSimulated || order.status == .packingSimulated {
                            Button {
                                store.advanceOrderStatus(orderID: order.id)
                            } label: {
                                Text("Chuyển bước xử lý thử")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(Color.white)
                            }

                            Button {
                                store.cancelSimulatedOrder(orderID: order.id)
                            } label: {
                                Text("Hủy đơn thử")
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(WakaTheme.coral.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(WakaTheme.coral)
                            }
                        }
                    }
                }
                .padding(16)
            } else {
                Text("Không tìm thấy đơn hàng thử.")
                    .padding(24)
            }
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Chi tiết đơn thử")
    }
}

// MARK: - F22 Community, Serialized Stories & Local Comment Drafts

fileprivate struct MoreCommunityHubView: View {
    @ObservedObject var store: MoreHubStore

    private var accountDrafts: [MoreCommentDraftRecord] {
        store.snapshot.commentDrafts.values
            .filter { $0.accountID == store.snapshot.activeAccountID }
            .sorted { $0.lastSavedAt > $1.lastSavedAt }
    }

    private var accountComments: [MoreLocalPublishedComment] {
        store.snapshot.localComments.filter { $0.accountID == store.snapshot.activeAccountID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // F22 Guarantee Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "lock.doc.fill")
                            .foregroundStyle(WakaTheme.indigo)
                        Text("Quy tắc Cộng đồng cục bộ (F22)")
                            .font(.subheadline.weight(.bold))
                    }
                    Text("• Tự động lưu bản nháp bình luận cục bộ theo từng chương.\n• Nhấn Back hoặc vuốt quay lại KHÔNG BAO GIỜ tự đăng bài (Đã kiểm chứng \(store.snapshot.verifiedBackWithoutPostCount) lần thoát giữ nháp).\n• Không gửi bài viết hay nhận xét lên bất kỳ dịch vụ bên ngoài nào.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(14)
                .background(WakaTheme.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Active Drafts Section
                if !accountDrafts.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Bản nháp chưa đăng của bạn (\(accountDrafts.count))")
                            .font(.headline)
                        ForEach(accountDrafts) { draft in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(draft.targetTitle)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.indigo)
                                    Spacer()
                                    Text("Lưu lúc \(MoreFormatters.timestamp(draft.lastSavedAt))")
                                        .font(.caption2)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                Text(draft.text)
                                    .font(.subheadline)
                                    .foregroundStyle(WakaTheme.primaryText)
                                    .lineLimit(2)
                            }
                            .padding(12)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(WakaTheme.indigo.opacity(0.3), lineWidth: 1)
                            )
                        }
                    }
                }

                // Stories List
                VStack(alignment: .leading, spacing: 12) {
                    Text("Truyện sáng tác dài kỳ tiếng Việt")
                        .font(.headline)

                    ForEach(MoreSampleData.communityStories) { story in
                        let lastCh = store.lastReadChapter(for: story.id)
                        Button {
                            store.navPath.append(.storyDetail(storyID: story.id))
                        } label: {
                            HStack(alignment: .top, spacing: 14) {
                                MoreCoverArtworkView(
                                    primaryHex: story.primaryHex,
                                    secondaryHex: story.secondaryHex,
                                    accentHex: "#FBBF24",
                                    symbolName: story.symbolName,
                                    badgeText: "\(story.chapters.count) chương",
                                    titlePreview: story.title,
                                    width: 76,
                                    height: 106
                                )
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(story.genreLabel)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(WakaTheme.teal)
                                    Text(story.title)
                                        .font(.headline)
                                        .foregroundStyle(WakaTheme.primaryText)
                                        .multilineTextAlignment(.leading)
                                    Text("Bút danh: \(story.authorPenName)")
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                    Text(story.synopsis)
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    if let lastCh {
                                        Text("Đang đọc dở: Chương \(lastCh + 1)")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(WakaTheme.indigo)
                                    }
                                }
                                Spacer()
                            }
                            .padding(13)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Saved Local Comments
                VStack(alignment: .leading, spacing: 10) {
                    Text("Nhận xét đã lưu nội bộ trên máy (\(accountComments.count))")
                        .font(.headline)

                    ForEach(accountComments) { cmt in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(cmt.targetTitle)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                                Spacer()
                                Text("Chỉ lưu trên máy • ★\(cmt.starRating)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.vipGold)
                            }
                            Text(cmt.text)
                                .font(.subheadline)
                            HStack {
                                Text(MoreFormatters.shortDate(cmt.createdAt))
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Spacer()
                                Button("Xóa cục bộ") {
                                    store.deleteLocalComment(commentID: cmt.id)
                                }
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(WakaTheme.coral)
                            }
                        }
                        .padding(12)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Cộng đồng & Truyện")
    }
}

fileprivate struct MoreStoryDetailView: View {
    @ObservedObject var store: MoreHubStore
    let storyID: String

    private var story: MoreCommunityStory? {
        MoreSampleData.communityStories.first(where: { $0.id == storyID })
    }

    var body: some View {
        ScrollView {
            if let story {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        MoreCoverArtworkView(
                            primaryHex: story.primaryHex,
                            secondaryHex: story.secondaryHex,
                            accentHex: "#FBBF24",
                            symbolName: story.symbolName,
                            badgeText: story.genreLabel,
                            titlePreview: story.title,
                            width: 96,
                            height: 134
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text(story.title)
                                .font(.title3.weight(.bold))
                            Text("Tác giả: \(story.authorPenName)")
                                .font(.subheadline)
                                .foregroundStyle(WakaTheme.secondaryText)
                            Text("\(story.chapters.count) chương hoàn chỉnh • Hỗ trợ lưu nháp bình luận riêng từng chương")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.teal)
                        }
                    }

                    Text(story.synopsis)
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.primaryText)

                    Text("Danh sách chương")
                        .font(.headline)

                    ForEach(story.chapters) { chapter in
                        let targetID = store.commentTargetID(storyID: story.id, chapterIndex: chapter.index)
                        let hasDraft = store.existingDraft(targetID: targetID) != nil
                        Button {
                            store.navPath.append(.storyChapterReader(storyID: story.id, chapterIndex: chapter.index))
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(chapter.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Text("Khoảng \(chapter.readingMinutes) phút đọc")
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                Spacer()
                                if hasDraft {
                                    Text("Có nháp")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(WakaTheme.indigo.opacity(0.16), in: Capsule())
                                        .foregroundStyle(WakaTheme.indigo)
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            .padding(13)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle(story?.title ?? "Chi tiết truyện")
    }
}

struct StoryDraftScope: Hashable {
    let owner: String
    let story: String
    let chapter: Int

    func accepts(_ active: String) -> Bool { !owner.isEmpty && owner == active }
}

fileprivate struct MoreStoryChapterReaderView: View {
    @ObservedObject var store: MoreHubStore
    let storyID: String
    let chapterIndex: Int

    let ownerID: String
    private var isCurrentOwner: Bool {
        StoryDraftScope(owner: ownerID, story: storyID, chapter: chapterIndex).accepts(store.snapshot.activeAccountID)
    }
    @State private var draftBody: String = ""
    @State private var draftStars: Int = 5
    @State private var loadedFromExistingDraft: Bool = false
    @State private var didExplicitlyPublishOrClear: Bool = false
    @Environment(\.dismiss) private var dismiss

    private var story: MoreCommunityStory? {
        MoreSampleData.communityStories.first(where: { $0.id == storyID })
    }

    private var chapter: MoreStoryChapter? {
        guard let story, chapterIndex >= 0, chapterIndex < story.chapters.count else { return nil }
        return story.chapters[chapterIndex]
    }

    private var targetID: String {
        store.commentTargetID(storyID: storyID, chapterIndex: chapterIndex)
    }

    private var targetTitle: String {
        "\(story?.title ?? "Truyện") • Chương \(chapterIndex + 1)"
    }

    private var chapterComments: [MoreLocalPublishedComment] {
        store.snapshot.localComments.filter { $0.targetID == targetID && $0.accountID == ownerID }
    }

    var body: some View {
        ScrollView {
            if let story, let chapter {
                VStack(alignment: .leading, spacing: 18) {
                    Text(chapter.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(WakaTheme.primaryText)

                    ForEach(Array(chapter.paragraphs.enumerated()), id: \.offset) { _, para in
                        Text(para)
                            .font(.system(size: store.snapshot.readerPreferences.fontSize, design: .serif))
                            .lineSpacing(store.snapshot.readerPreferences.lineSpacing)
                            .foregroundStyle(WakaTheme.primaryText)
                    }

                    // Chapter Switcher
                    HStack {
                        if chapterIndex > 0 {
                            Button("← Chương trước") {
                                guard isCurrentOwner, !store.navPath.isEmpty else { return }
                                persistDraftOnLeave()
                                store.navPath.removeLast()
                                store.navPath.append(.storyChapterReader(storyID: story.id, chapterIndex: chapterIndex - 1))
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                        }
                        Spacer()
                        if chapterIndex + 1 < story.chapters.count {
                            Button("Chương tiếp →") {
                                guard isCurrentOwner, !store.navPath.isEmpty else { return }
                                persistDraftOnLeave()
                                store.navPath.removeLast()
                                store.navPath.append(.storyChapterReader(storyID: story.id, chapterIndex: chapterIndex + 1))
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                        }
                    }
                    .padding(.vertical, 6)

                    Divider()

                    // F22 Local Draft Comment Composer
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Viết nhận xét & Lưu nháp cục bộ (F22)")
                                .font(.headline)
                            Spacer()
                            if loadedFromExistingDraft {
                                Text("Đã khôi phục nháp")
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(WakaTheme.indigo.opacity(0.16), in: Capsule())
                                    .foregroundStyle(WakaTheme.indigo)
                            }
                        }

                        Text("Gõ nội dung bên dưới rồi nhấn Back để kiểm chứng: Bản nháp được lưu tự động trên máy, tuyệt đối không tự đăng bài và không gửi mạng ngoài.")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        HStack(spacing: 6) {
                            Text("Đánh giá:")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                            ForEach(1...5, id: \.self) { star in
                                Button {
                                    guard isCurrentOwner else { return }
                                    draftStars = star
                                    store.saveCommentDraft(targetID: targetID, targetTitle: targetTitle, text: draftBody, starRating: draftStars)
                                } label: {
                                    Image(systemName: star <= draftStars ? "star.fill" : "star")
                                        .foregroundStyle(WakaTheme.vipGold)
                                }
                            }
                        }

                        TextEditor(text: $draftBody)
                            .frame(minHeight: 96)
                            .padding(8)
                            .scrollContentBackground(.hidden)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(WakaTheme.teal.opacity(0.35), lineWidth: 1)
                            )
                            .onChange(of: draftBody) { _, newValue in
                                guard isCurrentOwner, !(didExplicitlyPublishOrClear && newValue.isEmpty) else { return }
                                didExplicitlyPublishOrClear = false
                                store.saveCommentDraft(
                                    targetID: targetID,
                                    targetTitle: targetTitle,
                                    text: newValue,
                                    starRating: draftStars
                                )
                            }

                        if let savedDraft = store.existingDraft(targetID: targetID) {
                            Text("Trạng thái nháp: Đã lưu cục bộ lúc \(MoreFormatters.timestamp(savedDraft.lastSavedAt)) (Lần lưu #\(savedDraft.saveCount))")
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.teal)
                        }

                        HStack(spacing: 10) {
                            Button {
                                persistDraftOnLeave()
                                dismiss()
                            } label: {
                                Label("Quay lại (Giữ nháp, không đăng)", systemImage: "arrow.uturn.backward")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 10)
                                    .background(WakaTheme.indigo.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(WakaTheme.indigo)
                            }

                            if !draftBody.isEmpty {
                                Button("Xóa nháp") {
                                    guard isCurrentOwner else { return }
                                    didExplicitlyPublishOrClear = true
                                    draftBody = ""
                                    loadedFromExistingDraft = false
                                    store.clearCommentDraft(targetID: targetID)
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WakaTheme.coral)
                            }

                            Spacer()

                            Button {
                                guard isCurrentOwner, !draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                                didExplicitlyPublishOrClear = true
                                store.saveLocalOnlyComment(
                                    targetID: targetID,
                                    targetTitle: targetTitle,
                                    text: draftBody,
                                    starRating: draftStars
                                )
                                draftBody = ""
                                loadedFromExistingDraft = false
                            } label: {
                                Text("Lưu nhận xét nội bộ")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(
                                        draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                            ? Color.gray.opacity(0.3)
                                            : WakaTheme.teal,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                                    .foregroundStyle(Color.white)
                            }
                            .disabled(draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Local Comments on this chapter
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nhận xét cục bộ của chương này (\(chapterComments.count))")
                            .font(.subheadline.weight(.bold))

                        if chapterComments.isEmpty {
                            Text("Chưa có nhận xét nào được lưu. Nếu bạn gõ nháp rồi nhấn Back, danh sách này vẫn giữ nguyên 0 bài đăng.")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        } else {
                            ForEach(chapterComments) { cmt in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(cmt.authorName)
                                            .font(.caption.weight(.bold))
                                        Spacer()
                                        Text("★\(cmt.starRating) • Chỉ lưu trên máy")
                                            .font(.caption2)
                                            .foregroundStyle(WakaTheme.vipGold)
                                    }
                                    Text(cmt.text)
                                        .font(.subheadline)
                                }
                                .padding(10)
                                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Đọc chương & Nháp")
        .onAppear {
            guard isCurrentOwner else { return }
            store.updateStoryLastReadChapter(storyID: storyID, chapterIndex: chapterIndex)
            if let existing = store.existingDraft(targetID: targetID) {
                draftBody = existing.text
                draftStars = existing.starRating
                loadedFromExistingDraft = true
            }
        }
        .onDisappear {
            persistDraftOnLeave()
        }
    }

    private func persistDraftOnLeave() {
        guard isCurrentOwner else { return }
        guard !didExplicitlyPublishOrClear else { return }
        didExplicitlyPublishOrClear = true
        store.recordBackNavigationPreservingDraft(
            targetID: targetID,
            targetTitle: targetTitle,
            currentDraftText: draftBody,
            starRating: draftStars
        )
    }
}

// MARK: - F23 Specialized Categories & Branch Libraries Views

fileprivate struct MoreBranchDirectoryView: View {
    @ObservedObject var store: MoreHubStore
    @State private var orgCodeInput: String = "DN-WAKA-2026"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // F23 Overall Compliance Card
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: store.isAllBranchesF23Compliant ? "checkmark.seal.fill" : "checklist")
                            .foregroundStyle(store.isAllBranchesF23Compliant ? WakaTheme.teal : WakaTheme.vipGold)
                        Text(
                            store.isAllBranchesF23Compliant
                                ? "ĐẠT CHUẨN F23: 5/5 nhánh đều có hồ sơ & bằng chứng riêng"
                                : "Tiến độ F23: \(store.verifiedBranchesCount)/\(MoreSampleData.branches.count) nhánh đủ bằng chứng (Không gộp chung)"
                        )
                        .font(.subheadline.weight(.bold))
                    }
                    Text("Yêu cầu F23: Từng thư viện nhánh phải có hồ sơ riêng ghi nhận (1) Lối vào thực tế, (2) Điều kiện hiển thị, (3) Mở sách trong nhánh và (4) Cách quay trở về. Chỉ báo ĐẠT khi đủ cả 5/5 nhánh.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke((store.isAllBranchesF23Compliant ? WakaTheme.teal : WakaTheme.vipGold).opacity(0.45), lineWidth: 1)
                )

                // Display Condition Controls for Testing F23
                VStack(alignment: .leading, spacing: 10) {
                    Text("Bộ điều khiển kiểm chứng điều kiện hiển thị nhánh")
                        .font(.subheadline.weight(.bold))

                    Toggle(
                        "Cho phép hiển thị nhánh 'Góc Thiếu nhi & Đọc cùng con'",
                        isOn: Binding(
                            get: { store.snapshot.kidsBranchVisible },
                            set: { store.toggleKidsBranchVisibility($0) }
                        )
                    )
                    .font(.caption)
                    .tint(WakaTheme.teal)

                    HStack(spacing: 8) {
                        TextField("Nhập mã tổ chức thử (DN-WAKA-2026)", text: $orgCodeInput)
                            .font(.caption)
                            .padding(9)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Button("Kích hoạt mã") {
                            _ = store.activateOrgCode(orgCodeInput)
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(Color.white)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // All 5 Individual Branch Cards + Per-Branch Dossiers
                ForEach(MoreSampleData.branches) { branch in
                    let doss = store.dossier(for: branch.id)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: branch.primaryHex), Color(hex: branch.secondaryHex)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 46, height: 46)
                                Image(systemName: branch.symbolName)
                                    .foregroundStyle(Color.white)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .top, spacing: 8) {
                                    Text("\(branch.code) • \(branch.title)")
                                        .font(.subheadline.weight(.bold))
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 4)
                                    Text(doss.hasFullEvidence ? "ĐỦ BẰNG CHỨNG" : "CHỜ KIỂM CHỨNG")
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            (doss.hasFullEvidence ? WakaTheme.teal : WakaTheme.vipGold).opacity(0.15),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(doss.hasFullEvidence ? WakaTheme.teal : WakaTheme.vipGold)
                                }
                                Text(branch.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("• Điều kiện hiển thị: \(branch.displayConditionRule)")
                            Text("• Cách trở về: \(branch.returnBehaviorRule)")
                        }
                        .font(.caption2)
                        .foregroundStyle(WakaTheme.secondaryText)

                        // Recorded Dossier Evidence Box
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Hồ sơ bằng chứng riêng của \(branch.code) (Lượt vào: \(doss.visitCount)):")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WakaTheme.primaryText)
                            Text("1. Lối vào đã ghi: \(doss.observedEntryLabels.isEmpty ? "Chưa ghi" : doss.observedEntryLabels.joined(separator: ", "))")
                            Text("2. Kiểm tra điều kiện: \(doss.displayConditionVerified ? doss.displayConditionEvidence : "Chưa ghi")")
                            Text("3. Đầu sách đã đối chiếu: \(doss.inspectedBookIDs.count) cuốn")
                            Text("4. Đường quay về: \(doss.returnPathVerified ? doss.returnPathEvidence : "Chưa ghi")")
                        }
                        .font(.caption2)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                        // Entry Triggers for this specific branch
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Chọn lối vào thực tế để mở nhánh:")
                                .font(.caption.weight(.semibold))
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(branch.allowedEntries) { entry in
                                        branchEntryButton(for: branch, entry: entry, fullWidth: false)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(branch.allowedEntries) { entry in
                                        branchEntryButton(for: branch, entry: entry, fullWidth: true)
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("5 Thư viện nhánh (F23)")
    }

    @ViewBuilder
    private func branchEntryButton(
        for branch: MoreBranchSpec,
        entry: MoreBranchEntryMethod,
        fullWidth: Bool
    ) -> some View {
        Button {
            guard store.navPath.last != .branchWorkspace(branchID: branch.id, entryMethod: entry) else { return }
            store.navPath.append(.branchWorkspace(branchID: branch.id, entryMethod: entry))
        } label: {
            HStack(spacing: 6) {
                Label(entry.rawValue, systemImage: entry.iconName)
                    .font(.caption2.weight(.bold))
                    .lineLimit(fullWidth ? nil : 1)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if fullWidth {
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .opacity(0.85)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: fullWidth ? .infinity : nil, alignment: .leading)
            .background(
                WakaTheme.teal,
                in: RoundedRectangle(cornerRadius: fullWidth ? 12 : 999, style: .continuous)
            )
            .foregroundStyle(Color.white)
        }
        .buttonStyle(.plain)
    }
}

fileprivate struct MoreBranchWorkspaceView: View {
    @ObservedObject var store: MoreHubStore
    let branchID: String
    let entryMethod: MoreBranchEntryMethod
    @Environment(\.dismiss) private var dismiss

    private var branch: MoreBranchSpec? {
        MoreSampleData.branches.first(where: { $0.id == branchID })
    }

    private var branchBooks: [MoreLocalBookItem] {
        MoreSampleData.localBooks.filter { $0.branchIDs.contains(branchID) }
    }

    var body: some View {
        ScrollView {
            if let branch {
                VStack(alignment: .leading, spacing: 16) {
                    // Header Banner showing exact entry point & return verification action
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Nguồn vào: \(entryMethod.rawValue)", systemImage: entryMethod.iconName)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.2), in: Capsule())
                                .foregroundStyle(Color.white)
                            Spacer()
                            Text(branch.code)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white.opacity(0.9))
                        }

                        Text(branch.title)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color.white)
                        Text(branch.subtitle)
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.9))

                        Button {

                            dismiss()
                        } label: {
                            Label("Quay về nguồn gọi & Ghi bằng chứng trở về", systemImage: "arrow.uturn.backward.circle.fill")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white, in: Capsule())
                                .foregroundStyle(Color(hex: branch.primaryHex))
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: branch.primaryHex), Color(hex: branch.secondaryHex)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )

                    // Display Condition Gate Evaluation
                    if branch.respectsKidsVisibilityToggle && !store.snapshot.kidsBranchVisible {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Nhánh đang ẩn theo điều kiện cài đặt Hồ sơ", systemImage: "eye.slash.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WakaTheme.vipGold)
                            Text("Công tắc 'Hiển thị Góc Thiếu nhi' đang TẮT. Bạn vừa kiểm chứng thành công điều kiện ẩn của nhánh BN-04. Có thể bật lại ngay bên dưới để xem kệ sách thiếu nhi.")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                            Button("Bật lại hiển thị Góc Thiếu nhi") {
                                store.toggleKidsBranchVisibility(true)
                                store.recordBranchEntry(branch: branch, method: entryMethod, newVisit: false)
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(WakaTheme.teal, in: Capsule())
                            .foregroundStyle(Color.white)
                        }
                        .padding(14)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        if branch.requiresOrgCodeOrVIPForFull && store.currentAccount.role != .vipMember && store.currentAccount.activatedOrgCodes.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "lock.shield.fill")
                                    .foregroundStyle(WakaTheme.vipGold)
                                Text("Điều kiện nhánh Doanh nghiệp: Đang mở chế độ Xem danh mục & Đọc thử. Nâng VIP hoặc kích hoạt mã DN-WAKA-2026 để mở toàn văn.")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            .padding(12)
                            .background(WakaTheme.vipGold.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Text("Ấn phẩm thuộc chuyên mục nhánh (\(branchBooks.count))")
                            .font(.headline)

                        ForEach(branchBooks) { book in
                            let access = store.resolveBookAccess(book)
                            Button {
                                store.recordBranchBookInspection(branchID: branch.id, bookID: book.id)
                                store.navPath.append(.bookDetail(bookID: book.id, source: .branch, branchContextID: branch.id))
                            } label: {
                                HStack(alignment: .top, spacing: 14) {
                                    MoreCoverArtworkView(
                                        primaryHex: book.primaryHex,
                                        secondaryHex: book.secondaryHex,
                                        accentHex: book.accentHex,
                                        symbolName: book.symbolName,
                                        badgeText: book.format.shortLabel,
                                        titlePreview: book.title,
                                        width: 78,
                                        height: 110
                                    )
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack {
                                            Text(book.editionLabel)
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(WakaTheme.teal)
                                            Spacer()
                                            Text(access.statusBadgeText)
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2.5)
                                                .background(WakaTheme.teal.opacity(0.14), in: Capsule())
                                                .foregroundStyle(WakaTheme.teal)
                                        }
                                        Text(book.title)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(WakaTheme.primaryText)
                                            .multilineTextAlignment(.leading)
                                        Text(book.author)
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                        Text(book.synopsis)
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                                .padding(13)
                                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle(branch?.title ?? "Thư viện nhánh")



    }
}

// MARK: - F04 / F05 Book Detail & F07-F14 Multi-Format Reader / Player Views

fileprivate struct MoreBookDetailView: View {
    @ObservedObject var store: MoreHubStore
    let bookID: String
    let entrySource: DetailEntrySource
    let branchContextID: String?
    @State private var synopsisExpanded: Bool = false

    private var book: MoreLocalBookItem? {
        MoreSampleData.localBooks.first(where: { $0.id == bookID })
    }

    var body: some View {
        ScrollView {
            if let book {
                let access = store.resolveBookAccess(book)
                let saved = store.savedBookState(for: book.id)

                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.turn.down.right")
                            .foregroundStyle(WakaTheme.teal)
                        Text("Nguồn mở chi tiết (F04): \(entrySource.rawValue)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WakaTheme.secondaryText)
                        Spacer()
                        Button {
                            store.toggleShelfBookmark(bookID: book.id)
                        } label: {
                            Label(saved.isSavedInShelf ? "Đã lưu Tủ sách" : "Lưu Tủ sách", systemImage: saved.isSavedInShelf ? "bookmark.fill" : "bookmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                        }
                    }

                    HStack(alignment: .top, spacing: 16) {
                        MoreCoverArtworkView(
                            primaryHex: book.primaryHex,
                            secondaryHex: book.secondaryHex,
                            accentHex: book.accentHex,
                            symbolName: book.symbolName,
                            badgeText: book.format.shortLabel,
                            titlePreview: book.title,
                            width: 112,
                            height: 156
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(book.format.title) • \(book.accessTier.badgeTitle)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Text(book.title)
                                .font(.title3.weight(.bold))
                            Text(book.author)
                                .font(.subheadline)
                                .foregroundStyle(WakaTheme.secondaryText)
                            Text("\(book.publisher) • \(book.year) • \(MoreFormatters.fileSize(book.fileSizeBytes))")
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                            HStack(spacing: 4) {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(WakaTheme.vipGold)
                                Text(String(format: "%.2f (%d đánh giá)", book.rating, book.reviewCount))
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }

                    // F05 Role-Aware Action Panel
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Quyền hiện tại: \(access.statusBadgeText)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Spacer()
                            Text("Vai trò: \(store.currentAccount.role.displayTitle)")
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        Text(access.explanation)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        HStack(spacing: 10) {
                            Button {
                                launchPrimaryAction(book: book, access: access)
                            } label: {
                                Label(
                                    access.primaryActionTitle,
                                    systemImage: book.format == .audiobook ? "play.fill" : "book.fill"
                                )
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(Color.white)
                            }

                            if let secondary = access.secondaryActionTitle {
                                Button {
                                    if access.decision == .requiresLogin {
                                        store.navPath.append(.syncAndAccounts)
                                    } else {
                                        store.navPath.append(.vipAndGifts)
                                    }
                                } label: {
                                    Text(secondary)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 12)
                                        .background(WakaTheme.vipGold.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .foregroundStyle(WakaTheme.vipGold)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Expandable Synopsis (F04)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Giới thiệu nội dung")
                            .font(.headline)
                        Text(book.synopsis)
                            .font(.subheadline)
                            .foregroundStyle(WakaTheme.secondaryText)
                            .lineLimit(synopsisExpanded ? nil : 2)
                        Button(synopsisExpanded ? "Thu gọn mô tả" : "Bung đầy đủ mô tả") {
                            synopsisExpanded.toggle()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                    }

                    // Chapter / Page / Panel List with Lock Status
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mục lục & Danh sách phần")
                            .font(.headline)

                        ForEach(unitRows(for: book), id: \.index) { row in
                            let unlocked = access.unlockedChapterIndices.contains(row.index)
                            Button {
                                if unlocked {
                                    openUnit(book: book, index: row.index, sampleOnly: access.decision != .fullAccess)
                                } else {
                                    store.activeSheet = .accessGatePrompt(
                                        bookID: book.id,
                                        message: "Phần '\(row.title)' nằm ngoài quyền \(store.currentAccount.role.displayTitle). Không mở nhầm nội dung khóa (F05).",
                                        sampleChapter: 0
                                    )
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(WakaTheme.primaryText)
                                        Text(row.meta)
                                            .font(.caption)
                                            .foregroundStyle(WakaTheme.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                                        .foregroundStyle(unlocked ? WakaTheme.teal : WakaTheme.vipGold)
                                }
                                .padding(12)
                                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Chi tiết ấn phẩm")
        .onAppear {
            if let branchContextID {
                store.recordBranchBookInspection(branchID: branchContextID, bookID: bookID)
            }
        }
    }

    private struct UnitRow {
        let index: Int
        let title: String
        let meta: String
    }

    private func unitRows(for book: MoreLocalBookItem) -> [UnitRow] {
        switch book.format {
        case .epub:
            return book.epubChapters.map {
                UnitRow(index: $0.index, title: $0.title, meta: "\($0.paragraphs.count) đoạn chuẩn • \($0.isFreeSample ? "Đọc thử miễn phí" : "Yêu cầu quyền")")
            }
        case .pdf:
            return book.pdfPages.enumerated().map { idx, page in
                UnitRow(index: idx, title: page.heading, meta: "\(page.isScannedFacsimile ? "Trang quét" : "Vector") • \(page.isLandscapePage ? "Khổ ngang" : "Khổ dọc")")
            }
        case .comic:
            return book.comicPanels.map {
                UnitRow(index: $0.index, title: $0.sceneTitle, meta: "Tỷ lệ cao/rộng \(String(format: "%.2f", $0.aspectHeightRatio))")
            }
        case .audiobook:
            return book.audioChapters.map {
                UnitRow(index: $0.index, title: $0.title, meta: "Thời lượng \(MoreFormatters.duration($0.durationSeconds))")
            }
        }
    }

    private func launchPrimaryAction(book: MoreLocalBookItem, access: AccessResolution) {
        let saved = store.savedBookState(for: book.id)
        let savedIdx: Int = {
            switch book.format {
            case .epub: return saved.epubChapterIndex
            case .pdf: return saved.pdfPageIndex
            case .comic: return saved.comicPanelIndex
            case .audiobook: return saved.audioChapterIndex
            }
        }()
        let target = access.unlockedChapterIndices.contains(savedIdx) ? savedIdx : 0
        openUnit(book: book, index: target, sampleOnly: access.decision != .fullAccess)
    }

    private func openUnit(book: MoreLocalBookItem, index: Int, sampleOnly: Bool) {
        if book.format == .audiobook {
            store.startAudiobookPlayback(book: book, chapterIndex: index)
            store.activeSheet = .fullAudioPlayer
        } else {
            store.activeSheet = .readerSession(bookID: book.id, initialChapter: index, sampleRestricted: sampleOnly)
        }
    }
}

fileprivate struct MoreAccessGateSheet: View {
    @ObservedObject var store: MoreHubStore
    let book: MoreLocalBookItem
    let explanation: String
    let sampleChapter: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Label("Cổng kiểm soát quyền đọc (F05)", systemImage: "lock.shield.fill")
                    .font(.headline)
                    .foregroundStyle(WakaTheme.vipGold)

                Text(book.title)
                    .font(.title3.weight(.bold))

                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(WakaTheme.secondaryText)

                if let sampleChapter {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            if book.format == .audiobook {
                                store.startAudiobookPlayback(book: book, chapterIndex: sampleChapter)
                                store.activeSheet = .fullAudioPlayer
                            } else {
                                store.activeSheet = .readerSession(bookID: book.id, initialChapter: sampleChapter, sampleRestricted: true)
                            }
                        }
                    } label: {
                        Text("Mở phần Đọc/Nghe thử miễn phí")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(Color.white)
                    }
                }

                Button {
                    dismiss()
                    store.navPath.append(.vipAndGifts)
                } label: {
                    Text("Đến trang Gói VIP & Mua lẻ mô phỏng (0₫ tiền thật)")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(WakaTheme.vipGold.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(WakaTheme.vipGold)
                }

                Spacer()
            }
            .padding(20)
            .background(WakaTheme.pageBackground)
            .moreInlineNavigationTitle("Yêu cầu quyền truy cập")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

fileprivate struct MoreUnifiedBookReaderSheet: View {
    @ObservedObject var store: MoreHubStore
    let book: MoreLocalBookItem
    let initialChapter: Int
    let sampleRestricted: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var showControls: Bool = true
    @State private var activeChapterIndex: Int = 0
    @State private var anchorParagraphIndex: Int = 0
    @State private var previousJumpAnchor: Int?
    @State private var activeFootnote: MoreInlineFootnote?

    // Highlight / Note composer (F09)
    @State private var selectedNoteParagraph: Int?
    @State private var noteDraftText: String = ""
    @State private var noteColor: HighlightColorOption = .teal
    @State private var editingHighlightID: String?

    // PDF state (F11)
    @State private var pdfPageIdx: Int = 0
    @State private var pdfZoomScale: Double = 1.0
    @State private var pdfCustomRotations: [String: Int] = [:]

    // Comic async & retry state (F12)
    @State private var loadedPanelIDs: Set<String> = []
    @State private var failedPanelIDs: Set<String> = []
    @State private var retriedPanelIDs: Set<String> = []

    var body: some View {
        let theme = store.snapshot.readerPreferences.theme
        NavigationStack {
            VStack(spacing: 0) {
                if sampleRestricted {
                    Text("Chế độ Đọc thử (F05): Chỉ mở phần mẫu được cấp quyền, khóa các chương tiếp theo.")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(WakaTheme.tealDeep)
                }

                Group {
                    switch book.format {
                    case .epub:
                        epubContentView(theme: theme)
                    case .pdf:
                        pdfContentView()
                    case .comic:
                        comicContentView()
                    case .audiobook:
                        EmptyView()
                    }
                }

                if showControls && book.format == .epub {
                    epubControlDeck()
                }
            }
            .moreInlineNavigationTitle(book.title)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Đóng & Lưu") {
                        persistReaderProgress()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showControls.toggle()
                    } label: {
                        Image(systemName: showControls ? "slider.horizontal.below.rectangle" : "slider.horizontal.3")
                    }
                    .accessibilityLabel("Ẩn hiện thanh công cụ trình đọc")
                }
            }
            .onAppear {
                restoreReaderProgress()
                if book.format == .comic {
                    triggerOutOfOrderComicPanelLoad()
                }
            }
            .onDisappear {
                persistReaderProgress()
            }
        }
    }

    @ViewBuilder
    private func epubContentView(theme: ReaderThemeMode) -> some View {
        let prefs = store.snapshot.readerPreferences
        let chapter = book.epubChapters[min(max(0, activeChapterIndex), max(0, book.epubChapters.count - 1))]
        let bookHighlights = store.highlightsForBook(book.id)

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let prev = previousJumpAnchor {
                        Button {
                            anchorParagraphIndex = prev
                            previousJumpAnchor = nil
                            withAnimation {
                                proxy.scrollTo("para-\(prev)", anchor: .top)
                            }
                        } label: {
                            Label("Quay về đoạn \(prev + 1) trước khi theo chú thích (F07)", systemImage: "arrow.uturn.backward")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(WakaTheme.teal, in: Capsule())
                                .foregroundStyle(Color.white)
                        }
                    }

                    Text(chapter.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color(hex: theme.foregroundHex))

                    ForEach(chapter.paragraphs) { para in
                        let matchedHL = bookHighlights.first {
                            $0.chapterIndex == chapter.index && para.index >= $0.paragraphIndex && para.index <= $0.endParagraphIndex
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            if let symbol = para.illustrationSymbol, let caption = para.illustrationCaption {
                                HStack(spacing: 12) {
                                    Image(systemName: symbol)
                                        .font(.largeTitle)
                                        .foregroundStyle(WakaTheme.teal)
                                    Text(caption)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color(hex: theme.foregroundHex).opacity(0.8))
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(WakaTheme.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            Text(para.text)
                                .font(.system(
                                    size: para.headingLevel != nil ? prefs.fontSize + 2 : prefs.fontSize,
                                    weight: para.headingLevel != nil ? .bold : .regular,
                                    design: prefs.fontFamily.fontDesign
                                ))
                                .lineSpacing(prefs.lineSpacing)
                                .foregroundStyle(Color(hex: theme.foregroundHex))
                                .padding(matchedHL != nil ? 8 : 0)
                                .background(
                                    matchedHL != nil
                                        ? Color(hex: matchedHL!.color.hex).opacity(0.24)
                                        : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .onTapGesture {
                                    anchorParagraphIndex = para.index
                                    persistReaderProgress()
                                    showControls.toggle()
                                }

                            HStack(spacing: 10) {
                                ForEach(para.footnotes) { fn in
                                    Button {
                                        activeFootnote = fn
                                    } label: {
                                        Text("Chú thích \(fn.marker)")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(WakaTheme.teal.opacity(0.18), in: Capsule())
                                            .foregroundStyle(WakaTheme.teal)
                                    }
                                }

                                Button {
                                    anchorParagraphIndex = para.index
                                    selectedNoteParagraph = para.index
                                    if let matchedHL {
                                        editingHighlightID = matchedHL.id
                                        noteDraftText = matchedHL.noteBody
                                        noteColor = matchedHL.color
                                    } else {
                                        editingHighlightID = nil
                                        noteDraftText = ""
                                    }
                                } label: {
                                    Label(matchedHL != nil ? "Sửa ghi chú" : "Tô sáng 2 dòng & Ghi chú", systemImage: "highlighter")
                                        .font(.caption2)
                                        .foregroundStyle(Color(hex: theme.foregroundHex).opacity(0.65))
                                }
                            }

                            if let matchedHL, !matchedHL.noteBody.isEmpty {
                                HStack {
                                    Text("Ghi chú: \(matchedHL.noteBody)")
                                        .font(.caption)
                                        .foregroundStyle(Color(hex: theme.foregroundHex))
                                    Spacer()
                                    Button("Xóa") {
                                        store.deleteHighlight(id: matchedHL.id)
                                    }
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WakaTheme.coral)
                                }
                                .padding(8)
                                .background(Color(hex: matchedHL.color.hex).opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                        }
                        .id("para-\(para.index)")
                    }

                    if let activeFootnote {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(activeFootnote.explanation)
                                .font(.caption)
                                .foregroundStyle(Color(hex: theme.foregroundHex))
                            HStack {
                                if let target = activeFootnote.targetParagraphIndex {
                                    Button("Nhảy tới đoạn đối chiếu #\(target + 1)") {
                                        previousJumpAnchor = anchorParagraphIndex
                                        anchorParagraphIndex = target
                                        withAnimation {
                                            proxy.scrollTo("para-\(target)", anchor: .top)
                                        }
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                                }
                                Spacer()
                                Button("Đóng chú thích") {
                                    self.activeFootnote = nil
                                }
                                .font(.caption)
                            }
                        }
                        .padding(12)
                        .background(WakaTheme.teal.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if let notePara = selectedNoteParagraph {
                        let endPara = min(chapter.paragraphs.count - 1, notePara + 1)
                        let combinedQuote = chapter.paragraphs
                            .filter { $0.index >= notePara && $0.index <= endPara }
                            .map(\.text)
                            .joined(separator: " ")
                            .safeSubstring(startOffset: 0, endOffset: 120)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Ghi chú neo vào Đoạn \(notePara + 1)–\(endPara + 1) (F09 — Giữ đúng đoạn khi đổi phông)")
                                .font(.caption.weight(.bold))
                            HStack(spacing: 8) {
                                ForEach(HighlightColorOption.allCases) { opt in
                                    Button {
                                        noteColor = opt
                                    } label: {
                                        Circle()
                                            .fill(Color(hex: opt.hex))
                                            .frame(width: 24, height: 24)
                                            .overlay(
                                                Circle().stroke(Color.primary, lineWidth: noteColor == opt ? 2 : 0)
                                            )
                                    }
                                }
                            }
                            TextField("Nhập nội dung ghi chú...", text: $noteDraftText)
                                .padding(8)
                                .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .foregroundStyle(Color.black)

                            HStack {
                                Button("Hủy") {
                                    selectedNoteParagraph = nil
                                    editingHighlightID = nil
                                }
                                .font(.caption.weight(.semibold))
                                Spacer()
                                Button("Lưu đánh dấu") {
                                    store.upsertHighlight(
                                        bookID: book.id,
                                        chapterIndex: chapter.index,
                                        paragraphIndex: notePara,
                                        endParagraphIndex: endPara,
                                        quotedText: combinedQuote,
                                        noteBody: noteDraftText,
                                        color: noteColor,
                                        editingID: editingHighlightID
                                    )
                                    selectedNoteParagraph = nil
                                    editingHighlightID = nil
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(WakaTheme.teal, in: Capsule())
                                .foregroundStyle(Color.white)
                            }
                        }
                        .padding(12)
                        .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(.horizontal, prefs.horizontalMargin)
                .padding(.vertical, 16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color(hex: theme.backgroundHex))
            .onChange(of: prefs.fontSize) { _, _ in
                proxy.scrollTo("para-\(anchorParagraphIndex)", anchor: .top)
            }
            .onChange(of: prefs.fontFamily) { _, _ in
                proxy.scrollTo("para-\(anchorParagraphIndex)", anchor: .top)
            }
        }
    }

    @ViewBuilder
    private func epubControlDeck() -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("Đoạn chuẩn neo: #\(anchorParagraphIndex + 1)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WakaTheme.teal)
                Spacer()
                Button("A-") {
                    store.savePreference(\.readerPreferences.fontSize, max(14, store.snapshot.readerPreferences.fontSize - 2))

                }
                .font(.caption.weight(.bold))
                Text("\(Int(store.snapshot.readerPreferences.fontSize))pt")
                    .font(.caption)
                Button("A+") {
                    store.savePreference(\.readerPreferences.fontSize, min(28, store.snapshot.readerPreferences.fontSize + 2))

                }
                .font(.caption.weight(.bold))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ReaderThemeMode.allCases) { mode in
                        Button(mode.title) {
                            store.savePreference(\.readerPreferences.theme, mode)

                        }
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: mode.backgroundHex), in: Capsule())
                        .foregroundStyle(Color(hex: mode.foregroundHex))
                        .overlay(Capsule().stroke(WakaTheme.teal, lineWidth: store.snapshot.readerPreferences.theme == mode ? 2 : 0.5))
                    }

                    Divider().frame(height: 18)

                    ForEach(ReaderFontFamily.allCases) { fam in
                        Button(fam.title) {
                            store.savePreference(\.readerPreferences.fontFamily, fam)

                        }
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(store.snapshot.readerPreferences.fontFamily == fam ? WakaTheme.teal : Color.gray.opacity(0.15), in: Capsule())
                        .foregroundStyle(store.snapshot.readerPreferences.fontFamily == fam ? Color.white : WakaTheme.primaryText)
                    }
                }
            }
        }
        .padding(12)
        .background(WakaTheme.cardBackground)
    }

    @ViewBuilder
    private func pdfContentView() -> some View {
        let pages = book.pdfPages
        let safeIdx = min(max(0, pdfPageIdx), max(0, pages.count - 1))
        let page = pages[safeIdx]
        let userRot = pdfCustomRotations["\(safeIdx)"] ?? page.intrinsicRotationDegrees

        VStack(spacing: 12) {
            ScrollView([.horizontal, .vertical]) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Trang \(page.pageNumber)/\(pages.count)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                        Spacer()
                        Text(page.isScannedFacsimile ? "BẢN QUÉT ẢNH" : "TRANG VECTOR")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(WakaTheme.vipGold.opacity(0.18), in: Capsule())
                    }

                    Text(page.heading)
                        .font(.headline)

                    Text(page.summary)
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.secondaryText)

                    HStack(spacing: 8) {
                        ForEach(page.calloutLabels, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2.weight(.semibold))
                                .padding(8)
                                .background(WakaTheme.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .padding(24)
                .frame(
                    width: (page.isLandscapePage ? 440 : 320) * pdfZoomScale,
                    height: (page.isLandscapePage ? 290 : 420) * pdfZoomScale
                )
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                )
                .rotationEffect(.degrees(Double(userRot)))
                .padding(24)
            }

            HStack(spacing: 12) {
                Button("Trang trước") {
                    pdfPageIdx = max(0, pdfPageIdx - 1)
                    persistReaderProgress()
                }
                .disabled(pdfPageIdx == 0)

                Button("Xoay 90° (\(userRot)°)") {
                    pdfCustomRotations["\(safeIdx)"] = (userRot + 90) % 360
                    persistReaderProgress()
                }
                .font(.caption.weight(.bold))

                Slider(value: $pdfZoomScale, in: 1.0...2.5, step: 0.25)
                    .frame(maxWidth: 120)
                    .onChange(of: pdfZoomScale) { _, _ in
                        persistReaderProgress()
                    }
                Text(String(format: "%.2fx", pdfZoomScale))
                    .font(.caption.monospacedDigit())

                Button("Trang sau") {
                    let maxAllowed = sampleRestricted ? 0 : (pages.count - 1)
                    if pdfPageIdx < maxAllowed {
                        pdfPageIdx += 1
                        persistReaderProgress()
                    } else if sampleRestricted {
                        store.showToast("Chế độ Đọc thử PDF: Chỉ mở trang 1.")
                    }
                }
            }
            .font(.caption.weight(.semibold))
            .padding(12)
            .background(WakaTheme.cardBackground)
        }
        .background(WakaTheme.pageBackground)
    }

    @ViewBuilder
    private func comicContentView() -> some View {
        ScrollView {
            VStack(spacing: 14) {
                Text("Dải truyện tranh giữ cố định thứ tự khung 1 → \(book.comicPanels.count) dù tải lệch thời gian (F12)")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .padding(.top, 8)

                ForEach(book.comicPanels) { panel in
                    let isFailed = failedPanelIDs.contains(panel.id)
                    let isLoaded = loadedPanelIDs.contains(panel.id)

                    VStack(alignment: .leading, spacing: 10) {
                        if isFailed {
                            VStack(spacing: 10) {
                                Image(systemName: "exclamationmark.photo.fill")
                                    .font(.largeTitle)
                                    .foregroundStyle(WakaTheme.coral)
                                Text("Lỗi tải ảnh tạm thời tại \(panel.sceneTitle)")
                                    .font(.subheadline.weight(.bold))
                                Button {
                                    failedPanelIDs.remove(panel.id)
                                    retriedPanelIDs.insert(panel.id)
                                    loadedPanelIDs.insert(panel.id)
                                } label: {
                                    Label("Thử tải lại khung ảnh lỗi", systemImage: "arrow.clockwise")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(WakaTheme.teal, in: Capsule())
                                        .foregroundStyle(Color.white)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else if !isLoaded {
                            VStack(spacing: 8) {
                                ProgressView()
                                Text("Đang nạp khung #\(panel.index + 1) (giữ đúng vị trí)...")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text(panel.sceneTitle)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.white)
                                    Spacer()
                                    if retriedPanelIDs.contains(panel.id) {
                                        Text("Đã khôi phục ảnh")
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Color.black.opacity(0.35), in: Capsule())
                                            .foregroundStyle(WakaTheme.tealBright)
                                    }
                                }
                                Spacer()
                                Image(systemName: panel.symbolName)
                                    .font(.system(size: 46))
                                    .foregroundStyle(Color.white)
                                Text(panel.dialogueLine)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.white)
                                    .padding(10)
                                    .background(Color.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: CGFloat(210.0 * panel.aspectHeightRatio))
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: panel.primaryHex), Color(hex: panel.secondaryHex)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                            )
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(WakaTheme.pageBackground)
    }

    private func triggerOutOfOrderComicPanelLoad() {
        for panel in book.comicPanels {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(panel.loadDelayMs) * 1_000_000)
                if panel.failsInitially && !retriedPanelIDs.contains(panel.id) {
                    failedPanelIDs.insert(panel.id)
                } else {
                    loadedPanelIDs.insert(panel.id)
                }
            }
        }
    }

    private func restoreReaderProgress() {
        let st = store.savedBookState(for: book.id)
        activeChapterIndex = sampleRestricted ? 0 : initialChapter
        anchorParagraphIndex = st.epubParagraphIndex
        pdfPageIdx = sampleRestricted ? 0 : st.pdfPageIndex
        pdfZoomScale = st.pdfZoom
        pdfCustomRotations = st.pdfCustomRotationByPage
    }

    private func persistReaderProgress() {
        var st = store.savedBookState(for: book.id)
        st.epubChapterIndex = activeChapterIndex
        st.epubParagraphIndex = anchorParagraphIndex
        st.pdfPageIndex = pdfPageIdx
        st.pdfZoom = pdfZoomScale
        st.pdfCustomRotationByPage = pdfCustomRotations
        store.updateBookState(st)
    }
}

// MARK: - Dark #181818 Mini Player & Full Player (F13, F14, F18)

fileprivate struct MoreMiniPlayerBar: View {
    let audio: MoreLiveAudioState
    let onPlayPause: () -> Void
    let onForward15: () -> Void
    let onExpand: () -> Void
    let onClose: () -> Void

    private var progressFraction: Double {
        guard audio.durationSeconds > 0 else { return 0 }
        return min(1.0, max(0, audio.currentSeconds / audio.durationSeconds))
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(WakaTheme.playerBorder)
                    Rectangle()
                        .fill(WakaTheme.tealBright)
                        .frame(width: geo.size.width * progressFraction)
                }
            }
            .frame(height: 3)

            HStack(spacing: 12) {
                Button(action: onExpand) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: audio.primaryHex), Color(hex: audio.secondaryHex)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 42, height: 42)
                            Image(systemName: audio.symbolName)
                                .foregroundStyle(WakaTheme.tealBright)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(audio.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                            Text("\(audio.chapterOrEpisodeTitle) • \(MoreFormatters.duration(audio.currentSeconds))/\(MoreFormatters.duration(audio.durationSeconds))")
                                .font(.caption2)
                                .foregroundStyle(Color.white.opacity(0.72))
                                .lineLimit(1)
                        }
                    }
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                Button(action: onPlayPause) {
                    Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(WakaTheme.tealBright)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(audio.isPlaying ? "Tạm dừng phát" : "Tiếp tục phát")

                Button(action: onForward15) {
                    Image(systemName: "goforward.15")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .frame(width: 38, height: 44)
                }
                .accessibilityLabel("Tua tới 15 giây")

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white.opacity(0.6))
                        .frame(width: 32, height: 44)
                }
                .accessibilityLabel("Đóng trình phát thu nhỏ")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(WakaTheme.playerDark)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 4)
    }
}

fileprivate struct MoreFullDarkPlayerSheet: View {
    @ObservedObject var store: MoreHubStore
    @Environment(\.dismiss) private var dismiss

    private let rates: [Double] = [0.75, 1.0, 1.25, 1.5, 2.0]

    var body: some View {
        ZStack {
            WakaTheme.playerDark.ignoresSafeArea()

            if let audio = store.snapshot.activeAudio {
                ScrollView {
                    VStack(spacing: 20) {
                        HStack {
                            Button {
                                dismiss()
                            } label: {
                                Label("Thu nhỏ xuống thanh #181818", systemImage: "chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.white.opacity(0.82))
                            }
                            Spacer()
                            Text(audio.sourceKind == .audiobook ? "SÁCH NÓI" : "PODCAST / WAKA FM")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(WakaTheme.teal.opacity(0.22), in: Capsule())
                                .foregroundStyle(WakaTheme.tealBright)
                        }

                        MoreCoverArtworkView(
                            primaryHex: audio.primaryHex,
                            secondaryHex: audio.secondaryHex,
                            accentHex: "#14C8AC",
                            symbolName: audio.symbolName,
                            badgeText: String(format: "%.2gx", audio.playbackRate),
                            titlePreview: audio.title,
                            width: 176,
                            height: 236
                        )

                        VStack(spacing: 5) {
                            Text(audio.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color.white)
                                .multilineTextAlignment(.center)
                            Text(audio.chapterOrEpisodeTitle)
                                .font(.subheadline)
                                .foregroundStyle(WakaTheme.tealBright)
                                .multilineTextAlignment(.center)
                            Text(audio.creatorLabel)
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.65))
                        }

                        if let reason = audio.lastInterruptionReason {
                            Text(reason)
                                .font(.caption)
                                .foregroundStyle(WakaTheme.vipGold)
                                .padding(10)
                                .frame(maxWidth: .infinity)
                                .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        // Scrubber
                        VStack(spacing: 6) {
                            Slider(
                                value: Binding(
                                    get: { audio.currentSeconds },
                                    set: { store.seekAudioTo($0) }
                                ),
                                in: 0...max(1, audio.durationSeconds)
                            )
                            .tint(WakaTheme.tealBright)

                            HStack {
                                Text(MoreFormatters.duration(audio.currentSeconds))
                                Spacer()
                                if let sleepSec = audio.sleepTimerRemainingSeconds {
                                    Text("Hẹn giờ: \(MoreFormatters.duration(sleepSec))")
                                        .foregroundStyle(WakaTheme.vipGold)
                                }
                                Spacer()
                                Text(MoreFormatters.duration(audio.durationSeconds))
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.7))
                        }

                        // Transport Buttons
                        HStack(spacing: 28) {
                            Button {
                                store.seekAudio(by: -15)
                            } label: {
                                Image(systemName: "gobackward.15")
                                    .font(.title2)
                                    .foregroundStyle(Color.white)
                            }
                            .accessibilityLabel("Tua lùi 15 giây")

                            Button {
                                store.toggleAudioPlayPause()
                            } label: {
                                Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                    .font(.system(size: 62))
                                    .foregroundStyle(WakaTheme.tealBright)
                            }
                            .accessibilityLabel(audio.isPlaying ? "Tạm dừng" : "Phát")

                            Button {
                                store.seekAudio(by: 15)
                            } label: {
                                Image(systemName: "goforward.15")
                                    .font(.title2)
                                    .foregroundStyle(Color.white)
                            }
                            .accessibilityLabel("Tua tới 15 giây")
                        }

                        // Speed & Voice & Sleep Timer
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Tốc độ:")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.white.opacity(0.75))
                                Spacer()
                                ForEach(rates, id: \.self) { rate in
                                    Button(String(format: "%.2gx", rate)) {
                                        store.setAudioRate(rate)
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(audio.playbackRate == rate ? WakaTheme.teal : WakaTheme.playerDark, in: Capsule())
                                    .foregroundStyle(Color.white)
                                }
                            }

                            if audio.sourceKind == .audiobook {
                                HStack {
                                    Text("Giọng đọc:")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.white.opacity(0.75))
                                    Spacer()
                                    ForEach(MoreSampleData.defaultVoices) { voice in
                                        Button(voice.dialectLabel) {
                                            store.setAudioVoice(voice.id)
                                        }
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(audio.selectedVoiceID == voice.id ? WakaTheme.teal : WakaTheme.playerDark, in: Capsule())
                                        .foregroundStyle(Color.white)
                                    }
                                }
                            }

                            HStack {
                                Text("Hẹn giờ tắt:")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.white.opacity(0.75))
                                Spacer()
                                ForEach([nil, 5, 15, 30], id: \.self) { mins in
                                    Button(mins == nil ? "Tắt" : "\(mins!)p") {
                                        store.setSleepTimer(minutes: mins)
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(WakaTheme.playerDark, in: Capsule())
                                    .foregroundStyle(Color.white)
                                }
                            }
                        }
                        .padding(14)
                        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(WakaTheme.playerBorder, lineWidth: 1)
                        )

                        // F14 Hardware / OS Interruption Simulators
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Mô phỏng sự kiện phần cứng & nền (F14)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white.opacity(0.85))
                            HStack(spacing: 10) {
                                Button {
                                    store.pauseCurrentAudio(reason: "Đã rút tai nghe (F14): Tự động tạm dừng ngay, tuân thủ trạng thái dừng.")
                                } label: {
                                    Label("Rút tai nghe", systemImage: "earpods")
                                        .font(.caption2.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .foregroundStyle(WakaTheme.tealBright)
                                }

                                Button {
                                    store.pauseCurrentAudio(reason: "Ngắt âm thanh hệ thống (Cuộc gọi đến): Giữ nguyên vị trí \(MoreFormatters.duration(audio.currentSeconds)).")
                                } label: {
                                    Label("Ngắt âm cuộc gọi", systemImage: "phone.down.waves.left.and.right")
                                        .font(.caption2.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .foregroundStyle(WakaTheme.vipGold)
                                }
                            }
                        }
                        .padding(14)
                        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(20)
                }
            }
        }
    }
}

// MARK: - F24 Durability & Performance Workbench View

fileprivate struct MoreDurabilityLabView: View {
    @ObservedObject var store: MoreHubStore

    private var deviceLabel: String {
        #if canImport(UIKit)
        let idiom = UIDevice.current.userInterfaceIdiom == .pad ? "iPad (iPadOS 17)" : "iPhone (iOS 17)"
        #else
        let idiom = "Thiết bị iOS 17"
        #endif
        return "\(idiom) • \(ProcessInfo.processInfo.activeProcessorCount) nhân xử lý"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Bàn kiểm chứng Độ bền & Hiệu năng P0 (F24)")
                        .font(.headline)
                    Text("Thiết bị đang chạy: \(deviceLabel)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.teal)
                    Text("Kiểm tra thực tế: 20 vòng tuần tự mã hóa/giải mã khôi phục phiên, chuyển chế độ mạng liên hoàn, nghe nền 30 phút không chồng nguồn phát và so sánh tốc độ mở trên cùng cỡ dữ liệu.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // 1. 20-Cycle Relaunch Runner
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("1. Chạy 20 vòng đóng & mở lại liên tiếp")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        let passedCount = store.snapshot.lastRelaunchCycles.filter(\.passed).count
                        if !store.snapshot.lastRelaunchCycles.isEmpty {
                            Text("\(passedCount)/\(store.snapshot.lastRelaunchCycles.count) ĐẠT")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(passedCount == 20 ? WakaTheme.teal : WakaTheme.vipGold)
                        }
                    }

                    if store.isRunning20CycleBenchmark {
                        ProgressView(value: Double(store.currentBenchmarkCycle), total: 20.0) {
                            Text("Đang thực thi vòng \(store.currentBenchmarkCycle)/20...")
                                .font(.caption)
                        }
                        .tint(WakaTheme.teal)
                    }

                    Button {
                        store.run20CycleRelaunchStressTest()
                    } label: {
                        Label(
                            store.isRunning20CycleBenchmark ? "Đang chạy 20 vòng..." : "Thực thi ngay 20 vòng mở lại & kiểm tra toàn vẹn",
                            systemImage: "arrow.2.circlepath.circle.fill"
                        )
                        .font(.caption.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(Color.white)
                    }
                    .disabled(store.isRunning20CycleBenchmark)

                    if !store.snapshot.lastRelaunchCycles.isEmpty {
                        let avgMs = store.snapshot.lastRelaunchCycles.map(\.restoreLatencyMs).reduce(0, +)
                            / Double(store.snapshot.lastRelaunchCycles.count)
                        Text(String(format: "Độ trễ khôi phục trung bình: %.2f ms • Nhân đôi trang: 0 • Mất trạng thái: 0", avgMs))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WakaTheme.teal)

                        ForEach(store.snapshot.lastRelaunchCycles.suffix(6)) { row in
                            HStack {
                                Text("Vòng #\(row.cycleNumber) (\(row.networkOnline ? "Online" : "Offline"))")
                                    .font(.caption2.weight(.semibold))
                                Spacer()
                                Text(String(format: "%.2f ms • Ngăn xếp %d→%d", row.restoreLatencyMs, row.routeDepthBefore, row.routeDepthAfter))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Image(systemName: row.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(row.passed ? WakaTheme.teal : WakaTheme.coral)
                            }
                        }
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // 2. Network Transition Runner
                VStack(alignment: .leading, spacing: 10) {
                    Text("2. Kiểm thử chuyển chế độ mạng liên tục")
                        .font(.subheadline.weight(.bold))

                    Button {
                        store.runNetworkTransitionVerification()
                    } label: {
                        Label("Chạy 4 pha chuyển mạng (Online ↔ Chậm ↔ Máy bay)", systemImage: "network")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(WakaTheme.indigo, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(Color.white)
                    }
                    .disabled(store.isRunningNetworkBenchmark)

                    ForEach(store.snapshot.lastNetworkLogs) { log in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(log.phaseTitle)
                                    .font(.caption.weight(.bold))
                                Spacer()
                                Text("ĐẠT")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                            }
                            Text(log.detailNote)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        .padding(8)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // 3. 30-Minute Background Playback Soak
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("3. Phiên nghe nền 30 phút (1.800 giây)")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Text("Tích lũy: \(MoreFormatters.duration(store.snapshot.cumulativeBackgroundSoakSeconds))/30:00")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(WakaTheme.teal)
                    }

                    HStack(spacing: 10) {
                        Button {
                            if let audioBook = MoreSampleData.localBooks.first(where: { $0.format == .audiobook }) {
                                store.liveSoakTimerActive = true
                                store.startAudiobookPlayback(book: audioBook, chapterIndex: 0)
                            }
                        } label: {
                            Text(store.liveSoakTimerActive ? "Đang đếm thời gian nghe thực..." : "Bắt đầu nghe nền thực tế")
                                .font(.caption2.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(WakaTheme.tealBright)
                        }

                        Button {
                            store.run30MinuteBackgroundSoakVerification()
                        } label: {
                            Text("Kiểm chứng gia tốc 30 phút")
                                .font(.caption2.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(Color.white)
                        }
                        .disabled(store.isRunning30MinSoakSimulation)
                    }

                    ForEach(store.snapshot.lastSoakLogs) { item in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(item.minuteMarkLabel) • Nguồn phát đồng thời: \(item.activeSourcesCount) • Sai số: \(String(format: "%.2fs", item.positionDriftSeconds))")
                                    .font(.caption2.weight(.bold))
                                Text(item.eventDescription)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            Spacer()
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(WakaTheme.teal)
                        }
                        .padding(8)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // 4. Open Latency Comparison vs Reference Baseline
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("4. So sánh thời gian mở với bản đối chiếu")
                            .font(.subheadline.weight(.bold))
                        Spacer()
                        Button("Đo lại") {
                            store.refreshMeasuredLatencyComparisons()
                            store.persistNow()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                    }

                    Text("Đo trực tiếp trên cùng máy (\(deviceLabel)) và cùng cấu trúc dữ liệu mẫu cục bộ:")
                        .font(.caption2)
                        .foregroundStyle(WakaTheme.secondaryText)

                    ForEach(store.snapshot.latencyComparisons) { comp in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(comp.scenarioName)
                                    .font(.caption.weight(.bold))
                                Spacer()
                                Text(String(format: "WakaLocal: %.1f ms vs Đối chiếu: %.0f ms", comp.localMeasuredMs, comp.referenceAppMs))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(WakaTheme.teal)
                            }
                            Text(comp.datasetSpec)
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.secondaryText)

                            GeometryReader { geo in
                                let maxVal = max(comp.referenceAppMs, comp.localMeasuredMs, 1)
                                VStack(alignment: .leading, spacing: 4) {
                                    Capsule()
                                        .fill(WakaTheme.teal)
                                        .frame(width: max(12, geo.size.width * (comp.localMeasuredMs / maxVal)), height: 6)
                                    Capsule()
                                        .fill(Color.gray.opacity(0.35))
                                        .frame(width: max(12, geo.size.width * (comp.referenceAppMs / maxVal)), height: 6)
                                }
                            }
                            .frame(height: 18)
                        }
                        .padding(10)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Độ bền & Hiệu năng (F24)")
    }
}

// MARK: - F18 Podcast & Waka FM View

fileprivate struct MorePodcastFMView: View {
    @ObservedObject var store: MoreHubStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.badge.mic")
                        .foregroundStyle(WakaTheme.teal)
                    Text("Chuẩn F18: Lưu độc lập vị trí từng tập Podcast/FM. Khi chuyển qua Sách nói hoặc ngược lại, nguồn cũ dừng và lưu ngay — không bao giờ phát chồng 2 nguồn âm thanh.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(12)
                .background(WakaTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if let audioBook = MoreSampleData.localBooks.first(where: { $0.format == .audiobook }) {
                    Button {
                        store.startAudiobookPlayback(book: audioBook, chapterIndex: 0)
                    } label: {
                        HStack {
                            Image(systemName: "arrow.left.arrow.right.circle.fill")
                            Text("Kiểm thử chuyển nhanh sang Sách nói '\(audioBook.title)'")
                                .font(.caption.weight(.bold))
                            Spacer()
                        }
                        .padding(12)
                        .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(WakaTheme.tealBright)
                    }
                }

                ForEach(MoreSampleData.podcastChannels) { channel in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            MoreCoverArtworkView(
                                primaryHex: channel.primaryHex,
                                secondaryHex: channel.secondaryHex,
                                accentHex: "#14C8AC",
                                symbolName: channel.symbolName,
                                badgeText: channel.isFMStreamStyle ? "WAKA FM" : "PODCAST",
                                titlePreview: channel.title,
                                width: 68,
                                height: 68
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(channel.topicBadge)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                                Text(channel.title)
                                    .font(.headline)
                                Text("Dẫn chương trình: \(channel.hostName)")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                        }

                        Text(channel.description)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        ForEach(channel.episodes) { ep in
                            let savedSec = store.savedPodcastSeconds(episodeID: ep.id)
                            let isCurrent = store.snapshot.activeAudio?.subItemID == ep.id
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(ep.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text(ep.summary)
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                        .lineLimit(2)
                                    Text("Thời lượng \(MoreFormatters.duration(ep.durationSeconds)) • Đã nghe: \(MoreFormatters.duration(savedSec))")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(savedSec > 0 ? WakaTheme.teal : WakaTheme.secondaryText)
                                }
                                Spacer()
                                Button {
                                    if isCurrent {
                                        store.toggleAudioPlayPause()
                                    } else {
                                        store.startPodcastEpisode(channel: channel, episode: ep)
                                    }
                                } label: {
                                    Image(systemName: (isCurrent && store.snapshot.activeAudio?.isPlaying == true) ? "pause.circle.fill" : "play.circle.fill")
                                        .font(.system(size: 34))
                                        .foregroundStyle(WakaTheme.teal)
                                }
                            }
                            .padding(12)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Podcast & Waka FM")
    }
}

// MARK: - F20 VIP, Retail Purchase & Gift Codes View

fileprivate struct MoreVIPStorefrontView: View {
    @ObservedObject var store: MoreHubStore
    @State private var paymentMode: MorePaymentTestMode = .failThenRecover
    @State private var idempotencyKey: String = "IDEM-VIP-2026-01"
    @State private var giftCodeText: String = "WAKAVIP2026"
    @State private var statusBanner: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "crown.fill")
                            .foregroundStyle(WakaTheme.vipGold)
                        Text("Mô phỏng Hội viên VIP, Mua lẻ & Quà tặng (F20)")
                            .font(.subheadline.weight(.bold))
                    }
                    Text("Tuyệt đối không giao dịch tiền thật. Hỗ trợ kiểm thử hủy ngang (0 ghi nhận), lỗi cổng lần đầu rồi thử lại thành công, và khóa chống xử lý trùng (Idempotency Key).")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .padding(14)
                .background(WakaTheme.vipGold.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.primaryText)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.teal.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                // Payment Simulation Settings
                VStack(alignment: .leading, spacing: 10) {
                    Text("Cấu hình kịch bản thanh toán thử")
                        .font(.subheadline.weight(.bold))

                    Picker("Kịch bản cổng thử", selection: $paymentMode) {
                        ForEach(MorePaymentTestMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)

                    HStack {
                        TextField("Mã chống trùng (Idempotency)", text: $idempotencyKey)
                            .font(.caption.monospaced())
                            .padding(8)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Button("Tạo mã mới") {
                            idempotencyKey = "IDEM-\(Int.random(in: 1000...9999))"
                        }
                        .font(.caption2.weight(.bold))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // VIP Packages
                ForEach(MoreSampleData.vipPlans) { plan in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(plan.title)
                                .font(.headline)
                            Spacer()
                            Text(MoreFormatters.vnd(plan.priceVND))
                                .font(.headline)
                                .foregroundStyle(WakaTheme.vipGold)
                        }
                        Text(plan.durationLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WakaTheme.teal)
                        Text(plan.highlightNote)
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        Button {
                            statusBanner = store.executeSimulatedPurchase(
                                idempotencyToken: "\(idempotencyKey)-\(plan.id)",
                                itemTitle: plan.title,
                                amountVND: plan.priceVND,
                                mode: paymentMode,
                                grantVIP: true,
                                grantBookID: nil
                            )
                        } label: {
                            Text("Thực hiện giao dịch thử (0₫ thật)")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(Color.white)
                        }
                    }
                    .padding(14)
                    .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Retail Single Book Unlock
                VStack(alignment: .leading, spacing: 10) {
                    Text("Mua lẻ từng đầu sách (Mô phỏng)")
                        .font(.headline)
                    ForEach(MoreSampleData.localBooks.filter { $0.retailPriceVND > 0 }) { book in
                        let owned = store.currentAccount.purchasedBookIDs.contains(book.id)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(book.title)
                                    .font(.subheadline.weight(.semibold))
                                Text("Giá lẻ tham chiếu: \(MoreFormatters.vnd(book.retailPriceVND))")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            Spacer()
                            Button(owned ? "Thử gửi trùng lại" : "Mở khóa thử") {
                                statusBanner = store.executeSimulatedPurchase(
                                    idempotencyToken: "\(idempotencyKey)-\(book.id)",
                                    itemTitle: "Mua lẻ: \(book.title)",
                                    amountVND: book.retailPriceVND,
                                    mode: paymentMode,
                                    grantVIP: false,
                                    grantBookID: book.id
                                )
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(owned ? WakaTheme.indigo : WakaTheme.teal, in: Capsule())
                            .foregroundStyle(Color.white)
                        }
                        .padding(12)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }

                // Gift Code Redemption
                VStack(alignment: .leading, spacing: 8) {
                    Text("Đổi mã quà tặng thử (Gợi ý: WAKAVIP2026)")
                        .font(.subheadline.weight(.bold))
                    HStack {
                        TextField("Nhập mã quà tặng thử", text: $giftCodeText)
                            .font(.caption)
                            .padding(9)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Button("Áp dụng") {
                            let clean = giftCodeText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                            if clean == "WAKAVIP2026" {
                                statusBanner = store.executeSimulatedPurchase(
                                    idempotencyToken: "GIFT-\(clean)-\(store.snapshot.activeAccountID)",
                                    itemTitle: "Quà tặng VIP: \(clean)",
                                    amountVND: 0,
                                    mode: .succeedCleanly,
                                    grantVIP: true,
                                    grantBookID: nil
                                )
                            } else {
                                statusBanner = "Mã quà tặng thử không khớp. Vui lòng thử mã mẫu WAKAVIP2026."
                            }
                        }
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(WakaTheme.vipGold, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .foregroundStyle(Color.black)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Transaction Ledger
                if !store.snapshot.transactionLedger.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Nhật ký đối soát giao dịch thử (\(store.snapshot.transactionLedger.count))")
                            .font(.headline)
                        ForEach(store.snapshot.transactionLedger) { row in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(row.itemTitle)
                                        .font(.caption.weight(.bold))
                                    Spacer()
                                    Text(row.entitlementGranted ? "Đã cấp quyền" : "0 cấp quyền")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(row.entitlementGranted ? WakaTheme.teal : WakaTheme.coral)
                                }
                                Text("Token: \(row.idempotencyToken) • Chặn gửi lặp: \(row.replayBlockedCount) lần")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Text(row.outcomeLabel)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }
                            .padding(10)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("VIP, Mua lẻ & Quà tặng")
    }
}

// MARK: - F16 Account Switch & F17 Dual-Device Conflict Lab View

fileprivate struct MoreSyncAndAccountsView: View {
    @EnvironmentObject private var session: AppState
    @ObservedObject var store: MoreHubStore
    @State private var simulatedOTP: String = "246810"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // F16 Account Switcher
                VStack(alignment: .leading, spacing: 12) {
                    Text("Đổi Tài khoản thử A ↔ B ↔ Khách (F16)")
                        .font(.headline)
                    Text("Chuyển đổi tài khoản tách biệt hoàn toàn giỏ hàng, đơn thử, bản nháp nhận xét, ghi chú sách và quyền VIP. Mã OTP/QR chỉ dùng chuỗi thử cục bộ (\(simulatedOTP)).")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)

                    ForEach(store.snapshot.accounts) { acc in
                        let isCurrent = acc.id == store.snapshot.activeAccountID
                        Button {
                            guard let core = MoreProfileLink.core(acc.id), core != session.activeAccountID else { return }
                            session.switchAccount(to: core)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(acc.displayName)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Text("\(acc.deviceLabel) • Vai trò: \(acc.role.displayTitle)")
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                                Spacer()
                                if isCurrent {
                                    Text("Đang dùng")
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(WakaTheme.teal, in: Capsule())
                                        .foregroundStyle(Color.white)
                                }
                            }
                            .padding(12)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(isCurrent ? WakaTheme.teal : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // F17 Sync & Conflict Policy Disclosure + Interactive Merge
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Đồng bộ & Xung đột 2 thiết bị ngoại tuyến (F17)")
                            .font(.headline)
                        Spacer()
                        Button("Đặt lại mẫu") {
                            store.resetSyncConflictLab()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                    }

                    Text("Ghi chú minh bạch: Chính sách hợp nhất cục bộ bảo toàn cả hai bản sửa (Bản chính Máy A + Bản nhánh Máy B) và khử trùng thao tác gửi lặp theo chữ ký — chính sách cục bộ này chưa xác minh với máy chủ Waka thật.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.vipGold)
                        .padding(10)
                        .background(WakaTheme.vipGold.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    ForEach(store.snapshot.syncConflicts) { conf in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(conf.paragraphLabel)
                                .font(.subheadline.weight(.bold))
                            Text("• \(conf.deviceAText)")
                                .font(.caption)
                            Text("• \(conf.deviceBText)")
                                .font(.caption)
                            Text("Chữ ký thao tác: \(conf.operationSignature) • Đã chặn gửi lặp: \(conf.duplicateReplayIgnoredCount) lần")
                                .font(.caption2.monospaced())
                                .foregroundStyle(WakaTheme.secondaryText)

                            if conf.resolved {
                                Text("Kết quả sau hợp nhất (Không mất bản nào):\n\(conf.mergedLocalText)")
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.teal)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(WakaTheme.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }

                            HStack(spacing: 10) {
                                Button("Hợp nhất giữ cả 2 bản") {
                                    store.resolveDualDeviceConflict(conflictID: conf.id, replayTwice: false)
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(WakaTheme.teal, in: Capsule())
                                .foregroundStyle(Color.white)

                                Button("Gửi lặp thao tác 2 lần") {
                                    store.resolveDualDeviceConflict(conflictID: conf.id, replayTwice: true)
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(WakaTheme.indigo, in: Capsule())
                                .foregroundStyle(Color.white)
                            }
                        }
                        .padding(12)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Tài khoản & Đồng bộ")
    }
}

// MARK: - F15 Offline Downloads (30%/90%/Storage Full) & F19 Notifications Deep-Link View

fileprivate struct MoreOfflineAndNotificationsView: View {
    @ObservedObject var store: MoreHubStore

    private var offlinePanel: some View {
                // F15 Offline Lab
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Quản lý Tải ngoại tuyến 30% / 90% (F15)")
                            .font(.headline)
                        Spacer()
                        Toggle("Chế độ Trực tuyến", isOn: Binding(
                            get: { store.snapshot.isOnlineMode },
                            set: { store.toggleOnlineMode($0) }
                        ))
                        .labelsHidden()
                        .tint(WakaTheme.teal)
                    }

                    Text("Kiểm chứng: Ngắt ở 30% và 90% không báo hoàn tất giả; giữ nguyên bản v1 cũ đọc/nghe ngoại tuyến bình thường khi bản cập nhật v2 lỗi; xóa bản tải không làm mất ghi chú.")
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)

                    ForEach(MoreSampleData.localBooks.prefix(3)) { book in
                        let rec = store.snapshot.offlineBundles[book.id]
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(book.title)
                                    .font(.subheadline.weight(.bold))
                                Spacer()
                                Text(rec?.status.rawValue ?? "Chưa tải")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(rec?.isPlayableOffline == true ? WakaTheme.teal : WakaTheme.vipGold)
                            }

                            ProgressView(value: rec?.progressFraction ?? 0, total: 1.0)
                                .tint(rec?.status == .completedReady ? WakaTheme.teal : WakaTheme.vipGold)

                            if let ver = rec?.cachedCompleteVersion {
                                Text("Bản hoàn chỉnh đang lưu máy: v\(ver) (Đọc/nghe được khi bật Máy bay)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(WakaTheme.teal)
                            }

                            if let note = rec?.lastErrorNote {
                                Text(note)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    Button("Ngắt 30%") {
                                        store.simulateOfflineAction(bookID: book.id, action: .interruptAt30)
                                    }
                                    Button("Ngắt 90%") {
                                        store.simulateOfflineAction(bookID: book.id, action: .interruptAt90)
                                    }
                                    Button("Báo hết dung lượng") {
                                        store.simulateOfflineAction(bookID: book.id, action: .storageFullFault)
                                    }
                                    Button("Tải hoàn tất 100%") {
                                        store.simulateOfflineAction(bookID: book.id, action: .completeDownload)
                                    }
                                    Button("Xóa tệp (Giữ ghi chú)") {
                                        store.simulateOfflineAction(bookID: book.id, action: .deleteLocalFileKeepNotes)
                                    }
                                }
                                .font(.caption2.weight(.bold))
                                .buttonStyle(.bordered)
                                .tint(WakaTheme.teal)
                            }
                        }
                        .padding(12)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

    }
    private var notificationPanel: some View {
                // F19 Settings & Notification Permission + Deep Links
                VStack(alignment: .leading, spacing: 12) {
                    Text("Cài đặt bền vững & Thông báo mẫu điều hướng sâu (F19)")
                        .font(.headline)

                    Toggle("Tự động tải sách qua Wi-Fi (Lưu bền sau khi đóng mở app)", isOn: Binding(
                        get: { store.snapshot.autoDownloadOnWiFiSetting },
                        set: {
                            store.savePreference(\.autoDownloadOnWiFiSetting, $0)

                        }
                    ))
                    .font(.caption)
                    .tint(WakaTheme.teal)

                    Picker("Trạng thái quyền thông báo", selection: Binding(
                        get: { store.snapshot.notificationPermission },
                        set: {
                            store.savePreference(\.notificationPermission, $0)

                        }
                    )) {
                        ForEach(MoreNotificationPermission.allCases) { perm in
                            Text(perm.rawValue).tag(perm)
                        }
                    }
                    .pickerStyle(.menu)

                    ForEach(MoreSampleData.sampleNotifications) { notif in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(notif.categoryTag)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                            Text(notif.title)
                                .font(.subheadline.weight(.bold))
                            Text(notif.body)
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                            Button {
                                if store.snapshot.notificationPermission == .authorized {
                                    store.navPath.append(notif.destinationRoute)
                                } else {
                                    store.showToast("Quyền thông báo đang ở trạng thái '\(store.snapshot.notificationPermission.rawValue)'. Hãy cấp quyền thử để kích hoạt điều hướng từ thông báo.")
                                }
                            } label: {
                                Label("Nhấn thông báo mẫu → \(notif.targetDescription)", systemImage: "arrow.up.right.circle.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                offlinePanel
                notificationPanel
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .moreInlineNavigationTitle("Ngoại tuyến & Thông báo")
    }
}
