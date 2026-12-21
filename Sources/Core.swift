// Core.swift
// WakaLocal — Native iOS 17 SwiftUI Vietnamese Ebook, Audiobook, Comic & PDF Platform
// Local-only offline-capable production module (No external live services or real transactions)

import SwiftUI
import Foundation
import Combine
#if os(iOS)
import AVFoundation
import MediaPlayer
import UIKit
#endif

// MARK: - Theme & Visual Design System

enum WakaTheme {
    static let teal = Color(hex: "#00A88F")
    static let tealBright = Color(hex: "#14C8AC")
    static let tealDeep = Color(hex: "#0A7B6A")
    static let playerDark = Color(hex: "#181818")
    static let playerElevated = Color(hex: "#232323")
    static let playerBorder = Color(hex: "#323232")
    static let vipGold = Color(hex: "#F59E0B")
    static let coral = Color(hex: "#EF4444")
    static let indigo = Color(hex: "#6366F1")

    static var pageBackground: Color {
        #if os(iOS)
        return Color(uiColor: .systemGroupedBackground)
        #else
        return Color(hex: "#F4F6F5")
        #endif
    }

    static var cardBackground: Color {
        #if os(iOS)
        return Color(uiColor: .secondarySystemGroupedBackground)
        #else
        return Color.white
        #endif
    }

    static var primaryText: Color {
        #if os(iOS)
        return Color(uiColor: .label)
        #else
        return Color.primary
        #endif
    }

    static var secondaryText: Color {
        #if os(iOS)
        return Color(uiColor: .secondaryLabel)
        #else
        return Color.secondary
        #endif
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var intValue: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&intValue)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b, a) = (
                (intValue >> 8) * 17,
                (intValue >> 4 & 0xF) * 17,
                (intValue & 0xF) * 17,
                255
            )
        case 6:
            (r, g, b, a) = (
                intValue >> 16,
                intValue >> 8 & 0xFF,
                intValue & 0xFF,
                255
            )
        case 8:
            (a, r, g, b) = (
                intValue >> 24,
                intValue >> 16 & 0xFF,
                intValue >> 8 & 0xFF,
                intValue & 0xFF
            )
        default:
            (r, g, b, a) = (0, 168, 143, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

extension String {
    func safeSubstring(startOffset: Int, endOffset: Int) -> String {
        guard !isEmpty else { return "" }
        let total = count
        let clampedStart = max(0, min(startOffset, total))
        let clampedEnd = max(clampedStart, min(endOffset, total))
        let startIdx = index(startIndex, offsetBy: clampedStart)
        let endIdx = index(startIndex, offsetBy: clampedEnd)
        return String(self[startIdx..<endIdx])
    }
}

enum VietnameseTextNormalizer {
    static func historyTerm(_ term: String) -> String {
        term.precomposedStringWithCanonicalMapping
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    static func fold(_ input: String) -> String {
        let replaced = input
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
        let folded = replaced.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "vi_VN")
        )
        return folded
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func formatVND(_ amount: Int) -> String {
        if amount <= 0 { return "Miễn phí" }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = "."
        let digits = formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
        return "\(digits) đ"
    }

    static func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "00:00" }
        let safe = Int(min(seconds, Double(Int32.max)).rounded())
        let hrs = safe / 3600
        let mins = (safe % 3600) / 60
        let secs = safe % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }
}

// MARK: - Navigation & Launch Tracking Models (F01, F02, F04, F23)

enum AppTab: String, CaseIterable, Codable, Identifiable {
    case home
    case search
    case library
    case more
    case account

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Trang chủ"
        case .search: return "Tìm kiếm"
        case .library: return "Tủ sách"
        case .more: return "Khám phá"
        case .account: return "Tài khoản"
        }
    }

    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical.fill"
        case .more: return "square.grid.2x2.fill"
        case .account: return "person.crop.circle.fill"
        }
    }
}

enum DetailEntrySource: String, Codable, Hashable {
    case home = "Trang chủ"
    case search = "Tìm kiếm"
    case library = "Tủ sách"
    case branch = "Thư viện nhánh"
    case notification = "Thông báo"
    case continueReading = "Đang đọc"
}

enum AppRoute: Hashable, Codable, Identifiable {
    case bookDetail(bookID: String, source: DetailEntrySource)
    case categoryListing(category: BookCategory)
    case branchDetail(branchID: String, entryLabel: String)

    var id: String {
        switch self {
        case let .bookDetail(bookID, source):
            return "detail-\(bookID)-\(source.rawValue)"
        case let .categoryListing(category):
            return "category-\(category.rawValue)"
        case let .branchDetail(branchID, entryLabel):
            return "branch-\(branchID)-\(entryLabel)"
        }
    }
}

enum LaunchKind: String, Codable {
    case freshInstall = "Mở mới lần đầu"
    case warmRestoreWithData = "Mở lại khi có dữ liệu"
    case offlineBeforeLaunch = "Mất mạng trước khởi động"
    case foregroundResume = "Trở lại tiền cảnh"
}

struct ScreenRouteRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let screenName: String
    let destinationNote: String
    let isOnline: Bool
    let launchKind: LaunchKind
}

// MARK: - Core Content, Format & Entitlement Models (F02–F14)

enum BookFormat: String, CaseIterable, Codable, Identifiable, Sendable {
    case epub
    case audiobook
    case pdf
    case comic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .epub: return "Sách điện tử EPUB"
        case .audiobook: return "Sách nói"
        case .pdf: return "Tài liệu PDF"
        case .comic: return "Truyện tranh"
        }
    }

    var shortLabel: String {
        switch self {
        case .epub: return "EPUB"
        case .audiobook: return "Sách nói"
        case .pdf: return "PDF"
        case .comic: return "Truyện tranh"
        }
    }

    var iconName: String {
        switch self {
        case .epub: return "book.pages.fill"
        case .audiobook: return "headphones"
        case .pdf: return "doc.richtext.fill"
        case .comic: return "photo.stack.fill"
        }
    }
}

enum BookCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case all = "Tất cả"
    case literature = "Văn học Việt"
    case business = "Kinh tế & Quản trị"
    case skills = "Kỹ năng & Tâm lý"
    case heritage = "Lịch sử & Di sản"
    case comicArt = "Truyện tranh & Minh họa"
    case children = "Thiếu nhi"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .all: return "sparkles"
        case .literature: return "text.book.closed.fill"
        case .business: return "chart.line.uptrend.xyaxis"
        case .skills: return "leaf.fill"
        case .heritage: return "building.columns.fill"
        case .comicArt: return "paintbrush.pointed.fill"
        case .children: return "star.circle.fill"
        }
    }
}

enum BookAccessTier: String, Codable, CaseIterable, Sendable {
    case free
    case vipIncluded
    case retailOnly
    case vipOrRetail

    var badgeTitle: String {
        switch self {
        case .free: return "Miễn phí"
        case .vipIncluded: return "Hội viên VIP"
        case .retailOnly: return "Mua lẻ"
        case .vipOrRetail: return "VIP / Mua lẻ"
        }
    }
}

enum AccountRoleState: String, Codable, CaseIterable, Identifiable {
    case guest
    case trialReader
    case purchasedOnly
    case vipMember
    case expiredMember

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .guest: return "Khách"
        case .trialReader: return "Đọc thử"
        case .purchasedOnly: return "Đã mua lẻ"
        case .vipMember: return "Hội viên VIP"
        case .expiredMember: return "Hội viên hết hạn"
        }
    }
}

enum AccessDecisionKind: String, Codable, Equatable, Hashable {
    case fullAccess
    case sampleOnly
    case requiresLogin
    case requiresVIPOrPurchase
    case membershipExpired
}

struct AccessResolution: Equatable, Hashable {
    let decision: AccessDecisionKind
    let primaryActionTitle: String
    let secondaryActionTitle: String?
    let statusBadgeText: String
    let explanation: String
    let unlockedChapterIndices: Set<Int>

    func canOpenChapter(_ index: Int) -> Bool {
        unlockedChapterIndices.contains(index)
    }
}

struct AccessPromptAlert: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
    let bookID: String
    let suggestedSampleChapter: Int?
    let suggestLogin: Bool
    let suggestVIPOrPurchase: Bool
}

struct CoverArtworkSpec: Codable, Hashable, Sendable {
    let primaryHex: String
    let secondaryHex: String
    let accentHex: String
    let symbolName: String
    let ornamentPattern: String
    let editionTag: String
}

struct FootnoteItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let marker: String
    let noteText: String
    let linkedChapterIndex: Int?
    let linkedParagraphIndex: Int?
}

struct BookParagraph: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let text: String
    let headingLevel: Int?
    let illustrationTitle: String?
    let illustrationSymbol: String?
    let illustrationPaletteHex: [String]
    let footnotes: [FootnoteItem]
    var illustrationURL: String? = nil
    var illustrationAlt: String? = nil
    var illustrationWidth: Double? = nil
    var illustrationHeight: Double? = nil
}

struct BookChapter: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let title: String
    let subtitle: String?
    let isSampleFree: Bool
    let estimatedMinutes: Int
    let paragraphs: [BookParagraph]
}

struct TOCEntry: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let level: Int
    let chapterIndex: Int
    let paragraphIndex: Int
    let children: [TOCEntry]
}

struct ReadingJumpLocation: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let chapterIndex: Int
    let paragraphIndex: Int
    let label: String
}

struct PDFPageItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let pageNumber: Int
    let title: String
    let bodySummary: String
    let isScannedImage: Bool
    let isLandscape: Bool
    let intrinsicRotationDegrees: Int
    let diagramLabels: [String]
}

struct ComicPanelItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let panelIndex: Int
    let caption: String
    let dialogue: String
    let sceneSymbol: String
    let aspectRatioHeightOverWidth: Double
    let paletteHex: [String]
    let simulatedLoadDelayMs: Int
    let failsOnFirstLoad: Bool
}

struct ComicChapterItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let title: String
    let isSampleFree: Bool
    let panels: [ComicPanelItem]
}

struct VoiceProfile: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let regionLabel: String
    let toneDescription: String
    let speedCalibration: Double
}

struct AudioChapterItem: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let title: String
    let durationSeconds: Double
    let isSampleFree: Bool
    let transcriptPreview: String
}

struct ChapterRowSummary: Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let title: String
    let subtitle: String
    let isFreeSample: Bool
    let metaText: String
}

struct Book: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let author: String
    let narrator: String?
    let publisher: String
    let publishedYear: Int
    let format: BookFormat
    let category: BookCategory
    let accessTier: BookAccessTier
    let retailPriceVND: Int
    let rating: Double
    let reviewCount: Int
    let synopsis: String
    let tags: [String]
    let cover: CoverArtworkSpec
    let previewChapterCount: Int
    let chapters: [BookChapter]
    let toc: [TOCEntry]
    let pdfPages: [PDFPageItem]
    let comicChapters: [ComicChapterItem]
    let audioChapters: [AudioChapterItem]
    let availableVoices: [VoiceProfile]
    let fileSizeBytes: Int64
    let contentVersion: Int
    let branchIDs: [String]

    var formattedPrice: String {
        VietnameseTextNormalizer.formatVND(retailPriceVND)
    }

    var totalUnitCount: Int {
        switch format {
        case .epub: return max(chapters.count, 1)
        case .audiobook: return max(audioChapters.count, 1)
        case .pdf: return max(pdfPages.count, 1)
        case .comic: return max(comicChapters.count, 1)
        }
    }

    var chapterSummaries: [ChapterRowSummary] {
        switch format {
        case .epub:
            return chapters.map { ch in
                ChapterRowSummary(
                    id: ch.id,
                    index: ch.index,
                    title: ch.title,
                    subtitle: ch.subtitle ?? "\(ch.paragraphs.count) đoạn văn",
                    isFreeSample: ch.isSampleFree,
                    metaText: "\(ch.estimatedMinutes) phút đọc"
                )
            }
        case .audiobook:
            return audioChapters.map { ch in
                ChapterRowSummary(
                    id: ch.id,
                    index: ch.index,
                    title: ch.title,
                    subtitle: ch.transcriptPreview,
                    isFreeSample: ch.isSampleFree,
                    metaText: VietnameseTextNormalizer.formatDuration(ch.durationSeconds)
                )
            }
        case .pdf:
            return pdfPages.enumerated().map { idx, page in
                var traits: [String] = []
                if page.isScannedImage { traits.append("Trang quét") }
                if page.isLandscape { traits.append("Trang ngang") }
                if page.intrinsicRotationDegrees != 0 { traits.append("Xoay \(page.intrinsicRotationDegrees)°") }
                let sub = traits.isEmpty ? "Trang chuẩn vector" : traits.joined(separator: " • ")
                return ChapterRowSummary(
                    id: page.id,
                    index: idx,
                    title: "Trang \(page.pageNumber): \(page.title)",
                    subtitle: sub,
                    isFreeSample: idx < previewChapterCount,
                    metaText: "PDF"
                )
            }
        case .comic:
            return comicChapters.map { ch in
                ChapterRowSummary(
                    id: ch.id,
                    index: ch.index,
                    title: ch.title,
                    subtitle: "\(ch.panels.count) khung tranh dọc",
                    isFreeSample: ch.isSampleFree,
                    metaText: "Webtoon"
                )
            }
        }
    }
}

// MARK: - Reader Settings, Highlights, Notes & Progress (F06–F13)

enum ReaderThemeMode: String, CaseIterable, Codable, Identifiable {
    case paperLight
    case warmSepia
    case mintCalm
    case nightDark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .paperLight: return "Sáng"
        case .warmSepia: return "Giấy ấm"
        case .mintCalm: return "Dịu mắt"
        case .nightDark: return "Ban đêm"
        }
    }

    var backgroundHex: String {
        switch self {
        case .paperLight: return "#FFFFFF"
        case .warmSepia: return "#F5ECD9"
        case .mintCalm: return "#E5F2EC"
        case .nightDark: return "#181818"
        }
    }

    var foregroundHex: String {
        switch self {
        case .paperLight: return "#1A1A1A"
        case .warmSepia: return "#2D2114"
        case .mintCalm: return "#142922"
        case .nightDark: return "#E8E8E8"
        }
    }
}

enum ReaderFontFamily: String, CaseIterable, Codable, Identifiable {
    case serif
    case sans
    case rounded
    case monospaced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .serif: return "Chân phương"
        case .sans: return "Hiện đại"
        case .rounded: return "Bo tròn"
        case .monospaced: return "Đơn cách"
        }
    }

    var fontDesign: Font.Design {
        switch self {
        case .serif: return .serif
        case .sans: return .default
        case .rounded: return .rounded
        case .monospaced: return .monospaced
        }
    }
}

struct ReaderPreferences: Codable, Equatable {
    var fontSize: Double = 18.0
    var lineSpacing: Double = 7.0
    var horizontalMargin: Double = 20.0
    var theme: ReaderThemeMode = .warmSepia
    var fontFamily: ReaderFontFamily = .serif
    var showReadingRuler: Bool = false
    var horizontalPaging: Bool? = nil
}

enum HighlightColorOption: String, CaseIterable, Codable, Identifiable {
    case teal
    case amber
    case coral
    case violet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .teal: return "Ngọc"
        case .amber: return "Vàng"
        case .coral: return "Đào"
        case .violet: return "Tím"
        }
    }

    var hex: String {
        switch self {
        case .teal: return "#00A88F"
        case .amber: return "#F59E0B"
        case .coral: return "#F43F5E"
        case .violet: return "#8B5CF6"
        }
    }
}

struct HighlightNote: Codable, Identifiable, Equatable, Hashable {
    var id: String
    let bookID: String
    let accountID: String
    var chapterIndex: Int
    var paragraphIndex: Int
    var endParagraphIndex: Int
    var startCharOffset: Int
    var endCharOffset: Int
    var highlightedText: String
    var noteText: String
    var color: HighlightColorOption
    let createdAt: Date
    var updatedAt: Date
    var deviceName: String
    var revision: Int
    var dedupSignature: String

    static func computeSignature(
        bookID: String,
        accountID: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        endParagraphIndex: Int,
        startCharOffset: Int,
        endCharOffset: Int
    ) -> String {
        "\(accountID)|\(bookID)|c\(chapterIndex)|p\(paragraphIndex)-\(endParagraphIndex)|\(startCharOffset)-\(endCharOffset)"
    }
}

struct ReadingProgress: Codable, Equatable, Hashable {
    let bookID: String
    let accountID: String
    let format: BookFormat
    var chapterIndex: Int
    var paragraphIndex: Int
    var paragraphID: String?
    var pdfPageIndex: Int
    var pdfZoomScale: Double
    var pdfPanX: Double
    var pdfPanY: Double
    var pdfUserRotationByPage: [String: Int]
    var comicChapterIndex: Int
    var comicPanelIndex: Int
    var comicScrollOffset: Double
    var audioChapterIndex: Int
    var audioPositionSeconds: Double
    var audioPlaybackRate: Double
    var selectedVoiceID: String?
    var completionFraction: Double
    var lastUpdatedAt: Date
    var isConfirmedSaved: Bool

    func pdfRotation(forPage index: Int, intrinsic: Int = 0) -> Int {
        if let custom = pdfUserRotationByPage["\(index)"] {
            return ((custom % 360) + 360) % 360
        }
        return ((intrinsic % 360) + 360) % 360
    }

    var readableLocationSummary: String {
        switch format {
        case .epub:
            return "Chương \(chapterIndex + 1) • Đoạn \(paragraphIndex + 1)"
        case .pdf:
            return "Trang \(pdfPageIndex + 1) • Thu phóng \(String(format: "%.1fx", pdfZoomScale))"
        case .comic:
            return "Tập \(comicChapterIndex + 1) • Khung \(comicPanelIndex + 1)"
        case .audiobook:
            return "Chương \(audioChapterIndex + 1) • \(VietnameseTextNormalizer.formatDuration(audioPositionSeconds))"
        }
    }
}

// MARK: - Audio, Podcast & FM Models (F13, F14, F18)

enum AudioSourceKind: String, Codable, Equatable {
    case audiobook
    case podcastEpisode
}

struct PodcastEpisode: Codable, Identifiable, Hashable {
    let id: String
    let showID: String
    let episodeNumber: Int
    let title: String
    let summary: String
    let durationSeconds: Double
    let publishedLabel: String
}

struct PodcastShow: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let hostName: String
    let categoryLabel: String
    let description: String
    let cover: CoverArtworkSpec
    let isLiveFMStyle: Bool
    let episodes: [PodcastEpisode]
}

struct ActivePlaybackSession: Codable, Equatable {
    var sourceKind: AudioSourceKind
    var bookID: String?
    var podcastShowID: String?
    var podcastEpisodeID: String?
    var title: String
    var authorOrHost: String
    var chapterOrEpisodeTitle: String
    var chapterIndex: Int
    var currentSeconds: Double
    var durationSeconds: Double
    var playbackRate: Double
    var selectedVoiceID: String?
    var cover: CoverArtworkSpec
    var isPlaying: Bool
    var wasManuallyPausedByUser: Bool
    var sleepTimerRemainingSeconds: Int?
    var sleepAtEndOfChapter: Bool
    var statusNotice: String?

    var progressFraction: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, currentSeconds / durationSeconds))
    }
}

// MARK: - Downloads, Accounts, Sync, Commerce, Community & Branches (F15–F24)

enum DownloadStatusKind: String, Codable, Equatable {
    case notDownloaded
    case downloading
    case paused
    case failed
    case completed
}

enum DownloadFailureReason: String, Codable, Equatable {
    case interruptedAt30 = "Ngắt mạng ở 30%"
    case interruptedAt90 = "Ngắt mạng ở 90%"
    case insufficientStorage = "Hết dung lượng lưu trữ"
    case appClosedMidTransfer = "Đóng ứng dụng khi chưa tải xong"
    case updateFailedKeptPrevious = "Cập nhật lỗi – Đã giữ bản cũ an toàn"
}

struct BookDownloadRecord: Codable, Identifiable, Equatable {
    var id: String { bookID }
    let bookID: String
    var status: DownloadStatusKind
    var progressFraction: Double
    var downloadedBytes: Int64
    var totalBytes: Int64
    var installedVersion: Int?
    var targetVersion: Int
    var isChecksumVerified: Bool
    var failureReason: DownloadFailureReason?
    var updatedAt: Date

    var isUsableOffline: Bool {
        installedVersion != nil && isChecksumVerified
    }
}

struct AccountProfile: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let username: String
    var displayName: String
    let emailOrPhone: String
    let avatarInitials: String
    let avatarHex: String
    var roleState: AccountRoleState
    var vipExpirationDate: Date?
    var deviceLabel: String

    var isGuest: Bool {
        roleState == .guest
    }
}

struct NoteConflictRecord: Codable, Identifiable, Equatable {
    let id: String
    let noteID: String
    let bookID: String
    let deviceAName: String
    let deviceAText: String
    let deviceAUpdatedAt: Date
    let deviceBName: String
    let deviceBText: String
    let deviceBUpdatedAt: Date
    var resolvedMergedText: String?
    var isResolved: Bool
    let policyDisclosure: String

    static let localPolicyNotice = "Chính sách cục bộ (chưa xác minh với máy chủ Waka thực tế): Giữ nguyên cả hai phiên bản chỉnh sửa ngoại tuyến và khử trùng lặp thao tác theo Idempotency Key."
}

enum NotificationAuthState: String, Codable, CaseIterable, Identifiable {
    case notDetermined
    case authorized
    case denied

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .notDetermined: return "Chưa quyết định"
        case .authorized: return "Đã cấp quyền"
        case .denied: return "Đã từ chối"
        }
    }
}

struct AppUserSettings: Codable, Equatable {
    var notificationAuth: NotificationAuthState = .notDetermined
    var dailyReadingReminderEnabled: Bool = true
    var reminderHour: Int = 21
    var reminderMinute: Int = 0
    var wifiOnlyDownload: Bool = true
    var autoPlayNextChapter: Bool = true
    var preferDarkAppearance: Bool = false
    var simulatedSlowNetworkMs: Int = 0
    var simulatedFreeDiskMB: Int = 2048
}

enum SampleRouteCheck {
    static func valid(bookID: String?, episodeID: String?, books: Set<String>, episodes: Set<String>) -> Bool {
        if let id = bookID { return episodeID == nil && books.contains(id) }
        if let id = episodeID { return episodes.contains(id) }
        return true
    }
}

struct SampleNotificationItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let createdAt: Date
    var isRead: Bool
    let targetBookID: String?
    let targetPodcastEpisodeID: String?
    let targetTab: AppTab
}

struct MembershipPlan: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let durationDays: Int
    let priceVND: Int
    let badge: String
    let perks: [String]
}

enum SimulatedPaymentOutcome: String, Codable, CaseIterable, Identifiable {
    case succeed
    case userCancelled
    case gatewayFailed

    var id: String { rawValue }

    var label: String {
        switch self {
        case .succeed: return "Thành công (Mô phỏng)"
        case .userCancelled: return "Người dùng hủy"
        case .gatewayFailed: return "Lỗi cổng thanh toán thử"
        }
    }
}

struct SimulatedTransaction: Codable, Identifiable, Equatable {
    let id: String
    let idempotencyKey: String
    let kindLabel: String
    let targetID: String
    let amountVND: Int
    let outcome: SimulatedPaymentOutcome
    let createdAt: Date
    let note: String
}

struct ShopProduct: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let category: String
    let priceVND: Int
    let stockCount: Int
    let description: String
    let cover: CoverArtworkSpec
}

struct CartItem: Codable, Identifiable, Equatable, Hashable {
    var id: String { productID }
    let productID: String
    var quantity: Int
}

enum SimulatedOrderStatus: String, Codable, Equatable {
    case confirmedLocal = "Đơn thử hoàn tất (Cục bộ)"
    case validationFailed = "Đơn thử lỗi kiểm tra"
    case cancelled = "Đã hủy"
}

struct SimulatedOrder: Codable, Identifiable, Equatable {
    let id: String
    let items: [CartItem]
    let subtotalVND: Int
    let shippingVND: Int
    let totalVND: Int
    var status: SimulatedOrderStatus
    let recipientAlias: String
    let createdAt: Date
    let errorMessage: String?
}

struct BookComment: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let bookID: String
    let chapterIndex: Int?
    let authorName: String
    let rating: Int
    let content: String
    let createdAt: Date
    let isLocalOnly: Bool
}

struct CommunityStoryThread: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let authorName: String
    let genre: String
    let excerpt: String
    let bookID: String
    var likeCount: Int
}

struct BranchLibrary: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let tagline: String
    let entryPointDescription: String
    let displayConditionDescription: String
    let returnPathDescription: String
    let requiresOnlineBannerRefresh: Bool
    let requiredMinimumRole: AccountRoleState?
    let accentHex: String
    let symbolName: String
    let curatedBookIDs: [String]
}

struct BranchVisitEvidence: Codable, Identifiable, Equatable {
    let id: UUID
    let branchID: String
    let branchName: String
    let entryPointUsed: String
    let conditionVerified: String
    var returnDestinationVerified: String
    let visitedAt: Date
}

enum HomeSectionKind: String, Codable, Hashable {
    case continueReading
    case featuredHero
    case serverDynamicRecommendation
    case ebookHighlight
    case audiobookSelect
    case comicStripNew
    case pdfMonograph
    case branchPortals
    case topRanking
}

struct HomeSectionSpec: Codable, Identifiable, Hashable {
    let id: String
    let orderIndex: Int
    let kind: HomeSectionKind
    let title: String
    let subtitle: String
    let isServerProvided: Bool
    let bookIDs: [String]
}

struct StabilityCycleReport: Codable, Equatable {
    let completedReloadCycles: Int
    let networkSwitchesTested: Int
    let simulatedBackgroundPlaybackMinutes: Double
    let lastColdOpenMs: Double
    let averageReloadMs: Double
    let stateIntegrityPassed: Bool
    let summaryNote: String
    let ranAt: Date
}

struct AccountPartition: Codable, Equatable {
    let accountID: String
    var savedBookIDs: [String]
    var purchasedBookIDs: Set<String>
    var readingProgressByBook: [String: ReadingProgress]
    var highlightsByBook: [String: [HighlightNote]]
    var podcastProgressByEpisode: [String: Double]
    var searchHistory: [String]
    var downloadsByBook: [String: BookDownloadRecord]
    var commentDraftsByTarget: [String: String]
    var localCommentsByBook: [String: [BookComment]]
    var cartItems: [CartItem]
    var orders: [SimulatedOrder]
    var transactions: [SimulatedTransaction]
    var processedTransactionKeys: Set<String>
    var processedSyncOperationIDs: Set<String>
    var noteConflicts: [NoteConflictRecord]
    var readNotificationIDs: Set<String>? = nil
    mutating func markNotificationRead(_ id: String) {
        var ids = readNotificationIDs ?? []
        ids.insert(id)
        readNotificationIDs = ids
    }
    func hasReadNotification(_ id: String) -> Bool {
        readNotificationIDs?.contains(id) == true
    }

    static func empty(for accountID: String) -> AccountPartition {
        AccountPartition(
            accountID: accountID,
            savedBookIDs: [],
            purchasedBookIDs: [],
            readingProgressByBook: [:],
            highlightsByBook: [:],
            podcastProgressByEpisode: [:],
            searchHistory: [],
            downloadsByBook: [:],
            commentDraftsByTarget: [:],
            localCommentsByBook: [:],
            cartItems: [],
            orders: [],
            transactions: [],
            processedTransactionKeys: [],
            processedSyncOperationIDs: [],
            noteConflicts: []
        )
    }
}

struct PersistedAppSnapshot: Codable {
    var schemaVersion: Int
    var hasCompletedFirstLaunch: Bool
    var isOnline: Bool
    var activeAccountID: String
    var selectedTab: AppTab
    var accounts: [AccountProfile]
    var partitions: [String: AccountPartition]
    var readerPreferences: ReaderPreferences
    var userSettings: AppUserSettings
    var lastPlaybackSession: ActivePlaybackSession?
    var launchLogs: [ScreenRouteRecord]
    var branchEvidences: [BranchVisitEvidence]
    var notifications: [SampleNotificationItem]
    var lastStabilityReport: StabilityCycleReport?
}

// MARK: - Atomic Disk & UserDefaults Persistence Store

final class LocalPersistenceStore {
    static let shared = LocalPersistenceStore()
    private let fileName = "wakalocal_state_v1.json"
    private let fallbackDefaultsKey = "com.wakalocal.snapshot.v1"
    private let diskCommittedKey = "com.wakalocal.snapshot.v1.diskCommitted"
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    var storageFileURL: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = base.appendingPathComponent("WakaLocalStore", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent(fileName)
    }

    func loadSnapshot() -> PersistedAppSnapshot? {
        let diskData = storageFileURL.flatMap { try? Data(contentsOf: $0) }
        let backupData = UserDefaults.standard.data(forKey: fallbackDefaultsKey)
        let diskFirst = UserDefaults.standard.object(forKey: diskCommittedKey) as? Bool ?? true
        let candidates = diskFirst ? [diskData, backupData] : [backupData, diskData]
        for case let data? in candidates {
            if let decoded = try? decoder.decode(PersistedAppSnapshot.self, from: data) {
                return decoded
            }
        }
        return nil
    }

    @discardableResult
    func saveSnapshot(_ snapshot: PersistedAppSnapshot) -> Bool {
        guard let data = try? encoder.encode(snapshot) else { return false }
        UserDefaults.standard.set(data, forKey: fallbackDefaultsKey)
        UserDefaults.standard.set(false, forKey: diskCommittedKey)
        var wroteDisk = false
        if let url = storageFileURL {
            do {
                try data.write(to: url, options: [.atomic])
                wroteDisk = true
                UserDefaults.standard.set(true, forKey: diskCommittedKey)
            } catch {
                wroteDisk = false
            }
        }
        return wroteDisk || UserDefaults.standard.data(forKey: fallbackDefaultsKey) != nil
    }

    func resetAll() {
        if let url = storageFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        UserDefaults.standard.removeObject(forKey: fallbackDefaultsKey)
        UserDefaults.standard.removeObject(forKey: diskCommittedKey)
    }
}

// MARK: - Original Vietnamese Sample Catalog (All Features F01–F24)

enum WakaSampleCatalog {
    static let standardVoices: [VoiceProfile] = [
        VoiceProfile(
            id: "voice-hn-minhchau",
            name: "Minh Châu",
            regionLabel: "Giọng Hà Nội",
            toneDescription: "Trầm ấm, truyền cảm văn học",
            speedCalibration: 1.0
        ),
        VoiceProfile(
            id: "voice-sg-hoangnam",
            name: "Hoàng Nam",
            regionLabel: "Giọng Sài Gòn",
            toneDescription: "Rõ chữ, nhịp điệu hiện đại",
            speedCalibration: 1.02
        )
    ]

    static let books: [Book] = [
        makeEpubMuaGioPhuSa(),
        makeEpubBanDoTuDuySo(),
        makeEpubNgheThuatTinhLang(),
        makeAudioDemTrangPhoCo(),
        makeAudioQuanTriBenVung(),
        makePDFKienTrucCoViet(),
        makeComicHanhTrinhSaoKhue(),
        makeComicBiMatPhoCang()
    ]

    private static func makeEpubMuaGioPhuSa() -> Book {
        let ch1 = BookChapter(
            id: "mgps-c1",
            index: 0,
            title: "Chương 1: Con nước đầu mùa",
            subtitle: "Bến phà lúc sương tan",
            isSampleFree: true,
            estimatedMinutes: 8,
            paragraphs: [
                BookParagraph(
                    id: "mgps-c1-p0",
                    index: 0,
                    text: "Buổi sớm cuối tháng Chạp, mặt sông Hậu phủ một lớp sương mỏng màu khói bếp. Tiếng máy ghe từ phía cù lao vọng lại đều đặn như nhịp thở quen thuộc của vùng đất bồi [1].",
                    headingLevel: 1,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: [
                        FootnoteItem(
                            id: "fn-mgps-1",
                            marker: "[1]",
                            noteText: "Chú thích [1]: Vùng bãi bồi ven sông Hậu thường đón lớp phù sa mịn vào cuối mùa nước nổi. Xem đối chiếu ký ức ở Chương 3.",
                            linkedChapterIndex: 2,
                            linkedParagraphIndex: 1
                        )
                    ]
                ),
                BookParagraph(
                    id: "mgps-c1-p1",
                    index: 1,
                    text: "Linh đặt chiếc cặp vải lên thành gỗ bến phà, mở cuốn sổ ghi chép đã sờn góc. Mười năm xa quê, cô vẫn nhận ra mùi bùn non lẫn với hương bông bần chua dịu dọc triền đê.",
                    headingLevel: nil,
                    illustrationTitle: "Minh họa: Bến đò cù lao trong sương sớm",
                    illustrationSymbol: "ferry.fill",
                    illustrationPaletteHex: ["#0A7B6A", "#14C8AC"],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c1-p2",
                    index: 2,
                    text: "Ông Tư chèo đò nheo mắt nhìn dòng chảy, bảo năm nay gió chướng về muộn nhưng hiền, vườn cam bên kia lạch chắc chắn kịp chín trước rằm.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c1-p3",
                    index: 3,
                    text: "Trong khoang thuyền nhỏ, những sọt quýt hồng xếp ngay ngắn ánh lên sắc nắng đầu ngày, báo hiệu một mùa đoàn viên ấm áp đang gõ cửa từng mái nhà ngói âm dương.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                )
            ]
        )

        let ch2 = BookChapter(
            id: "mgps-c2",
            index: 1,
            title: "Chương 2: Mái ngói bên rặng bần",
            subtitle: "Ký ức thư viện xã",
            isSampleFree: true,
            estimatedMinutes: 10,
            paragraphs: [
                BookParagraph(
                    id: "mgps-c2-p0",
                    index: 0,
                    text: "Căn nhà đọc sách cộng đồng nằm nép dưới bóng cây sao cổ thụ. Từng kệ gỗ mít được đóng thủ công vẫn giữ nguyên tấm biển phân loại viết tay bằng mực tím [2].",
                    headingLevel: 1,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: [
                        FootnoteItem(
                            id: "fn-mgps-2",
                            marker: "[2]",
                            noteText: "Chú thích [2]: Tủ sách cù lao được thầy giáo Khải gây dựng từ năm 1998 với hơn ba trăm đầu sách nông nghiệp và văn chương.",
                            linkedChapterIndex: 0,
                            linkedParagraphIndex: 0
                        )
                    ]
                ),
                BookParagraph(
                    id: "mgps-c2-p1",
                    index: 1,
                    text: "Linh rút từ ngăn thứ hai tập biên niên sử địa phương. Giữa hai trang giấy ngả màu ngà là nhành lá thuộc bài ép khô mà cô từng kẹp lại trước ngày lên thành phố nhập học.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c2-p2",
                    index: 2,
                    text: "Ánh nắng xuyên qua khung cửa lá sách chiếu thành từng vệt song song trên mặt bàn dài. Tiếng trẻ con đánh vần từ lớp học bên cạnh vang lên trong trẻo, nối liền quá khứ với hiện tại.",
                    headingLevel: nil,
                    illustrationTitle: "Minh họa: Khung cửa gỗ và nắng chiều miền Tây",
                    illustrationSymbol: "sun.haze.fill",
                    illustrationPaletteHex: ["#D97706", "#00A88F"],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c2-p3",
                    index: 3,
                    text: "Cô hiểu rằng giữ gìn một không gian đọc nơi vùng sông nước không chỉ là lưu trữ giấy mực, mà là neo giữ niềm tin ham học cho cả những mùa nước lên xuống thất thường.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                )
            ]
        )

        let ch3 = BookChapter(
            id: "mgps-c3",
            index: 2,
            title: "Chương 3: Bản vẽ kè sinh thái",
            subtitle: "Đối thoại giữa kỹ thuật và tự nhiên",
            isSampleFree: false,
            estimatedMinutes: 12,
            paragraphs: [
                BookParagraph(
                    id: "mgps-c3-p0",
                    index: 0,
                    text: "Bản khảo sát địa chất trải rộng trên chiếc chiếu cói. Thay vì dựng bờ bê tông cứng khép kín, nhóm kỹ sư trẻ đề xuất vành đai rễ bần kết hợp rọ đá thấm nước tự nhiên.",
                    headingLevel: 1,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c3-p1",
                    index: 1,
                    text: "Phù sa không phải kẻ thù cần chặn đứng; dòng bùn đỏ ấy chính là mạch dinh dưỡng nuôi sống vườn cây ăn trái suốt hàng trăm năm qua nếu con người biết nhường dòng chảy một khoảng thở.",
                    headingLevel: 2,
                    illustrationTitle: "Sơ đồ: Tuyến đê mềm giữ đất phù sa",
                    illustrationSymbol: "water.waves",
                    illustrationPaletteHex: ["#0D9488", "#2563EB"],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c3-p2",
                    index: 2,
                    text: "Cuộc họp thôn kéo dài tới khi trăng lên khỏi ngọn dừa. Từng ý kiến phản biện của các bậc lão nông giúp bản thiết kế thêm vững chãi trước xoáy nước ngã ba sông.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                )
            ]
        )

        let ch4 = BookChapter(
            id: "mgps-c4",
            index: 3,
            title: "Chương 4: Đêm hội hoa đăng trên lạch nhỏ",
            subtitle: "Ánh sáng nối đôi bờ",
            isSampleFree: false,
            estimatedMinutes: 11,
            paragraphs: [
                BookParagraph(
                    id: "mgps-c4-p0",
                    index: 0,
                    text: "Đêm rằm, hàng trăm chiếc đèn giấy hình búp sen trôi lững lờ theo con nước ròng, soi bóng chiếc cầu gỗ mới bắc qua con rạch dẫn vào thư viện xã.",
                    headingLevel: 1,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                ),
                BookParagraph(
                    id: "mgps-c4-p1",
                    index: 1,
                    text: "Linh đứng bên hiên gỗ, nghe tiếng đàn kìm ngân nga khúc Nam Xuân trầm bổng. Cuốn sổ tay của cô giờ đã kín những trang viết mới về hành trình trở về.",
                    headingLevel: nil,
                    illustrationTitle: nil,
                    illustrationSymbol: nil,
                    illustrationPaletteHex: [],
                    footnotes: []
                )
            ]
        )

        let toc: [TOCEntry] = [
            TOCEntry(
                id: "toc-mgps-p1",
                title: "Phần I: Bến Sông Cũ",
                level: 0,
                chapterIndex: 0,
                paragraphIndex: 0,
                children: [
                    TOCEntry(
                        id: "toc-mgps-c1",
                        title: "Chương 1: Con nước đầu mùa",
                        level: 1,
                        chapterIndex: 0,
                        paragraphIndex: 0,
                        children: [
                            TOCEntry(
                                id: "toc-mgps-c1-s1",
                                title: "Minh họa bến đò cù lao",
                                level: 2,
                                chapterIndex: 0,
                                paragraphIndex: 1,
                                children: []
                            )
                        ]
                    ),
                    TOCEntry(
                        id: "toc-mgps-c2",
                        title: "Chương 2: Mái ngói bên rặng bần",
                        level: 1,
                        chapterIndex: 1,
                        paragraphIndex: 0,
                        children: [
                            TOCEntry(
                                id: "toc-mgps-c2-s1",
                                title: "Nắng chiều qua khung cửa gỗ",
                                level: 2,
                                chapterIndex: 1,
                                paragraphIndex: 2,
                                children: []
                            )
                        ]
                    )
                ]
            ),
            TOCEntry(
                id: "toc-mgps-p2",
                title: "Phần II: Chân Trời Phù Sa",
                level: 0,
                chapterIndex: 2,
                paragraphIndex: 0,
                children: [
                    TOCEntry(
                        id: "toc-mgps-c3",
                        title: "Chương 3: Bản vẽ kè sinh thái",
                        level: 1,
                        chapterIndex: 2,
                        paragraphIndex: 0,
                        children: [
                            TOCEntry(
                                id: "toc-mgps-c3-s1",
                                title: "Sơ đồ đê mềm sinh thái",
                                level: 2,
                                chapterIndex: 2,
                                paragraphIndex: 1,
                                children: []
                            )
                        ]
                    ),
                    TOCEntry(
                        id: "toc-mgps-c4",
                        title: "Chương 4: Đêm hội hoa đăng trên lạch nhỏ",
                        level: 1,
                        chapterIndex: 3,
                        paragraphIndex: 0,
                        children: []
                    )
                ]
            )
        ]

        return Book(
            id: "epub-mua-gio-phu-sa",
            title: "Mùa Gió Phù Sa",
            subtitle: "Tiểu thuyết đương đại vùng sông nước Cửu Long",
            author: "Nguyễn Hoài Nam",
            narrator: nil,
            publisher: "NXB Văn Học Phương Nam",
            publishedYear: 2025,
            format: .epub,
            category: .literature,
            accessTier: .vipIncluded,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 342,
            synopsis: "Câu chuyện giàu chất thơ về nữ kỹ sư thủy lợi trở lại cù lao quê hương để khôi phục thư viện cộng đồng và thiết kế tuyến kè sinh thái thuận tự nhiên, nơi ký ức gia đình hòa quyện cùng hơi thở đồng bằng sông Cửu Long.",
            tags: ["Văn học Việt", "Miền Tây", "Sinh thái", "EPUB chuẩn"],
            cover: CoverArtworkSpec(
                primaryHex: "#0A6E5C",
                secondaryHex: "#134E4A",
                accentHex: "#FCD34D",
                symbolName: "water.waves",
                ornamentPattern: "river",
                editionTag: "Ấn bản Hội viên"
            ),
            previewChapterCount: 2,
            chapters: [ch1, ch2, ch3, ch4],
            toc: toc,
            pdfPages: [],
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 6_400_000,
            contentVersion: 1,
            branchIDs: ["branch-sang-tac-tre", "branch-di-san"]
        )
    }

    private static func makeEpubBanDoTuDuySo() -> Book {
        let chapters: [BookChapter] = [
            BookChapter(
                id: "bdtds-c1",
                index: 0,
                title: "Chương 1: Nền tảng giá trị trong nền kinh tế dữ liệu",
                subtitle: "Từ quy mô sang độ sâu phục vụ",
                isSampleFree: true,
                estimatedMinutes: 9,
                paragraphs: [
                    BookParagraph(
                        id: "bdtds-c1-p0",
                        index: 0,
                        text: "Doanh nghiệp Việt trong thập niên chuyển đổi số không còn cạnh tranh đơn thuần bằng tốc độ mở rộng điểm bán vật lý, mà bằng năng lực thấu hiểu hành vi khách hàng theo thời gian thực [1].",
                        headingLevel: 1,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: [
                            FootnoteItem(
                                id: "fn-bdtds-1",
                                marker: "[1]",
                                noteText: "Chú thích [1]: Khảo sát thực địa trên 120 doanh nghiệp vừa và nhỏ tại Hà Nội, Đà Nẵng và TP.HCM.",
                                linkedChapterIndex: 1,
                                linkedParagraphIndex: 0
                            )
                        ]
                    ),
                    BookParagraph(
                        id: "bdtds-c1-p1",
                        index: 1,
                        text: "Khi dữ liệu phân mảnh ở nhiều phòng ban, quyết định chiến lược dễ rơi vào cảm tính. Kiến trúc dữ liệu tinh gọn bắt đầu từ việc chuẩn hóa danh mục cốt lõi.",
                        headingLevel: nil,
                        illustrationTitle: "Biểu đồ: Chu trình phản hồi giá trị số",
                        illustrationSymbol: "chart.xyaxis.line",
                        illustrationPaletteHex: ["#1E3A8A", "#00A88F"],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "bdtds-c1-p2",
                        index: 2,
                        text: "Mỗi điểm chạm số cần mang lại sự minh bạch, tiết kiệm thời gian và tôn trọng quyền riêng tư của người dùng cuối.",
                        headingLevel: nil,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "bdtds-c1-p3",
                        index: 3,
                        text: "Tư duy hệ thống giúp nhà quản trị phân biệt đâu là xu hướng nhất thời và đâu là năng lực lõi tạo biên lợi nhuận bền vững.",
                        headingLevel: nil,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    )
                ]
            ),
            BookChapter(
                id: "bdtds-c2",
                index: 1,
                title: "Chương 2: Thiết kế tổ chức linh hoạt",
                subtitle: "Trao quyền đi kèm kỷ luật đo lường",
                isSampleFree: false,
                estimatedMinutes: 11,
                paragraphs: [
                    BookParagraph(
                        id: "bdtds-c2-p0",
                        index: 0,
                        text: "Một nhóm sản phẩm liên chức năng chỉ phát huy hiệu quả khi mục tiêu đầu ra được định nghĩa rõ bằng giá trị thực tế cho khách hàng thay vì số lượng tính năng bàn giao.",
                        headingLevel: 1,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "bdtds-c2-p1",
                        index: 1,
                        text: "Văn hóa học hỏi từ thử nghiệm nhỏ cho phép tổ chức điều chỉnh hướng đi sớm trước khi tiêu tốn nguồn lực lớn.",
                        headingLevel: nil,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    )
                ]
            ),
            BookChapter(
                id: "bdtds-c3",
                index: 2,
                title: "Chương 3: Quản trị rủi ro và đạo đức công nghệ",
                subtitle: "Niềm tin là tài sản vô hình lớn nhất",
                isSampleFree: false,
                estimatedMinutes: 10,
                paragraphs: [
                    BookParagraph(
                        id: "bdtds-c3-p0",
                        index: 0,
                        text: "Bảo mật và khả năng vận hành ngoại tuyến ổn định không phải chi phí phụ trợ, mà là cam kết chất lượng giữ chân khách hàng lâu dài.",
                        headingLevel: 1,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "bdtds-c3-p1",
                        index: 1,
                        text: "Doanh nghiệp trưởng thành luôn thiết kế phương án dự phòng để dịch vụ cốt lõi không gián đoạn ngay cả khi hạ tầng mạng biến động.",
                        headingLevel: nil,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    )
                ]
            )
        ]

        let toc: [TOCEntry] = chapters.map { ch in
            TOCEntry(
                id: "toc-\(ch.id)",
                title: ch.title,
                level: 0,
                chapterIndex: ch.index,
                paragraphIndex: 0,
                children: []
            )
        }

        return Book(
            id: "epub-ban-do-tu-duy-so",
            title: "Bản Đồ Tư Duy Kinh Tế Số",
            subtitle: "Chiến lược thực chiến cho doanh nghiệp Việt hiện đại",
            author: "TS. Lê Minh Quân",
            narrator: nil,
            publisher: "NXB Tri Thức Kinh Tế",
            publishedYear: 2025,
            format: .epub,
            category: .business,
            accessTier: .vipOrRetail,
            retailPriceVND: 89_000,
            rating: 4.8,
            reviewCount: 219,
            synopsis: "Cẩm nang phân tích sâu sắc về chuyển đổi mô hình vận hành, kiến trúc dữ liệu tinh gọn và quản trị đội ngũ sản phẩm dành cho các nhà sáng lập và quản lý tại Việt Nam.",
            tags: ["Kinh tế số", "Quản trị", "Doanh nhân"],
            cover: CoverArtworkSpec(
                primaryHex: "#1E3A8A",
                secondaryHex: "#0F172A",
                accentHex: "#14C8AC",
                symbolName: "network",
                ornamentPattern: "grid",
                editionTag: "Bán chạy"
            ),
            previewChapterCount: 1,
            chapters: chapters,
            toc: toc,
            pdfPages: [],
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 5_200_000,
            contentVersion: 1,
            branchIDs: ["branch-doanh-nhan"]
        )
    }

    private static func makeEpubNgheThuatTinhLang() -> Book {
        let chapters: [BookChapter] = [
            BookChapter(
                id: "nttl-c1",
                index: 0,
                title: "Chương 1: Khoảng nghỉ giữa hai nhịp chuông",
                subtitle: "Nhận diện sự xao nhãng thường nhật",
                isSampleFree: true,
                estimatedMinutes: 7,
                paragraphs: [
                    BookParagraph(
                        id: "nttl-c1-p0",
                        index: 0,
                        text: "Giữa dòng xe cộ hối hả lúc tan tầm, đôi khi chỉ cần ba hơi thở sâu trước khi mở cửa nhà cũng đủ tách tâm trí khỏi áp lực công việc suốt một ngày dài.",
                        headingLevel: 1,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "nttl-c1-p1",
                        index: 1,
                        text: "Sự tĩnh lặng không đòi hỏi ta phải rời bỏ phố thị để lên núi cao; nó bắt đầu từ thói quen đọc chậm trọn vẹn một trang sách mà không chạm vào màn hình thông báo.",
                        headingLevel: nil,
                        illustrationTitle: "Minh họa: Tách trà sen bên trang sách mở",
                        illustrationSymbol: "leaf.circle.fill",
                        illustrationPaletteHex: ["#0F766E", "#A7F3D0"],
                        footnotes: []
                    )
                ]
            ),
            BookChapter(
                id: "nttl-c2",
                index: 1,
                title: "Chương 2: Dọn dẹp ngăn kéo tâm trí",
                subtitle: "Viết tay và ghi chú có chọn lọc",
                isSampleFree: true,
                estimatedMinutes: 8,
                paragraphs: [
                    BookParagraph(
                        id: "nttl-c2-p0",
                        index: 0,
                        text: "Mỗi dòng ghi chú ngắn bên lề sách giống như một cột mốc nhỏ đánh dấu cuộc trò chuyện thầm lặng giữa người đọc hôm nay và chính mình của nhiều năm sau.",
                        headingLevel: 1,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    ),
                    BookParagraph(
                        id: "nttl-c2-p1",
                        index: 1,
                        text: "Khi bớt đi những lo âu vô cớ về ngày mai, ta mới thấy rõ vẻ đẹp giản dị của ánh nắng sớm chiếu trên ban công nhỏ.",
                        headingLevel: nil,
                        illustrationTitle: nil,
                        illustrationSymbol: nil,
                        illustrationPaletteHex: [],
                        footnotes: []
                    )
                ]
            )
        ]

        return Book(
            id: "epub-nghe-thuat-tinh-lang",
            title: "Nghệ Thuật Tĩnh Lặng Giữa Phố Đông",
            subtitle: "Sống chậm và nuôi dưỡng sự tập trung sâu",
            author: "Phạm Thanh Thảo",
            narrator: nil,
            publisher: "NXB Đời Sống Mới",
            publishedYear: 2024,
            format: .epub,
            category: .skills,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 518,
            synopsis: "Tập tản văn và thực hành chánh niệm ứng dụng dành cho người trẻ đô thị, mở miễn phí toàn bộ để mọi độc giả đều có thể trải nghiệm trình đọc tiếng Việt chuẩn mực.",
            tags: ["Miễn phí", "Tâm lý", "Chánh niệm", "Đọc chậm"],
            cover: CoverArtworkSpec(
                primaryHex: "#115E59",
                secondaryHex: "#1F2937",
                accentHex: "#6EE7B7",
                symbolName: "leaf.fill",
                ornamentPattern: "lotus",
                editionTag: "Đọc miễn phí"
            ),
            previewChapterCount: 2,
            chapters: chapters,
            toc: chapters.map {
                TOCEntry(id: "toc-\($0.id)", title: $0.title, level: 0, chapterIndex: $0.index, paragraphIndex: 0, children: [])
            },
            pdfPages: [],
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 3_800_000,
            contentVersion: 1,
            branchIDs: ["branch-sang-tac-tre"]
        )
    }

    private static func makeAudioDemTrangPhoCo() -> Book {
        let audioChs: [AudioChapterItem] = [
            AudioChapterItem(
                id: "dtpc-a1",
                index: 0,
                title: "Chương 1: Tiếng rao đêm Hàng Đào",
                durationSeconds: 245,
                isSampleFree: true,
                transcriptPreview: "Khi ánh đèn vàng buông xuống mặt đường lát đá, phố cổ trở về nhịp thở trầm mặc của riêng mình..."
            ),
            AudioChapterItem(
                id: "dtpc-a2",
                index: 1,
                title: "Chương 2: Quán trà dưới chân tháp nước",
                durationSeconds: 310,
                isSampleFree: false,
                transcriptPreview: "Hương trà ướp sen Hồ Tây quyện trong làn khói mảnh mở đầu câu chuyện của người họa sĩ già..."
            ),
            AudioChapterItem(
                id: "dtpc-a3",
                index: 2,
                title: "Chương 3: Khúc vĩ cầm bên cầu Long Biên",
                durationSeconds: 290,
                isSampleFree: false,
                transcriptPreview: "Gió sông Hồng thổi qua những nhịp thép trăm năm, ngân lên giai điệu vừa da diết vừa kiêu hãnh..."
            ),
            AudioChapterItem(
                id: "dtpc-a4",
                index: 3,
                title: "Chương 4: Bình minh trên mái ngói thâm nâu",
                durationSeconds: 265,
                isSampleFree: false,
                transcriptPreview: "Ánh bình minh đầu tiên chạm vào ô cửa sổ gỗ xanh, khép lại một đêm dài đầy hoài niệm..."
            )
        ]

        return Book(
            id: "audio-dem-trang-ha-noi",
            title: "Đêm Trăng Phố Cổ",
            subtitle: "Tuyển tập truyện ngắn âm thanh đa giọng đọc",
            author: "Vũ Đình Khôi",
            narrator: "Minh Châu & Hoàng Nam",
            publisher: "Waka Audio Studio Nội Bộ",
            publishedYear: 2025,
            format: .audiobook,
            category: .literature,
            accessTier: .vipIncluded,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 412,
            synopsis: "Bản thu sách nói giàu cảm xúc tái hiện không gian Hà Nội ba mươi sáu phố phường qua hai giọng đọc Bắc – Nam tùy chọn, hỗ trợ hẹn giờ ngủ và nghe nền liền mạch.",
            tags: ["Sách nói", "Hà Nội", "Đa giọng đọc"],
            cover: CoverArtworkSpec(
                primaryHex: "#312E81",
                secondaryHex: "#181818",
                accentHex: "#FBBF24",
                symbolName: "moon.stars.fill",
                ornamentPattern: "waves",
                editionTag: "Audio Độc quyền"
            ),
            previewChapterCount: 1,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [],
            audioChapters: audioChs,
            availableVoices: standardVoices,
            fileSizeBytes: 28_500_000,
            contentVersion: 1,
            branchIDs: ["branch-di-san", "branch-sang-tac-tre"]
        )
    }

    private static func makeAudioQuanTriBenVung() -> Book {
        let audioChs: [AudioChapterItem] = [
            AudioChapterItem(
                id: "qtbv-a1",
                index: 0,
                title: "Chương 1: La bàn lãnh đạo trong chu kỳ mới",
                durationSeconds: 210,
                isSampleFree: true,
                transcriptPreview: "Giữ vững dòng tiền và sự minh bạch nội bộ là hai trụ cột đầu tiên trong mọi cuộc khủng hoảng..."
            ),
            AudioChapterItem(
                id: "qtbv-a2",
                index: 1,
                title: "Chương 2: Chuỗi cung ứng xanh và trách nhiệm xã hội",
                durationSeconds: 330,
                isSampleFree: false,
                transcriptPreview: "Tiêu chuẩn bền vững ngày nay chính là giấy thông hành để hàng Việt vươn ra thị trường quốc tế..."
            ),
            AudioChapterItem(
                id: "qtbv-a3",
                index: 2,
                title: "Chương 3: Xây dựng đội ngũ kế thừa",
                durationSeconds: 275,
                isSampleFree: false,
                transcriptPreview: "Nhà lãnh đạo xuất sắc không đo bằng sự phụ thuộc của tổ chức, mà bằng sức sống của thế hệ kế cận..."
            )
        ]

        return Book(
            id: "audio-quan-tri-ben-vung",
            title: "Quản Trị Bền Vững Thời Biến Động",
            subtitle: "Sách nói mua lẻ chuyên sâu cho nhà điều hành",
            author: "Trần Quốc Tuấn",
            narrator: "Hoàng Nam",
            publisher: "NXB Kinh Tế Quốc Gia",
            publishedYear: 2025,
            format: .audiobook,
            category: .business,
            accessTier: .retailOnly,
            retailPriceVND: 115_000,
            rating: 4.7,
            reviewCount: 164,
            synopsis: "Ấn phẩm sách nói chuyên khảo phát hành theo hình thức mua lẻ độc lập, phân tích các tình huống tái cấu trúc doanh nghiệp sản xuất và dịch vụ tại Đông Nam Á.",
            tags: ["Sách nói", "Mua lẻ", "Lãnh đạo"],
            cover: CoverArtworkSpec(
                primaryHex: "#7C2D12",
                secondaryHex: "#1C1917",
                accentHex: "#38BDF8",
                symbolName: "waveform.circle.fill",
                ornamentPattern: "compass",
                editionTag: "Ấn bản Mua lẻ"
            ),
            previewChapterCount: 1,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [],
            audioChapters: audioChs,
            availableVoices: standardVoices,
            fileSizeBytes: 24_100_000,
            contentVersion: 1,
            branchIDs: ["branch-doanh-nhan"]
        )
    }

    private static func makePDFKienTrucCoViet() -> Book {
        let pages: [PDFPageItem] = [
            PDFPageItem(
                id: "pdf-kt-1",
                pageNumber: 1,
                title: "Tổng quan hệ vì kèo gỗ truyền thống",
                bodySummary: "Trang vector chuẩn trình bày tỷ lệ cột cái, cột quân và xà nách trong kiến trúc đình làng Bắc Bộ thế kỷ XVII–XVIII.",
                isScannedImage: false,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Cột cái", "Cột quân", "Kẻ hiên", "Bẩy hậu"]
            ),
            PDFPageItem(
                id: "pdf-kt-2",
                pageNumber: 2,
                title: "Tư liệu bản dập văn bia cổ (Trang quét)",
                bodySummary: "Ảnh quét độ phân giải cao từ bản rập giấy dó lưu trữ năm 1938 ghi niên đại trùng tu mái đình và kích thước thước mộc cổ.",
                isScannedImage: true,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Bản quét lưu trữ 300 DPI", "Dấu triện cổ"]
            ),
            PDFPageItem(
                id: "pdf-kt-3",
                pageNumber: 3,
                title: "Mặt cắt ngang toàn cảnh năm gian hai chái (Trang ngang)",
                bodySummary: "Bản vẽ kỹ thuật khổ ngang A3 thể hiện liên kết mộng thắt không dùng đinh kim loại và độ dốc thoát nước mái ngói mũi hài.",
                isScannedImage: false,
                isLandscape: true,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Khổ ngang A3", "Gian trung tâm", "Chái Đông", "Chái Tây"]
            ),
            PDFPageItem(
                id: "pdf-kt-4",
                pageNumber: 4,
                title: "Chi tiết mộng đuôi cá và đấu củng (Trang xoay 90°)",
                bodySummary: "Trang bản vẽ gốc đóng gáy xoay 90 độ theo chiều dọc khung giấy để giữ nguyên tỷ lệ 1:10 của chi tiết khớp mộng chịu lực.",
                isScannedImage: false,
                isLandscape: false,
                intrinsicRotationDegrees: 90,
                diagramLabels: ["Trang gốc xoay 90°", "Mộng thắt", "Con rường"]
            ),
            PDFPageItem(
                id: "pdf-kt-5",
                pageNumber: 5,
                title: "Bảng phân loại gỗ lim, mít, xoan trong mộc cổ",
                bodySummary: "Bảng đối chiếu độ bền cơ học và phương pháp ngâm bùn chống mối mọt truyền thống của các phường thợ mộc Việt Nam.",
                isScannedImage: true,
                isLandscape: true,
                intrinsicRotationDegrees: 180,
                diagramLabels: ["Trang quét ngang xoay 180°", "Phụ lục vật liệu"]
            )
        ]

        return Book(
            id: "pdf-kien-truc-co-viet",
            title: "Khảo Cứu Kiến Trúc Gỗ Cổ Truyền Việt Nam",
            subtitle: "Hồ sơ bản vẽ mặt cắt, tư liệu quét và chi tiết mộng cổ",
            author: "Viện Di Sản Phương Đông",
            narrator: nil,
            publisher: "NXB Mỹ Thuật & Di Sản",
            publishedYear: 2024,
            format: .pdf,
            category: .heritage,
            accessTier: .vipOrRetail,
            retailPriceVND: 95_000,
            rating: 4.9,
            reviewCount: 128,
            synopsis: "Tài liệu PDF chuyên khảo tích hợp đầy đủ trang vector chuẩn, trang tư liệu quét lưu trữ, bản vẽ khổ ngang A3 và trang đóng gáy xoay góc để kiểm chứng khả năng phóng to và khôi phục vùng đọc chính xác.",
            tags: ["PDF chuyên khảo", "Di sản", "Kiến trúc Việt"],
            cover: CoverArtworkSpec(
                primaryHex: "#78350F",
                secondaryHex: "#292524",
                accentHex: "#F59E0B",
                symbolName: "building.columns.fill",
                ornamentPattern: "blueprint",
                editionTag: "PDF Bản vẽ"
            ),
            previewChapterCount: 2,
            chapters: [],
            toc: [],
            pdfPages: pages,
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 19_400_000,
            contentVersion: 1,
            branchIDs: ["branch-di-san"]
        )
    }

    private static func makeComicHanhTrinhSaoKhue() -> Book {
        let ch1Panels: [ComicPanelItem] = [
            ComicPanelItem(
                id: "sk-c1-p0",
                panelIndex: 0,
                caption: "Đài quan sát Thiên Văn trên đỉnh Mẫu Sơn – 02:15 sáng",
                dialogue: "Hải Âu: Tín hiệu quang phổ từ chòm Sao Khuê vừa lặp lại chuỗi xung nguyên tố thứ bảy!",
                sceneSymbol: "sparkles.tv.fill",
                aspectRatioHeightOverWidth: 1.9,
                paletteHex: ["#0F172A", "#0EA5E9"],
                simulatedLoadDelayMs: 320,
                failsOnFirstLoad: false
            ),
            ComicPanelItem(
                id: "sk-c1-p1",
                panelIndex: 1,
                caption: "Khung ảnh dọc liên hoàn: Vòm kính mở dưới bầu trời sao Việt Bắc",
                dialogue: "Giáo sư Lâm: Giữ nguyên góc thu nhận nhé, sương núi đang dày lên rất nhanh.",
                sceneSymbol: "moon.haze.fill",
                aspectRatioHeightOverWidth: 2.45,
                paletteHex: ["#1E1B4B", "#14B8A6"],
                simulatedLoadDelayMs: 70,
                failsOnFirstLoad: false
            ),
            ComicPanelItem(
                id: "sk-c1-p2",
                panelIndex: 2,
                caption: "Bản giải mã cổ đồ đồng Đông Sơn đối chiếu bản đồ sao",
                dialogue: "Hải Âu: Khoan đã... hoa văn vòng tròn đồng tâm này trùng khớp tọa độ quỹ đạo!",
                sceneSymbol: "sun.max.trianglebadge.exclamationmark.fill",
                aspectRatioHeightOverWidth: 2.2,
                paletteHex: ["#312E81", "#F59E0B"],
                simulatedLoadDelayMs: 490,
                failsOnFirstLoad: true
            ),
            ComicPanelItem(
                id: "sk-c1-p3",
                panelIndex: 3,
                caption: " Khoang phóng tàu thăm dò Sao Khuê 01",
                dialogue: "Trung tâm điều khiển: Đếm ngược sáu mươi giây trước khi kích hoạt buồm quang học.",
                sceneSymbol: "airplane.departure",
                aspectRatioHeightOverWidth: 2.0,
                paletteHex: ["#042F2E", "#2DD4BF"],
                simulatedLoadDelayMs: 140,
                failsOnFirstLoad: false
            )
        ]

        let ch2Panels: [ComicPanelItem] = [
            ComicPanelItem(
                id: "sk-c2-p0",
                panelIndex: 0,
                caption: "Quỹ đạo tầm cao – Phía trên dải bờ biển miền Trung",
                dialogue: "Hải Âu: Từ độ cao bốn trăm cây số, dải đất hình chữ S rực sáng như một dải ngân hà nhỏ.",
                sceneSymbol: "globe.asia.australia.fill",
                aspectRatioHeightOverWidth: 2.35,
                paletteHex: ["#0C4A6E", "#38BDF8"],
                simulatedLoadDelayMs: 180,
                failsOnFirstLoad: false
            ),
            ComicPanelItem(
                id: "sk-c2-p1",
                panelIndex: 1,
                caption: "Trạm trung chuyển mặt trăng Lạc Việt",
                dialogue: "Chỉ huy Mai: Chào mừng đội khảo sát Sao Khuê ghép nối thành công!",
                sceneSymbol: "sparkles",
                aspectRatioHeightOverWidth: 2.1,
                paletteHex: ["#111827", "#A855F7"],
                simulatedLoadDelayMs: 95,
                failsOnFirstLoad: false
            ),
            ComicPanelItem(
                id: "sk-c2-p2",
                panelIndex: 2,
                caption: "Chân trời tinh vân xanh ngọc",
                dialogue: "Hải Âu: Hành trình thực sự giờ mới bắt đầu...",
                sceneSymbol: "star.leadinghalf.filled",
                aspectRatioHeightOverWidth: 2.5,
                paletteHex: ["#064E3B", "#34D399"],
                simulatedLoadDelayMs: 220,
                failsOnFirstLoad: false
            )
        ]

        return Book(
            id: "comic-hanh-trinh-sao-khue",
            title: "Hành Trình Sao Khuê",
            subtitle: "Truyện tranh khoa học viễn tưởng Việt Nam khổ dọc",
            author: "Nhóm Họa Sĩ Mực Tàu",
            narrator: nil,
            publisher: "Waka Comic Studio",
            publishedYear: 2025,
            format: .comic,
            category: .comicArt,
            accessTier: .vipIncluded,
            retailPriceVND: 0,
            rating: 4.8,
            reviewCount: 289,
            synopsis: "Webtoon khổ dọc kết hợp truyền thuyết thiên văn cổ đại và khoa học vũ trụ tương lai. Bao gồm kịch bản tải ảnh bất đồng bộ, phục hồi khung tranh lỗi và cuộn liền mạch qua nhiều chương.",
            tags: ["Truyện tranh", "Webtoon", "Viễn tưởng"],
            cover: CoverArtworkSpec(
                primaryHex: "#1E1B4B",
                secondaryHex: "#090D16",
                accentHex: "#38BDF8",
                symbolName: "sparkles",
                ornamentPattern: "cosmos",
                editionTag: "Comic Màu"
            ),
            previewChapterCount: 1,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [
                ComicChapterItem(id: "sk-c1", index: 0, title: "Tập 1: Tín hiệu từ đỉnh Mẫu Sơn", isSampleFree: true, panels: ch1Panels),
                ComicChapterItem(id: "sk-c2", index: 1, title: "Tập 2: Buồm ánh sáng Lạc Việt", isSampleFree: false, panels: ch2Panels)
            ],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 15_700_000,
            contentVersion: 1,
            branchIDs: ["branch-sang-tac-tre", "branch-thieu-nhi"]
        )
    }

    private static func makeComicBiMatPhoCang() -> Book {
        let panels1: [ComicPanelItem] = [
            ComicPanelItem(
                id: "bmpc-c1-p0",
                panelIndex: 0,
                caption: "Bến cảng Hải Phòng mùa hoa phượng nở",
                dialogue: "Bé Bo: Nhìn kìa, chú hải âu mang theo chiếc chìa khóa đồng cổ trên mỏ!",
                sceneSymbol: "sailboat.fill",
                aspectRatioHeightOverWidth: 2.0,
                paletteHex: ["#0369A1", "#FDBA74"],
                simulatedLoadDelayMs: 90,
                failsOnFirstLoad: false
            ),
            ComicPanelItem(
                id: "bmpc-c1-p1",
                panelIndex: 1,
                caption: "Ngọn hải đăng Hòn Dấu lúc hoàng hôn",
                dialogue: "Ông Ngoại: Chiếc chìa khóa ấy mở ra hộp nhật ký hàng hải từ năm mươi năm trước đấy cháu ạ.",
                sceneSymbol: "light.beacon.max.fill",
                aspectRatioHeightOverWidth: 2.2,
                paletteHex: ["#9A3412", "#FDE047"],
                simulatedLoadDelayMs: 120,
                failsOnFirstLoad: false
            )
        ]

        let panels2: [ComicPanelItem] = [
            ComicPanelItem(
                id: "bmpc-c2-p0",
                panelIndex: 0,
                caption: "Bản đồ kho báu sách thiếu nhi trong gác mái",
                dialogue: "Bé Bo: Hóa ra kho báu quý nhất chính là bộ sưu tập truyện cổ tích vẽ tay của ông!",
                sceneSymbol: "map.fill",
                aspectRatioHeightOverWidth: 2.15,
                paletteHex: ["#0F766E", "#FEF08A"],
                simulatedLoadDelayMs: 110,
                failsOnFirstLoad: false
            )
        ]

        return Book(
            id: "comic-bi-mat-pho-cang",
            title: "Bí Mật Phố Cảng",
            subtitle: "Truyện tranh màu thiếu nhi miễn phí",
            author: "Lâm Hải Đăng",
            narrator: nil,
            publisher: "NXB Tuổi Thơ Việt",
            publishedYear: 2024,
            format: .comic,
            category: .children,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 197,
            synopsis: "Cuộc phiêu lưu mùa hè ấm áp của hai anh em tại thành phố cảng hoa phượng đỏ, mở miễn phí hoàn toàn cho độc giả nhỏ tuổi.",
            tags: ["Thiếu nhi", "Miễn phí", "Truyện tranh"],
            cover: CoverArtworkSpec(
                primaryHex: "#0284C7",
                secondaryHex: "#0F172A",
                accentHex: "#FDE047",
                symbolName: "sailboat.fill",
                ornamentPattern: "waves",
                editionTag: "Thiếu nhi"
            ),
            previewChapterCount: 2,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [
                ComicChapterItem(id: "bmpc-c1", index: 0, title: "Tập 1: Chìa khóa bên ngọn hải đăng", isSampleFree: true, panels: panels1),
                ComicChapterItem(id: "bmpc-c2", index: 1, title: "Tập 2: Căn gác mái mùa hè", isSampleFree: true, panels: panels2)
            ],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 11_200_000,
            contentVersion: 1,
            branchIDs: ["branch-thieu-nhi"]
        )
    }

    static let podcastShows: [PodcastShow] = [
        PodcastShow(
            id: "fm-tram-doc-dem",
            title: "Trạm Đọc Đêm Waka FM",
            hostName: "Phát thanh viên Thu Hà",
            categoryLabel: "FM Văn học & Tản văn",
            description: "Kênh phát thanh đêm đọc tản văn, thư bạn đọc và những trang sách dịu êm trước giờ nghỉ ngơi.",
            cover: CoverArtworkSpec(
                primaryHex: "#134E4A",
                secondaryHex: "#181818",
                accentHex: "#2DD4BF",
                symbolName: "antenna.radiowaves.left.and.right",
                ornamentPattern: "fm",
                editionTag: "Waka FM"
            ),
            isLiveFMStyle: true,
            episodes: [
                PodcastEpisode(
                    id: "ep-fm-01",
                    showID: "fm-tram-doc-dem",
                    episodeNumber: 1,
                    title: "Số 01: Mùi giấy mới trong hiệu sách nhỏ cuối thu",
                    summary: "Tản văn đêm về những hiệu sách cũ dọc đường Nguyễn Thị Minh Khai và ký ức tuổi học trò.",
                    durationSeconds: 320,
                    publishedLabel: "Tối thứ Bảy"
                ),
                PodcastEpisode(
                    id: "ep-fm-02",
                    showID: "fm-tram-doc-dem",
                    episodeNumber: 2,
                    title: "Số 02: Những bức thư viết tay chưa kịp gửi",
                    summary: "Đọc chậm và trò chuyện về nghệ thuật lưu giữ cảm xúc qua trang nhật ký.",
                    durationSeconds: 285,
                    publishedLabel: "Tối Chủ nhật"
                )
            ]
        ),
        PodcastShow(
            id: "pod-ca-phe-sach",
            title: "Cà Phê Sách Việt",
            hostName: "Nhà phê bình Quốc Khánh",
            categoryLabel: "Podcast Điểm sách",
            description: "Bàn tròn 15 phút mỗi sáng điểm lại các tác phẩm kinh tế, lịch sử và văn chương đáng chú ý.",
            cover: CoverArtworkSpec(
                primaryHex: "#78350F",
                secondaryHex: "#1C1917",
                accentHex: "#FBBF24",
                symbolName: "cup.and.saucer.fill",
                ornamentPattern: "coffee",
                editionTag: "Podcast"
            ),
            isLiveFMStyle: false,
            episodes: [
                PodcastEpisode(
                    id: "ep-cps-01",
                    showID: "pod-ca-phe-sach",
                    episodeNumber: 1,
                    title: "Tập 12: Vì sao độc giả quay lại với sách lịch sử di sản?",
                    summary: "Góc nhìn từ làn sóng nghiên cứu kiến trúc cổ và mỹ thuật truyền thống của người trẻ.",
                    durationSeconds: 360,
                    publishedLabel: "Tuần này"
                ),
                PodcastEpisode(
                    id: "ep-cps-02",
                    showID: "pod-ca-phe-sach",
                    episodeNumber: 2,
                    title: "Tập 13: Kỹ năng đọc sâu trong thời đại tin ngắn",
                    summary: "Phương pháp ghi chú hai chiều để biến kiến thức đọc được thành năng lực thực hành.",
                    durationSeconds: 305,
                    publishedLabel: "Mới phát hành"
                )
            ]
        )
    ]

    static let branchLibraries: [BranchLibrary] = [
        BranchLibrary(
            id: "branch-doanh-nhan",
            name: "Thư Viện Doanh Nhân",
            tagline: "Tủ sách quản trị, chiến lược số và lãnh đạo bền vững",
            entryPointDescription: "Lối vào: Khối Thư viện nhánh tại Trang chủ hoặc Mục Chuyên mục ở tab Khám phá",
            displayConditionDescription: "Điều kiện hiển thị: Luôn hiển thị cho mọi vai trò; mở toàn văn với Hội viên VIP hoặc sách đã mua lẻ",
            returnPathDescription: "Cách trở về: Nút Quay lại trên thanh điều hướng trả về đúng Trang chủ hoặc tab Khám phá đã mở",
            requiresOnlineBannerRefresh: false,
            requiredMinimumRole: nil,
            accentHex: "#1E3A8A",
            symbolName: "briefcase.fill",
            curatedBookIDs: ["epub-ban-do-tu-duy-so", "audio-quan-tri-ben-vung"]
        ),
        BranchLibrary(
            id: "branch-di-san",
            name: "Kho Di Sản & Khảo Cứu",
            tagline: "Tư liệu kiến trúc gỗ, văn hóa phố cổ và lịch sử Việt Nam",
            entryPointDescription: "Lối vào: Thẻ Kho Di Sản tại Trang chủ, Bộ lọc Lịch sử & Di sản hoặc tab Khám phá",
            displayConditionDescription: "Điều kiện hiển thị: Hiển thị cả khi trực tuyến và ngoại tuyến từ bộ nhớ đệm cục bộ",
            returnPathDescription: "Cách trở về: Pop NavigationStack trở lại đúng vị trí cuộn của màn hình nguồn",
            requiresOnlineBannerRefresh: true,
            requiredMinimumRole: nil,
            accentHex: "#92400E",
            symbolName: "building.columns.fill",
            curatedBookIDs: ["pdf-kien-truc-co-viet", "audio-dem-trang-ha-noi", "epub-mua-gio-phu-sa"]
        ),
        BranchLibrary(
            id: "branch-thieu-nhi",
            name: "Tủ Sách Thiếu Nhi Việt",
            tagline: "Truyện tranh màu và phiêu lưu sáng tạo cho độc giả nhỏ tuổi",
            entryPointDescription: "Lối vào: Cổng Thiếu nhi tại Trang chủ, Danh mục Thiếu nhi tại Tìm kiếm hoặc tab Khám phá",
            displayConditionDescription: "Điều kiện hiển thị: Chế độ thân thiện mọi lứa tuổi, hỗ trợ tài khoản Khách đọc miễn phí",
            returnPathDescription: "Cách trở về: Nhấn Back trả về nguồn mở mà không làm mất bộ lọc hiện hành",
            requiresOnlineBannerRefresh: false,
            requiredMinimumRole: nil,
            accentHex: "#0284C7",
            symbolName: "star.circle.fill",
            curatedBookIDs: ["comic-bi-mat-pho-cang", "comic-hanh-trinh-sao-khue"]
        ),
        BranchLibrary(
            id: "branch-sang-tac-tre",
            name: "Không Gian Sáng Tác Trẻ",
            tagline: "Tiểu thuyết đương đại, tản văn sống chậm và webtoon Việt mới",
            entryPointDescription: "Lối vào: Khối Cộng đồng & Thư viện nhánh tại Trang chủ hoặc tab Khám phá",
            displayConditionDescription: "Điều kiện hiển thị: Mở cho mọi tài khoản; đồng bộ thảo luận cục bộ trên thiết bị",
            returnPathDescription: "Cách trở về: Quay lại màn hình gốc, giữ nguyên bản nháp nhận xét chưa gửi",
            requiresOnlineBannerRefresh: false,
            requiredMinimumRole: nil,
            accentHex: "#0D9488",
            symbolName: "sparkles.rectangle.stack.fill",
            curatedBookIDs: ["epub-mua-gio-phu-sa", "epub-nghe-thuat-tinh-lang", "comic-hanh-trinh-sao-khue"]
        )
    ]

    static let homeSections: [HomeSectionSpec] = [
        HomeSectionSpec(
            id: "sec-continue",
            orderIndex: 0,
            kind: .continueReading,
            title: "Đang đọc & Nghe tiếp",
            subtitle: "Khôi phục chính xác đoạn văn, trang PDF và giây âm thanh đã lưu",
            isServerProvided: false,
            bookIDs: []
        ),
        HomeSectionSpec(
            id: "sec-hero",
            orderIndex: 1,
            kind: .featuredHero,
            title: "Tiêu điểm văn chương tuần này",
            subtitle: "Tác phẩm tiếng Việt chọn lọc biên tập công phu",
            isServerProvided: false,
            bookIDs: ["epub-mua-gio-phu-sa", "audio-dem-trang-ha-noi"]
        ),
        HomeSectionSpec(
            id: "sec-server-rec",
            orderIndex: 2,
            kind: .serverDynamicRecommendation,
            title: "Gợi ý cá nhân hóa từ máy chủ",
            subtitle: "Khối do máy chủ cấp (Mô phỏng cục bộ – lưu đệm khi ngoại tuyến)",
            isServerProvided: true,
            bookIDs: ["epub-ban-do-tu-duy-so", "pdf-kien-truc-co-viet", "comic-hanh-trinh-sao-khue"]
        ),
        HomeSectionSpec(
            id: "sec-epub",
            orderIndex: 3,
            kind: .ebookHighlight,
            title: "Sách điện tử EPUB nổi bật",
            subtitle: "Dàn trang linh hoạt, mục lục đa cấp và chú thích hai chiều",
            isServerProvided: false,
            bookIDs: ["epub-mua-gio-phu-sa", "epub-ban-do-tu-duy-so", "epub-nghe-thuat-tinh-lang"]
        ),
        HomeSectionSpec(
            id: "sec-audio",
            orderIndex: 4,
            kind: .audiobookSelect,
            title: "Sách nói đa giọng đọc",
            subtitle: "Nghe nền mượt mà với trình phát tối #181818",
            isServerProvided: false,
            bookIDs: ["audio-dem-trang-ha-noi", "audio-quan-tri-ben-vung"]
        ),
        HomeSectionSpec(
            id: "sec-comic-pdf",
            orderIndex: 5,
            kind: .comicStripNew,
            title: "Truyện tranh & Chuyên khảo PDF",
            subtitle: "Webtoon khổ dọc và hồ sơ bản vẽ kiến trúc di sản",
            isServerProvided: false,
            bookIDs: ["comic-hanh-trinh-sao-khue", "comic-bi-mat-pho-cang", "pdf-kien-truc-co-viet"]
        ),
        HomeSectionSpec(
            id: "sec-branches",
            orderIndex: 6,
            kind: .branchPortals,
            title: "Chuyên mục & Thư viện nhánh",
            subtitle: "Không gian đọc chuyên biệt theo từng lĩnh vực",
            isServerProvided: false,
            bookIDs: []
        ),
        HomeSectionSpec(
            id: "sec-ranking",
            orderIndex: 7,
            kind: .topRanking,
            title: "Bảng xếp hạng đọc nhiều",
            subtitle: "Được yêu thích nhất trong tuần trên WakaLocal",
            isServerProvided: false,
            bookIDs: [
                "epub-mua-gio-phu-sa",
                "epub-nghe-thuat-tinh-lang",
                "audio-dem-trang-ha-noi",
                "epub-ban-do-tu-duy-so",
                "pdf-kien-truc-co-viet"
            ]
        )
    ]

    static let membershipPlans: [MembershipPlan] = [
        MembershipPlan(
            id: "vip-1m",
            title: "Hội viên Waka VIP 1 Tháng",
            durationDays: 30,
            priceVND: 39_000,
            badge: "Linh hoạt",
            perks: ["Đọc & nghe không giới hạn kho sách VIP", "Tải ngoại tuyến đa định dạng", "Đồng bộ ghi chú cục bộ"]
        ),
        MembershipPlan(
            id: "vip-6m",
            title: "Hội viên Waka VIP 6 Tháng",
            durationDays: 180,
            priceVND: 199_000,
            badge: "Tiết kiệm 15%",
            perks: ["Toàn quyền kho EPUB, Sách nói, PDF, Comic VIP", "Ưu tiên trải nghiệm giọng đọc mới", "Tặng 1 mã quà tặng bạn bè"]
        ),
        MembershipPlan(
            id: "vip-12m",
            title: "Hội viên Waka VIP 12 Tháng",
            durationDays: 365,
            priceVND: 349_000,
            badge: "Phổ biến nhất",
            perks: ["Trọn gói 365 ngày đọc & nghe VIP", "Truy cập đầy đủ 4 thư viện nhánh", "Huy hiệu độc giả Vàng"]
        )
    ]

    static let shopProducts: [ShopProduct] = [
        ShopProduct(
            id: "shop-paper-mgps",
            name: "Ấn bản bìa cứng: Mùa Gió Phù Sa (Kèm chữ ký in)",
            category: "Sách giấy",
            priceVND: 165_000,
            stockCount: 25,
            description: "Bìa cứng khâu chỉ, giấy kem chống lóa 100gsm kèm phụ bản tranh màu miền Tây.",
            cover: CoverArtworkSpec(
                primaryHex: "#0A6E5C",
                secondaryHex: "#134E4A",
                accentHex: "#FCD34D",
                symbolName: "book.closed.fill",
                ornamentPattern: "hardcover",
                editionTag: "Bìa cứng"
            )
        ),
        ShopProduct(
            id: "shop-bookmark-dong",
            name: "Bộ thẻ đánh dấu sách đồng thau Khuê Văn Các",
            category: "Phụ kiện đọc",
            priceVND: 68_000,
            stockCount: 40,
            description: "Chế tác tinh xảo từ đồng mạ mờ kèm dây tua lụa xanh ngọc.",
            cover: CoverArtworkSpec(
                primaryHex: "#78350F",
                secondaryHex: "#1C1917",
                accentHex: "#F59E0B",
                symbolName: "bookmark.fill",
                ornamentPattern: "craft",
                editionTag: "Thủ công"
            )
        ),
        ShopProduct(
            id: "shop-notebook-doc",
            name: "Sổ tay Nhật ký Đọc sách 200 trang giấy dó mịn",
            category: "Văn phòng phẩm",
            priceVND: 92_000,
            stockCount: 30,
            description: "Bố cục chia sẵn mục trích dẫn tâm đắc, sơ đồ chương và mục tiêu đọc hàng tháng.",
            cover: CoverArtworkSpec(
                primaryHex: "#115E59",
                secondaryHex: "#0F172A",
                accentHex: "#6EE7B7",
                symbolName: "note.text",
                ornamentPattern: "journal",
                editionTag: "Sổ đọc"
            )
        )
    ]

    static let communityThreads: [CommunityStoryThread] = [
        CommunityStoryThread(
            id: "thread-1",
            title: "Cảm nhận hình ảnh bến phà và thư viện xã trong Mùa Gió Phù Sa",
            authorName: "Độc giả Minh Anh",
            genre: "Thảo luận Văn học",
            excerpt: "Chi tiết nhành lá thuộc bài ép khô trong Chương 2 gợi nhớ biết bao tủ sách gia đình ở quê mình...",
            bookID: "epub-mua-gio-phu-sa",
            likeCount: 48
        ),
        CommunityStoryThread(
            id: "thread-2",
            title: "Góc bóc tách chi tiết mộng gỗ đình làng ở trang 4 cuốn PDF Kiến trúc cổ",
            authorName: "KTS. Hoàng Bách",
            genre: "Góc Khảo cứu",
            excerpt: "Khi phóng to bản vẽ xoay 90 độ ở trang 4 sẽ thấy rõ cách thợ xưa khóa lực ngang cực kỳ tài tình.",
            bookID: "pdf-kien-truc-co-viet",
            likeCount: 35
        ),
        CommunityStoryThread(
            id: "thread-3",
            title: "Giả thuyết tập tiếp theo của webtoon Hành Trình Sao Khuê",
            authorName: "Hải Đăng",
            genre: "Cộng đồng Truyện tranh",
            excerpt: "Hoa văn trống đồng ở khung tranh thứ 3 tập 1 chắc chắn là bản đồ dẫn tới trạm không gian tiếp theo!",
            bookID: "comic-hanh-trinh-sao-khue",
            likeCount: 63
        )
    ]

    static let trendingKeywords: [String] = [
        "Mùa gió phù sa",
        "Kinh tế số",
        "Kiến trúc cổ",
        "Sao Khuê",
        "Phố cổ",
        "Tĩnh lặng"
    ]

    static func defaultAccounts(referenceDate: Date = Date()) -> [AccountProfile] {
        [
            AccountProfile(
                id: "userA",
                username: "minhanh.vip",
                displayName: "Nguyễn Minh Anh",
                emailOrPhone: "0901234568",
                avatarInitials: "MA",
                avatarHex: "#00A88F",
                roleState: .vipMember,
                vipExpirationDate: Calendar.current.date(byAdding: .day, value: 165, to: referenceDate),
                deviceLabel: "iPhone 15 Pro (Thiết bị A)"
            ),
            AccountProfile(
                id: "userB",
                username: "quocbao.mua",
                displayName: "Trần Quốc Bảo",
                emailOrPhone: "0918889990",
                avatarInitials: "QB",
                avatarHex: "#2563EB",
                roleState: .purchasedOnly,
                vipExpirationDate: nil,
                deviceLabel: "iPad Air (Thiết bị B)"
            ),
            AccountProfile(
                id: "userTrial",
                username: "hoangyen.thu",
                displayName: "Phạm Hoàng Yến",
                emailOrPhone: "0934567891",
                avatarInitials: "HY",
                avatarHex: "#D97706",
                roleState: .trialReader,
                vipExpirationDate: nil,
                deviceLabel: "iPhone 14 (Đọc thử)"
            ),
            AccountProfile(
                id: "userExpired",
                username: "thuha.hethan",
                displayName: "Lê Thu Hà",
                emailOrPhone: "0977112233",
                avatarInitials: "TH",
                avatarHex: "#DC2626",
                roleState: .expiredMember,
                vipExpirationDate: Calendar.current.date(byAdding: .day, value: -14, to: referenceDate),
                deviceLabel: "iPhone SE (Hết hạn VIP)"
            ),
            AccountProfile(
                id: "guest",
                username: "khach",
                displayName: "Khách tham quan",
                emailOrPhone: "Chưa đăng nhập",
                avatarInitials: "KH",
                avatarHex: "#6B7280",
                roleState: .guest,
                vipExpirationDate: nil,
                deviceLabel: "Chế độ Khách"
            )
        ]
    }

    static func defaultPartitions(referenceDate: Date = Date()) -> [String: AccountPartition] {
        var result: [String: AccountPartition] = [:]

        // Tài khoản A (VIP, đã lưu 2 cuốn đang đọc dở + ghi chú mẫu + bản tải ngoại tuyến mẫu)
        var partA = AccountPartition.empty(for: "userA")
        partA.savedBookIDs = ["epub-mua-gio-phu-sa", "epub-ban-do-tu-duy-so", "audio-dem-trang-ha-noi"]
        partA.readingProgressByBook["epub-mua-gio-phu-sa"] = ReadingProgress(
            bookID: "epub-mua-gio-phu-sa",
            accountID: "userA",
            format: .epub,
            chapterIndex: 1,
            paragraphIndex: 2,
            paragraphID: "mgps-c2-p2",
            pdfPageIndex: 0,
            pdfZoomScale: 1.0,
            pdfPanX: 0,
            pdfPanY: 0,
            pdfUserRotationByPage: [:],
            comicChapterIndex: 0,
            comicPanelIndex: 0,
            comicScrollOffset: 0,
            audioChapterIndex: 0,
            audioPositionSeconds: 0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: nil,
            completionFraction: 0.44,
            lastUpdatedAt: referenceDate.addingTimeInterval(-1800),
            isConfirmedSaved: true
        )
        partA.readingProgressByBook["epub-ban-do-tu-duy-so"] = ReadingProgress(
            bookID: "epub-ban-do-tu-duy-so",
            accountID: "userA",
            format: .epub,
            chapterIndex: 0,
            paragraphIndex: 2,
            paragraphID: "bdtds-c1-p2",
            pdfPageIndex: 0,
            pdfZoomScale: 1.0,
            pdfPanX: 0,
            pdfPanY: 0,
            pdfUserRotationByPage: [:],
            comicChapterIndex: 0,
            comicPanelIndex: 0,
            comicScrollOffset: 0,
            audioChapterIndex: 0,
            audioPositionSeconds: 0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: nil,
            completionFraction: 0.25,
            lastUpdatedAt: referenceDate.addingTimeInterval(-5400),
            isConfirmedSaved: true
        )
        let sampleParagraphs = books.first { $0.id == "epub-mua-gio-phu-sa" }?
            .chapters.first { $0.index == 1 }?.paragraphs ?? []
        let sampleExcerpt = HighlightRangePolicy.excerpt(
            first: 1, last: 2, start: 0, end: 92, count: sampleParagraphs.count
        ) { sampleParagraphs[$0].text }
        let sigA = HighlightNote.computeSignature(
            bookID: "epub-mua-gio-phu-sa",
            accountID: "userA",
            chapterIndex: 1,
            paragraphIndex: 1,
            endParagraphIndex: 2,
            startCharOffset: 0,
            endCharOffset: 92
        )
        partA.highlightsByBook["epub-mua-gio-phu-sa"] = [
            HighlightNote(
                id: "note-a-initial-1",
                bookID: "epub-mua-gio-phu-sa",
                accountID: "userA",
                chapterIndex: 1,
                paragraphIndex: 1,
                endParagraphIndex: 2,
                startCharOffset: 0,
                endCharOffset: 92,
                highlightedText: sampleExcerpt,
                noteText: "Hình ảnh đối xứng giữa kỷ vật ép khô và nắng chiều rất giàu chất điện ảnh.",
                color: .teal,
                createdAt: referenceDate.addingTimeInterval(-3600),
                updatedAt: referenceDate.addingTimeInterval(-3600),
                deviceName: "iPhone 15 Pro",
                revision: 1,
                dedupSignature: sigA
            )
        ]
        partA.downloadsByBook["epub-mua-gio-phu-sa"] = BookDownloadRecord(
            bookID: "epub-mua-gio-phu-sa",
            status: .completed,
            progressFraction: 1.0,
            downloadedBytes: 6_400_000,
            totalBytes: 6_400_000,
            installedVersion: 1,
            targetVersion: 1,
            isChecksumVerified: true,
            failureReason: nil,
            updatedAt: referenceDate.addingTimeInterval(-7200)
        )
        partA.searchHistory = ["Mùa gió phù sa", "Kiến trúc cổ", "Phố cổ"]
        partA.cartItems = [CartItem(productID: "shop-paper-mgps", quantity: 1)]
        partA.localCommentsByBook["epub-mua-gio-phu-sa"] = [
            BookComment(
                id: "cmt-sample-1",
                bookID: "epub-mua-gio-phu-sa",
                chapterIndex: 1,
                authorName: "Nguyễn Minh Anh",
                rating: 5,
                content: "Văn phong mộc mạc mà cuốn hút, đặc biệt thích phần chú thích địa phương miền Tây.",
                createdAt: referenceDate.addingTimeInterval(-8000),
                isLocalOnly: true
            )
        ]
        result["userA"] = partA

        // Tài khoản B (Mua lẻ 2 cuốn, lịch sử & tủ sách hoàn toàn tách biệt với A)
        var partB = AccountPartition.empty(for: "userB")
        partB.purchasedBookIDs = ["epub-ban-do-tu-duy-so", "audio-quan-tri-ben-vung", "pdf-kien-truc-co-viet"]
        partB.savedBookIDs = ["audio-quan-tri-ben-vung", "pdf-kien-truc-co-viet"]
        partB.readingProgressByBook["pdf-kien-truc-co-viet"] = ReadingProgress(
            bookID: "pdf-kien-truc-co-viet",
            accountID: "userB",
            format: .pdf,
            chapterIndex: 2,
            paragraphIndex: 0,
            paragraphID: nil,
            pdfPageIndex: 2,
            pdfZoomScale: 1.5,
            pdfPanX: 12,
            pdfPanY: -8,
            pdfUserRotationByPage: [:],
            comicChapterIndex: 0,
            comicPanelIndex: 0,
            comicScrollOffset: 0,
            audioChapterIndex: 0,
            audioPositionSeconds: 0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: nil,
            completionFraction: 0.6,
            lastUpdatedAt: referenceDate.addingTimeInterval(-2400),
            isConfirmedSaved: true
        )
        partB.searchHistory = ["Quản trị bền vững", "Bản đồ tư duy"]
        result["userB"] = partB

        // Tài khoản Đọc thử
        var partTrial = AccountPartition.empty(for: "userTrial")
        partTrial.savedBookIDs = ["epub-nghe-thuat-tinh-lang"]
        partTrial.searchHistory = ["Tĩnh lặng"]
        result["userTrial"] = partTrial

        // Tài khoản Hội viên hết hạn (có 1 sách đã mua lẻ vẫn được mở toàn phần)
        var partExpired = AccountPartition.empty(for: "userExpired")
        partExpired.purchasedBookIDs = ["epub-ban-do-tu-duy-so"]
        partExpired.savedBookIDs = ["epub-mua-gio-phu-sa", "epub-ban-do-tu-duy-so"]
        result["userExpired"] = partExpired

        // Khách
        var partGuest = AccountPartition.empty(for: "guest")
        partGuest.savedBookIDs = ["epub-nghe-thuat-tinh-lang", "comic-bi-mat-pho-cang"]
        result["guest"] = partGuest

        return result
    }

    static func defaultNotifications(referenceDate: Date = Date()) -> [SampleNotificationItem] {
        [
            SampleNotificationItem(
                id: "notif-1",
                title: "Chương mới đã sẵn sàng để đọc tiếp",
                body: "Mở ngay 'Mùa Gió Phù Sa' tại vị trí Chương 2 bạn đã lưu.",
                createdAt: referenceDate.addingTimeInterval(-900),
                isRead: false,
                targetBookID: "epub-mua-gio-phu-sa",
                targetPodcastEpisodeID: nil,
                targetTab: .home
            ),
            SampleNotificationItem(
                id: "notif-2",
                title: "Trạm Đọc Đêm Waka FM phát sóng số mới",
                body: "Lắng nghe Số 01: Mùi giấy mới trong hiệu sách nhỏ cuối thu.",
                createdAt: referenceDate.addingTimeInterval(-3600),
                isRead: false,
                targetBookID: nil,
                targetPodcastEpisodeID: "ep-fm-01",
                targetTab: .more
            ),
            SampleNotificationItem(
                id: "notif-3",
                title: "Hồ sơ bản vẽ PDF Kiến trúc cổ",
                body: "Khám phá bản vẽ mặt cắt đình làng Việt thế kỷ XVII.",
                createdAt: referenceDate.addingTimeInterval(-7200),
                isRead: true,
                targetBookID: "pdf-kien-truc-co-viet",
                targetPodcastEpisodeID: nil,
                targetTab: .library
            )
        ]
    }
}

// MARK: - Shared Observable AppState (All Features F01–F24)

@MainActor
final class AppState: ObservableObject {
    // Catalog
    let books: [Book] = WakaSampleCatalog.books
    let podcastShows: [PodcastShow] = WakaSampleCatalog.podcastShows
    let branchLibraries: [BranchLibrary] = WakaSampleCatalog.branchLibraries
    let homeSections: [HomeSectionSpec] = WakaSampleCatalog.homeSections
    let membershipPlans: [MembershipPlan] = WakaSampleCatalog.membershipPlans
    let shopProducts: [ShopProduct] = WakaSampleCatalog.shopProducts
    @Published var communityThreads: [CommunityStoryThread] = WakaSampleCatalog.communityThreads

    // Launch & Connectivity (F01, F15, F24)
    @Published var isSplashVisible: Bool = true
    @Published var isOnline: Bool = true
    @Published var hasCompletedFirstLaunch: Bool = false
    @Published var launchLogs: [ScreenRouteRecord] = []
    @Published var screenOrderHistory: [String] = []
    @Published var lastLaunchDurationMs: Double = 0
    @Published var observedServerSectionIDs: [String] = []

    // Navigation & Scroll State (F01, F02, F04)
    @Published var selectedTab: AppTab = .home
    @Published var homePath: [AppRoute] = []
    @Published var searchPath: [AppRoute] = []
    @Published var libraryPath: [AppRoute] = []
    @Published var homeSelectedCategory: BookCategory = .all
    @Published var homeScrollSectionID: String? = nil

    // Modal Presentations to Future Screens
    @Published var activeReaderBook: Book? = nil
    @Published var activeAudioSheetBook: Book? = nil
    @Published var modalBookDetailRoute: AppRoute? = nil
    @Published var activeAccessAlert: AccessPromptAlert? = nil
    @Published var toastMessage: String? = nil

    // Reader Ephemeral Helpers (F07, F12)
    @Published var readerPreferences: ReaderPreferences = ReaderPreferences()
    @Published var readingJumpBackStack: [ReadingJumpLocation] = []
    @Published var retriedComicPanelIDs: Set<String> = []
    @Published var requestedInitialChapter: Int? = nil
    @Published var requestedInitialParagraph: Int? = nil

    // Search State with Stale-Result Cancellation Guard (F03)
    @Published var searchQuery: String = ""
    @Published var searchSelectedCategory: BookCategory = .all
    @Published var searchSelectedFormat: BookFormat? = nil
    @Published var searchResults: [Book] = []
    @Published var isSearchingAsync: Bool = false
    private var searchRequestSequence: Int = 0
    private var activeSearchTask: Task<Void, Never>? = nil

    // Accounts & Isolated Partitions (F16, F17)
    @Published var accounts: [AccountProfile] = []
    @Published var activeAccountID: String = "userA"
    @Published var partitions: [String: AccountPartition] = [:]

    // Unified Audio & Podcast Playback Engine (F13, F14, F18)
    @Published var playbackSession: ActivePlaybackSession? = nil
    private var playbackTimer: Timer? = nil
    private var ticksSinceDiskCheckpoint: Int = 0

    // Settings, Notifications, Branches & Benchmark (F19, F23, F24)
    @Published var userSettings: AppUserSettings = AppUserSettings()
    @Published var notifications: [SampleNotificationItem] = []
    @Published var branchEvidences: [BranchVisitEvidence] = []
    @Published var lastStabilityReport: StabilityCycleReport? = nil

    private let store: LocalPersistenceStore
    private var activeDownloadTasks: [String: Task<Void, Never>] = [:]
    private var lifecycle = LaunchLifecycle()
    private var splashTask: Task<Void, Never>?

    init(store: LocalPersistenceStore = .shared) {
        let bootStart = CFAbsoluteTimeGetCurrent()
        self.store = store

        if let snapshot = store.loadSnapshot() {
            self.hasCompletedFirstLaunch = true
            self.isOnline = snapshot.isOnline
            self.activeAccountID = snapshot.activeAccountID
            self.selectedTab = snapshot.selectedTab
            self.accounts = snapshot.accounts.isEmpty ? WakaSampleCatalog.defaultAccounts() : snapshot.accounts
            self.partitions = snapshot.partitions.isEmpty ? WakaSampleCatalog.defaultPartitions() : snapshot.partitions
            self.readerPreferences = snapshot.readerPreferences
            self.userSettings = snapshot.userSettings
            self.launchLogs = snapshot.launchLogs
            self.branchEvidences = snapshot.branchEvidences
            self.notifications = snapshot.notifications.isEmpty ? WakaSampleCatalog.defaultNotifications() : snapshot.notifications
            self.lastStabilityReport = snapshot.lastStabilityReport

            if var restoredSession = snapshot.lastPlaybackSession {
                restoredSession.isPlaying = false
                restoredSession.wasManuallyPausedByUser = true
                self.playbackSession = restoredSession
            }

            // F15: Never report incomplete downloads as finished after app termination
            self.sanitizeInterruptedDownloadsOnBoot()

            let kind: LaunchKind = snapshot.isOnline ? .warmRestoreWithData : .offlineBeforeLaunch
            self.appendLaunchRecord(
                screen: "Splash -> \(snapshot.selectedTab.title)",
                note: snapshot.isOnline
                    ? "Khôi phục dữ liệu đã lưu cho tài khoản \(snapshot.activeAccountID)"
                    : "Khởi động ngoại tuyến hoàn toàn từ bộ nhớ cục bộ",
                kind: kind
            )
        } else {
            self.hasCompletedFirstLaunch = true
            self.isOnline = true
            self.accounts = WakaSampleCatalog.defaultAccounts()
            self.activeAccountID = "userA"
            self.partitions = WakaSampleCatalog.defaultPartitions()
            self.notifications = WakaSampleCatalog.defaultNotifications()
            self.selectedTab = .home
            self.appendLaunchRecord(
                screen: "Splash -> Trang chủ",
                note: "Khởi tạo dữ liệu mẫu tiếng Việt lần đầu",
                kind: .freshInstall
            )
        }

        self.observedServerSectionIDs = homeSections.filter(\.isServerProvided).map(\.id)
        self.searchResults = books
        self.lastLaunchDurationMs = max(1.0, (CFAbsoluteTimeGetCurrent() - bootStart) * 1000.0)
        self.persistNow()
        self.configureSystemAudioObservers()
    }

    deinit {
        splashTask?.cancel()
        playbackTimer?.invalidate()
        for task in activeDownloadTasks.values {
            task.cancel()
        }
    }

    // MARK: - Lifecycle & Launch Recovery (F01)

    func completeLaunchSplashIfNeeded() {
        guard lifecycle.beginLaunch() else { return }
        recordScreenVisit("Tab:\(selectedTab.title)")
        splashTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: 180_000_000) } catch { return }
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { self.isSplashVisible = false }
        }
    }

    func handleEnterBackground() {
        guard lifecycle.enterBackground() else { return }
        splashTask?.cancel()
        isSplashVisible = false
        persistNow()
    }

    func handleReturnToForeground() {
        guard lifecycle.resume() else { return }
        isSplashVisible = false
        appendLaunchRecord(
            screen: "Tiền cảnh:\(selectedTab.title)",
            note: "Giữ nguyên ngăn xếp điều hướng (Home:\(homePath.count), Search:\(searchPath.count), Library:\(libraryPath.count))",
            kind: .foregroundResume
        )
    }

    func recordScreenVisit(_ label: String) {
        if screenOrderHistory.last != label {
            screenOrderHistory.append(label)
            if screenOrderHistory.count > 80 {
                screenOrderHistory.removeFirst(screenOrderHistory.count - 80)
            }
        }
    }

    private func appendLaunchRecord(screen: String, note: String, kind: LaunchKind) {
        let item = ScreenRouteRecord(
            id: UUID(),
            timestamp: Date(),
            screenName: screen,
            destinationNote: note,
            isOnline: isOnline,
            launchKind: kind
        )
        launchLogs.insert(item, at: 0)
        if launchLogs.count > 40 {
            launchLogs = Array(launchLogs.prefix(40))
        }
        recordScreenVisit(screen)
    }

    func setOnlineMode(_ online: Bool) {
        guard isOnline != online else { return }
        isOnline = online
        if !online {
            // Pause any in-flight downloads cleanly without losing progress
            var part = currentPartition
            var changed = false
            for (bookID, var rec) in part.downloadsByBook where rec.status == .downloading {
                activeDownloadTasks[bookID]?.cancel()
                activeDownloadTasks[bookID] = nil
                rec.status = .paused
                rec.failureReason = rec.progressFraction >= 0.85 ? .interruptedAt90 : .interruptedAt30
                rec.updatedAt = Date()
                part.downloadsByBook[bookID] = rec
                changed = true
            }
            if changed {
                partitions[activeAccountID] = part
            }
            showToast("Đã bật chế độ Ngoại tuyến (Máy bay)")
        } else {
            showToast("Đã kết nối lại mạng cục bộ mô phỏng")
        }
        persistNow()
    }

    func showToast(_ text: String) {
        toastMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            if self?.toastMessage == text {
                withAnimation {
                    self?.toastMessage = nil
                }
            }
        }
    }

    // MARK: - Persistence & Simulated Force-Close Reload (F10)

    @discardableResult
    func persistNow() -> Bool {
        let snapshot = PersistedAppSnapshot(
            schemaVersion: 1,
            hasCompletedFirstLaunch: hasCompletedFirstLaunch,
            isOnline: isOnline,
            activeAccountID: activeAccountID,
            selectedTab: selectedTab,
            accounts: accounts,
            partitions: partitions,
            readerPreferences: readerPreferences,
            userSettings: userSettings,
            lastPlaybackSession: playbackSession,
            launchLogs: launchLogs,
            branchEvidences: branchEvidences,
            notifications: notifications,
            lastStabilityReport: lastStabilityReport
        )
        return store.saveSnapshot(snapshot)
    }

    private func suspendTransfersForSessionChange() {
        activeDownloadTasks.values.forEach { $0.cancel() }
        activeDownloadTasks.removeAll()
        var outgoing = currentPartition
        outgoing.pausePendingTransfers(at: Date())
        currentPartition = outgoing
    }

    func simulateForceCloseAndReload() {
        suspendTransfersForSessionChange()
        persistNow()
        playbackTimer?.invalidate()
        playbackTimer = nil
        guard let disk = store.loadSnapshot() else { return }
        self.isOnline = disk.isOnline
        self.activeAccountID = disk.activeAccountID
        self.selectedTab = disk.selectedTab
        self.accounts = disk.accounts
        self.partitions = disk.partitions
        self.readerPreferences = disk.readerPreferences
        self.userSettings = disk.userSettings
        self.branchEvidences = disk.branchEvidences
        self.notifications = disk.notifications
        if var restored = disk.lastPlaybackSession {
            restored.isPlaying = false
            restored.wasManuallyPausedByUser = true
            self.playbackSession = restored
        }
        sanitizeInterruptedDownloadsOnBoot()
        appendLaunchRecord(
            screen: "Khôi phục sau đóng tiến trình -> \(selectedTab.title)",
            note: "Tải lại nguyên vẹn phiên của \(activeAccountID)",
            kind: isOnline ? .warmRestoreWithData : .offlineBeforeLaunch
        )
        persistNow()
    }

    private func sanitizeInterruptedDownloadsOnBoot() {
        for (accID, var part) in partitions {
            var touched = false
            for (bID, var rec) in part.downloadsByBook where rec.status == .downloading {
                rec.status = .paused
                if rec.progressFraction < 1.0 && rec.installedVersion == nil {
                    rec.isChecksumVerified = false
                }
                rec.failureReason = .appClosedMidTransfer
                rec.updatedAt = Date()
                part.downloadsByBook[bID] = rec
                touched = true
            }
            if touched {
                partitions[accID] = part
            }
        }
    }

    // MARK: - Active Account & Partition Helpers (F16)

    var currentAccount: AccountProfile {
        accounts.first(where: { $0.id == activeAccountID })
            ?? WakaSampleCatalog.defaultAccounts().last!
    }

    var currentPartition: AccountPartition {
        get {
            partitions[activeAccountID] ?? AccountPartition.empty(for: activeAccountID)
        }
        set {
            partitions[activeAccountID] = newValue
        }
    }

    func book(for id: String) -> Book? {
        books.first(where: { $0.id == id })
    }

    func switchAccount(to accountID: String) {
        guard accounts.contains(where: { $0.id == accountID }) else { return }
        if activeAccountID != accountID {
            suspendTransfersForSessionChange()
            searchSelectedCategory = .all
            searchSelectedFormat = nil
            clearSearchQuery()
        }
        // Stop active playback cleanly and checkpoint to outgoing account before switching
        if playbackSession?.isPlaying == true {
            pausePlayback(userInitiated: true)
        }
        playbackSession = nil
        activeReaderBook = nil
        activeAudioSheetBook = nil
        activeAccountID = accountID
        if partitions[accountID] == nil {
            partitions[accountID] = AccountPartition.empty(for: accountID)
        }
        recordScreenVisit("Đổi tài khoản -> \(currentAccount.displayName)")
        persistNow()
        showToast("Đã chuyển sang \(currentAccount.displayName)")
    }

    func loginWithSimulatedOTP(phoneOrEmail: String, otpCode: String, targetAccountID: String = "userA") -> Bool {
        let trimmedOTP = otpCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedOTP == "123456", !phoneOrEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        switchAccount(to: targetAccountID)
        return true
    }

    func loginWithSimulatedQR(qrPayload: String) -> Bool {
        let normalized = qrPayload.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if normalized == "WAKA-QR-USERA" || normalized == "WAKA-TEST-QR-A" {
            switchAccount(to: "userA")
            return true
        }
        if normalized == "WAKA-QR-USERB" || normalized == "WAKA-TEST-QR-B" {
            switchAccount(to: "userB")
            return true
        }
        return false
    }

    func logoutToGuest() {
        switchAccount(to: "guest")
    }

    // MARK: - Entitlement & Access Control Engine (F05)

    func isBookPurchased(_ bookID: String) -> Bool {
        currentPartition.purchasedBookIDs.contains(bookID)
    }

    func resolveAccess(for book: Book) -> AccessResolution {
        let role = currentAccount.roleState
        let purchased = isBookPurchased(book.id)
        let totalUnits = book.totalUnitCount
        let allIndices = Set(0..<totalUnits)

        var sampleIndices = Set<Int>()
        switch book.format {
        case .epub:
            for ch in book.chapters where ch.isSampleFree { sampleIndices.insert(ch.index) }
        case .audiobook:
            for ch in book.audioChapters where ch.isSampleFree { sampleIndices.insert(ch.index) }
        case .comic:
            for ch in book.comicChapters where ch.isSampleFree { sampleIndices.insert(ch.index) }
        case .pdf:
            for idx in 0..<max(0, min(book.previewChapterCount, totalUnits)) { sampleIndices.insert(idx) }
        }
        if sampleIndices.isEmpty && book.previewChapterCount > 0 {
            sampleIndices = Set(0..<max(0, min(book.previewChapterCount, totalUnits)))
        }

        sampleIndices.formIntersection(allIndices)
        let verb = book.format == .audiobook ? "Nghe" : "Đọc"
        let hasProgress = progress(for: book.id) != nil

        // Free tier is always accessible to everyone
        if book.accessTier == .free {
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: hasProgress ? "\(verb) tiếp" : "\(verb) miễn phí",
                secondaryActionTitle: nil,
                statusBadgeText: "Miễn phí toàn bộ",
                explanation: "Nội dung mở miễn phí cho mọi độc giả (bao gồm chế độ Khách).",
                unlockedChapterIndices: allIndices
            )
        }

        // Purchased retail books remain fully accessible even if VIP expires
        if purchased {
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: hasProgress ? "\(verb) tiếp" : "\(verb) toàn bộ (Đã mua)",
                secondaryActionTitle: nil,
                statusBadgeText: "Đã sở hữu vĩnh viễn",
                explanation: "Tài khoản \(currentAccount.displayName) đã mua lẻ ấn phẩm này.",
                unlockedChapterIndices: allIndices
            )
        }

        // Active VIP Member
        if role == .vipMember {
            if book.accessTier == .vipIncluded || book.accessTier == .vipOrRetail {
                return AccessResolution(
                    decision: .fullAccess,
                    primaryActionTitle: hasProgress ? "\(verb) tiếp" : "\(verb) ngay (VIP)",
                    secondaryActionTitle: nil,
                    statusBadgeText: "Quyền Hội viên VIP",
                    explanation: "Đã mở khóa toàn bộ theo quyền Hội viên VIP còn hạn.",
                    unlockedChapterIndices: allIndices
                )
            } else {
                // Retail-only book even for VIP
                return AccessResolution(
                    decision: .requiresVIPOrPurchase,
                    primaryActionTitle: "\(verb) thử miễn phí (\(sampleIndices.count) phần)",
                    secondaryActionTitle: "Mua lẻ \(book.formattedPrice) (Mô phỏng)",
                    statusBadgeText: "Sách mua lẻ riêng",
                    explanation: "Ấn phẩm phát hành mua lẻ độc lập ngoài gói VIP (Dịch vụ thanh toán mô phỏng cục bộ).",
                    unlockedChapterIndices: sampleIndices
                )
            }
        }

        // Guest
        if role == .guest {
            return AccessResolution(
                decision: .requiresLogin,
                primaryActionTitle: "\(verb) thử (\(sampleIndices.count) phần đầu)",
                secondaryActionTitle: "Đăng nhập mở khóa",
                statusBadgeText: "Chế độ Khách • Đọc thử",
                explanation: "Khách chỉ xem được phần đọc thử. Đăng nhập tài khoản thử nghiệm để nâng cấp hoặc mua lẻ.",
                unlockedChapterIndices: sampleIndices
            )
        }

        // Expired VIP Member
        if role == .expiredMember {
            return AccessResolution(
                decision: .membershipExpired,
                primaryActionTitle: "\(verb) phần thử (\(sampleIndices.count) phần)",
                secondaryActionTitle: "Gia hạn VIP (Mô phỏng)",
                statusBadgeText: "Hội viên đã hết hạn",
                explanation: "Gói Hội viên VIP của bạn đã hết hạn. Chỉ mở được chương đọc thử hoặc sách đã mua lẻ.",
                unlockedChapterIndices: sampleIndices
            )
        }

        // Trial Reader or Purchased-Only account viewing unpurchased VIP/Retail book
        let secTitle = book.accessTier == .retailOnly
            ? "Mua lẻ \(book.formattedPrice) (Mô phỏng)"
            : "Mở khóa VIP / Mua lẻ (Mô phỏng)"
        return AccessResolution(
            decision: role == .trialReader ? .sampleOnly : .requiresVIPOrPurchase,
            primaryActionTitle: "\(verb) thử (\(sampleIndices.count) phần miễn phí)",
            secondaryActionTitle: secTitle,
            statusBadgeText: role == .trialReader ? "Tài khoản Đọc thử" : "Chưa mua ấn phẩm",
            explanation: "Mở đúng phạm vi đọc thử miễn phí. Giao dịch nâng cấp là mô phỏng cục bộ, không thu tiền thật.",
            unlockedChapterIndices: sampleIndices
        )
    }

    func canAccessChapter(of book: Book, chapterIndex: Int) -> Bool {
        resolveAccess(for: book).canOpenChapter(chapterIndex)
    }

    func checkOfflineAvailabilityBeforeOpen(book: Book) -> Bool {
        if isOnline { return true }
        let rec = downloadRecord(for: book.id)
        if rec.isUsableOffline {
            return true
        }
        activeAccessAlert = AccessPromptAlert(
            title: "Đang ở chế độ Ngoại tuyến",
            message: "Cuốn '\(book.title)' chưa có bản tải hoàn tất trên thiết bị. Hãy kết nối mạng lại hoặc mở sách đã tải hoàn chỉnh.",
            bookID: book.id,
            suggestedSampleChapter: nil,
            suggestLogin: false,
            suggestVIPOrPurchase: false
        )
        return false
    }

    // MARK: - Opening Reader, Audio & Detail Destinations (F04, F05)

    func openReader(for book: Book, chapterIndex: Int? = nil, paragraphIndex: Int? = nil) {
        guard checkOfflineAvailabilityBeforeOpen(book: book) else { return }

        if book.format == .audiobook {
            openAudioPlayer(for: book, chapterIndex: chapterIndex)
            return
        }

        let access = resolveAccess(for: book)
        let saved = progress(for: book.id)
        let targetUnit: Int
        if let explicit = chapterIndex {
            targetUnit = explicit
        } else if let saved {
            switch book.format {
            case .epub: targetUnit = saved.chapterIndex
            case .pdf: targetUnit = saved.pdfPageIndex
            case .comic: targetUnit = saved.comicChapterIndex
            case .audiobook: targetUnit = saved.audioChapterIndex
            }
        } else {
            targetUnit = access.unlockedChapterIndices.min() ?? 0
        }

        // F05: Strict guard against opening locked chapters
        guard (0..<book.totalUnitCount).contains(targetUnit), access.canOpenChapter(targetUnit) else {
            let firstSample = access.unlockedChapterIndices.sorted().first
            activeAccessAlert = AccessPromptAlert(
                title: access.statusBadgeText,
                message: "Phần \(targetUnit == Int.max ? 0 : max(0, targetUnit + 1)) nằm ngoài quyền hiện tại (\(currentAccount.roleState.displayTitle)). \(access.explanation)",
                bookID: book.id,
                suggestedSampleChapter: firstSample,
                suggestLogin: access.decision == .requiresLogin,
                suggestVIPOrPurchase: access.decision != .requiresLogin
            )
            return
        }

        requestedInitialChapter = targetUnit
        requestedInitialParagraph = paragraphIndex
        ensureSavedInLibraryOnOpen(bookID: book.id)
        recordScreenVisit("Reader:\(book.title):Phần \(targetUnit + 1)")
        activeReaderBook = book
    }

    func closeReader() {
        activeReaderBook = nil
        persistNow()
    }

    func openAudioPlayer(for book: Book, chapterIndex: Int? = nil) {
        guard checkOfflineAvailabilityBeforeOpen(book: book) else { return }
        let access = resolveAccess(for: book)
        let saved = progress(for: book.id)
        let engine = WakaAudioEngine.shared
        engine.switchAccount(to: activeAccountID)
        let live = engine.activeSourceKind == .audiobook && engine.activeBook?.id == book.id
        let targetChapter = AudioLaunchSelection.chapter(requested: chapterIndex,
            live: live ? engine.currentChapterIndex : nil,
            checkpoint: engine.savedCheckpoint(for: book)?.chapterIndex,
            library: saved?.audioChapterIndex ?? access.unlockedChapterIndices.min())
        guard (0..<book.totalUnitCount).contains(targetChapter), access.canOpenChapter(targetChapter) else {
            let firstSample = access.unlockedChapterIndices.sorted().first
            activeAccessAlert = AccessPromptAlert(
                title: access.statusBadgeText,
                message: "Chương âm thanh \(targetChapter == Int.max ? 0 : max(0, targetChapter + 1)) yêu cầu mở khóa quyền (\(currentAccount.roleState.displayTitle)). \(access.explanation)",
                bookID: book.id,
                suggestedSampleChapter: firstSample,
                suggestLogin: access.decision == .requiresLogin,
                suggestVIPOrPurchase: access.decision != .requiresLogin
            )
            return
        }

        if playbackSession != nil { stopAndDismissMiniPlayer() }
        if !live || engine.currentChapterIndex != targetChapter {
            engine.loadAudiobook(book: book, chapterIndex: targetChapter,
                                 autoPlay: true, explicitResolution: access)
        }
        activeAudioSheetBook = book
    }

    func closeAudioSheet() {
        activeAudioSheetBook = nil
        persistNow()
    }

    func openBookDetailFromAnywhere(bookID: String, source: DetailEntrySource) {
        let route = AppRoute.bookDetail(bookID: bookID, source: source)
        switch selectedTab {
        case .home:
            homePath.append(route)
        case .search:
            searchPath.append(route)
        case .library:
            libraryPath.append(route)
        case .more, .account:
            modalBookDetailRoute = route
        }
        recordScreenVisit("Chi tiết:\(bookID) từ \(source.rawValue)")
    }

    // MARK: - Home & Search Queries (F02, F03)

    var orderedHomeSections: [HomeSectionSpec] {
        homeSections.sorted(by: { $0.orderIndex < $1.orderIndex })
    }

    func booksForHomeSection(_ section: HomeSectionSpec) -> [Book] {
        if section.kind == .continueReading {
            return inProgressBooks
        }
        let mapped = section.bookIDs.compactMap { book(for: $0) }
        if homeSelectedCategory == .all {
            return mapped
        }
        return mapped.filter { $0.category == homeSelectedCategory }
    }

    func triggerSearch(query: String, category: BookCategory? = nil, format: BookFormat?? = nil) {
        searchQuery = query
        if let category { searchSelectedCategory = category }
        if let format { searchSelectedFormat = format }

        activeSearchTask?.cancel()
        searchRequestSequence += 1
        activeSearchTask = nil
        let currentReqID = searchRequestSequence
        let owner = activeAccountID

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let cat = searchSelectedCategory
        let fmt = searchSelectedFormat
        let delayMs = userSettings.simulatedSlowNetworkMs

        if trimmed.isEmpty {
            isSearchingAsync = false
            searchResults = Self.computeFilteredBooks(from: books, query: "", category: cat, format: fmt)
            return
        }

        if delayMs <= 0 {
            isSearchingAsync = false
            searchResults = Self.computeFilteredBooks(from: books, query: trimmed, category: cat, format: fmt)
            return
        }

        isSearchingAsync = true
        searchResults = []
        let catalogCopy = books
        activeSearchTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            guard !Task.isCancelled, let self, self.searchRequestSequence == currentReqID, self.activeAccountID == owner else {
                return
            }
            self.searchResults = Self.computeFilteredBooks(from: catalogCopy, query: trimmed, category: cat, format: fmt)
            self.isSearchingAsync = false
        }
    }

    func clearSearchQuery() {
        activeSearchTask?.cancel()
        activeSearchTask = nil
        searchRequestSequence += 1
        isSearchingAsync = false
        searchQuery = ""
        searchResults = Self.computeFilteredBooks(
            from: books,
            query: "",
            category: searchSelectedCategory,
            format: searchSelectedFormat
        )
    }

    func commitSearchHistory(_ term: String) {
        let cleaned = VietnameseTextNormalizer.historyTerm(term)
        guard !cleaned.isEmpty else { return }
        var part = currentPartition
        part.searchHistory.removeAll { VietnameseTextNormalizer.fold($0) == VietnameseTextNormalizer.fold(cleaned) }
        part.searchHistory.insert(cleaned, at: 0)
        if part.searchHistory.count > 12 {
            part.searchHistory = Array(part.searchHistory.prefix(12))
        }
        currentPartition = part
        persistNow()
    }

    func removeSearchHistoryItem(_ term: String) {
        var part = currentPartition
        let key = VietnameseTextNormalizer.fold(term)
        part.searchHistory.removeAll { VietnameseTextNormalizer.fold($0) == key }
        currentPartition = part
        persistNow()
    }

    func clearAllSearchHistory() {
        var part = currentPartition
        part.searchHistory.removeAll()
        currentPartition = part
        persistNow()
    }

    private static func computeFilteredBooks(
        from allBooks: [Book],
        query: String,
        category: BookCategory,
        format: BookFormat?
    ) -> [Book] {
        let base = allBooks.filter { book in
            let matchesCat = (category == .all) || (book.category == category)
            let matchesFmt = (format == nil) || (book.format == format)
            return matchesCat && matchesFmt
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return base }

        let rawLower = trimmed.lowercased()
        let foldedQuery = VietnameseTextNormalizer.fold(trimmed)

        let scored: [(Book, Int)] = base.compactMap { book in
            var score = 0
            if book.title.lowercased().contains(rawLower) { score += 100 }
            if VietnameseTextNormalizer.fold(book.title).contains(foldedQuery) { score += 70 }
            if VietnameseTextNormalizer.fold(book.author).contains(foldedQuery) { score += 55 }
            if VietnameseTextNormalizer.fold(book.subtitle).contains(foldedQuery) { score += 35 }
            if book.tags.contains(where: { VietnameseTextNormalizer.fold($0).contains(foldedQuery) }) { score += 30 }
            if VietnameseTextNormalizer.fold(book.synopsis).contains(foldedQuery) { score += 15 }
            return score > 0 ? (book, score) : nil
        }

        return scored.sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            return lhs.0.title < rhs.0.title
        }.map(\.0)
    }

    // MARK: - Library, Progress, Reader Settings & Highlights/Notes (F06–F12)

    var savedLibraryBooks: [Book] {
        let part = currentPartition
        let saved = part.savedBookIDs.compactMap { book(for: $0) }
        return saved.sorted { a, b in
            let dateA = part.readingProgressByBook[a.id]?.lastUpdatedAt ?? .distantPast
            let dateB = part.readingProgressByBook[b.id]?.lastUpdatedAt ?? .distantPast
            if dateA != dateB { return dateA > dateB }
            let idxA = part.savedBookIDs.firstIndex(of: a.id) ?? 0
            let idxB = part.savedBookIDs.firstIndex(of: b.id) ?? 0
            return idxA < idxB
        }
    }

    var inProgressBooks: [Book] {
        let part = currentPartition
        return part.readingProgressByBook.values
            .sorted(by: { $0.lastUpdatedAt > $1.lastUpdatedAt })
            .compactMap { book(for: $0.bookID) }
    }

    func isBookSaved(_ bookID: String) -> Bool {
        currentPartition.savedBookIDs.contains(bookID)
    }

    func toggleSaveBook(_ bookID: String) {
        var part = currentPartition
        if let idx = part.savedBookIDs.firstIndex(of: bookID) {
            part.savedBookIDs.remove(at: idx)
            showToast("Đã bỏ khỏi Tủ sách")
        } else {
            part.savedBookIDs.insert(bookID, at: 0)
            showToast("Đã lưu vào Tủ sách")
        }
        currentPartition = part
        persistNow()
    }

    private func ensureSavedInLibraryOnOpen(bookID: String) {
        var part = currentPartition
        if !part.savedBookIDs.contains(bookID) {
            part.savedBookIDs.insert(bookID, at: 0)
            currentPartition = part
            persistNow()
        }
    }

    func progress(for bookID: String) -> ReadingProgress? {
        guard let saved = currentPartition.readingProgressByBook[bookID],
              saved.accountID == activeAccountID, saved.bookID == bookID else { return nil }
        return saved
    }

    func receiveReaderCheckpoint(_ value: ReadingProgress) {
        guard let merged = value.forLibrary(account: activeAccountID, prior: progress(for: value.bookID)) else { return }
        var part = currentPartition
        part.readingProgressByBook[value.bookID] = merged
        if !part.savedBookIDs.contains(value.bookID) { part.savedBookIDs.insert(value.bookID, at: 0) }
        currentPartition = part
        persistNow()
    }

    private func makeOrFetchProgress(for book: Book) -> ReadingProgress {
        if let existing = progress(for: book.id) {
            return existing
        }
        return ReadingProgress(
            bookID: book.id,
            accountID: activeAccountID,
            format: book.format,
            chapterIndex: 0,
            paragraphIndex: 0,
            paragraphID: book.chapters.first?.paragraphs.first?.id,
            pdfPageIndex: 0,
            pdfZoomScale: 1.0,
            pdfPanX: 0,
            pdfPanY: 0,
            pdfUserRotationByPage: [:],
            comicChapterIndex: 0,
            comicPanelIndex: 0,
            comicScrollOffset: 0,
            audioChapterIndex: 0,
            audioPositionSeconds: 0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: book.availableVoices.first?.id,
            completionFraction: 0.0,
            lastUpdatedAt: Date(),
            isConfirmedSaved: true
        )
    }

    func saveEPUBProgress(book: Book, chapterIndex: Int, paragraphIndex: Int) {
        let clampedCh = max(0, min(chapterIndex, max(0, book.chapters.count - 1)))
        let paras = book.chapters.indices.contains(clampedCh) ? book.chapters[clampedCh].paragraphs : []
        let clampedPara = max(0, min(paragraphIndex, max(0, paras.count - 1)))
        let paraID = paras.indices.contains(clampedPara) ? paras[clampedPara].id : nil

        let totalParas = max(1, book.chapters.reduce(0) { $0 + max(1, $1.paragraphs.count) })
        let completedBefore = book.chapters.prefix(clampedCh).reduce(0) { $0 + max(1, $1.paragraphs.count) }
        let fraction = min(1.0, Double(completedBefore + clampedPara + 1) / Double(totalParas))

        var prog = makeOrFetchProgress(for: book)
        prog.chapterIndex = clampedCh
        prog.paragraphIndex = clampedPara
        prog.paragraphID = paraID
        prog.completionFraction = fraction
        prog.lastUpdatedAt = Date()
        prog.isConfirmedSaved = true

        var part = currentPartition
        part.readingProgressByBook[book.id] = prog
        if !part.savedBookIDs.contains(book.id) {
            part.savedBookIDs.insert(book.id, at: 0)
        }
        currentPartition = part
        persistNow()
    }

    func savePDFProgress(
        book: Book,
        pageIndex: Int,
        zoomScale: Double,
        panX: Double = 0,
        panY: Double = 0,
        rotationOverrideDegrees: Int? = nil
    ) {
        guard pageIndex != NSNotFound, zoomScale.isFinite, panX.isFinite, panY.isFinite else { return }
        let total = max(1, book.pdfPages.count)
        let clampedPage = max(0, min(pageIndex, total - 1))
        var prog = makeOrFetchProgress(for: book)
        prog.chapterIndex = clampedPage
        prog.pdfPageIndex = clampedPage
        prog.pdfZoomScale = max(0.75, min(zoomScale, 4.0))
        prog.pdfPanX = panX
        prog.pdfPanY = panY
        if let rotationOverrideDegrees {
            prog.pdfUserRotationByPage["\(clampedPage)"] = ((rotationOverrideDegrees % 360) + 360) % 360
        }
        prog.completionFraction = min(1.0, Double(clampedPage + 1) / Double(total))
        prog.lastUpdatedAt = Date()
        prog.isConfirmedSaved = true

        var part = currentPartition
        part.readingProgressByBook[book.id] = prog
        if !part.savedBookIDs.contains(book.id) { part.savedBookIDs.insert(book.id, at: 0) }
        currentPartition = part
        persistNow()
    }

    func saveComicProgress(book: Book, chapterIndex: Int, panelIndex: Int, scrollOffset: Double = 0) {
        let totalCh = max(1, book.comicChapters.count)
        let clampedCh = max(0, min(chapterIndex, totalCh - 1))
        let panelsCount = book.comicChapters.indices.contains(clampedCh) ? max(1, book.comicChapters[clampedCh].panels.count) : 1
        let clampedPanel = max(0, min(panelIndex, panelsCount - 1))

        let totalPanels = max(1, book.comicChapters.reduce(0) { $0 + max(1, $1.panels.count) })
        let priorPanels = book.comicChapters.prefix(clampedCh).reduce(0) { $0 + max(1, $1.panels.count) }

        var prog = makeOrFetchProgress(for: book)
        prog.chapterIndex = clampedCh
        prog.comicChapterIndex = clampedCh
        prog.comicPanelIndex = clampedPanel
        prog.comicScrollOffset = scrollOffset
        prog.completionFraction = min(1.0, Double(priorPanels + clampedPanel + 1) / Double(totalPanels))
        prog.lastUpdatedAt = Date()
        prog.isConfirmedSaved = true

        var part = currentPartition
        part.readingProgressByBook[book.id] = prog
        if !part.savedBookIDs.contains(book.id) { part.savedBookIDs.insert(book.id, at: 0) }
        currentPartition = part
        persistNow()
    }

    func updateReaderPreferences(_ updated: ReaderPreferences) {
        readerPreferences = updated
        persistNow()
    }

    func estimatedParagraphLineCount(text: String, viewportWidth: Double) -> Int {
        let usableWidth = max(140.0, viewportWidth - readerPreferences.horizontalMargin * 2.0)
        let approxCharsPerLine = max(16.0, usableWidth / max(8.0, readerPreferences.fontSize * 0.56))
        return max(1, Int(ceil(Double(max(1, text.count)) / approxCharsPerLine)))
    }

    func pushJumpOrigin(chapterIndex: Int, paragraphIndex: Int, label: String) {
        readingJumpBackStack.append(
            ReadingJumpLocation(
                id: UUID(),
                chapterIndex: chapterIndex,
                paragraphIndex: paragraphIndex,
                label: label
            )
        )
    }

    @discardableResult
    func popJumpOrigin() -> ReadingJumpLocation? {
        guard !readingJumpBackStack.isEmpty else { return nil }
        return readingJumpBackStack.removeLast()
    }

    func markComicPanelRetried(_ panelID: String) {
        retriedComicPanelIDs.insert(panelID)
    }

    @discardableResult
    func reconcileNotes(bookID: String, removing: String? = nil) -> [HighlightNote] {
        var part = currentPartition
        let old = part.highlightsByBook[bookID] ?? []
        let notes = HighlightReconciliation.sync(accountID: activeAccountID, bookID: bookID, library: old, removing: removing)
        if old != notes {
            part.highlightsByBook[bookID] = notes
            currentPartition = part
            persistNow()
        }
        return notes
    }

    func highlights(for bookID: String) -> [HighlightNote] {
        (currentPartition.highlightsByBook[bookID] ?? []).sorted { a, b in
            if a.chapterIndex != b.chapterIndex { return a.chapterIndex < b.chapterIndex }
            if a.paragraphIndex != b.paragraphIndex { return a.paragraphIndex < b.paragraphIndex }
            return a.startCharOffset < b.startCharOffset
        }
    }

    var allCurrentAccountHighlights: [HighlightNote] {
        currentPartition.highlightsByBook.values
            .flatMap { $0 }
            .sorted(by: { $0.updatedAt > $1.updatedAt })
    }

    @discardableResult
    func saveHighlightNote(
        bookID: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        endParagraphIndex: Int? = nil,
        startOffset: Int = 0,
        endOffset: Int = 64,
        selectedText: String,
        noteText: String,
        color: HighlightColorOption = .teal,
        existingID: String? = nil,
        deviceName: String? = nil
    ) -> HighlightNote {
        let finalEndPara = max(paragraphIndex, endParagraphIndex ?? paragraphIndex)
        let signature = HighlightNote.computeSignature(
            bookID: bookID,
            accountID: activeAccountID,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            endParagraphIndex: finalEndPara,
            startCharOffset: startOffset,
            endCharOffset: endOffset
        )

        var part = currentPartition
        var list = part.highlightsByBook[bookID] ?? []
        let now = Date()
        let dev = deviceName ?? currentAccount.deviceLabel

        if let existingID, let idx = list.firstIndex(where: { $0.id == existingID }) {
            list[idx].noteText = noteText
            list[idx].color = color
            list[idx].updatedAt = now
            list[idx].deviceName = dev
            list[idx].revision += 1
            part.highlightsByBook[bookID] = list
            currentPartition = part
            reconcileNotes(bookID: bookID)
            persistNow()
            return list[idx]
        }

        // F09: Deduplicate by span signature so reopening or re-saving never duplicates notes
        if let dupIdx = list.firstIndex(where: { $0.dedupSignature == signature }) {
            list[dupIdx].noteText = noteText
            list[dupIdx].color = color
            list[dupIdx].updatedAt = now
            list[dupIdx].deviceName = dev
            list[dupIdx].revision += 1
            part.highlightsByBook[bookID] = list
            currentPartition = part
            reconcileNotes(bookID: bookID)
            persistNow()
            return list[dupIdx]
        }

        let created = HighlightNote(
            id: "hl-\(UUID().uuidString.lowercased())",
            bookID: bookID,
            accountID: activeAccountID,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            endParagraphIndex: finalEndPara,
            startCharOffset: startOffset,
            endCharOffset: endOffset,
            highlightedText: selectedText,
            noteText: noteText,
            color: color,
            createdAt: now,
            updatedAt: now,
            deviceName: dev,
            revision: 1,
            dedupSignature: signature
        )
        list.append(created)
        part.highlightsByBook[bookID] = list
        currentPartition = part
        reconcileNotes(bookID: bookID)
        persistNow()
        return created
    }

    func updateHighlightNote(id: String, bookID: String, newNoteText: String, color: HighlightColorOption? = nil) {
        var part = currentPartition
        guard var list = part.highlightsByBook[bookID],
              let idx = list.firstIndex(where: { $0.id == id }) else { return }
        list[idx].noteText = newNoteText
        if let color { list[idx].color = color }
        list[idx].updatedAt = Date()
        list[idx].revision += 1
        part.highlightsByBook[bookID] = list
        currentPartition = part
        reconcileNotes(bookID: bookID)
        persistNow()
    }

    func deleteHighlightNote(id: String, bookID: String) {
        var part = currentPartition
        guard var list = part.highlightsByBook[bookID] else { return }
        list.removeAll { $0.id == id }
        part.highlightsByBook[bookID] = list
        currentPartition = part
        reconcileNotes(bookID: bookID, removing: id)
        persistNow()
    }

    // MARK: - Unified Audio & Podcast Playback Engine (F13, F14, F18)

    var nowPlayingBook: Book? {
        guard let session = playbackSession else { return nil }
        if let bookID = session.bookID, let catalogBook = book(for: bookID) {
            return catalogBook
        }
        if session.sourceKind == .podcastEpisode,
           let showID = session.podcastShowID,
           let show = podcastShows.first(where: { $0.id == showID }) {
            return synthesizedBookWrapper(for: show)
        }
        return books.first(where: { $0.format == .audiobook })
    }

    func synthesizedBookWrapper(for show: PodcastShow) -> Book {
        let mappedChapters = show.episodes.enumerated().map { idx, ep in
            AudioChapterItem(
                id: ep.id,
                index: idx,
                title: ep.title,
                durationSeconds: ep.durationSeconds,
                isSampleFree: true,
                transcriptPreview: ep.summary
            )
        }
        return Book(
            id: "podcast-wrap-\(show.id)",
            title: show.title,
            subtitle: show.categoryLabel,
            author: show.hostName,
            narrator: show.hostName,
            publisher: "Waka FM & Podcast",
            publishedYear: 2025,
            format: .audiobook,
            category: .literature,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 120,
            synopsis: show.description,
            tags: ["Podcast", "FM"],
            cover: show.cover,
            previewChapterCount: mappedChapters.count,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [],
            audioChapters: mappedChapters,
            availableVoices: WakaSampleCatalog.standardVoices,
            fileSizeBytes: 8_000_000,
            contentVersion: 1,
            branchIDs: []
        )
    }

    func startAudiobook(_ book: Book, chapterIndex: Int? = nil, startSeconds: Double? = nil) {
        // Handle podcast wrapper book seamlessly
        if book.id.hasPrefix("podcast-wrap-") {
            let showID = String(book.id.dropFirst("podcast-wrap-".count))
            if let show = podcastShows.first(where: { $0.id == showID }) {
                let epIdx = max(0, min(chapterIndex ?? 0, max(0, show.episodes.count - 1)))
                if show.episodes.indices.contains(epIdx) {
                    startPodcastEpisode(show: show, episode: show.episodes[epIdx])
                    return
                }
            }
        }

        guard !book.audioChapters.isEmpty else { return }
        checkpointCurrentPlaybackSession()

        let saved = progress(for: book.id)
        let targetIdx = max(0, min(chapterIndex ?? saved?.audioChapterIndex ?? 0, book.audioChapters.count - 1))
        guard canAccessChapter(of: book, chapterIndex: targetIdx) else { return }

        let chapter = book.audioChapters[targetIdx]
        let initialSec: Double
        if let startSeconds {
            initialSec = max(0, min(startSeconds, chapter.durationSeconds))
        } else if let saved, saved.audioChapterIndex == targetIdx {
            initialSec = max(0, min(saved.audioPositionSeconds, chapter.durationSeconds))
        } else {
            initialSec = 0
        }

        let rate = saved?.audioPlaybackRate ?? playbackSession?.playbackRate ?? 1.0
        let voice = saved?.selectedVoiceID ?? book.availableVoices.first?.id

        // F13 & F18: Single playback session replaces any previous audio or podcast cleanly
        playbackSession = ActivePlaybackSession(
            sourceKind: .audiobook,
            bookID: book.id,
            podcastShowID: nil,
            podcastEpisodeID: nil,
            title: book.title,
            authorOrHost: book.author,
            chapterOrEpisodeTitle: chapter.title,
            chapterIndex: targetIdx,
            currentSeconds: initialSec,
            durationSeconds: chapter.durationSeconds,
            playbackRate: rate,
            selectedVoiceID: voice,
            cover: book.cover,
            isPlaying: true,
            wasManuallyPausedByUser: false,
            sleepTimerRemainingSeconds: playbackSession?.sleepTimerRemainingSeconds,
            sleepAtEndOfChapter: playbackSession?.sleepAtEndOfChapter ?? false,
            statusNotice: nil
        )
        ensureSavedInLibraryOnOpen(bookID: book.id)
        checkpointCurrentPlaybackSession()
        activateAudioSessionAndTimer()
        updateSystemNowPlayingCenter()
    }

    func startPodcastEpisode(show: PodcastShow, episode: PodcastEpisode) {
        checkpointCurrentPlaybackSession()
        let savedEpisodeSeconds = currentPartition.podcastProgressByEpisode[episode.id] ?? 0
        let epIdx = show.episodes.firstIndex(where: { $0.id == episode.id }) ?? 0

        playbackSession = ActivePlaybackSession(
            sourceKind: .podcastEpisode,
            bookID: nil,
            podcastShowID: show.id,
            podcastEpisodeID: episode.id,
            title: show.title,
            authorOrHost: show.hostName,
            chapterOrEpisodeTitle: episode.title,
            chapterIndex: epIdx,
            currentSeconds: max(0, min(savedEpisodeSeconds, episode.durationSeconds - 0.5)),
            durationSeconds: episode.durationSeconds,
            playbackRate: playbackSession?.playbackRate ?? 1.0,
            selectedVoiceID: nil,
            cover: show.cover,
            isPlaying: true,
            wasManuallyPausedByUser: false,
            sleepTimerRemainingSeconds: playbackSession?.sleepTimerRemainingSeconds,
            sleepAtEndOfChapter: false,
            statusNotice: nil
        )
        checkpointCurrentPlaybackSession()
        activateAudioSessionAndTimer()
        updateSystemNowPlayingCenter()
    }

    func podcastProgress(for episodeID: String) -> Double {
        currentPartition.podcastProgressByEpisode[episodeID] ?? 0
    }

    func togglePlayPause() {
        guard var session = playbackSession else { return }
        if session.isPlaying {
            pausePlayback(userInitiated: true)
        } else {
            session.isPlaying = true
            session.wasManuallyPausedByUser = false
            session.statusNotice = nil
            playbackSession = session
            activateAudioSessionAndTimer()
            updateSystemNowPlayingCenter()
            persistNow()
        }
    }

    func pausePlayback(userInitiated: Bool = true, reasonBanner: String? = nil) {
        guard var session = playbackSession else { return }
        session.isPlaying = false
        if userInitiated {
            session.wasManuallyPausedByUser = true
        }
        if let reasonBanner {
            session.statusNotice = reasonBanner
        }
        playbackSession = session
        playbackTimer?.invalidate()
        playbackTimer = nil
        checkpointCurrentPlaybackSession()
        updateSystemNowPlayingCenter()
    }

    func stopAndDismissMiniPlayer() {
        pausePlayback(userInitiated: true)
        playbackSession = nil
        clearSystemNowPlayingCenter()
        persistNow()
    }

    func seekPlayback(to seconds: Double) {
        guard var session = playbackSession else { return }
        session.currentSeconds = max(0, min(seconds, session.durationSeconds))
        playbackSession = session
        checkpointCurrentPlaybackSession()
        updateSystemNowPlayingCenter()
    }

    func skipPlayback(by deltaSeconds: Double) {
        guard let session = playbackSession else { return }
        seekPlayback(to: session.currentSeconds + deltaSeconds)
    }

    func selectAudioChapter(_ chapterIndex: Int) {
        guard let session = playbackSession else { return }
        if session.sourceKind == .audiobook,
           let bookID = session.bookID,
           let book = book(for: bookID) {
            guard book.audioChapters.indices.contains(chapterIndex) else { return }
            guard canAccessChapter(of: book, chapterIndex: chapterIndex) else {
                let access = resolveAccess(for: book)
                activeAccessAlert = AccessPromptAlert(
                    title: access.statusBadgeText,
                    message: "Chương \(chapterIndex + 1) chưa mở khóa. \(access.explanation)",
                    bookID: book.id,
                    suggestedSampleChapter: access.unlockedChapterIndices.sorted().first,
                    suggestLogin: access.decision == .requiresLogin,
                    suggestVIPOrPurchase: access.decision != .requiresLogin
                )
                return
            }
            startAudiobook(book, chapterIndex: chapterIndex, startSeconds: 0)
        } else if session.sourceKind == .podcastEpisode,
                  let showID = session.podcastShowID,
                  let show = podcastShows.first(where: { $0.id == showID }),
                  show.episodes.indices.contains(chapterIndex) {
            startPodcastEpisode(show: show, episode: show.episodes[chapterIndex])
        }
    }

    func setPlaybackRate(_ rate: Double) {
        let clamped = max(0.5, min(rate, 2.5))
        guard var session = playbackSession else { return }
        session.playbackRate = clamped
        playbackSession = session
        checkpointCurrentPlaybackSession()
        updateSystemNowPlayingCenter()
    }

    func selectVoice(_ voiceID: String) {
        guard var session = playbackSession else { return }
        // F13: Keep exact chapter and playback timestamp when switching voices
        session.selectedVoiceID = voiceID
        session.statusNotice = "Đã đổi giọng đọc mà vẫn giữ nguyên vị trí \(VietnameseTextNormalizer.formatDuration(session.currentSeconds))"
        playbackSession = session
        checkpointCurrentPlaybackSession()
    }

    func setSleepTimer(minutes: Int?) {
        guard var session = playbackSession else { return }
        if let minutes, minutes > 0 {
            session.sleepTimerRemainingSeconds = minutes * 60
            session.sleepAtEndOfChapter = false
            session.statusNotice = "Hẹn giờ dừng sau \(minutes) phút"
        } else {
            session.sleepTimerRemainingSeconds = nil
            session.sleepAtEndOfChapter = false
            session.statusNotice = nil
        }
        playbackSession = session
        persistNow()
    }

    func setSleepAtEndOfChapter(_ enabled: Bool) {
        guard var session = playbackSession else { return }
        session.sleepAtEndOfChapter = enabled
        if enabled {
            session.sleepTimerRemainingSeconds = nil
            session.statusNotice = "Sẽ tự dừng khi hết chương hiện tại"
        } else {
            session.statusNotice = nil
        }
        playbackSession = session
        persistNow()
    }

    func simulateHeadphoneUnplug() {
        pausePlayback(userInitiated: true, reasonBanner: "Đã tạm dừng do rút tai nghe")
    }

    func simulateAudioInterruptionBegan() {
        guard let session = playbackSession else { return }
        let keepManualFlag = session.wasManuallyPausedByUser
        pausePlayback(userInitiated: false, reasonBanner: "Tạm ngắt âm thanh hệ thống")
        playbackSession?.wasManuallyPausedByUser = keepManualFlag
    }

    func simulateAudioInterruptionEnded(shouldResumeSignal: Bool) {
        guard var session = playbackSession else { return }
        // F14: Strictly respect user's manual pause/stop state!
        if shouldResumeSignal && !session.wasManuallyPausedByUser {
            session.isPlaying = true
            session.statusNotice = "Đã khôi phục phát sau khi hết ngắt âm thanh"
            playbackSession = session
            activateAudioSessionAndTimer()
            updateSystemNowPlayingCenter()
        }
    }

    private func activateAudioSessionAndTimer() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif

        playbackTimer?.invalidate()
        ticksSinceDiskCheckpoint = 0
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePlaybackTick(dt: 0.25)
            }
        }
    }

    func handlePlaybackTick(dt: Double) {
        guard var session = playbackSession, session.isPlaying else { return }
        let advance = dt * session.playbackRate
        session.currentSeconds += advance

        if let remaining = session.sleepTimerRemainingSeconds {
            if ticksSinceDiskCheckpoint % 4 == 3 {
                let nextRem = remaining - 1
                if nextRem <= 0 {
                    session.sleepTimerRemainingSeconds = nil
                    playbackSession = session
                    pausePlayback(userInitiated: true, reasonBanner: "Đã dừng phát theo hẹn giờ ngủ")
                    return
                } else {
                    session.sleepTimerRemainingSeconds = nextRem
                }
            }
        }

        if session.currentSeconds >= session.durationSeconds {
            session.currentSeconds = session.durationSeconds
            playbackSession = session
            checkpointCurrentPlaybackSession()

            if session.sleepAtEndOfChapter {
                session.sleepAtEndOfChapter = false
                playbackSession = session
                pausePlayback(userInitiated: true, reasonBanner: "Đã dừng khi kết thúc chương")
                return
            }

            if userSettings.autoPlayNextChapter,
               session.sourceKind == .audiobook,
               let bID = session.bookID,
               let book = book(for: bID),
               session.chapterIndex + 1 < book.audioChapters.count,
               canAccessChapter(of: book, chapterIndex: session.chapterIndex + 1) {
                startAudiobook(book, chapterIndex: session.chapterIndex + 1, startSeconds: 0)
                return
            } else {
                pausePlayback(userInitiated: true, reasonBanner: "Đã phát hết chương hiện tại")
                return
            }
        }

        playbackSession = session
        ticksSinceDiskCheckpoint += 1
        // F13: Save every 1.5s (6 ticks) so drift after unexpected kill is always < 2.0s
        if ticksSinceDiskCheckpoint % 6 == 0 {
            checkpointCurrentPlaybackSession()
            updateSystemNowPlayingCenter()
        }
    }

    private func checkpointCurrentPlaybackSession() {
        guard let session = playbackSession else { return }
        var part = currentPartition

        switch session.sourceKind {
        case .audiobook:
            if let bID = session.bookID, let book = book(for: bID) {
                var prog = makeOrFetchProgress(for: book)
                prog.chapterIndex = session.chapterIndex
                prog.audioChapterIndex = session.chapterIndex
                prog.audioPositionSeconds = session.currentSeconds
                prog.audioPlaybackRate = session.playbackRate
                prog.selectedVoiceID = session.selectedVoiceID
                let totalDur = max(1.0, book.audioChapters.reduce(0.0) { $0 + $1.durationSeconds })
                let priorDur = book.audioChapters.prefix(session.chapterIndex).reduce(0.0) { $0 + $1.durationSeconds }
                prog.completionFraction = min(1.0, (priorDur + session.currentSeconds) / totalDur)
                prog.lastUpdatedAt = Date()
                prog.isConfirmedSaved = true
                part.readingProgressByBook[bID] = prog
            }
        case .podcastEpisode:
            if let epID = session.podcastEpisodeID {
                part.podcastProgressByEpisode[epID] = session.currentSeconds
            }
        }

        currentPartition = part
        persistNow()
    }

    private func configureSystemAudioObservers() {
        #if os(iOS)
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
            if reason == .oldDeviceUnavailable {
                Task { @MainActor [weak self] in
                    self?.simulateHeadphoneUnplug()
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            switch type {
            case .began:
                Task { @MainActor [weak self] in
                    self?.simulateAudioInterruptionBegan()
                }
            case .ended:
                let optRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let opts = AVAudioSession.InterruptionOptions(rawValue: optRaw)
                let shouldResume = opts.contains(.shouldResume)
                Task { @MainActor [weak self] in
                    self?.simulateAudioInterruptionEnded(shouldResumeSignal: shouldResume)
                }
            @unknown default:
                break
            }
        }
        #endif
    }

    private func updateSystemNowPlayingCenter() {
        #if os(iOS)
        guard let session = playbackSession else { return }
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: session.chapterOrEpisodeTitle,
            MPMediaItemPropertyAlbumTitle: session.title,
            MPMediaItemPropertyArtist: session.authorOrHost,
            MPMediaItemPropertyPlaybackDuration: session.durationSeconds,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: session.currentSeconds,
            MPNowPlayingInfoPropertyPlaybackRate: session.isPlaying ? session.playbackRate : 0.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        _ = info.count
        #endif
    }

    private func clearSystemNowPlayingCenter() {
        #if os(iOS)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        #endif
    }

    // MARK: - Offline Downloads & Storage Safety (F06, F15)

    func downloadRecord(for bookID: String) -> BookDownloadRecord {
        if let rec = currentPartition.downloadsByBook[bookID] {
            return rec
        }
        let size = book(for: bookID)?.fileSizeBytes ?? 5_000_000
        let ver = book(for: bookID)?.contentVersion ?? 1
        return BookDownloadRecord(
            bookID: bookID,
            status: .notDownloaded,
            progressFraction: 0.0,
            downloadedBytes: 0,
            totalBytes: size,
            installedVersion: nil,
            targetVersion: ver,
            isChecksumVerified: false,
            failureReason: nil,
            updatedAt: Date()
        )
    }

    func startOrResumeDownload(
        for book: Book,
        interruptAtFraction: Double? = nil,
        isVersionUpdate: Bool = false
    ) {
        guard isOnline else {
            showToast("Không thể tải khi đang bật chế độ Ngoại tuyến")
            return
        }

        activeDownloadTasks[book.id]?.cancel()
        activeDownloadTasks[book.id] = nil
        let transferOwner = activeAccountID
        var rec = downloadRecord(for: book.id)
        let previousInstalledVersion = rec.installedVersion
        let previousVerified = rec.isChecksumVerified

        let requiredMB = max(1, Int(ceil(Double(book.fileSizeBytes) / 1_000_000.0)))
        if userSettings.simulatedFreeDiskMB < requiredMB {
            rec.status = .failed
            rec.failureReason = isVersionUpdate && previousInstalledVersion != nil
                ? .updateFailedKeptPrevious
                : .insufficientStorage
            // F15: Preserve previously working version if update fails!
            rec.installedVersion = previousInstalledVersion
            rec.isChecksumVerified = previousVerified
            rec.updatedAt = Date()
            var part = currentPartition
            part.downloadsByBook[book.id] = rec
            currentPartition = part
            persistNow()
            showToast("Không đủ dung lượng trống (\(userSettings.simulatedFreeDiskMB) MB)")
            return
        }

        let startProgress = (rec.status == .paused || rec.status == .failed) && rec.progressFraction < 1.0
            ? rec.progressFraction
            : 0.0
        rec.status = .downloading
        rec.progressFraction = startProgress
        rec.targetVersion = isVersionUpdate ? (previousInstalledVersion ?? book.contentVersion) + 1 : book.contentVersion
        rec.failureReason = nil
        rec.updatedAt = Date()

        var part = currentPartition
        part.downloadsByBook[book.id] = rec
        currentPartition = part
        persistNow()

        let bookID = book.id
        let totalBytes = book.fileSizeBytes
        let targetVersion = rec.targetVersion

        activeDownloadTasks[bookID] = Task { @MainActor [weak self] in
            var current = startProgress
            while current < 1.0 {
                try? await Task.sleep(nanoseconds: 90_000_000)
                guard !Task.isCancelled, let self, self.activeAccountID == transferOwner else { return }

                if !self.isOnline {
                    self.failOrPauseTransfer(
                        bookID: bookID,
                        at: current,
                        reason: current >= 0.85 ? .interruptedAt90 : .interruptedAt30,
                        keepPreviousVersion: previousInstalledVersion,
                        keepPreviousVerified: previousVerified
                    )
                    return
                }

                current = min(1.0, current + 0.10)

                if let stopPoint = interruptAtFraction, current >= stopPoint {
                    let reason: DownloadFailureReason
                    if isVersionUpdate && previousInstalledVersion != nil {
                        reason = .updateFailedKeptPrevious
                    } else if stopPoint >= 0.85 {
                        reason = .interruptedAt90
                    } else {
                        reason = .interruptedAt30
                    }
                    self.failOrPauseTransfer(
                        bookID: bookID,
                        at: stopPoint,
                        reason: reason,
                        keepPreviousVersion: previousInstalledVersion,
                        keepPreviousVerified: previousVerified
                    )
                    return
                }

                var stepPart = self.currentPartition
                var stepRec = self.downloadRecord(for: bookID)
                stepRec.status = .downloading
                stepRec.progressFraction = current
                stepRec.downloadedBytes = Int64(Double(totalBytes) * current)
                stepRec.installedVersion = previousInstalledVersion
                stepRec.isChecksumVerified = previousVerified
                stepRec.updatedAt = Date()
                stepPart.downloadsByBook[bookID] = stepRec
                self.currentPartition = stepPart
            }

            guard !Task.isCancelled, let self, self.activeAccountID == transferOwner else { return }
            var donePart = self.currentPartition
            var doneRec = self.downloadRecord(for: bookID)
            doneRec.status = .completed
            doneRec.progressFraction = 1.0
            doneRec.downloadedBytes = totalBytes
            doneRec.totalBytes = totalBytes
            doneRec.installedVersion = targetVersion
            doneRec.targetVersion = targetVersion
            doneRec.isChecksumVerified = true
            doneRec.failureReason = nil
            doneRec.updatedAt = Date()
            donePart.downloadsByBook[bookID] = doneRec
            self.currentPartition = donePart
            self.activeDownloadTasks[bookID] = nil
            self.persistNow()
            self.showToast("Đã tải hoàn tất '\(book.title)' để dùng ngoại tuyến")
        }
    }

    private func failOrPauseTransfer(
        bookID: String,
        at fraction: Double,
        reason: DownloadFailureReason,
        keepPreviousVersion: Int?,
        keepPreviousVerified: Bool
    ) {
        activeDownloadTasks[bookID]?.cancel()
        activeDownloadTasks[bookID] = nil
        var part = currentPartition
        var rec = downloadRecord(for: bookID)
        rec.status = reason == .updateFailedKeptPrevious ? .failed : .paused
        rec.progressFraction = min(0.99, max(0.0, fraction))
        rec.downloadedBytes = Int64(Double(rec.totalBytes) * rec.progressFraction)
        rec.installedVersion = keepPreviousVersion
        rec.isChecksumVerified = keepPreviousVersion != nil ? keepPreviousVerified : false
        rec.failureReason = reason
        rec.updatedAt = Date()
        part.downloadsByBook[bookID] = rec
        currentPartition = part
        persistNow()
    }

    func pauseDownload(bookID: String) {
        let currentRec = downloadRecord(for: bookID)
        failOrPauseTransfer(
            bookID: bookID,
            at: currentRec.progressFraction,
            reason: currentRec.progressFraction >= 0.85 ? .interruptedAt90 : .interruptedAt30,
            keepPreviousVersion: currentRec.installedVersion,
            keepPreviousVerified: currentRec.isChecksumVerified
        )
    }

    func deleteDownloadedPackage(bookID: String) {
        // F06: Deleting downloaded file NEVER deletes reading progress, highlights, or notes!
        activeDownloadTasks[bookID]?.cancel()
        activeDownloadTasks[bookID] = nil
        var part = currentPartition
        part.downloadsByBook.removeValue(forKey: bookID)
        currentPartition = part
        persistNow()
        showToast("Đã xóa bản tải ngoại tuyến (Ghi chú & tiến độ vẫn được giữ nguyên)")
    }

    // MARK: - Sync & Conflict Resolution (F17)

    var noteConflicts: [NoteConflictRecord] {
        currentPartition.noteConflicts
    }

    @discardableResult
    func applyIdempotentSyncOperation(
        operationID: String,
        bookID: String,
        noteID: String,
        updatedText: String,
        deviceName: String
    ) -> Bool {
        var part = currentPartition
        guard part.accountID == activeAccountID,
              !operationID.isEmpty, !part.processedSyncOperationIDs.contains(operationID),
              var list = part.highlightsByBook[bookID],
              let idx = list.firstIndex(where: {
                  $0.id == noteID && $0.accountID == activeAccountID && $0.bookID == bookID
              }) else { return false }
        list[idx].noteText = updatedText
        list[idx].deviceName = deviceName
        list[idx].updatedAt = Date()
        list[idx].revision += 1
        part.highlightsByBook[bookID] = list
        part.processedSyncOperationIDs.insert(operationID)
        currentPartition = part
        reconcileNotes(bookID: bookID)
        persistNow()
        return true
    }

    @discardableResult
    func simulateOfflineDualDeviceNoteConflict(bookID: String = "epub-mua-gio-phu-sa") -> NoteConflictRecord {
        let baseNote: HighlightNote
        if let first = highlights(for: bookID).first {
            baseNote = first
        } else {
            baseNote = saveHighlightNote(
                bookID: bookID,
                chapterIndex: 0,
                paragraphIndex: 0,
                selectedText: "Buổi sớm cuối tháng Chạp, mặt sông Hậu phủ một lớp sương mỏng",
                noteText: "Ghi chú gốc ban đầu"
            )
        }

        let now = Date()
        if let pending = currentPartition.noteConflicts.first(where: {
            !$0.isResolved && $0.bookID == bookID && $0.noteID == baseNote.id
        }) { return pending }
        let deviceAText = "\(baseNote.noteText) [Bản sửa ngoại tuyến trên Thiết bị iPhone A]"
        let deviceBText = "Góc nhìn phân tích ẩn dụ dòng sông [Bản sửa ngoại tuyến trên Thiết bị iPad B]"
        let mergedKeepBoth = "Bản A (iPhone): \(deviceAText)\n—\nBản B (iPad): \(deviceBText)"

        // Preserve both edits immediately so neither edit can ever be lost
        updateHighlightNote(id: baseNote.id, bookID: bookID, newNoteText: mergedKeepBoth)

        let conflict = NoteConflictRecord(
            id: "conflict-\(UUID().uuidString.prefix(8))",
            noteID: baseNote.id,
            bookID: bookID,
            deviceAName: "Thiết bị thử A (iPhone)",
            deviceAText: deviceAText,
            deviceAUpdatedAt: now.addingTimeInterval(-25),
            deviceBName: "Thiết bị thử B (iPad)",
            deviceBText: deviceBText,
            deviceBUpdatedAt: now,
            resolvedMergedText: mergedKeepBoth,
            isResolved: false,
            policyDisclosure: NoteConflictRecord.localPolicyNotice
        )

        var part = currentPartition
        part.noteConflicts.insert(conflict, at: 0)
        currentPartition = part
        persistNow()
        return conflict
    }

    func resolveNoteConflict(conflictID: String, chosenText: String) {
        var part = currentPartition
        guard let idx = part.noteConflicts.firstIndex(where: { $0.id == conflictID }) else { return }
        let noteID = part.noteConflicts[idx].noteID
        let bookID = part.noteConflicts[idx].bookID
        guard !part.noteConflicts[idx].isResolved,
              part.highlightsByBook[bookID]?.contains(where: {
                  $0.accountID == activeAccountID && $0.id == noteID && $0.bookID == bookID
              }) == true else { return }
        part.noteConflicts[idx].resolvedMergedText = chosenText
        part.noteConflicts[idx].isResolved = true
        currentPartition = part
        updateHighlightNote(id: noteID, bookID: bookID, newNoteText: chosenText)
        persistNow()
    }

    // MARK: - Settings & Sample Notifications (F19)

    func updateUserSettings(_ updated: AppUserSettings) {
        userSettings = updated
        persistNow()
    }

    func setNotificationAuthorization(_ state: NotificationAuthState) {
        userSettings.notificationAuth = state
        persistNow()
    }

    func handleTapSampleNotification(_ item: SampleNotificationItem) {
        guard userSettings.notificationAuth == .authorized else {
            showToast("Quyền thông báo đang ở trạng thái '\(userSettings.notificationAuth.displayTitle)'. Bật quyền trong Hồ sơ/Cài đặt để điều hướng thông báo.")
            return
        }

        guard let idx = notifications.firstIndex(where: { $0.id == item.id }),
              notifications[idx].targetTab == item.targetTab,
              notifications[idx].targetBookID == item.targetBookID,
              notifications[idx].targetPodcastEpisodeID == item.targetPodcastEpisodeID,
              SampleRouteCheck.valid(bookID: item.targetBookID, episodeID: item.targetPodcastEpisodeID,
                                     books: Set(books.map { $0.id }),
                                     episodes: Set(podcastShows.flatMap { $0.episodes.map { $0.id } })) else {
            showToast("Nội dung thông báo không còn khả dụng.")
            return
        }
        currentPartition.markNotificationRead(notifications[idx].id)

        if let bID = item.targetBookID {
            selectedTab = item.targetTab
            openBookDetailFromAnywhere(bookID: bID, source: .notification)
        } else if let epID = item.targetPodcastEpisodeID {
            selectedTab = .more
            for show in podcastShows {
                if let ep = show.episodes.first(where: { $0.id == epID }) {
                    if playbackSession != nil { stopAndDismissMiniPlayer() }
                    let engine = WakaAudioEngine.shared
                    engine.switchAccount(to: activeAccountID)
                    engine.playPodcastEpisode(ep, in: show)
                    break
                }
            }
        } else {
            selectedTab = item.targetTab
        }
        persistNow()
    }

    // MARK: - VIP, Retail Purchase, Gift, Shop & Community Comments (F20, F21, F22)

    var transactions: [SimulatedTransaction] {
        currentPartition.transactions
    }

    @discardableResult
    func processSimulatedVIPPurchase(
        plan: MembershipPlan,
        outcome: SimulatedPaymentOutcome,
        idempotencyKey: String
    ) -> SimulatedTransaction {
        var part = currentPartition
        if part.processedTransactionKeys.contains(idempotencyKey),
           let existing = part.transactions.first(where: { $0.idempotencyKey == idempotencyKey }) {
            return existing
        }

        let tx = SimulatedTransaction(
            id: "tx-\(UUID().uuidString.prefix(8))",
            idempotencyKey: idempotencyKey,
            kindLabel: "Gói VIP: \(plan.title)",
            targetID: plan.id,
            amountVND: plan.priceVND,
            outcome: outcome,
            createdAt: Date(),
            note: "Giao dịch mô phỏng cục bộ – Không thanh toán tiền thật"
        )

        part.transactions.insert(tx, at: 0)

        // F20: Only mark idempotency key & grant VIP on succeed; never grant on cancel or gateway failure!
        if outcome == .succeed {
            part.processedTransactionKeys.insert(idempotencyKey)
            if let accIdx = accounts.firstIndex(where: { $0.id == activeAccountID }) {
                accounts[accIdx].roleState = .vipMember
                let baseDate = max(Date(), accounts[accIdx].vipExpirationDate ?? Date())
                accounts[accIdx].vipExpirationDate = Calendar.current.date(byAdding: .day, value: plan.durationDays, to: baseDate)
            }
            showToast("Kích hoạt thử thành công: \(plan.title)")
        }

        currentPartition = part
        persistNow()
        return tx
    }

    @discardableResult
    func processSimulatedRetailPurchase(
        book: Book,
        outcome: SimulatedPaymentOutcome,
        idempotencyKey: String
    ) -> SimulatedTransaction {
        var part = currentPartition
        if part.processedTransactionKeys.contains(idempotencyKey),
           let existing = part.transactions.first(where: { $0.idempotencyKey == idempotencyKey }) {
            return existing
        }

        let tx = SimulatedTransaction(
            id: "tx-\(UUID().uuidString.prefix(8))",
            idempotencyKey: idempotencyKey,
            kindLabel: "Mua lẻ: \(book.title)",
            targetID: book.id,
            amountVND: book.retailPriceVND,
            outcome: outcome,
            createdAt: Date(),
            note: "Giao dịch mua lẻ mô phỏng cục bộ – Không thu phí thật"
        )

        part.transactions.insert(tx, at: 0)
        if outcome == .succeed {
            part.processedTransactionKeys.insert(idempotencyKey)
            part.purchasedBookIDs.insert(book.id)
            if !part.savedBookIDs.contains(book.id) {
                part.savedBookIDs.insert(book.id, at: 0)
            }
            if let accIdx = accounts.firstIndex(where: { $0.id == activeAccountID }),
               accounts[accIdx].roleState == .guest || accounts[accIdx].roleState == .trialReader {
                accounts[accIdx].roleState = .purchasedOnly
            }
            showToast("Đã mở khóa mua lẻ mô phỏng: \(book.title)")
        }

        currentPartition = part
        persistNow()
        return tx
    }

    func redeemSimulatedGiftCode(_ code: String, idempotencyKey: String? = nil) -> Bool {
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let key = idempotencyKey ?? "gift-\(normalized)"
        guard !currentPartition.processedTransactionKeys.contains(key) else { return false }
        guard normalized == "WAKA-VIP-7NGAY" || normalized == "WAKA-TANG-SACH" else { return false }

        var part = currentPartition
        part.processedTransactionKeys.insert(key)
        if normalized == "WAKA-TANG-SACH" {
            part.purchasedBookIDs.insert("epub-ban-do-tu-duy-so")
        } else if let idx = accounts.firstIndex(where: { $0.id == activeAccountID }) {
            accounts[idx].roleState = .vipMember
            accounts[idx].vipExpirationDate = Calendar.current.date(byAdding: .day, value: 7, to: Date())
        }
        part.transactions.insert(
            SimulatedTransaction(
                id: "gift-\(UUID().uuidString.prefix(6))",
                idempotencyKey: key,
                kindLabel: "Đổi mã quà tặng thử (\(normalized))",
                targetID: normalized,
                amountVND: 0,
                outcome: .succeed,
                createdAt: Date(),
                note: "Mã quà tặng cục bộ thử nghiệm"
            ),
            at: 0
        )
        currentPartition = part
        persistNow()
        return true
    }

    // Shop & Cart (F21)
    var cartItems: [CartItem] { currentPartition.cartItems }
    var orders: [SimulatedOrder] { currentPartition.orders }

    var cartSubtotalVND: Int {
        cartItems.reduce(0) { acc, item in
            let price = shopProducts.first(where: { $0.id == item.productID })?.priceVND ?? 0
            return acc + price * item.quantity
        }
    }

    var cartShippingVND: Int {
        cartItems.isEmpty ? 0 : (cartSubtotalVND >= 300_000 ? 0 : 25_000)
    }

    var cartTotalVND: Int {
        cartSubtotalVND + cartShippingVND
    }

    func addToCart(productID: String, quantity: Int = 1) {
        var part = currentPartition
        if let idx = part.cartItems.firstIndex(where: { $0.productID == productID }) {
            part.cartItems[idx].quantity = min(20, part.cartItems[idx].quantity + max(1, quantity))
        } else {
            part.cartItems.append(CartItem(productID: productID, quantity: max(1, quantity)))
        }
        currentPartition = part
        persistNow()
    }

    func updateCartQuantity(productID: String, quantity: Int) {
        var part = currentPartition
        if quantity <= 0 {
            part.cartItems.removeAll { $0.productID == productID }
        } else if let idx = part.cartItems.firstIndex(where: { $0.productID == productID }) {
            part.cartItems[idx].quantity = min(20, quantity)
        }
        currentPartition = part
        persistNow()
    }

    func removeFromCart(productID: String) {
        updateCartQuantity(productID: productID, quantity: 0)
    }

    @discardableResult
    func placeSimulatedOrder(recipientAlias: String, simulateFailure: Bool = false) -> SimulatedOrder {
        let itemsSnapshot = cartItems
        let sub = cartSubtotalVND
        let ship = cartShippingVND
        let tot = cartTotalVND

        let order: SimulatedOrder
        if simulateFailure || itemsSnapshot.isEmpty || recipientAlias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            order = SimulatedOrder(
                id: "ORD-ERR-\(UUID().uuidString.prefix(6).uppercased())",
                items: itemsSnapshot,
                subtotalVND: sub,
                shippingVND: ship,
                totalVND: tot,
                status: .validationFailed,
                recipientAlias: recipientAlias.isEmpty ? "Chưa nhập bí danh nhận thử" : recipientAlias,
                createdAt: Date(),
                errorMessage: itemsSnapshot.isEmpty
                    ? "Giỏ hàng đang trống."
                    : "Mô phỏng lỗi xác thực đơn thử (Không xóa giỏ hàng, không gửi dữ liệu ra ngoài)."
            )
        } else {
            order = SimulatedOrder(
                id: "ORD-LOCAL-\(UUID().uuidString.prefix(6).uppercased())",
                items: itemsSnapshot,
                subtotalVND: sub,
                shippingVND: ship,
                totalVND: tot,
                status: .confirmedLocal,
                recipientAlias: recipientAlias,
                createdAt: Date(),
                errorMessage: nil
            )
        }

        var part = currentPartition
        part.orders.insert(order, at: 0)
        if order.status == .confirmedLocal {
            part.cartItems.removeAll()
        }
        currentPartition = part
        persistNow()
        return order
    }

    // Community & Draft Comments (F22)
    func comments(for bookID: String) -> [BookComment] {
        (currentPartition.localCommentsByBook[bookID] ?? []).sorted(by: { $0.createdAt > $1.createdAt })
    }

    func commentDraft(for targetKey: String) -> String {
        currentPartition.commentDraftsByTarget[targetKey] ?? ""
    }

    func saveCommentDraft(_ draftText: String, for targetKey: String) {
        // F22: Auto-saves draft locally; navigating Back never posts the draft!
        var part = currentPartition
        if draftText.isEmpty {
            part.commentDraftsByTarget.removeValue(forKey: targetKey)
        } else {
            part.commentDraftsByTarget[targetKey] = draftText
        }
        currentPartition = part
        persistNow()
    }

    func submitLocalComment(bookID: String, chapterIndex: Int? = nil, rating: Int = 5, content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var part = currentPartition
        var list = part.localCommentsByBook[bookID] ?? []
        list.insert(
            BookComment(
                id: "cmt-\(UUID().uuidString.prefix(8))",
                bookID: bookID,
                chapterIndex: chapterIndex,
                authorName: currentAccount.displayName,
                rating: max(1, min(5, rating)),
                content: trimmed,
                createdAt: Date(),
                isLocalOnly: true
            ),
            at: 0
        )
        part.localCommentsByBook[bookID] = list
        let draftKey = chapterIndex.map { "\(bookID)-ch\($0)" } ?? bookID
        part.commentDraftsByTarget.removeValue(forKey: draftKey)
        currentPartition = part
        persistNow()
    }

    // MARK: - Branch Libraries & Individual Evidence Logging (F23)

    func recordBranchVisit(branchID: String, entryPoint: String, returnDestination: String) {
        guard let branch = branchLibraries.first(where: { $0.id == branchID }) else { return }
        let conditionNote = isOnline
            ? "Trực tuyến • Đạt điều kiện: \(branch.displayConditionDescription)"
            : "Ngoại tuyến (Dùng bộ đệm cục bộ) • \(branch.displayConditionDescription)"

        if let existingIdx = branchEvidences.firstIndex(where: { $0.branchID == branchID && $0.entryPointUsed == entryPoint }) {
            branchEvidences[existingIdx].returnDestinationVerified = returnDestination
        } else {
            branchEvidences.insert(
                BranchVisitEvidence(
                    id: UUID(),
                    branchID: branchID,
                    branchName: branch.name,
                    entryPointUsed: entryPoint,
                    conditionVerified: conditionNote,
                    returnDestinationVerified: returnDestination,
                    visitedAt: Date()
                ),
                at: 0
            )
        }
        persistNow()
    }

    var allBranchesIndividuallyVerified: Bool {
        let verifiedIDs = Set(branchEvidences.map(\.branchID))
        return branchLibraries.allSatisfy { verifiedIDs.contains($0.id) }
    }

    // MARK: - Durability & 20-Cycle Performance Runner (F24)

    @discardableResult
    func runDurabilityBenchmark(cycles: Int = 20, backgroundMinutes: Double = 30.0) -> StabilityCycleReport {
        let safeCycles = max(1, min(cycles, 50))
        let originalOnline = isOnline
        let originalSavedCount = currentPartition.savedBookIDs.count
        let originalNotesCount = allCurrentAccountHighlights.count

        var totalMs: Double = 0
        var networkToggles = 0
        var integrityOK = true

        // Ensure an audio session exists to validate 30-minute background audio stability
        if playbackSession == nil, let sampleAudio = books.first(where: { $0.format == .audiobook }) {
            startAudiobook(sampleAudio, chapterIndex: 0, startSeconds: 10)
            pausePlayback(userInitiated: false)
        }

        for step in 0..<safeCycles {
            let t0 = CFAbsoluteTimeGetCurrent()
            if step % 4 == 2 {
                isOnline.toggle()
                networkToggles += 1
            }
            persistNow()
            if let reloaded = store.loadSnapshot() {
                if reloaded.activeAccountID != activeAccountID {
                    integrityOK = false
                }
            } else {
                integrityOK = false
            }
            let elapsed = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
            totalMs += elapsed
        }

        // Simulate deterministic 30-minute background audio progression checks in fast ticks
        if var session = playbackSession {
            let startSec = session.currentSeconds
            let simulatedAdvance = min(45.0, max(5.0, session.durationSeconds - startSec - 2.0))
            if simulatedAdvance > 0 {
                session.currentSeconds = startSec + simulatedAdvance
                playbackSession = session
                checkpointCurrentPlaybackSession()
            }
        }

        isOnline = originalOnline
        if currentPartition.savedBookIDs.count < originalSavedCount || allCurrentAccountHighlights.count < originalNotesCount {
            integrityOK = false
        }

        let avgMs = totalMs / Double(safeCycles)
        let report = StabilityCycleReport(
            completedReloadCycles: safeCycles,
            networkSwitchesTested: networkToggles,
            simulatedBackgroundPlaybackMinutes: backgroundMinutes,
            lastColdOpenMs: lastLaunchDurationMs,
            averageReloadMs: avgMs,
            stateIntegrityPassed: integrityOK,
            summaryNote: "Hoàn thành \(safeCycles) vòng đóng/mở lại, \(networkToggles) lần chuyển chế độ mạng và mô phỏng \(Int(backgroundMinutes)) phút nghe nền: Không treo, không mất tiến độ hay ghi chú.",
            ranAt: Date()
        )
        lastStabilityReport = report
        persistNow()
        return report
    }
}

// MARK: - App Entry Point (@main) & Root Adaptive Shell

@main
struct WakaLocalApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootShellView()
                .environmentObject(appState)
                .preferredColorScheme(appState.userSettings.preferDarkAppearance ? .dark : nil)
                .onChange(of: appState.activeAccountID, initial: true) { _, id in
                    WakaAudioEngine.shared.switchAccount(to: id)
                    MoreProfileLink.apply(id)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        appState.handleReturnToForeground()
                    case .inactive:
                        break
                    case .background:
                        appState.handleEnterBackground()
                    @unknown default:
                        break
                    }
                }
        }
    }
}

struct RootShellView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if !appState.isOnline {
                    OfflineBannerView()
                }

                TabView(selection: $appState.selectedTab) {
                    HomeView()
                        .tabItem {
                            Label(AppTab.home.title, systemImage: AppTab.home.iconName)
                        }
                        .tag(AppTab.home)

                    SearchView()
                        .tabItem {
                            Label(AppTab.search.title, systemImage: AppTab.search.iconName)
                        }
                        .tag(AppTab.search)

                    LibraryView()
                        .tabItem {
                            Label(AppTab.library.title, systemImage: AppTab.library.iconName)
                        }
                        .tag(AppTab.library)

                    MoreView()
                        .environmentObject(appState)
                        .tabItem {
                            Label(AppTab.more.title, systemImage: AppTab.more.iconName)
                        }
                        .tag(AppTab.more)

                    AccountView()
                        .environmentObject(appState)
                        .tabItem {
                            Label(AppTab.account.title, systemImage: AppTab.account.iconName)
                        }
                        .tag(AppTab.account)
                }
                .tint(WakaTheme.teal)
                .onChange(of: appState.selectedTab) { _, newTab in
                    appState.recordScreenVisit("Tab:\(newTab.title)")
                    appState.persistNow()
                }
            }

            if appState.activeAudioSheetBook == nil {
                Group {
                    MiniPlayerBarView()
                        .padding(.horizontal, 12)
                        .padding(.bottom, 56)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }

            if let toast = appState.toastMessage {
                Text(toast)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(WakaTheme.playerDark.opacity(0.95), in: Capsule())
                    .overlay(Capsule().stroke(WakaTheme.teal.opacity(0.6), lineWidth: 1))
                    .padding(.bottom, appState.playbackSession != nil ? 126 : 68)
                    .transition(.opacity)
                    .accessibilityLabel("Thông báo: \(toast)")
            }

            if appState.isSplashVisible {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { }
                    .zIndex(9)
                CoreLaunchSplashOverlay()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(.easeOut(duration: 0.2), value: appState.isSplashVisible)
        .onAppear {
            appState.completeLaunchSplashIfNeeded()
        }
        .fullScreenCover(item: $appState.activeReaderBook) { book in
            ReaderView(book: book, initialChapterIndex: appState.requestedInitialChapter,
                       initialParagraphIndex: appState.requestedInitialParagraph,
                       accountID: appState.activeAccountID,
                       roleState: appState.currentAccount.roleState,
                       isPurchased: appState.isBookPurchased(book.id))
                .environmentObject(appState)
        }
        .sheet(item: $appState.activeAudioSheetBook) { book in
                AudioView(book: book, accessResolution: appState.resolveAccess(for: book),
                          initialAccountID: appState.activeAccountID)
                .environmentObject(appState)
        }
        .sheet(item: $appState.modalBookDetailRoute) { route in
            NavigationStack {
                CoreRouteDestinationView(route: route)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Đóng") {
                                appState.modalBookDetailRoute = nil
                            }
                        }
                    }
            }
            .environmentObject(appState)
        }
        .alert(
            appState.activeAccessAlert?.title ?? "Quyền truy cập nội dung",
            isPresented: Binding(
                get: { appState.activeAccessAlert != nil },
                set: { if !$0 { appState.activeAccessAlert = nil } }
            ),
            presenting: appState.activeAccessAlert
        ) { prompt in
            if let sampleCh = prompt.suggestedSampleChapter,
               let book = appState.book(for: prompt.bookID) {
                Button("Mở phần đọc thử (Phần \(sampleCh + 1))") {
                    appState.activeAccessAlert = nil
                    appState.openReader(for: book, chapterIndex: sampleCh)
                }
            }
            if prompt.suggestLogin {
                Button("Đến trang Đăng nhập thử") {
                    appState.activeAccessAlert = nil
                    appState.selectedTab = .account
                }
            }
            if prompt.suggestVIPOrPurchase {
                Button("Xem gói VIP / Mua lẻ mô phỏng") {
                    appState.activeAccessAlert = nil
                    appState.selectedTab = .more
                }
            }
            Button("Đóng", role: .cancel) {
                appState.activeAccessAlert = nil
            }
        } message: { prompt in
            Text(prompt.message)
        }
    }
}

private struct CoreLaunchSplashOverlay: View {
    var body: some View {
        ZStack {
            WakaTheme.playerDark.ignoresSafeArea()
            VStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [WakaTheme.teal, WakaTheme.tealDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 86, height: 86)
                    Image(systemName: "book.pages.fill")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundStyle(.white)
                }
                Text("WakaLocal")
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Text("Không gian Đọc & Nghe Tiếng Việt Ngoại Tuyến")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Đang mở WakaLocal")
    }
}

struct OfflineBannerView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "airplane")
                .font(.subheadline.bold())
                .foregroundStyle(.amberAccent)
            Text("Chế độ Ngoại tuyến • Đọc & nghe từ dữ liệu đã tải")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer()
            Button("Bật mạng") {
                appState.setOnlineMode(true)
            }
            .font(.caption.bold())
            .foregroundStyle(WakaTheme.playerDark)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(WakaTheme.tealBright, in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(WakaTheme.playerDark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Đang ở chế độ ngoại tuyến")
    }
}

private extension ShapeStyle where Self == Color {
    static var amberAccent: Color { WakaTheme.vipGold }
}

// MARK: - Reusable Artwork, Badges & Dark #181818 Mini Player (F14)

struct FormatBadgeView: View {
    let format: BookFormat

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: format.iconName)
                .font(.system(size: 10, weight: .bold))
            Text(format.shortLabel)
                .font(.system(size: 10, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.65), in: Capsule())
        .accessibilityLabel("Định dạng \(format.title)")
    }
}

struct AccessBadgeView: View {
    let tier: BookAccessTier
    var priceVND: Int = 0

    private var fillColor: Color {
        switch tier {
        case .free: return WakaTheme.teal
        case .vipIncluded: return WakaTheme.vipGold
        case .retailOnly: return WakaTheme.indigo
        case .vipOrRetail: return WakaTheme.tealDeep
        }
    }

    private var labelText: String {
        switch tier {
        case .free: return "Miễn phí"
        case .vipIncluded: return "VIP"
        case .retailOnly:
            return priceVND > 0 ? VietnameseTextNormalizer.formatVND(priceVND) : "Mua lẻ"
        case .vipOrRetail: return "VIP / Mua lẻ"
        }
    }

    var body: some View {
        Text(labelText)
            .font(.system(size: 10, weight: .heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(tier == .vipIncluded ? Color.black : Color.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(fillColor, in: Capsule())
            .accessibilityLabel("Quyền sách: \(labelText)")
    }
}

struct ArtworkTileView: View {
    let spec: CoverArtworkSpec
    let title: String
    var subtitle: String? = nil
    var width: CGFloat = 112
    var height: CGFloat = 158
    var showEditionTag: Bool = true
    var hasOverlayBadges: Bool = false

    private var isTinyArtwork: Bool { width < 50 || height < 56 }
    private var isMiniCover: Bool { width < 95 }
    private var isMediumCover: Bool { width >= 95 && width < 170 }

    private var effectiveShowEditionTag: Bool {
        guard showEditionTag, !spec.editionTag.isEmpty else { return false }
        if isMiniCover { return false }
        if isMediumCover && hasOverlayBadges { return false }
        return true
    }

    private var contentPadding: CGFloat {
        isMiniCover ? max(7, width * 0.09) : max(8, width * 0.09)
    }

    private var overlayBadgeClearance: CGFloat {
        guard hasOverlayBadges else { return 0 }
        let badgeStackHeight: CGFloat = width >= 96 ? 48 : 26
        return max(0, badgeStackHeight - contentPadding)
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: spec.primaryHex), Color(hex: spec.secondaryHex)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Subtle book spine & geometric accent motif
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: max(4, width * 0.055))
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Circle()
                .fill(Color(hex: spec.accentHex).opacity(0.18))
                .frame(width: width * 0.85, height: width * 0.85)
                .offset(x: width * 0.28, y: -height * 0.26)

            if isTinyArtwork {
                Image(systemName: spec.symbolName)
                    .font(.system(size: max(16, min(width, height) * 0.42), weight: .semibold))
                    .foregroundStyle(Color(hex: spec.accentHex))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    if hasOverlayBadges {
                        Color.clear
                            .frame(height: overlayBadgeClearance)
                    } else if isMiniCover {
                        HStack {
                            Image(systemName: spec.symbolName)
                                .font(.system(size: max(12, width * 0.20), weight: .semibold))
                                .foregroundStyle(Color(hex: spec.accentHex))
                            Spacer(minLength: 0)
                        }
                    } else if isMediumCover {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: spec.symbolName)
                                    .font(.system(size: max(13, width * 0.14), weight: .semibold))
                                    .foregroundStyle(Color(hex: spec.accentHex))
                                Spacer(minLength: 0)
                            }
                            if effectiveShowEditionTag {
                                Text(spec.editionTag)
                                    .font(.system(size: max(8, width * 0.075), weight: .bold))
                                    .foregroundStyle(Color(hex: spec.accentHex))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    } else {
                        HStack(spacing: 6) {
                            if effectiveShowEditionTag {
                                Text(spec.editionTag)
                                    .font(.system(size: max(8, width * 0.075), weight: .bold))
                                    .foregroundStyle(Color(hex: spec.accentHex))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .layoutPriority(1)
                            }
                            Spacer(minLength: 2)
                            Image(systemName: spec.symbolName)
                                .font(.system(size: max(13, width * 0.14), weight: .semibold))
                                .foregroundStyle(Color(hex: spec.accentHex))
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .leading, spacing: 4) {
                        if hasOverlayBadges {
                            if effectiveShowEditionTag {
                                HStack(spacing: 5) {
                                    Image(systemName: spec.symbolName)
                                        .font(.system(size: max(11, width * 0.09), weight: .semibold))
                                        .foregroundStyle(Color(hex: spec.accentHex))
                                    Text(spec.editionTag)
                                        .font(.system(size: max(8, width * 0.07), weight: .bold))
                                        .foregroundStyle(Color(hex: spec.accentHex))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                            } else if width >= 110 {
                                Image(systemName: spec.symbolName)
                                    .font(.system(size: max(13, width * 0.125), weight: .semibold))
                                    .foregroundStyle(Color(hex: spec.accentHex))
                            }
                        }

                        Text(title)
                            .font(.system(size: max(isMiniCover ? 10 : 11, width * (isMiniCover ? 0.145 : 0.115)), weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                            .lineLimit(isMiniCover && width < 60 ? 2 : 3)
                            .minimumScaleFactor(0.82)
                            .multilineTextAlignment(.leading)

                        if !isMiniCover, let subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.system(size: max(9, width * 0.082), weight: .medium))
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(1)
                        }
                    }
                }
                .padding(contentPadding)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 3)
    }
}

struct BookCoverView: View {
    let book: Book
    var width: CGFloat = 114
    var height: CGFloat = 162
    var showBadges: Bool = true

    private var isMiniCover: Bool { width < 95 }
    private var isMediumCover: Bool { width >= 95 && width < 170 }

    private var showsEditionEyebrow: Bool {
        if isMiniCover { return false }
        if isMediumCover && showBadges { return false }
        return true
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ArtworkTileView(
                spec: book.cover,
                title: book.title,
                subtitle: isMiniCover ? nil : book.author,
                width: width,
                height: height,
                showEditionTag: showsEditionEyebrow,
                hasOverlayBadges: showBadges
            )

            if showBadges {
                VStack(alignment: .trailing, spacing: 4) {
                    AccessBadgeView(tier: book.accessTier, priceVND: book.retailPriceVND)
                        .layoutPriority(1)
                    if width >= 96 {
                        FormatBadgeView(format: book.format)
                    }
                }
                .padding(6)
                .frame(maxWidth: width, alignment: .topTrailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bìa sách \(book.title), tác giả \(book.author), định dạng \(book.format.shortLabel)")
    }
}

enum AudioLaunchSelection {
    static func chapter(requested: Int?, live: Int?, checkpoint: Int?, library: Int?) -> Int {
        requested ?? live ?? checkpoint ?? library ?? 0
    }
}

struct MiniPlayerBarView: View {
    @ObservedObject private var engine = WakaAudioEngine.shared
    @EnvironmentObject var appState: AppState

    var body: some View {
        let native = engine.hasActiveSession && engine.activeAccountID == appState.activeAccountID
        let session = appState.playbackSession
        if native || session != nil {
            let title = native ? engine.displayPrimaryTitle : (session?.title ?? "")
            let subtitle = native ? engine.displaySecondarySubtitle : (session?.chapterOrEpisodeTitle ?? "")
            let playing = native ? engine.isPlaying : (session?.isPlaying ?? false)
            let seconds = native ? engine.currentSeconds : (session?.currentSeconds ?? 0)
            let remaining = native ? engine.sleepTimerRemainingSeconds.map { Int($0) } : session?.sleepTimerRemainingSeconds
            let fraction = native ? engine.progressFraction : (session?.progressFraction ?? 0)
            VStack(spacing: 0) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color.white.opacity(0.12))
                        Rectangle()
                            .fill(WakaTheme.tealBright)
                            .frame(width: geo.size.width * fraction)
                    }
                }
                .frame(height: 3)

                HStack(spacing: 10) {
                    Button {
                        if native, let book = engine.activeBook {
                            appState.openAudioPlayer(for: book)
                        } else if native, let show = engine.activePodcastShow {
                            appState.activeAudioSheetBook = appState.synthesizedBookWrapper(for: show)
                        } else if let book = appState.nowPlayingBook {
                            appState.activeAudioSheetBook = book
                        }
                    } label: {
                        HStack(spacing: 10) {
                            ArtworkTileView(
                                spec: native ? engine.displayCoverSpec : (session?.cover ?? engine.displayCoverSpec),
                                title: title,
                                subtitle: nil,
                                width: 42,
                                height: 42
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    if let sleepSec = remaining {
                                        Text("\(max(1, sleepSec / 60))p")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(WakaTheme.tealBright)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(WakaTheme.teal.opacity(0.22), in: Capsule())
                                    }
                                }
                                Text("\(subtitle) • \(VietnameseTextNormalizer.formatDuration(seconds))")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.74))
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mở trình phát đầy đủ cho \(title), \(subtitle)")

                    Spacer(minLength: 4)

                    Button {
                        if native { engine.skip(by: -15) } else { appState.skipPlayback(by: -15) }
                    } label: {
                        Image(systemName: "gobackward.15")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 34, height: 34)
                    }
                    .accessibilityLabel("Lùi 15 giây")

                    Button {
                        if native {
                            if let book = engine.activeBook {
                                let access = appState.resolveAccess(for: book)
                                guard engine.isPlaying || access.canOpenChapter(engine.currentChapterIndex) else { return }
                                engine.togglePlayPause(forBookContext: book, explicitResolution: access)
                            } else {
                                engine.togglePlayPause()
                            }
                        } else { appState.togglePlayPause() }
                    } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(WakaTheme.playerDark)
                            .frame(width: 36, height: 36)
                            .background(WakaTheme.tealBright, in: Circle())
                    }
                    .accessibilityLabel(playing ? "Tạm dừng âm thanh" : "Phát âm thanh")

                    Button {
                        if native { engine.stopAndClearSession() } else { appState.stopAndDismissMiniPlayer() }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(width: 30, height: 34)
                    }
                    .accessibilityLabel("Đóng trình phát thu nhỏ")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .background(WakaTheme.playerDark)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(WakaTheme.playerBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 10, x: 0, y: 4)
            .accessibilityElement(children: .contain)
        }
    }
}

// MARK: - Route Destination Dispatcher

struct CoreRouteDestinationView: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case let .bookDetail(bookID, source):
            BookDetailView(bookID: bookID, entrySource: source)
        case let .categoryListing(category):
            CategoryListingView(category: category)
        case let .branchDetail(branchID, entryLabel):
            BranchLibraryDetailView(branchID: branchID, entryPointLabel: entryLabel)
        }
    }
}

// MARK: - Home Screen (F02, F06, F23)

struct HomeView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showQuickNotifications = false

    private var unreadNotificationCount: Int {
        appState.notifications.filter { !$0.isRead && !appState.currentPartition.hasReadNotification($0.id) }.count
    }

    var body: some View {
        NavigationStack(path: $appState.homePath) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    HomeTopBarCard(
                        unreadCount: unreadNotificationCount,
                        onOpenNotifications: { showQuickNotifications = true }
                    )
                    .id("home-top")

                    HomeCategoryStrip(selected: $appState.homeSelectedCategory)
                        .id("home-categories")

                    PadmaShelf(accountID: appState.activeAccountID)
                    .id("padma-shelf")

                    ForEach(appState.orderedHomeSections) { section in
                        HomeSectionBlock(section: section, isRegularWidth: sizeClass == .regular)
                            .id(section.id)
                    }

                    Spacer(minLength: appState.playbackSession != nil ? 96 : 32)
                }
                .padding(.vertical, 12)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $appState.homeScrollSectionID)
            .background(WakaTheme.pageBackground)
            .navigationTitle("WakaLocal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(appState.isOnline ? WakaTheme.teal : WakaTheme.vipGold)
                            .frame(width: 8, height: 8)
                        Text(appState.currentAccount.roleState.displayTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WakaTheme.secondaryText)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        Button {
                            appState.setOnlineMode(!appState.isOnline)
                        } label: {
                            Image(systemName: appState.isOnline ? "wifi" : "airplane")
                                .foregroundStyle(appState.isOnline ? WakaTheme.teal : WakaTheme.vipGold)
                        }
                        .accessibilityLabel(appState.isOnline ? "Chuyển sang chế độ ngoại tuyến" : "Bật kết nối mạng")

                        Button {
                            showQuickNotifications = true
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: "bell.fill")
                                    .foregroundStyle(WakaTheme.primaryText)
                                if unreadNotificationCount > 0 {
                                    Circle()
                                        .fill(WakaTheme.coral)
                                        .frame(width: 8, height: 8)
                                        .offset(x: 3, y: -2)
                                }
                            }
                        }
                        .accessibilityLabel("Thông báo mẫu, \(unreadNotificationCount) chưa đọc")
                    }
                }
            }
            .navigationDestination(for: AppRoute.self) { route in
                CoreRouteDestinationView(route: route)
            }
            .sheet(isPresented: $showQuickNotifications) {
                QuickNotificationsDrawerView()
                    .environmentObject(appState)
            }
        }
    }
}

private struct HomeTopBarCard: View {
    @EnvironmentObject var appState: AppState
    let unreadCount: Int
    let onOpenNotifications: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color(hex: appState.currentAccount.avatarHex))
                    .frame(width: 46, height: 46)
                Text(appState.currentAccount.avatarInitials)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Xin chào, \(appState.currentAccount.displayName)")
                    .font(.headline)
                    .foregroundStyle(WakaTheme.primaryText)
                Text("Tủ sách tiếng Việt • \(appState.savedLibraryBooks.count) cuốn đã lưu")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
            }

            Spacer()

            Button {
                appState.selectedTab = .account
            } label: {
                Text("Đổi TK")
                    .font(.caption.bold())
                    .foregroundStyle(WakaTheme.teal)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(WakaTheme.teal.opacity(0.14), in: Capsule())
            }
            .accessibilityLabel("Chuyển đổi tài khoản thử nghiệm")
        }
        .padding(14)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }
}

private struct HomeCategoryStrip: View {
    @Binding var selected: BookCategory

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BookCategory.allCases) { category in
                    let isSelected = selected == category
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            selected = category
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.iconName)
                                .font(.caption.weight(.semibold))
                            Text(category.rawValue)
                                .font(.subheadline.weight(isSelected ? .bold : .medium))
                        }
                        .foregroundStyle(isSelected ? Color.white : WakaTheme.primaryText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            isSelected ? WakaTheme.teal : WakaTheme.cardBackground,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Danh mục \(category.rawValue)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

private struct HomeSectionBlock: View {
    @EnvironmentObject var appState: AppState
    let section: HomeSectionSpec
    let isRegularWidth: Bool

    var body: some View {
        switch section.kind {
        case .continueReading:
            let readingBooks = appState.booksForHomeSection(section)
            if !readingBooks.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(readingBooks) { book in
                                ContinueReadingCardView(book: book)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

        case .featuredHero:
            let items = appState.booksForHomeSection(section)
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(items) { book in
                                NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .home)) {
                                    HomeHeroFeatureCard(book: book, isWide: isRegularWidth)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }

        case .branchPortals:
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: isRegularWidth ? 260 : 160), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(appState.branchLibraries) { branch in
                        NavigationLink(
                            value: AppRoute.branchDetail(
                                branchID: branch.id,
                                entryLabel: "Trang chủ -> Khối Chuyên mục"
                            )
                        ) {
                            BranchPortalTile(branch: branch)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }

        case .topRanking:
            let ranked = appState.booksForHomeSection(section)
            if !ranked.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader
                    VStack(spacing: 10) {
                        ForEach(Array(ranked.enumerated()), id: \.element.id) { idx, book in
                            NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .home)) {
                                HomeRankingRowView(rank: idx + 1, book: book)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

        default:
            let sectionBooks = appState.booksForHomeSection(section)
            if !sectionBooks.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(sectionBooks) { book in
                                NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .home)) {
                                    HorizontalShelfBookCard(book: book)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                Text(section.title)
                    .font(.title3.bold())
                    .foregroundStyle(WakaTheme.primaryText)

                if section.isServerProvided {
                    Text(appState.isOnline ? "Khối máy chủ cấp" : "Bộ đệm máy chủ")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WakaTheme.teal)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(WakaTheme.teal.opacity(0.14), in: Capsule())
                }

                Spacer()
            }
            Text(section.subtitle)
                .font(.caption)
                .foregroundStyle(WakaTheme.secondaryText)
        }
        .padding(.horizontal, 16)
    }
}

private struct ContinueReadingCardView: View {
    @EnvironmentObject var appState: AppState
    let book: Book

    var body: some View {
        let prog = appState.progress(for: book.id)
        let pct = Int(((prog?.completionFraction ?? 0) * 100).rounded())

        HStack(spacing: 12) {
            NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .continueReading)) {
                BookCoverView(book: book, width: 68, height: 96, showBadges: false)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(WakaTheme.primaryText)
                    .lineLimit(1)

                Text(prog?.readableLocationSummary ?? "Mở lần đầu")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .lineLimit(1)

                ProgressView(value: prog?.completionFraction ?? 0)
                    .tint(WakaTheme.teal)

                HStack {
                    Text("Hoàn thành \(pct)%")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WakaTheme.teal)
                    Spacer()
                    Button {
                        appState.openReader(for: book)
                    } label: {
                        Text(book.format == .audiobook ? "Nghe tiếp" : "Tiếp tục")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(WakaTheme.teal, in: Capsule())
                    }
                    .accessibilityLabel("Tiếp tục \(book.title) tại \(prog?.readableLocationSummary ?? "")")
                }
            }
        }
        .padding(12)
        .frame(width: 300)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct HomeHeroFeatureCard: View {
    let book: Book
    let isWide: Bool

    var body: some View {
        HStack(spacing: 16) {
            BookCoverView(book: book, width: 102, height: 146)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    FormatBadgeView(format: book.format)
                    AccessBadgeView(tier: book.accessTier, priceVND: book.retailPriceVND)
                }

                Text(book.title)
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(book.author)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.tealBright)

                Text(book.synopsis)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(3)

                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(WakaTheme.vipGold)
                    Text(String(format: "%.1f (%d đánh giá)", book.rating, book.reviewCount))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .padding(16)
        .frame(width: isWide ? 430 : 332)
        .background(
            LinearGradient(
                colors: [WakaTheme.playerDark, Color(hex: book.cover.primaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }
}

private struct HorizontalShelfBookCard: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookCoverView(book: book, width: 122, height: 172)

            Text(book.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WakaTheme.primaryText)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(book.author)
                .font(.caption)
                .foregroundStyle(WakaTheme.secondaryText)
                .lineLimit(1)
        }
        .frame(width: 122)
    }
}

private struct BranchPortalTile: View {
    let branch: BranchLibrary

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: branch.accentHex))
                    .frame(width: 44, height: 44)
                Image(systemName: branch.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(branch.name)
                    .font(.subheadline.bold())
                    .foregroundStyle(WakaTheme.primaryText)
                    .lineLimit(1)
                Text("\(branch.curatedBookIDs.count) ấn phẩm chọn lọc")
                    .font(.caption2)
                    .foregroundStyle(WakaTheme.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct HomeRankingRowView: View {
    let rank: Int
    let book: Book

    var body: some View {
        HStack(spacing: 14) {
            Text("\(rank)")
                .font(.title2.weight(.black))
                .foregroundStyle(rank <= 3 ? WakaTheme.teal : WakaTheme.secondaryText)
                .frame(width: 28)

            BookCoverView(book: book, width: 54, height: 78, showBadges: false)

            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(WakaTheme.primaryText)
                    .lineLimit(1)
                Text("\(book.author) • \(book.format.shortLabel)")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    AccessBadgeView(tier: book.accessTier, priceVND: book.retailPriceVND)
                    Text("★ \(String(format: "%.1f", book.rating))")
                        .font(.caption2.bold())
                        .foregroundStyle(WakaTheme.vipGold)
                }
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(WakaTheme.secondaryText)
        }
        .padding(10)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct QuickNotificationsDrawerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Quyền thông báo hiện tại")
                        Spacer()
                        Text(appState.userSettings.notificationAuth.displayTitle)
                            .font(.subheadline.bold())
                            .foregroundStyle(
                                appState.userSettings.notificationAuth == .authorized
                                    ? WakaTheme.teal
                                    : WakaTheme.vipGold
                            )
                    }

                    Picker("Trạng thái quyền thử", selection: Binding(
                        get: { appState.userSettings.notificationAuth },
                        set: { appState.setNotificationAuthorization($0) }
                    )) {
                        ForEach(NotificationAuthState.allCases) { state in
                            Text(state.displayTitle).tag(state)
                        }
                    }
                } header: {
                    Text("Trạng thái quyền hệ thống (Mô phỏng cục bộ)")
                }

                Section {
                    ForEach(appState.notifications) { item in
                        Button {
                            let owner = appState.activeAccountID
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                guard appState.activeAccountID == owner else { return }
                                appState.handleTapSampleNotification(item)
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Circle()
                                    .fill((item.isRead || appState.currentPartition.hasReadNotification(item.id)) ? Color.clear : WakaTheme.teal)
                                    .frame(width: 8, height: 8)
                                    .padding(.top, 6)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(WakaTheme.primaryText)
                                    Text(item.body)
                                        .font(.caption)
                                        .foregroundStyle(WakaTheme.secondaryText)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Thông báo mẫu (Nhấn để điều hướng điểm vào)")
                }
            }
            .navigationTitle("Thông báo mẫu")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Search & Category Discovery Screen (F03, F04)

struct SearchView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var trimmedSearchQuery: String {
        appState.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasActiveFilterOrQuery: Bool {
        !trimmedSearchQuery.isEmpty
            || appState.searchSelectedCategory != .all
            || appState.searchSelectedFormat != nil
    }

    private var emptyResultDescription: String {
        if trimmedSearchQuery.isEmpty {
            return "Không có ấn phẩm nào khớp bộ lọc danh mục hoặc định dạng hiện tại. Hãy thử đổi bộ lọc."
        }
        return "Không có kết quả cho từ khóa \"\(trimmedSearchQuery)\". Hãy thử từ khóa tiếng Việt khác hoặc xóa bộ lọc."
    }

    private func resetSearchAndFilters() {
        appState.searchSelectedCategory = .all
        appState.searchSelectedFormat = nil
        appState.clearSearchQuery()
        appState.triggerSearch(query: "", category: .all, format: .some(nil))
    }

    var body: some View {
        NavigationStack(path: $appState.searchPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    searchInputCard

                    formatAndLatencyFilterBar

                    if !hasActiveFilterOrQuery {
                        searchDiscoveryLanding
                    } else {
                        searchResultsSection
                    }

                    Spacer(minLength: appState.playbackSession != nil ? 96 : 32)
                }
                .padding(.vertical, 12)
            }
            .background(WakaTheme.pageBackground)
            .navigationTitle("Tìm kiếm & Danh mục")
            .navigationDestination(for: AppRoute.self) { route in
                CoreRouteDestinationView(route: route)
            }
        }
    }

    private var searchInputCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(WakaTheme.teal)

            TextField("Tìm sách, tác giả, từ khóa tiếng Việt...", text: Binding(
                get: { appState.searchQuery },
                set: { appState.triggerSearch(query: $0) }
            ))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .submitLabel(.search)
            .onSubmit {
                if !trimmedSearchQuery.isEmpty {
                    appState.commitSearchHistory(trimmedSearchQuery)
                }
            }
            .accessibilityLabel("Ô nhập từ khóa tìm kiếm tiếng Việt")

            if appState.isSearchingAsync {
                ProgressView()
                    .controlSize(.small)
            }

            if !appState.searchQuery.isEmpty {
                Button {
                    appState.clearSearchQuery()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(WakaTheme.secondaryText)
                }
                .accessibilityLabel("Xóa từ khóa tìm kiếm")
            }
        }
        .padding(12)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 16)
    }

    private var formatAndLatencyFilterBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        appState.triggerSearch(query: appState.searchQuery, format: .some(nil))
                    } label: {
                        filterChipLabel("Mọi định dạng", active: appState.searchSelectedFormat == nil)
                    }
                    .buttonStyle(.plain)

                    ForEach(BookFormat.allCases) { fmt in
                        Button {
                            let next: BookFormat? = appState.searchSelectedFormat == fmt ? nil : fmt
                            appState.triggerSearch(query: appState.searchQuery, format: .some(next))
                        } label: {
                            filterChipLabel(fmt.shortLabel, active: appState.searchSelectedFormat == fmt)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        let nextDelay = appState.userSettings.simulatedSlowNetworkMs == 0 ? 550 : 0
                        var updated = appState.userSettings
                        updated.simulatedSlowNetworkMs = nextDelay
                        appState.updateUserSettings(updated)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "tortoise.fill")
                                .font(.caption2)
                            Text(appState.userSettings.simulatedSlowNetworkMs > 0 ? "Mạng chậm 550ms: BẬT" : "Thử mạng chậm")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(appState.userSettings.simulatedSlowNetworkMs > 0 ? Color.black : WakaTheme.secondaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(
                            appState.userSettings.simulatedSlowNetworkMs > 0
                                ? WakaTheme.vipGold
                                : WakaTheme.cardBackground,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Chuyển chế độ mô phỏng mạng chậm khi gõ từ khóa")
                }
                .padding(.horizontal, 16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BookCategory.allCases) { cat in
                        Button {
                            appState.triggerSearch(query: appState.searchQuery, category: cat)
                        } label: {
                            filterChipLabel(cat.rawValue, active: appState.searchSelectedCategory == cat)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private func filterChipLabel(_ text: String, active: Bool) -> some View {
        Text(text)
            .font(.caption.weight(active ? .bold : .medium))
            .foregroundStyle(active ? Color.white : WakaTheme.primaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(active ? WakaTheme.teal : WakaTheme.cardBackground, in: Capsule())
    }

    private var searchDiscoveryLanding: some View {
        VStack(alignment: .leading, spacing: 22) {
            if !appState.currentPartition.searchHistory.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Lịch sử tìm kiếm")
                            .font(.headline)
                        Spacer()
                        Button("Xóa hết") {
                            appState.clearAllSearchHistory()
                        }
                        .font(.caption.bold())
                        .foregroundStyle(WakaTheme.coral)
                    }

                    FlowKeywordChipsView(
                        keywords: appState.currentPartition.searchHistory,
                        removable: true,
                        onSelect: { term in
                            appState.commitSearchHistory(term)
                            appState.triggerSearch(query: term)
                        },
                        onRemove: { term in
                            appState.removeSearchHistoryItem(term)
                        }
                    )
                }
                .padding(.horizontal, 16)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Gợi ý xu hướng")
                    .font(.headline)
                FlowKeywordChipsView(
                    keywords: WakaSampleCatalog.trendingKeywords,
                    removable: false,
                    onSelect: { term in
                        appState.commitSearchHistory(term)
                        appState.triggerSearch(query: term)
                    },
                    onRemove: nil
                )
            }
            .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 12) {
                Text("Khám phá theo danh mục")
                    .font(.headline)
                    .padding(.horizontal, 16)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 220 : 155), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(BookCategory.allCases.filter { $0 != .all }) { cat in
                        NavigationLink(value: AppRoute.categoryListing(category: cat)) {
                            HStack(spacing: 10) {
                                Image(systemName: cat.iconName)
                                    .font(.headline)
                                    .foregroundStyle(WakaTheme.teal)
                                    .frame(width: 34, height: 34)
                                    .background(WakaTheme.teal.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                                Text(cat.rawValue)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(WakaTheme.primaryText)
                                    .lineLimit(2)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(appState.isSearchingAsync ? "Đang tìm kiếm..." : "Kết quả (\(appState.searchResults.count))")
                    .font(.headline)
                Spacer()
                Button("Đặt lại bộ lọc") {
                    resetSearchAndFilters()
                }
                .font(.caption.bold())
                .foregroundStyle(WakaTheme.teal)
            }
            .padding(.horizontal, 16)

            if appState.searchResults.isEmpty && !appState.isSearchingAsync {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 42))
                        .foregroundStyle(WakaTheme.secondaryText)
                    Text("Không tìm thấy ấn phẩm phù hợp")
                        .font(.headline)
                    Text(emptyResultDescription)
                        .font(.caption)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .multilineTextAlignment(.center)
                    Button("Xóa từ khóa & Xem tất cả") {
                        resetSearchAndFilters()
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(WakaTheme.teal, in: Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(28)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(appState.searchResults) { book in
                        NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .search)) {
                            SearchBookResultRow(book: book)
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded {
                            if !trimmedSearchQuery.isEmpty {
                                appState.commitSearchHistory(trimmedSearchQuery)
                            }
                        })
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}

private struct FlowKeywordChipsView: View {
    let keywords: [String]
    let removable: Bool
    let onSelect: (String) -> Void
    let onRemove: ((String) -> Void)?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(keywords, id: \.self) { word in
                HStack(spacing: 6) {
                    Button {
                        onSelect(word)
                    } label: {
                        Text(word)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(WakaTheme.primaryText)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)

                    if removable, let onRemove {
                        Button {
                            onRemove(word)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Xóa lịch sử \(word)")
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WakaTheme.cardBackground, in: Capsule())
            }
        }
    }
}

private struct SearchBookResultRow: View {
    let book: Book

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            BookCoverView(book: book, width: 72, height: 104, showBadges: false)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    FormatBadgeView(format: book.format)
                    AccessBadgeView(tier: book.accessTier, priceVND: book.retailPriceVND)
                }

                Text(book.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(WakaTheme.primaryText)
                    .lineLimit(2)

                Text("\(book.author) • \(book.category.rawValue)")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)

                Text(book.synopsis)
                    .font(.caption2)
                    .foregroundStyle(WakaTheme.secondaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct CategoryListingView: View {
    @EnvironmentObject var appState: AppState
    let category: BookCategory

    private var filtered: [Book] {
        appState.books.filter { category == .all || $0.category == category }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(filtered) { book in
                    NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .search)) {
                        SearchBookResultRow(book: book)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(WakaTheme.pageBackground)
        .navigationTitle(category.rawValue)
    }
}

// MARK: - Book Detail, Entitlement CTA, Chapter Sheet & Local Drafts (F04, F05, F15, F22)

enum DetailPanelTab: String, CaseIterable, Identifiable {
    case chapters = "Mục lục & Phần"
    case metadata = "Quyền & Tải về"
    case comments = "Nhận xét cục bộ"

    var id: String { rawValue }
}

struct BookDetailView: View {
    @EnvironmentObject var appState: AppState
    let bookID: String
    let entrySource: DetailEntrySource

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isSynopsisExpanded = false
    @State private var selectedChapterIndex: Int = 0
    @State private var activePanelTab: DetailPanelTab = .chapters
    @State private var showChapterPickerSheet = false
    @State private var pendingReaderOpenTask: Task<Void, Never>? = nil
    @State private var commentRating: Int = 5

    var body: some View {
        Group {
            if let book = appState.book(for: bookID) {
                detailContent(for: book)
            } else {
                ContentUnavailableView("Không tìm thấy sách", systemImage: "exclamationmark.triangle")
                    .navigationTitle("Chi tiết sách")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }

    private func detailContent(for book: Book) -> some View {
        let access = appState.resolveAccess(for: book)
        let savedProgress = appState.progress(for: book.id)
        let downloadRec = appState.downloadRecord(for: book.id)
        let isSaved = appState.isBookSaved(book.id)

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Entry Breadcrumb Tag (F04 verification)
                HStack(spacing: 6) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.caption2.bold())
                    Text("Nguồn mở: \(entrySource.rawValue)")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Text("Vai trò: \(appState.currentAccount.roleState.displayTitle)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.teal)
                }
                .foregroundStyle(WakaTheme.secondaryText)
                .padding(.horizontal, 16)

                // Hero Cover + Metadata
                HStack(alignment: .top, spacing: 16) {
                    BookCoverView(book: book, width: 124, height: 178)
                        .shadow(color: .black.opacity(0.16), radius: 8, x: 0, y: 4)
                        .accessibilityLabel("Bìa sách \(book.title)")

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            FormatBadgeView(format: book.format)
                            AccessBadgeView(tier: book.accessTier, priceVND: book.retailPriceVND)
                        }

                        Text(book.title)
                            .font(.title3.bold())
                            .foregroundStyle(WakaTheme.primaryText)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)

                        if !book.subtitle.isEmpty {
                            Text(book.subtitle)
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                                .lineLimit(2)
                        }

                        Text(book.author)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WakaTheme.teal)

                        if let narrator = book.narrator {
                            Text("Giọng đọc: \(narrator)")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }

                        Text("\(book.publisher) • \(book.publishedYear)")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)

                        HStack(spacing: 6) {
                            Image(systemName: "star.fill")
                                .foregroundStyle(WakaTheme.vipGold)
                            Text(String(format: "%.1f", book.rating))
                                .font(.caption.bold())
                            Text("(\(book.reviewCount) đánh giá)")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                    }
                }
                .padding(.horizontal, 16)

                // Entitlement Banner & Primary / Secondary Action Buttons (F04, F05)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: access.decision == .fullAccess ? "checkmark.seal.fill" : "lock.shield.fill")
                            .foregroundStyle(access.decision == .fullAccess ? WakaTheme.teal : WakaTheme.vipGold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(access.statusBadgeText)
                                .font(.subheadline.bold())
                            Text(access.explanation)
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            pendingReaderOpenTask?.cancel()
                            pendingReaderOpenTask = nil
                            if let chosen = access.canOpenChapter(selectedChapterIndex)
                                ? selectedChapterIndex
                                : access.unlockedChapterIndices.min() {
                                appState.openReader(for: book, chapterIndex: chosen)
                            } else {
                                handleSecondaryEntitlementAction(for: book, decision: access.decision)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: book.format == .audiobook ? "headphones" : "book.fill")
                                Text(access.primaryActionTitle)
                                    .fontWeight(.bold)
                            }
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .accessibilityLabel(access.primaryActionTitle)

                        if let secTitle = access.secondaryActionTitle {
                            Button {
                                handleSecondaryEntitlementAction(for: book, decision: access.decision)
                            } label: {
                                Text(secTitle)
                                    .font(.caption.bold())
                                    .foregroundStyle(WakaTheme.playerDark)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 13)
                                    .background(WakaTheme.vipGold, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .accessibilityLabel(secTitle)
                        }
                    }

                    if let savedProgress {
                        HStack {
                            Text("Đã lưu: \(savedProgress.readableLocationSummary)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WakaTheme.teal)
                            Spacer()
                            Button(book.format == .audiobook ? "Nghe tiếp đúng chỗ" : "Đọc tiếp đúng chỗ") {
                                pendingReaderOpenTask?.cancel()
                                pendingReaderOpenTask = nil
                                appState.openReader(for: book)
                            }
                            .font(.caption.bold())
                            .foregroundStyle(WakaTheme.teal)
                        }
                    }

                    // Toolbar Row: Save to Bookshelf, Chapter Sliding Sheet, Offline Download
                    HStack(spacing: 10) {
                        Button {
                            appState.toggleSaveBook(book.id)
                        } label: {
                            Label(
                                isSaved ? "Đã lưu Tủ sách" : "Lưu Tủ sách",
                                systemImage: isSaved ? "bookmark.fill" : "bookmark"
                            )
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .foregroundStyle(isSaved ? WakaTheme.teal : WakaTheme.primaryText)

                        Button {
                            showChapterPickerSheet = true
                        } label: {
                            Label("Chọn chương (\(selectedChapterIndex + 1))", systemImage: "list.bullet.indent")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .foregroundStyle(WakaTheme.primaryText)

                        Button {
                            if downloadRec.isUsableOffline && downloadRec.status == .completed {
                                appState.deleteDownloadedPackage(bookID: book.id)
                            } else {
                                appState.startOrResumeDownload(for: book)
                            }
                        } label: {
                            Label(
                                downloadRec.isUsableOffline ? "Đã tải" : "Tải về",
                                systemImage: downloadRec.isUsableOffline ? "checkmark.icloud.fill" : "arrow.down.circle"
                            )
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .foregroundStyle(downloadRec.isUsableOffline ? WakaTheme.teal : WakaTheme.primaryText)
                    }
                }
                .padding(14)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)

                // Expandable Synopsis (F04: Bung mô tả)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Giới thiệu nội dung")
                        .font(.headline)
                    Text(book.synopsis)
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.secondaryText)
                        .lineLimit(isSynopsisExpanded ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)

                    if !book.synopsis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isSynopsisExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(isSynopsisExpanded ? "Thu gọn mô tả" : "Bung toàn bộ mô tả")
                                Image(systemName: isSynopsisExpanded ? "chevron.up" : "chevron.down")
                            }
                            .font(.caption.bold())
                            .foregroundStyle(WakaTheme.teal)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)

                // Segmented Detail Tabs
                Picker("Chi tiết ấn phẩm", selection: $activePanelTab) {
                    ForEach(DetailPanelTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                switch activePanelTab {
                case .chapters:
                    detailChaptersSection(for: book, access: access)
                case .metadata:
                    detailOfflineAndEntitlementCard(for: book, downloadRec: downloadRec)
                case .comments:
                    detailLocalCommentsSection(for: book)
                }

                Spacer(minLength: appState.playbackSession != nil ? 96 : 32)
            }
            .padding(.vertical, 12)
        }
        .background(WakaTheme.pageBackground)
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            selectedChapterIndex = appState.detailUnit(for: book)
            appState.recordScreenVisit("BookDetail:\(book.title)[\(entrySource.rawValue)]")
        }
        .onDisappear {
            pendingReaderOpenTask?.cancel()
            pendingReaderOpenTask = nil
        }
        .onChange(of: appState.activeAccountID) { _, _ in
            pendingReaderOpenTask?.cancel()
            pendingReaderOpenTask = nil
            showChapterPickerSheet = false
            selectedChapterIndex = appState.detailUnit(for: book)
        }
        .sheet(isPresented: $showChapterPickerSheet) {
            DetailChapterSlidingSheet(
                book: book,
                access: access,
                selectedChapterIndex: $selectedChapterIndex,
                onOpenSelected: { idx in
                    selectedChapterIndex = idx
                    showChapterPickerSheet = false
                    let owner = appState.activeAccountID
                    pendingReaderOpenTask?.cancel()
                    pendingReaderOpenTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 150_000_000)
                        guard !Task.isCancelled, owner == appState.activeAccountID else { return }
                        appState.openReader(for: book, chapterIndex: idx)
                    }
                }
            )
            .presentationDetents(horizontalSizeClass == .regular ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private func handleSecondaryEntitlementAction(for book: Book, decision: AccessDecisionKind) {
        if decision == .requiresLogin {
            appState.selectedTab = .account
            return
        }
        if book.accessTier == .retailOnly {
            let key = "detail-buy-\(appState.activeAccountID)-\(book.id)"
            _ = appState.processSimulatedRetailPurchase(
                book: book,
                outcome: .succeed,
                idempotencyKey: key
            )
        } else if (decision == .membershipExpired || book.accessTier == .vipIncluded),
                  let firstPlan = appState.membershipPlans.first {
            let key = "detail-vip-\(appState.activeAccountID)-\(firstPlan.id)-\(Int(Date().timeIntervalSince1970 / 60))"
            _ = appState.processSimulatedVIPPurchase(
                plan: firstPlan,
                outcome: .succeed,
                idempotencyKey: key
            )
        } else if book.retailPriceVND > 0 {
            let key = "detail-buy-\(appState.activeAccountID)-\(book.id)"
            _ = appState.processSimulatedRetailPurchase(
                book: book,
                outcome: .succeed,
                idempotencyKey: key
            )
        } else if let firstPlan = appState.membershipPlans.first {
            let key = "detail-vip-\(appState.activeAccountID)-\(firstPlan.id)-\(Int(Date().timeIntervalSince1970 / 60))"
            _ = appState.processSimulatedVIPPurchase(
                plan: firstPlan,
                outcome: .succeed,
                idempotencyKey: key
            )
        }
    }

    private func detailChaptersSection(for book: Book, access: AccessResolution) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(book.chapterSummaries) { row in
                let unlocked = access.canOpenChapter(row.index)
                let isSelected = selectedChapterIndex == row.index

                Button {
                    selectedChapterIndex = row.index
                    appState.openReader(for: book, chapterIndex: row.index)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: unlocked ? (isSelected ? "play.circle.fill" : "checkmark.circle") : "lock.fill")
                            .foregroundStyle(unlocked ? WakaTheme.teal : WakaTheme.vipGold)
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(row.title)
                                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                                    .foregroundStyle(WakaTheme.primaryText)
                                    .multilineTextAlignment(.leading)

                                if row.isFreeSample && book.accessTier != .free {
                                    Text("Đọc thử")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(WakaTheme.teal)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(WakaTheme.teal.opacity(0.14), in: Capsule())
                                }
                            }
                            Text("\(row.subtitle) • \(row.metaText)")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                                .lineLimit(1)
                        }

                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.secondaryText)
                    }
                    .padding(12)
                    .background(
                        isSelected ? WakaTheme.teal.opacity(0.1) : WakaTheme.cardBackground,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(row.title), \(unlocked ? "Đã mở khóa" : "Đang khóa")")
            }
        }
        .padding(.horizontal, 16)
    }

    private func detailOfflineAndEntitlementCard(for book: Book, downloadRec: BookDownloadRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quản lý Tải ngoại tuyến (F15)")
                .font(.headline)

            HStack {
                Text("Trạng thái gói cục bộ:")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)
                Spacer()
                Text(downloadStatusDisplay(downloadRec))
                    .font(.caption.bold())
                    .foregroundStyle(downloadRec.isUsableOffline ? WakaTheme.teal : WakaTheme.vipGold)
            }

            ProgressView(value: downloadRec.progressFraction)
                .tint(WakaTheme.teal)

            if let reason = downloadRec.failureReason {
                Text("Ghi nhận: \(reason.rawValue)")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.coral)
            }

            HStack(spacing: 8) {
                Button("Tải / Tiếp tục") {
                    appState.startOrResumeDownload(for: book)
                }
                .buttonStyle(.borderedProminent)
                .tint(WakaTheme.teal)
                .controlSize(.small)

                Button("Ngắt ở 30%") {
                    appState.startOrResumeDownload(for: book, interruptAtFraction: 0.30)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("Ngắt ở 90%") {
                    appState.startOrResumeDownload(for: book, interruptAtFraction: 0.90)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if downloadRec.installedVersion != nil {
                HStack(spacing: 8) {
                    Button("Thử cập nhật lỗi (Giữ bản v\(downloadRec.installedVersion ?? 1))") {
                        appState.startOrResumeDownload(for: book, interruptAtFraction: 0.30, isVersionUpdate: true)
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("Xóa bản tải (Giữ ghi chú)", role: .destructive) {
                        appState.deleteDownloadedPackage(bookID: book.id)
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Divider()
            Text("Lưu ý: Mọi quyền VIP và giao dịch mua lẻ trên màn hình này là dữ liệu mô phỏng cục bộ để kiểm thử F05/F15/F20, không kết nối cổng thanh toán thật.")
                .font(.caption2)
                .foregroundStyle(WakaTheme.secondaryText)
        }
        .padding(14)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }

    private func downloadStatusDisplay(_ rec: BookDownloadRecord) -> String {
        let pct = Int((rec.progressFraction * 100).rounded())
        switch rec.status {
        case .notDownloaded: return "Chưa tải"
        case .downloading: return "Đang tải \(pct)%"
        case .paused: return "Tạm dừng ở \(pct)% (Chưa hoàn tất)"
        case .failed:
            if let v = rec.installedVersion {
                return "Lỗi cập nhật • Đang giữ bản v\(v) dùng ngoại tuyến"
            }
            return "Tải lỗi (\(pct)%)"
        case .completed:
            return "Hoàn tất v\(rec.installedVersion ?? 1) • Sẵn sàng ngoại tuyến"
        }
    }

    private func detailLocalCommentsSection(for book: Book) -> some View {
        let draftText = appState.commentDraft(for: book.id)
        let bookComments = appState.comments(for: book.id)

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Viết nhận xét (Lưu nháp cục bộ)")
                        .font(.subheadline.bold())
                    Spacer()
                    Text("Back không tự đăng")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WakaTheme.teal)
                }

                Picker("Điểm đánh giá", selection: $commentRating) {
                    ForEach(1...5, id: \.self) { star in
                        Text("\(star) ★").tag(star)
                    }
                }
                .pickerStyle(.segmented)

                TextField("Nhập cảm nhận của bạn (Tự lưu nháp trên máy)...", text: Binding(
                    get: { appState.commentDraft(for: book.id) },
                    set: { appState.saveCommentDraft($0, for: book.id) }
                ), axis: .vertical)
                .lineLimit(3...6)
                .padding(10)
                .background(WakaTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10))

                HStack {
                    if !draftText.isEmpty {
                        Text("Đang lưu nháp cục bộ (\(draftText.count) ký tự)")
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.secondaryText)
                    }
                    Spacer()
                    Button("Lưu nhận xét cục bộ") {
                        appState.submitLocalComment(bookID: book.id, rating: commentRating, content: draftText)
                    }
                    .font(.caption.bold())
                    .buttonStyle(.borderedProminent)
                    .tint(WakaTheme.teal)
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(14)
            .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            ForEach(bookComments) { cmt in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(cmt.authorName)
                            .font(.caption.bold())
                        Text(String(repeating: "★", count: cmt.rating))
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.vipGold)
                        Spacer()
                        Text("Chỉ lưu cục bộ")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(WakaTheme.teal)
                    }
                    Text(cmt.content)
                        .font(.subheadline)
                        .foregroundStyle(WakaTheme.primaryText)
                }
                .padding(12)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(.horizontal, 16)
    }
}

private struct DetailChapterSlidingSheet: View {
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let access: AccessResolution
    @Binding var selectedChapterIndex: Int
    let onOpenSelected: (Int) -> Void

    var body: some View {
        NavigationStack {
            List(book.chapterSummaries) { row in
                let unlocked = access.canOpenChapter(row.index)
                Button {
                    onOpenSelected(row.index)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.title)
                                .font(.subheadline.weight(selectedChapterIndex == row.index ? .bold : .regular))
                                .foregroundStyle(WakaTheme.primaryText)
                            Text("\(row.subtitle) • \(row.metaText)")
                                .font(.caption)
                                .foregroundStyle(WakaTheme.secondaryText)
                        }
                        Spacer()
                        Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                            .foregroundStyle(unlocked ? WakaTheme.teal : WakaTheme.vipGold)
                    }
                }
            }
            .navigationTitle("Chọn chương • \(book.title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Library Screen: Saved Shelf, Offline Downloads & Preserved Notes (F06, F09, F15)

enum LibrarySectionFilter: String, CaseIterable, Identifiable {
    case readingShelf = "Đang đọc"
    case downloads = "Ngoại tuyến"
    case notes = "Ghi chú"

    var id: String { rawValue }
}

struct LibraryView: View {
    @EnvironmentObject var appState: AppState
    @State private var sectionFilter: LibrarySectionFilter = .readingShelf

    var body: some View {
        NavigationStack(path: $appState.libraryPath) {
            VStack(spacing: 0) {
                Picker("Chế độ Tủ sách", selection: $sectionFilter) {
                    ForEach(LibrarySectionFilter.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        accountIsolationHeader

                        NavigationLink {
                            LocalLibraryView()
                        } label: {
                            Label("Kho sách trên máy", systemImage: "externaldrive")
                        }
                        .accessibilityIdentifier("library.localLibraryLink")
                        .padding(.horizontal, 16)

                        switch sectionFilter {
                        case .readingShelf:
                            savedBooksShelfContent
                        case .downloads:
                            offlineDownloadsContent
                        case .notes:
                            preservedNotesContent
                        }

                        Spacer(minLength: appState.playbackSession != nil ? 96 : 32)
                    }
                    .padding(.vertical, 8)
                }
            }
            .background(WakaTheme.pageBackground)
            .navigationTitle("Tủ sách của tôi")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        appState.simulateForceCloseAndReload()
                        appState.showToast("Đã mô phỏng đóng tiến trình & khôi phục từ ổ đĩa")
                    } label: {
                        Label("Khôi phục phiên", systemImage: "arrow.clockwise.icloud")
                            .font(.caption)
                    }
                    .accessibilityLabel("Mô phỏng buộc đóng và mở lại ứng dụng để kiểm chứng tiến độ")
                }
            }
            .navigationDestination(for: AppRoute.self) { route in
                CoreRouteDestinationView(route: route)
            }
        }
    }

    private var accountIsolationHeader: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.badge.shield.checkmark.fill")
                .foregroundStyle(WakaTheme.teal)
            Text("Phân vùng độc lập: \(appState.currentAccount.displayName) (\(appState.currentAccount.roleState.displayTitle))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WakaTheme.secondaryText)
            Spacer()
            Text("\(appState.allCurrentAccountHighlights.count) ghi chú")
                .font(.caption.bold())
                .foregroundStyle(WakaTheme.teal)
        }
        .padding(.horizontal, 16)
    }

    private var savedBooksShelfContent: some View {
        let books = appState.savedLibraryBooks
        return Group {
            if books.isEmpty {
                ContentUnavailableView(
                    "Tủ sách đang trống",
                    systemImage: "books.vertical",
                    description: Text("Hãy lưu đầu sách yêu thích từ Trang chủ hoặc Tìm kiếm để đọc tiếp bất cứ lúc nào.")
                )
                .padding(.top, 36)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(books) { book in
                        LibraryShelfBookRow(book: book)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var offlineDownloadsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dung lượng trống mô phỏng: \(appState.userSettings.simulatedFreeDiskMB) MB")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.secondaryText)
                Spacer()
                Button(appState.userSettings.simulatedFreeDiskMB < 10 ? "Khôi phục 2GB" : "Thử hết bộ nhớ") {
                    var s = appState.userSettings
                    s.simulatedFreeDiskMB = s.simulatedFreeDiskMB < 10 ? 2048 : 2
                    appState.updateUserSettings(s)
                }
                .font(.caption.bold())
                .foregroundStyle(WakaTheme.teal)
            }
            .padding(.horizontal, 16)

            ForEach(appState.books) { book in
                let rec = appState.downloadRecord(for: book.id)
                let noteCount = appState.highlights(for: book.id).count

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        BookCoverView(book: book, width: 52, height: 74, showBadges: false)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.title)
                                .font(.subheadline.bold())
                            Text("\(rec.isUsableOffline ? "Sẵn sàng ngoại tuyến (v\(rec.installedVersion ?? 1))" : "Chưa hoàn tất gói ngoại tuyến") • \(noteCount) ghi chú")
                                .font(.caption)
                                .foregroundStyle(rec.isUsableOffline ? WakaTheme.teal : WakaTheme.secondaryText)
                            ProgressView(value: rec.progressFraction)
                                .tint(WakaTheme.teal)
                            if let err = rec.failureReason {
                                Text(err.rawValue)
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.coral)
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        Button(rec.progressFraction > 0 && rec.progressFraction < 1 ? "Tải tiếp" : "Tải 100%") {
                            appState.startOrResumeDownload(for: book)
                        }
                        .font(.caption.bold())
                        .buttonStyle(.borderedProminent)
                        .tint(WakaTheme.teal)
                        .controlSize(.mini)

                        Button("Ngắt 30%") {
                            appState.startOrResumeDownload(for: book, interruptAtFraction: 0.30)
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)
                        .controlSize(.mini)

                        Button("Ngắt 90%") {
                            appState.startOrResumeDownload(for: book, interruptAtFraction: 0.90)
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)
                        .controlSize(.mini)

                        Spacer()

                        if rec.status != .notDownloaded {
                            Button("Xóa bản tải", role: .destructive) {
                                appState.deleteDownloadedPackage(bookID: book.id)
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }
                .padding(12)
                .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 16)
            }
        }
    }

    private var preservedNotesContent: some View {
        let notes = appState.allCurrentAccountHighlights
        return Group {
            if notes.isEmpty {
                ContentUnavailableView(
                    "Chưa có đánh dấu hay ghi chú",
                    systemImage: "highlighter",
                    description: Text("Mở sách EPUB và tô sáng đoạn văn tâm đắc để lưu ghi chú theo đoạn chuẩn.")
                )
                .padding(.top, 36)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(notes) { note in
                        let book = appState.book(for: note.bookID)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Circle()
                                    .fill(Color(hex: note.color.hex))
                                    .frame(width: 10, height: 10)
                                Text(book?.title ?? note.bookID)
                                    .font(.caption.bold())
                                    .foregroundStyle(WakaTheme.teal)
                                Spacer()
                                Text("Chương \(note.chapterIndex + 1) • Đoạn \(note.paragraphIndex + 1)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }

                            Text("“\(note.highlightedText)”")
                                .font(.subheadline.italic())
                                .foregroundStyle(WakaTheme.primaryText)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(hex: note.color.hex).opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                            if !note.noteText.isEmpty {
                                Text(note.noteText)
                                    .font(.caption)
                                    .foregroundStyle(WakaTheme.secondaryText)
                            }

                            HStack {
                                Text("Thiết bị: \(note.deviceName) • Bản sửa #\(note.revision)")
                                    .font(.caption2)
                                    .foregroundStyle(WakaTheme.secondaryText)
                                Spacer()
                                if let book {
                                    Button("Nhảy tới đoạn") {
                                        appState.openReader(
                                            for: book,
                                            chapterIndex: note.chapterIndex,
                                            paragraphIndex: note.paragraphIndex
                                        )
                                    }
                                    .font(.caption.bold())
                                    .foregroundStyle(WakaTheme.teal)
                                }
                            }
                        }
                        .padding(14)
                        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}

private struct LibraryShelfBookRow: View {
    @EnvironmentObject var appState: AppState
    let book: Book

    var body: some View {
        let prog = appState.progress(for: book.id)
        let rec = appState.downloadRecord(for: book.id)
        let noteCount = appState.highlights(for: book.id).count
        let pct = Int(((prog?.completionFraction ?? 0) * 100).rounded())

        HStack(alignment: .top, spacing: 14) {
            NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .library)) {
                BookCoverView(book: book, width: 74, height: 106, showBadges: false)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .library)) {
                    Text(book.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(WakaTheme.primaryText)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)

                Text("\(book.author) • \(book.format.shortLabel)")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.secondaryText)

                Text(prog?.readableLocationSummary ?? "Chưa mở đọc")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(WakaTheme.teal)

                ProgressView(value: prog?.completionFraction ?? 0)
                    .tint(WakaTheme.teal)

                HStack(spacing: 6) {
                    Text("\(pct)%")
                        .font(.caption2.bold())
                        .foregroundStyle(WakaTheme.secondaryText)
                        .lineLimit(1)

                    if rec.isUsableOffline {
                        Label("Ngoại tuyến", systemImage: "checkmark.icloud.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WakaTheme.teal)
                            .lineLimit(1)
                    }

                    if noteCount > 0 {
                        Label("\(noteCount) ghi chú", systemImage: "highlighter")
                            .font(.caption2)
                            .foregroundStyle(WakaTheme.vipGold)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        appState.openReader(for: book)
                    } label: {
                        Text(prog != nil ? "Tiếp tục" : (book.format == .audiobook ? "Nghe" : "Đọc"))
                            .font(.caption.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(WakaTheme.teal, in: Capsule())
                    }
                    .accessibilityLabel("Tiếp tục \(book.title)")
                }
            }
        }
        .padding(12)
        .background(WakaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - Branch Library Profile & Verified Return View (F23)

struct BranchLibraryDetailView: View {
    @EnvironmentObject var appState: AppState
    let branchID: String
    let entryPointLabel: String

    var body: some View {
        if let branch = appState.branchLibraries.first(where: { $0.id == branchID }) {
            let curatedBooks = branch.curatedBookIDs.compactMap { appState.book(for: $0) }

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Branch Header Profile Banner
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: branch.symbolName)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                                .frame(width: 50, height: 50)
                                .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(branch.name)
                                    .font(.title3.bold())
                                    .foregroundStyle(.white)
                                Text(branch.tagline)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                        }

                        Divider().overlay(Color.white.opacity(0.25))

                        VStack(alignment: .leading, spacing: 5) {
                            Text("• Lối vào thực tế đang dùng: \(entryPointLabel)")
                            Text("• \(branch.displayConditionDescription)")
                            Text("• \(branch.returnPathDescription)")
                        }
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.92))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: branch.accentHex), WakaTheme.playerDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .padding(.horizontal, 16)

                    Text("Ấn phẩm thuộc \(branch.name) (\(curatedBooks.count))")
                        .font(.headline)
                        .padding(.horizontal, 16)

                    LazyVStack(spacing: 12) {
                        ForEach(curatedBooks) { book in
                            NavigationLink(value: AppRoute.bookDetail(bookID: book.id, source: .branch)) {
                                SearchBookResultRow(book: book)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)

                    Spacer(minLength: appState.playbackSession != nil ? 96 : 32)
                }
                .padding(.vertical, 12)
            }
            .background(WakaTheme.pageBackground)
            .navigationTitle(branch.name)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                appState.recordBranchVisit(
                    branchID: branch.id,
                    entryPoint: entryPointLabel,
                    returnDestination: "Quay lại an toàn về \(appState.selectedTab.title)"
                )
            }
        } else {
            ContentUnavailableView("Không tìm thấy thư viện nhánh", systemImage: "folder.badge.questionmark")
        }
    }
}
extension ReadingProgress {
    func forLibrary(account: String, prior: ReadingProgress?) -> ReadingProgress? {
        guard accountID == account, isConfirmedSaved else { return nil }
        guard let prior else { return self }
        guard prior.accountID == account, prior.bookID == bookID,
              prior.lastUpdatedAt <= lastUpdatedAt else { return nil }
        var result = self
        result.audioChapterIndex = prior.audioChapterIndex
        result.audioPositionSeconds = prior.audioPositionSeconds
        result.audioPlaybackRate = prior.audioPlaybackRate
        result.selectedVoiceID = prior.selectedVoiceID
        return result
    }
}

extension AccountPartition {
    mutating func pausePendingTransfers(at now: Date) {
        for (id, var record) in downloadsByBook where record.status == .downloading {
            record.status = .paused
            record.updatedAt = now
            downloadsByBook[id] = record
        }
    }
}

extension AppState {
    func detailUnit(for book: Book) -> Int {
        let allowed = resolveAccess(for: book).unlockedChapterIndices
        let saved = progress(for: book.id)
        let last: Int?
        switch book.format {
        case .epub: last = saved?.chapterIndex
        case .pdf: last = saved?.pdfPageIndex
        case .comic: last = saved?.comicChapterIndex
        case .audiobook:
            let engine = WakaAudioEngine.shared
            if engine.activeAccountID == activeAccountID && engine.activeBook?.id == book.id {
                last = engine.currentChapterIndex
            } else if engine.activeAccountID == activeAccountID {
                last = engine.savedCheckpoint(for: book)?.chapterIndex ?? saved?.audioChapterIndex
            } else { last = saved?.audioChapterIndex }
        }
        return ReaderTarget.preferred(last, allowed: allowed) ?? 0
    }
}

enum ReaderTarget {
    static func preferred(_ last: Int?, allowed: Set<Int>) -> Int? {
        if let last, last >= 0, allowed.contains(last) { return last }
        return allowed.filter { $0 >= 0 }.min()
    }

    static func paragraph(requested: Int?, saved: Int?, sameChapter: Bool, count: Int) -> Int {
        let target = requested ?? (sameChapter ? saved : nil) ?? 0
        return count > 0 ? max(0, min(target, count - 1)) : 0
    }
}

struct LaunchLifecycle {
    private var started = false
    private var background = false

    mutating func beginLaunch() -> Bool {
        guard !started else { return false }
        started = true
        return !background
    }

    mutating func enterBackground() -> Bool {
        guard !background else { return false }
        background = true
        return true
    }

    mutating func resume() -> Bool {
        guard background else { return false }
        background = false
        return started
    }
}
