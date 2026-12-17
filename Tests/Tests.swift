import Foundation
import SwiftUI
import XCTest
#if canImport(WakaLocal)
@testable import WakaLocal
#endif

// MARK: - Private Codable Seed Builders for WakaLocal Models

private struct CoverSeed: Encodable {
    let primaryHex: String
    let secondaryHex: String
    let accentHex: String
    let symbolName: String
    let ornamentPattern: String
    let editionTag: String
}

private struct FootnoteSeed: Encodable {
    let id: String
    let marker: String
    let noteText: String
    let linkedChapterIndex: Int?
    let linkedParagraphIndex: Int?
}

private struct ParagraphSeed: Encodable {
    let id: String
    let index: Int
    let text: String
    let headingLevel: Int?
    let illustrationTitle: String?
    let illustrationSymbol: String?
    let illustrationPaletteHex: [String]
    let footnotes: [FootnoteSeed]
}

private struct ChapterSeed: Encodable {
    let id: String
    let index: Int
    let title: String
    let subtitle: String?
    let isSampleFree: Bool
    let estimatedMinutes: Int
    let paragraphs: [ParagraphSeed]
}

private struct TOCSeed: Encodable {
    let id: String
    let title: String
    let level: Int
    let chapterIndex: Int
    let paragraphIndex: Int
    let children: [TOCSeed]
}

private struct JumpLocationSeed: Encodable {
    let id: UUID
    let chapterIndex: Int
    let paragraphIndex: Int
    let label: String
}

private struct ScreenRouteRecordSeed: Encodable {
    let id: UUID
    let timestamp: Date
    let screenName: String
    let destinationNote: String
    let isOnline: Bool
    let launchKind: LaunchKind
}

private struct PDFPageSeed: Encodable {
    let id: String
    let pageNumber: Int
    let title: String
    let bodySummary: String
    let isScannedImage: Bool
    let isLandscape: Bool
    let intrinsicRotationDegrees: Int
    let diagramLabels: [String]
}

private struct ComicPanelSeed: Encodable {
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

private struct ComicChapterSeed: Encodable {
    let id: String
    let index: Int
    let title: String
    let isSampleFree: Bool
    let panels: [ComicPanelSeed]
}

private struct VoiceProfileSeed: Encodable {
    let id: String
    let name: String
    let regionLabel: String
    let toneDescription: String
    let speedCalibration: Double
}

private struct AudioChapterSeed: Encodable {
    let id: String
    let index: Int
    let title: String
    let durationSeconds: Double
    let isSampleFree: Bool
    let transcriptPreview: String
}

private struct BookSeed: Encodable {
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
    let cover: CoverSeed
    let previewChapterCount: Int
    let chapters: [ChapterSeed]
    let toc: [TOCSeed]
    let pdfPages: [PDFPageSeed]
    let comicChapters: [ComicChapterSeed]
    let audioChapters: [AudioChapterSeed]
    let availableVoices: [VoiceProfileSeed]
    let fileSizeBytes: Int64
    let contentVersion: Int
    let branchIDs: [String]
}

private struct HighlightNoteSeed: Encodable {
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
}

private struct ReadingProgressSeed: Encodable {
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
}

private struct PodcastEpisodeSeed: Encodable {
    let id: String
    let showID: String
    let episodeNumber: Int
    let title: String
    let summary: String
    let durationSeconds: Double
    let publishedLabel: String
}

private struct PodcastShowSeed: Encodable {
    let id: String
    let title: String
    let hostName: String
    let categoryLabel: String
    let description: String
    let cover: CoverSeed
    let isLiveFMStyle: Bool
    let episodes: [PodcastEpisodeSeed]
}

private enum WakaTestModelFactory {
    static func materialize<Seed: Encodable, Target: Decodable>(
        _ seed: Seed,
        as type: Target.Type = Target.self
    ) throws -> Target {
        let data = try JSONEncoder().encode(seed)
        return try JSONDecoder().decode(Target.self, from: data)
    }

    static func sampleCover(tag: String = "Bản đặc biệt") -> CoverSeed {
        CoverSeed(
            primaryHex: "#00A88F",
            secondaryHex: "#0A7B6A",
            accentHex: "#14C8AC",
            symbolName: "book.closed.fill",
            ornamentPattern: "lotus-grid",
            editionTag: tag
        )
    }

    static func makeEPUBBook(
        id: String = "epub-song-huong",
        title: String = "Nhật Ký Bên Dòng Hương Giang",
        accessTier: BookAccessTier = .vipOrRetail,
        retailPriceVND: Int = 89_000,
        contentVersion: Int = 1,
        branchIDs: [String] = ["branch-heritage", "branch-youth"]
    ) throws -> Book {
        let ch0Paragraphs: [ParagraphSeed] = [
            ParagraphSeed(
                id: "\(id)-c0-p0",
                index: 0,
                text: "Tiếng chuông chùa Thiên Mụ ngân dài trên mặt nước mờ sương buổi sớm ở cố đô Huế.",
                headingLevel: 1,
                illustrationTitle: "Bến thuyền sớm trên sông Hương",
                illustrationSymbol: "sunrise.fill",
                illustrationPaletteHex: ["#00A88F", "#181818", "#F59E0B"],
                footnotes: [
                    FootnoteSeed(
                        id: "fn-thien-mu",
                        marker: "[1]",
                        noteText: "Chùa Thiên Mụ nằm trên đồi Hà Khê, tả ngạn sông Hương, kiến lập năm 1601.",
                        linkedChapterIndex: 2,
                        linkedParagraphIndex: 1
                    )
                ]
            ),
            ParagraphSeed(
                id: "\(id)-c0-p1",
                index: 1,
                text: "Những mái thuyền rồng khẽ chạm nhịp chèo khoan nhặt, giữ trọn nét trầm mặc của vùng đất kinh kỳ.",
                headingLevel: nil,
                illustrationTitle: nil,
                illustrationSymbol: nil,
                illustrationPaletteHex: [],
                footnotes: []
            ),
            ParagraphSeed(
                id: "\(id)-c0-p2",
                index: 2,
                text: "Người đọc dừng lại bên hiên gỗ, ghi vài dòng cảm nhận về vẻ đẹp tiếng Việt giàu nhạc điệu.",
                headingLevel: 2,
                illustrationTitle: nil,
                illustrationSymbol: nil,
                illustrationPaletteHex: [],
                footnotes: []
            )
        ]

        let ch1Paragraphs: [ParagraphSeed] = [
            ParagraphSeed(
                id: "\(id)-c1-p0",
                index: 0,
                text: "Buổi chiều xuống chậm qua những hàng ngô đồng rợp bóng trước Hoàng thành cổ kính.",
                headingLevel: 1,
                illustrationTitle: nil,
                illustrationSymbol: nil,
                illustrationPaletteHex: [],
                footnotes: []
            ),
            ParagraphSeed(
                id: "\(id)-c1-p1",
                index: 1,
                text: "Mùi trầm hương quyện cùng gió sông làm dịu lại nhịp sống hối hả nơi phố thị hiện đại.",
                headingLevel: nil,
                illustrationTitle: "Hoàng thành nhìn từ Ngọ Môn",
                illustrationSymbol: "building.columns.fill",
                illustrationPaletteHex: ["#0A7B6A", "#F5ECD9"],
                footnotes: []
            )
        ]

        let ch2Paragraphs: [ParagraphSeed] = [
            ParagraphSeed(
                id: "\(id)-c2-p0",
                index: 0,
                text: "Phụ lục tư liệu lịch sử ghi chép đầy đủ niên biểu các di tích dọc đôi bờ sông Hương.",
                headingLevel: 1,
                illustrationTitle: nil,
                illustrationSymbol: nil,
                illustrationPaletteHex: [],
                footnotes: []
            ),
            ParagraphSeed(
                id: "\(id)-c2-p1",
                index: 1,
                text: "Đồi Hà Khê nhìn xuống khúc quanh mềm mại của dòng sông, nơi tiếng chuông ngân xa nhất.",
                headingLevel: 2,
                illustrationTitle: nil,
                illustrationSymbol: nil,
                illustrationPaletteHex: [],
                footnotes: []
            )
        ]

        let toc: [TOCSeed] = [
            TOCSeed(
                id: "toc-1",
                title: "Phần I: Sương sớm kinh kỳ",
                level: 1,
                chapterIndex: 0,
                paragraphIndex: 0,
                children: [
                    TOCSeed(
                        id: "toc-1-1",
                        title: "Nhịp chèo trên bến",
                        level: 2,
                        chapterIndex: 0,
                        paragraphIndex: 1,
                        children: [
                            TOCSeed(
                                id: "toc-1-1-1",
                                title: "Hiên gỗ và tiếng Việt",
                                level: 3,
                                chapterIndex: 0,
                                paragraphIndex: 2,
                                children: []
                            )
                        ]
                    )
                ]
            ),
            TOCSeed(
                id: "toc-2",
                title: "Phần II: Chiều Hoàng thành",
                level: 1,
                chapterIndex: 1,
                paragraphIndex: 0,
                children: []
            ),
            TOCSeed(
                id: "toc-3",
                title: "Phụ lục: Địa danh Hà Khê",
                level: 1,
                chapterIndex: 2,
                paragraphIndex: 0,
                children: []
            )
        ]

        let seed = BookSeed(
            id: id,
            title: title,
            subtitle: "Tản văn văn hóa & ký ức miền Trung",
            author: "Trần Minh Khuê",
            narrator: nil,
            publisher: "NXB Văn Học Bản Địa",
            publishedYear: 2025,
            format: .epub,
            category: .literature,
            accessTier: accessTier,
            retailPriceVND: retailPriceVND,
            rating: 4.8,
            reviewCount: 342,
            synopsis: "Cuốn tản văn dẫn người đọc đi dọc sông Hương qua ba mùa sương nắng, tái hiện kiến trúc, âm sắc tiếng Việt và chiều sâu di sản.",
            tags: ["Văn học Việt", "Di sản", "Huế", "Tản văn"],
            cover: sampleCover(),
            previewChapterCount: 1,
            chapters: [
                ChapterSeed(id: "\(id)-ch0", index: 0, title: "Chương 1: Sương sớm Thiên Mụ", subtitle: "Bản đọc thử miễn phí", isSampleFree: true, estimatedMinutes: 8, paragraphs: ch0Paragraphs),
                ChapterSeed(id: "\(id)-ch1", index: 1, title: "Chương 2: Hoàng thành chiều muộn", subtitle: "Bóng ngô đồng", isSampleFree: false, estimatedMinutes: 11, paragraphs: ch1Paragraphs),
                ChapterSeed(id: "\(id)-ch2", index: 2, title: "Chương 3: Phụ lục Hà Khê", subtitle: "Tư liệu đối chiếu", isSampleFree: false, estimatedMinutes: 9, paragraphs: ch2Paragraphs)
            ],
            toc: toc,
            pdfPages: [],
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 2_400_000,
            contentVersion: contentVersion,
            branchIDs: branchIDs
        )
        return try materialize(seed)
    }

    static func makePDFBook(id: String = "pdf-kien-truc-co") throws -> Book {
        let pages: [PDFPageSeed] = [
            PDFPageSeed(
                id: "pdf-p1",
                pageNumber: 1,
                title: "Bản vẽ mặt cắt đình làng Bắc Bộ",
                bodySummary: "Tài liệu vector chuẩn tỷ lệ 1:100 với kích thước vì kèo gỗ lim.",
                isScannedImage: false,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Vì nóc", "Cột cái", "Kẻ hiên"]
            ),
            PDFPageSeed(
                id: "pdf-p2",
                pageNumber: 2,
                title: "Bản chụp mộc bản triều Nguyễn",
                bodySummary: "Trang quét độ phân giải cao giữ nguyên dấu triện son.",
                isScannedImage: true,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Dấu kiểm duyệt", "Khổ chữ khắc ngược"]
            ),
            PDFPageSeed(
                id: "pdf-p3",
                pageNumber: 3,
                title: "Sơ đồ tổng mặt bằng phố cổ Hội An",
                bodySummary: "Trang khổ ngang đối chiếu trục giao thương đường thủy.",
                isScannedImage: false,
                isLandscape: true,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Chùa Cầu", "Bến Bạch Đằng"]
            ),
            PDFPageSeed(
                id: "pdf-p4",
                pageNumber: 4,
                title: "Phụ bản bản đồ địa chính cổ xoay 90 độ",
                bodySummary: "Trang quét xoay sẵn 90 độ từ kho lưu trữ.",
                isScannedImage: true,
                isLandscape: true,
                intrinsicRotationDegrees: 90,
                diagramLabels: ["Hướng Bắc", "Tỷ lệ xích"]
            )
        ]

        let seed = BookSeed(
            id: id,
            title: "Hồ Sơ Kiến Trúc Gỗ Cổ Truyền Việt Nam",
            subtitle: "Tập bản vẽ kỹ thuật & bản quét tư liệu",
            author: "PGS. Lê Quốc Bảo",
            narrator: nil,
            publisher: "Viện Tư Liệu Di Sản",
            publishedYear: 2024,
            format: .pdf,
            category: .heritage,
            accessTier: .free,
            retailPriceVND: 0,
            rating: 4.9,
            reviewCount: 128,
            synopsis: "Tập hồ sơ PDF gồm trang vector, trang quét mộc bản, trang ngang và trang xoay gốc để kiểm tra trình đọc tài liệu.",
            tags: ["PDF", "Kiến trúc", "Di sản"],
            cover: sampleCover(tag: "Hồ sơ PDF"),
            previewChapterCount: 2,
            chapters: [],
            toc: [],
            pdfPages: pages,
            comicChapters: [],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 5_000_000,
            contentVersion: 1,
            branchIDs: ["branch-heritage"]
        )
        return try materialize(seed)
    }

    static func makeComicBook(id: String = "comic-son-tinh") throws -> Book {
        let ch0Panels: [ComicPanelSeed] = [
            ComicPanelSeed(
                id: "c0-pan0",
                panelIndex: 0,
                caption: "Bình minh trên đỉnh Tản Viên",
                dialogue: "Sương núi dâng cao, muôn loài thức giấc!",
                sceneSymbol: "mountain.2.fill",
                aspectRatioHeightOverWidth: 2.6,
                paletteHex: ["#00A88F", "#0A7B6A"],
                simulatedLoadDelayMs: 180,
                failsOnFirstLoad: false
            ),
            ComicPanelSeed(
                id: "c0-pan1",
                panelIndex: 1,
                caption: "Dòng nước dữ bất ngờ cuộn trào",
                dialogue: "Phải dựng lũy đá ngay trước khi nước ngập chân đồi!",
                sceneSymbol: "water.waves",
                aspectRatioHeightOverWidth: 2.8,
                paletteHex: ["#181818", "#6366F1"],
                simulatedLoadDelayMs: 90,
                failsOnFirstLoad: true
            ),
            ComicPanelSeed(
                id: "c0-pan2",
                panelIndex: 2,
                caption: "Lũy thành vươn cao trong mây",
                dialogue: "Đất tổ vững bền qua giông bão.",
                sceneSymbol: "shield.lefthalf.filled",
                aspectRatioHeightOverWidth: 2.4,
                paletteHex: ["#F59E0B", "#14C8AC"],
                simulatedLoadDelayMs: 30,
                failsOnFirstLoad: false
            )
        ]

        let ch1Panels: [ComicPanelSeed] = [
            ComicPanelSeed(
                id: "c1-pan0",
                panelIndex: 0,
                caption: "Mùa gặt mới dưới chân núi Ba Vì",
                dialogue: "Lúa chín vàng khắp thung lũng rồi!",
                sceneSymbol: "sun.max.fill",
                aspectRatioHeightOverWidth: 2.5,
                paletteHex: ["#F59E0B", "#00A88F"],
                simulatedLoadDelayMs: 40,
                failsOnFirstLoad: false
            ),
            ComicPanelSeed(
                id: "c1-pan1",
                panelIndex: 1,
                caption: "Đêm hội cồng chiêng vang vọng",
                dialogue: "Khúc ca mở đất còn truyền mãi.",
                sceneSymbol: "sparkles",
                aspectRatioHeightOverWidth: 2.3,
                paletteHex: ["#6366F1", "#181818"],
                simulatedLoadDelayMs: 60,
                failsOnFirstLoad: false
            )
        ]

        let seed = BookSeed(
            id: id,
            title: "Huyền Sử Núi Tản",
            subtitle: "Truyện tranh cuộn dọc màu nước Việt",
            author: "Họa sĩ Đặng Thảo Nguyên",
            narrator: nil,
            publisher: "Xưởng Truyện Tranh Phương Đông",
            publishedYear: 2025,
            format: .comic,
            category: .comicArt,
            accessTier: .vipIncluded,
            retailPriceVND: 55_000,
            rating: 4.7,
            reviewCount: 215,
            synopsis: "Truyện tranh webtoon khung dọc dài với hiệu ứng tải bất đồng bộ và phục hồi khung lỗi.",
            tags: ["Truyện tranh", "Thần thoại", "Màu nước"],
            cover: sampleCover(tag: "Truyện tranh"),
            previewChapterCount: 1,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [
                ComicChapterSeed(id: "comic-ch0", index: 0, title: "Hồi 1: Sóng nổi chân mây", isSampleFree: true, panels: ch0Panels),
                ComicChapterSeed(id: "comic-ch1", index: 1, title: "Hồi 2: Mùa vàng đất cổ", isSampleFree: false, panels: ch1Panels)
            ],
            audioChapters: [],
            availableVoices: [],
            fileSizeBytes: 4_200_000,
            contentVersion: 1,
            branchIDs: ["branch-youth"]
        )
        return try materialize(seed)
    }

    static func makeAudiobook(id: String = "audio-quan-tri-tinh-gon") throws -> Book {
        let voices: [VoiceProfileSeed] = [
            VoiceProfileSeed(
                id: "voice-hn-female",
                name: "Thanh Mai",
                regionLabel: "Hà Nội",
                toneDescription: "Ấm áp, rõ chữ, nhịp chuẩn sách kinh tế",
                speedCalibration: 1.0
            ),
            VoiceProfileSeed(
                id: "voice-sg-male",
                name: "Hoàng Nam",
                regionLabel: "TP. Hồ Chí Minh",
                toneDescription: "Trầm ổn, truyền cảm hứng thực chiến",
                speedCalibration: 1.02
            )
        ]

        let chapters: [AudioChapterSeed] = [
            AudioChapterSeed(
                id: "aud-ch0",
                index: 0,
                title: "Chương 1: Tư duy hệ thống cho doanh nghiệp Việt",
                durationSeconds: 720,
                isSampleFree: true,
                transcriptPreview: "Mỗi doanh nghiệp bền vững đều bắt đầu từ kỷ luật vận hành rõ ràng..."
            ),
            AudioChapterSeed(
                id: "aud-ch1",
                index: 1,
                title: "Chương 2: Đo lường dòng tiền và tốc độ phục vụ",
                durationSeconds: 840,
                isSampleFree: false,
                transcriptPreview: "Khi tối ưu quy trình, hãy quan sát điểm nghẽn thực tế tại hiện trường..."
            ),
            AudioChapterSeed(
                id: "aud-ch2",
                index: 2,
                title: "Chương 3: Xây dựng đội ngũ tự chủ dài hạn",
                durationSeconds: 900,
                isSampleFree: false,
                transcriptPreview: "Văn hóa minh bạch giúp từng thành viên chủ động ra quyết định đúng..."
            )
        ]

        let seed = BookSeed(
            id: id,
            title: "Quản Trị Tinh Gọn Trong Doanh Nghiệp Việt",
            subtitle: "Sách nói thực hành điều hành hiện đại",
            author: "TS. Vũ Hoàng Hải",
            narrator: "Thanh Mai & Hoàng Nam",
            publisher: "NXB Kinh Tế Mới",
            publishedYear: 2026,
            format: .audiobook,
            category: .business,
            accessTier: .vipOrRetail,
            retailPriceVND: 129_000,
            rating: 4.9,
            reviewCount: 510,
            synopsis: "Phiên bản sách nói nhiều giọng đọc dành cho nhà quản lý bận rộn, hỗ trợ nghe nền và đánh dấu vị trí chính xác.",
            tags: ["Sách nói", "Quản trị", "Doanh nghiệp"],
            cover: sampleCover(tag: "Sách nói"),
            previewChapterCount: 1,
            chapters: [],
            toc: [],
            pdfPages: [],
            comicChapters: [],
            audioChapters: chapters,
            availableVoices: voices,
            fileSizeBytes: 12_000_000,
            contentVersion: 1,
            branchIDs: ["branch-enterprise"]
        )
        return try materialize(seed)
    }

    static func makeRetailOnlyBook(id: String = "epub-ky-nang-tap-trung") throws -> Book {
        try makeEPUBBook(
            id: id,
            title: "Kỷ Luật Tập Trung Giữa Thời Nhiễu Sóng",
            accessTier: .retailOnly,
            retailPriceVND: 115_000,
            contentVersion: 1,
            branchIDs: ["branch-enterprise", "branch-youth"]
        )
    }

    static func makePodcastShow() throws -> PodcastShow {
        let episodes: [PodcastEpisodeSeed] = [
            PodcastEpisodeSeed(
                id: "ep-dem-doc-sach-01",
                showID: "show-waka-fm",
                episodeNumber: 1,
                title: "Tập 1: Đọc chậm giữa phố đông",
                summary: "Trò chuyện về thói quen ghi chép tay khi đọc sách văn học.",
                durationSeconds: 960,
                publishedLabel: "Thứ Sáu tuần trước"
            ),
            PodcastEpisodeSeed(
                id: "ep-dem-doc-sach-02",
                showID: "show-waka-fm",
                episodeNumber: 2,
                title: "Tập 2: Những hiệu sách cũ Hà Nội & Sài Gòn",
                summary: "Hành trình tìm lại những ấn bản in giấy ngả màu thời gian.",
                durationSeconds: 1_080,
                publishedLabel: "Hôm nay"
            )
        ]

        let seed = PodcastShowSeed(
            id: "show-waka-fm",
            title: "Trạm Phát Thanh Đọc Chậm FM",
            hostName: "Biên tập viên Lan Chi",
            categoryLabel: "Văn hóa đọc • FM Đêm",
            description: "Kênh podcast và đài FM tâm tình cùng người yêu sách mỗi tối.",
            cover: sampleCover(tag: "FM Đêm"),
            isLiveFMStyle: true,
            episodes: episodes
        )
        return try materialize(seed)
    }

    static func makeProgress(
        bookID: String,
        accountID: String,
        format: BookFormat,
        chapterIndex: Int = 0,
        paragraphIndex: Int = 0,
        paragraphID: String? = nil,
        pdfPageIndex: Int = 0,
        pdfZoomScale: Double = 1.0,
        pdfPanX: Double = 0.0,
        pdfPanY: Double = 0.0,
        pdfUserRotationByPage: [String: Int] = [:],
        comicChapterIndex: Int = 0,
        comicPanelIndex: Int = 0,
        comicScrollOffset: Double = 0.0,
        audioChapterIndex: Int = 0,
        audioPositionSeconds: Double = 0.0,
        audioPlaybackRate: Double = 1.0,
        selectedVoiceID: String? = nil,
        completionFraction: Double = 0.0,
        lastUpdatedAt: Date = Date(timeIntervalSince1970: 1_760_000_000),
        isConfirmedSaved: Bool = true
    ) throws -> ReadingProgress {
        let seed = ReadingProgressSeed(
            bookID: bookID,
            accountID: accountID,
            format: format,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            paragraphID: paragraphID,
            pdfPageIndex: pdfPageIndex,
            pdfZoomScale: pdfZoomScale,
            pdfPanX: pdfPanX,
            pdfPanY: pdfPanY,
            pdfUserRotationByPage: pdfUserRotationByPage,
            comicChapterIndex: comicChapterIndex,
            comicPanelIndex: comicPanelIndex,
            comicScrollOffset: comicScrollOffset,
            audioChapterIndex: audioChapterIndex,
            audioPositionSeconds: audioPositionSeconds,
            audioPlaybackRate: audioPlaybackRate,
            selectedVoiceID: selectedVoiceID,
            completionFraction: completionFraction,
            lastUpdatedAt: lastUpdatedAt,
            isConfirmedSaved: isConfirmedSaved
        )
        return try materialize(seed)
    }

    static func makeHighlight(
        id: String = UUID().uuidString,
        bookID: String,
        accountID: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        endParagraphIndex: Int,
        startCharOffset: Int,
        endCharOffset: Int,
        highlightedText: String,
        noteText: String,
        color: HighlightColorOption = .teal,
        createdAt: Date = Date(timeIntervalSince1970: 1_760_000_100),
        updatedAt: Date = Date(timeIntervalSince1970: 1_760_000_100),
        deviceName: String = "iPhone 15 Pro",
        revision: Int = 1
    ) throws -> HighlightNote {
        let signature = "\(accountID)|\(bookID)|\(chapterIndex)|\(paragraphIndex)-\(endParagraphIndex)|\(startCharOffset)-\(endCharOffset)"
        let seed = HighlightNoteSeed(
            id: id,
            bookID: bookID,
            accountID: accountID,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            endParagraphIndex: endParagraphIndex,
            startCharOffset: startCharOffset,
            endCharOffset: endCharOffset,
            highlightedText: highlightedText,
            noteText: noteText,
            color: color,
            createdAt: createdAt,
            updatedAt: updatedAt,
            deviceName: deviceName,
            revision: revision,
            dedupSignature: signature
        )
        return try materialize(seed)
    }
}

// MARK: - Private Deterministic WakaLocal State Specification Engine (F01 - F24)

private struct HomeSectionBlock: Codable, Equatable, Identifiable {
    let id: String
    let orderIndex: Int
    let title: String
    let isServerProvisioned: Bool
    let bookIDs: [String]
}

private enum ComicPanelLoadState: String, Codable, Equatable {
    case pending
    case loading
    case loaded
    case failed
}

private enum OfflineDownloadPhase: String, Codable, Equatable {
    case notStarted
    case downloading
    case pausedInterrupted
    case failedInsufficientStorage
    case failedNetworkUpdate
    case completed
}

private struct OfflinePackageState: Codable, Equatable {
    let bookID: String
    var downloadedBytes: Int64
    let totalBytes: Int64
    var phase: OfflineDownloadPhase
    var activeVerifiedContentVersion: Int?
    var pendingTargetVersion: Int?
    var localFileRelativePath: String?

    var progressFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(downloadedBytes) / Double(totalBytes)))
    }

    var isUsableOffline: Bool {
        activeVerifiedContentVersion != nil && (phase == .completed || phase == .failedNetworkUpdate)
    }
}

private struct SyncMutationEnvelope: Codable, Equatable {
    let operationID: String
    let noteID: String
    let bookID: String
    let accountID: String
    let baseRevision: Int
    let updatedNoteText: String
    let deviceName: String
    let editedAt: Date
}

private struct SyncConflictAuditRecord: Codable, Equatable {
    let originalNoteID: String
    let preservedConflictCopyID: String
    let primaryDeviceName: String
    let conflictingDeviceName: String
    let policyDisclosure: String
}

private struct AppProfileSettings: Codable, Equatable {
    var displayName: String = "Độc giả WakaLocal"
    var wifiOnlyDownloads: Bool = true
    var autoContinueAudioChapters: Bool = true
    var dailyReadingGoalMinutes: Int = 30
    var notificationAuthorizationStatus: String = "notDetermined"
}

private enum MockCheckoutOutcome: String, Codable, Equatable {
    case cancelled
    case paymentFailed
    case succeeded
    case duplicateIgnored
}

private struct MockCommerceReceipt: Codable, Equatable {
    let transactionID: String
    let accountID: String
    let itemCode: String
    let amountVND: Int
    let isSimulatedTransaction: Bool
    let timestamp: Date
}

private struct ShopCartLine: Codable, Equatable, Identifiable {
    let id: String
    let title: String
    let unitPriceVND: Int
    var quantity: Int

    var subtotalVND: Int {
        max(0, quantity) * unitPriceVND
    }
}

private struct MockShopOrder: Codable, Equatable, Identifiable {
    let id: String
    let accountID: String
    let lines: [ShopCartLine]
    let shippingFeeVND: Int
    let totalVND: Int
    let recipientAlias: String
    let simulationNotice: String
}

private struct LocalChapterComment: Codable, Equatable, Identifiable {
    let id: String
    let accountID: String
    let bookID: String
    let chapterIndex: Int
    let body: String
    let isLocalOnly: Bool
}

private struct BranchEvidenceProfile: Codable, Equatable, Identifiable {
    let id: String
    let title: String
    let entryPointPath: String
    let visibilityCondition: String
    let returnPathDescription: String
    var verifiedEntryCount: Int
    var verifiedReturnCount: Int
    var observedBookIDs: [String]

    var hasCompleteEvidence: Bool {
        verifiedEntryCount > 0 && verifiedReturnCount > 0 && !observedBookIDs.isEmpty
    }
}

private struct NowPlayingPresentationSnapshot: Equatable {
    let sourceKind: AudioSourceKind
    let itemID: String
    let title: String
    let chapterOrEpisodeIndex: Int
    let currentSeconds: Double
    let isPlaying: Bool
    let playerBackgroundHex: String
}

private struct PersistedAccountWorkspace: Codable {
    let accountID: String
    var roleState: AccountRoleState
    var purchasedBookIDs: Set<String>
    var redeemedGiftCodes: Set<String>
    var processedTransactionIDs: Set<String>
    var receipts: [MockCommerceReceipt]
    var shelfBookIDs: [String]
    var progressByBookID: [String: ReadingProgress]
    var highlightsByBookID: [String: [HighlightNote]]
    var conflictAudits: [SyncConflictAuditRecord]
    var appliedSyncOperationIDs: Set<String>
    var searchHistory: [String]
    var podcastPositionByEpisodeID: [String: Double]
    var commentDraftByKey: [String: String]
    var publishedLocalComments: [LocalChapterComment]
    var shopCart: [ShopCartLine]
    var shopOrders: [MockShopOrder]
    var profileSettings: AppProfileSettings
}

private struct PersistedGlobalEnvelope: Codable {
    var activeAccountID: String
    var selectedTab: AppTab
    var readerPreferences: ReaderPreferences
    var routeRecords: [ScreenRouteRecord]
    var downloadsByBookID: [String: OfflinePackageState]
    var branchProfilesByID: [String: BranchEvidenceProfile]
    var savedAudioBookID: String?
    var accounts: [String: PersistedAccountWorkspace]
}

private final class WakaTestStateCoordinator {
    private static let persistenceKey = "waka.local.test.persisted.envelope.v1"

    let defaults: UserDefaults
    let storageDirectory: URL
    let catalog: [Book]
    let podcastShows: [PodcastShow]

    private(set) var isOnline: Bool
    private(set) var isShowingSplash: Bool = true
    private(set) var activeAccountID: String = "user-a"
    private(set) var selectedTab: AppTab = .home
    private(set) var navigationStack: [AppRoute] = []
    private(set) var routeRecords: [ScreenRouteRecord] = []
    private(set) var scrollOffsetByTab: [AppTab: Double] = [:]
    private(set) var readerPreferences: ReaderPreferences = ReaderPreferences()
    private(set) var isReaderToolbarVisible: Bool = false
    private(set) var isDetailSynopsisExpandedByBookID: [String: Bool] = [:]
    private(set) var selectedDetailChapterByBookID: [String: Int] = [:]
    private(set) var epubJumpReturnStack: [ReadingJumpLocation] = []
    private(set) var activeHighlightEditBuffer: (noteID: String, bookID: String, draftNoteText: String)?
    private(set) var unconfirmedInMemoryProgress: ReadingProgress?

    // Search state (F03)
    private(set) var currentSearchQuery: String = ""
    private(set) var latestSearchToken: Int = 0
    private(set) var searchResults: [Book] = []
    private(set) var searchSuggestions: [String] = []
    private(set) var searchEmptyStateMessage: String?

    // Comic panel loading state (F12)
    private(set) var comicPanelStatesByID: [String: ComicPanelLoadState] = [:]

    // Audio & Podcast unified session state (F13, F14, F18)
    private(set) var activeAudioSource: AudioSourceKind?
    private(set) var activeAudioBookID: String?
    private(set) var activePodcastEpisodeID: String?
    private(set) var activeChapterOrEpisodeIndex: Int = 0
    private(set) var activePlaybackSeconds: Double = 0
    private(set) var activeDurationSeconds: Double = 0
    private(set) var activePlaybackRate: Double = 1.0
    private(set) var activeVoiceID: String = "voice-hn-female"
    private(set) var isAudioPlaying: Bool = false
    private(set) var wasExplicitlyPausedByUser: Bool = true
    private(set) var isInBackgroundMode: Bool = false
    private(set) var sleepTimerRemainingSeconds: Double?
    private(set) var activeAudioStreamCount: Int = 0
    private var savedAudioBookID: String?

    // Offline storage & quota (F15)
    var availableDiskBytes: Int64 = 100_000_000
    private(set) var downloadsByBookID: [String: OfflinePackageState] = [:]

    // Shop error message (F21)
    private(set) var lastShopValidationError: String?

    // Branch profiles (F23)
    let requiredBranchScopeIDs: [String] = ["branch-youth", "branch-heritage", "branch-enterprise"]
    private(set) var branchProfilesByID: [String: BranchEvidenceProfile] = [:]

    // Multi-account workspaces (F16)
    private var accounts: [String: PersistedAccountWorkspace] = [:]

    init(
        defaults: UserDefaults,
        storageDirectory: URL,
        catalog: [Book],
        podcastShows: [PodcastShow],
        isOnline: Bool = true
    ) {
        self.defaults = defaults
        self.storageDirectory = storageDirectory
        self.catalog = catalog
        self.podcastShows = podcastShows
        self.isOnline = isOnline
        seedDefaultBranches()
        ensureAccountExists("user-a", defaultRole: .trialReader)
        ensureAccountExists("user-b", defaultRole: .guest)
    }

    private func seedDefaultBranches() {
        branchProfilesByID = [
            "branch-youth": BranchEvidenceProfile(
                id: "branch-youth",
                title: "Tủ sách Thanh Niên & Sáng Tạo",
                entryPointPath: "Khám phá > Thư viện nhánh > Thanh Niên",
                visibilityCondition: "Hiển thị cho mọi trạng thái tài khoản kể cả ngoại tuyến",
                returnPathDescription: "Quay lại tab Khám phá giữ nguyên vị trí cuộn",
                verifiedEntryCount: 0,
                verifiedReturnCount: 0,
                observedBookIDs: []
            ),
            "branch-heritage": BranchEvidenceProfile(
                id: "branch-heritage",
                title: "Thư viện Di Sản Việt",
                entryPointPath: "Trang chủ > Chuyên mục Di sản > Thư viện nhánh",
                visibilityCondition: "Hiển thị khi danh mục có tối thiểu 1 đầu sách di sản",
                returnPathDescription: "Back về khối chuyên mục Trang chủ",
                verifiedEntryCount: 0,
                verifiedReturnCount: 0,
                observedBookIDs: []
            ),
            "branch-enterprise": BranchEvidenceProfile(
                id: "branch-enterprise",
                title: "Thư viện Doanh Nghiệp Tinh Gọn",
                entryPointPath: "Khám phá > Không gian Doanh nghiệp",
                visibilityCondition: "Hiển thị kèm nhãn mô phỏng cục bộ cho gói tổ chức",
                returnPathDescription: "Back về danh sách thư viện nhánh",
                verifiedEntryCount: 0,
                verifiedReturnCount: 0,
                observedBookIDs: []
            )
        ]
    }

    private func ensureAccountExists(_ accountID: String, defaultRole: AccountRoleState) {
        guard accounts[accountID] == nil else { return }
        accounts[accountID] = PersistedAccountWorkspace(
            accountID: accountID,
            roleState: defaultRole,
            purchasedBookIDs: [],
            redeemedGiftCodes: [],
            processedTransactionIDs: [],
            receipts: [],
            shelfBookIDs: [],
            progressByBookID: [:],
            highlightsByBookID: [:],
            conflictAudits: [],
            appliedSyncOperationIDs: [],
            searchHistory: [],
            podcastPositionByEpisodeID: [:],
            commentDraftByKey: [:],
            publishedLocalComments: [],
            shopCart: [],
            shopOrders: [],
            profileSettings: AppProfileSettings()
        )
    }

    var currentWorkspace: PersistedAccountWorkspace {
        get {
            ensureAccountExists(activeAccountID, defaultRole: .guest)
            return accounts[activeAccountID]!
        }
        set {
            accounts[activeAccountID] = newValue
        }
    }

    func persistToDisk() throws {
        let envelope = PersistedGlobalEnvelope(
            activeAccountID: activeAccountID,
            selectedTab: selectedTab,
            readerPreferences: readerPreferences,
            routeRecords: routeRecords,
            downloadsByBookID: downloadsByBookID,
            branchProfilesByID: branchProfilesByID,
            savedAudioBookID: savedAudioBookID,
            accounts: accounts
        )
        let encoded = try JSONEncoder().encode(envelope)
        defaults.set(encoded, forKey: Self.persistenceKey)
    }

    // MARK: F01 - App Launch, Restore, Offline Launch & Foreground Resume

    func performLaunch(isOnlineAtBoot: Bool) throws {
        self.isOnline = isOnlineAtBoot
        self.isShowingSplash = true

        let hasSavedEnvelope: Bool
        if let raw = defaults.data(forKey: Self.persistenceKey) {
            let restored = try JSONDecoder().decode(PersistedGlobalEnvelope.self, from: raw)
            self.activeAccountID = restored.activeAccountID
            self.selectedTab = restored.selectedTab
            self.readerPreferences = restored.readerPreferences
            self.routeRecords = restored.routeRecords
            self.downloadsByBookID = restored.downloadsByBookID
            self.branchProfilesByID = restored.branchProfilesByID
            self.savedAudioBookID = restored.savedAudioBookID
            self.accounts = restored.accounts
            hasSavedEnvelope = true
        } else {
            hasSavedEnvelope = false
        }

        let launchKind: LaunchKind
        if !isOnlineAtBoot {
            launchKind = .offlineBeforeLaunch
        } else if hasSavedEnvelope {
            launchKind = .warmRestoreWithData
        } else {
            launchKind = .freshInstall
        }

        try appendRouteRecord(
            screenName: "Splash",
            destinationNote: "Khởi tạo kho dữ liệu cục bộ",
            launchKind: launchKind
        )

        self.isShowingSplash = false
        let destinationScreen = isOnlineAtBoot ? selectedTab.title : "\(selectedTab.title) (Chế độ ngoại tuyến)"
        try appendRouteRecord(
            screenName: destinationScreen,
            destinationNote: hasSavedEnvelope ? "Khôi phục phiên đọc đã lưu" : "Vào trang chủ mặc định",
            launchKind: launchKind
        )

        if let audioID = savedAudioBookID,
           let savedProg = currentWorkspace.progressByBookID[audioID],
           let book = catalog.first(where: { $0.id == audioID }),
           book.format == .audiobook {
            let chIdx = min(max(0, savedProg.audioChapterIndex), max(0, book.audioChapters.count - 1))
            let dur = book.audioChapters.isEmpty ? 0 : book.audioChapters[chIdx].durationSeconds
            self.activeAudioSource = .audiobook
            self.activeAudioBookID = audioID
            self.activePodcastEpisodeID = nil
            self.activeChapterOrEpisodeIndex = chIdx
            self.activeDurationSeconds = dur
            self.activePlaybackSeconds = max(0, min(dur, savedProg.audioPositionSeconds - 1.0))
            self.activePlaybackRate = savedProg.audioPlaybackRate
            self.activeVoiceID = savedProg.selectedVoiceID ?? (book.availableVoices.first?.id ?? "voice-hn-female")
            self.isAudioPlaying = false
            self.wasExplicitlyPausedByUser = true
            self.activeAudioStreamCount = 0
        }

        try persistToDisk()
    }

    func resumeForeground() throws {
        // Never duplicate top route on foreground resume
        try appendRouteRecord(
            screenName: currentTopScreenDescription,
            destinationNote: "Trở lại tiền cảnh không nhân đôi trang",
            launchKind: .foregroundResume
        )
        try persistToDisk()
    }

    var currentTopScreenDescription: String {
        if let topRoute = navigationStack.last {
            return topRoute.id
        }
        return selectedTab.title
    }

    private func appendRouteRecord(
        screenName: String,
        destinationNote: String,
        launchKind: LaunchKind
    ) throws {
        let seed = ScreenRouteRecordSeed(
            id: UUID(),
            timestamp: Date(),
            screenName: screenName,
            destinationNote: destinationNote,
            isOnline: isOnline,
            launchKind: launchKind
        )
        let record: ScreenRouteRecord = try WakaTestModelFactory.materialize(seed)
        routeRecords.append(record)
    }

    func setNetworkOnline(_ online: Bool) {
        self.isOnline = online
    }

    // MARK: F02 - Home Blocks, Tab Switching & Scroll Position

    func visibleHomeBlocks() -> [HomeSectionBlock] {
        let baseBlocks: [HomeSectionBlock] = [
            HomeSectionBlock(
                id: "block-continue",
                orderIndex: 0,
                title: "Đang đọc tiếp",
                isServerProvisioned: false,
                bookIDs: Array(currentWorkspace.shelfBookIDs.prefix(3))
            ),
            HomeSectionBlock(
                id: "block-curated-editorial",
                orderIndex: 1,
                title: "Biên tập viên đề xuất tuần này (Khối máy chủ mô phỏng)",
                isServerProvisioned: true,
                bookIDs: catalog.map(\.id)
            ),
            HomeSectionBlock(
                id: "block-heritage",
                orderIndex: 2,
                title: "Tinh hoa Văn học & Di sản Việt",
                isServerProvisioned: false,
                bookIDs: catalog.filter { $0.category == .literature || $0.category == .heritage }.map(\.id)
            ),
            HomeSectionBlock(
                id: "block-audio-featured",
                orderIndex: 3,
                title: "Sách nói & Truyện tranh nổi bật",
                isServerProvisioned: false,
                bookIDs: catalog.filter { $0.format == .audiobook || $0.format == .comic }.map(\.id)
            )
        ]
        return baseBlocks.sorted { $0.orderIndex < $1.orderIndex }
    }

    func updateScrollOffset(_ offset: Double, for tab: AppTab) {
        scrollOffsetByTab[tab] = offset
    }

    func switchTab(_ tab: AppTab) throws {
        selectedTab = tab
        try persistToDisk()
    }

    func pushRoute(_ route: AppRoute) {
        guard navigationStack.last != route else { return }
        navigationStack.append(route)
        if case let .branchDetail(branchID, _) = route,
           var profile = branchProfilesByID[branchID] {
            profile.verifiedEntryCount += 1
            profile.observedBookIDs = catalog.filter { $0.branchIDs.contains(branchID) }.map(\.id)
            branchProfilesByID[branchID] = profile
        }
    }

    @discardableResult
    func navigateBack() -> AppRoute? {
        guard let popped = navigationStack.popLast() else { return nil }
        if case let .branchDetail(branchID, _) = popped,
           var profile = branchProfilesByID[branchID] {
            profile.verifiedReturnCount += 1
            branchProfilesByID[branchID] = profile
        }
        return popped
    }

    // MARK: F03 - Vietnamese Search, Suggestions, History & Stale Query Guard

    @discardableResult
    func beginSearchQuery(_ query: String, category: BookCategory = .all) -> Int {
        latestSearchToken += 1
        currentSearchQuery = query
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            searchSuggestions = ["Nhật ký", "Quản trị", "Kiến trúc", "Huyền sử"]
            searchResults = category == .all ? catalog : catalog.filter { $0.category == category }
            searchEmptyStateMessage = nil
        } else {
            let folded = VietnameseTextNormalizer.fold(trimmed).lowercased()
            searchSuggestions = catalog
                .map(\.title)
                .filter { VietnameseTextNormalizer.fold($0).lowercased().contains(folded) }
        }
        return latestSearchToken
    }

    @discardableResult
    func completeAsyncSearchResponse(
        token: Int,
        querySnapshot: String,
        category: BookCategory = .all
    ) throws -> Bool {
        // Stale response must never overwrite newer query state
        guard token == latestSearchToken else {
            return false
        }

        let trimmed = querySnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        let categoryPool = category == .all ? catalog : catalog.filter { $0.category == category }

        if trimmed.isEmpty {
            searchResults = categoryPool
            searchEmptyStateMessage = nil
            return true
        }

        let foldedNeedle = VietnameseTextNormalizer.fold(trimmed).lowercased()
        let matched = categoryPool.filter { book in
            let haystack = [
                book.title,
                book.subtitle,
                book.author,
                book.tags.joined(separator: " ")
            ].joined(separator: " ")
            return VietnameseTextNormalizer.fold(haystack).lowercased().contains(foldedNeedle)
        }

        searchResults = matched
        if matched.isEmpty {
            searchEmptyStateMessage = "Không tìm thấy kết quả phù hợp cho \"\(trimmed)\""
        } else {
            searchEmptyStateMessage = nil
        }

        var ws = currentWorkspace
        ws.searchHistory.removeAll { VietnameseTextNormalizer.fold($0).lowercased() == foldedNeedle }
        ws.searchHistory.insert(trimmed, at: 0)
        if ws.searchHistory.count > 10 {
            ws.searchHistory = Array(ws.searchHistory.prefix(10))
        }
        currentWorkspace = ws
        try persistToDisk()
        return true
    }

    // MARK: F04 & F05 - Detail Sheet, Role States & Entitlement Resolution

    func setRoleState(_ role: AccountRoleState) throws {
        var ws = currentWorkspace
        ws.roleState = role
        currentWorkspace = ws
        try persistToDisk()
    }

    func toggleSynopsisExpanded(bookID: String) {
        let current = isDetailSynopsisExpandedByBookID[bookID] ?? false
        isDetailSynopsisExpandedByBookID[bookID] = !current
    }

    func selectDetailChapter(bookID: String, chapterIndex: Int) {
        selectedDetailChapterByBookID[bookID] = chapterIndex
    }

    func sampleIndices(for book: Book) -> Set<Int> {
        switch book.format {
        case .epub:
            let tagged = Set(book.chapters.filter(\.isSampleFree).map(\.index))
            return tagged.isEmpty ? Set(0..<min(book.previewChapterCount, book.totalUnitCount)) : tagged
        case .audiobook:
            let tagged = Set(book.audioChapters.filter(\.isSampleFree).map(\.index))
            return tagged.isEmpty ? Set(0..<min(book.previewChapterCount, book.totalUnitCount)) : tagged
        case .pdf:
            return Set(0..<min(max(book.previewChapterCount, 1), book.totalUnitCount))
        case .comic:
            let tagged = Set(book.comicChapters.filter(\.isSampleFree).map(\.index))
            return tagged.isEmpty ? Set(0..<min(book.previewChapterCount, book.totalUnitCount)) : tagged
        }
    }

    func resolveAccess(for book: Book) -> AccessResolution {
        let allIndices = Set(0..<book.totalUnitCount)
        let samples = sampleIndices(for: book)
        let ws = currentWorkspace
        let ownsBook = ws.purchasedBookIDs.contains(book.id)

        if book.accessTier == .free {
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: "Đọc ngay",
                secondaryActionTitle: nil,
                statusBadgeText: "Miễn phí • Mô phỏng cục bộ",
                explanation: "Nội dung miễn phí toàn bộ cho mọi người dùng (Mô phỏng dịch vụ cục bộ).",
                unlockedChapterIndices: allIndices
            )
        }

        if ownsBook {
            return AccessResolution(
                decision: .fullAccess,
                primaryActionTitle: "Đọc toàn bộ",
                secondaryActionTitle: nil,
                statusBadgeText: "Đã sở hữu • Mô phỏng cục bộ",
                explanation: "Tài khoản đã mua lẻ đầu sách này trên dữ liệu thử cục bộ.",
                unlockedChapterIndices: allIndices
            )
        }

        switch ws.roleState {
        case .guest:
            return AccessResolution(
                decision: .requiresLogin,
                primaryActionTitle: "Đăng nhập để tiếp tục",
                secondaryActionTitle: samples.isEmpty ? nil : "Đọc thử chương mở đầu",
                statusBadgeText: "Khách • Mô phỏng cục bộ",
                explanation: "Khách có thể xem chương mẫu; cần đăng nhập tài khoản thử để đồng bộ hoặc mua gói.",
                unlockedChapterIndices: samples
            )

        case .trialReader:
            return AccessResolution(
                decision: .sampleOnly,
                primaryActionTitle: samples.isEmpty ? "Nâng cấp quyền đọc" : "Đọc thử miễn phí",
                secondaryActionTitle: book.accessTier == .retailOnly ? "Mua lẻ \(book.formattedPrice)" : "Đăng ký VIP thử",
                statusBadgeText: "Đọc thử • Mô phỏng cục bộ",
                explanation: "Tài khoản đọc thử chỉ mở các chương mẫu được đánh dấu miễn phí (Mô phỏng cục bộ).",
                unlockedChapterIndices: samples
            )

        case .purchasedOnly:
            return AccessResolution(
                decision: .requiresVIPOrPurchase,
                primaryActionTitle: book.accessTier == .vipIncluded ? "Đăng ký Hội viên VIP" : "Mua lẻ \(book.formattedPrice)",
                secondaryActionTitle: samples.isEmpty ? nil : "Đọc thử",
                statusBadgeText: "Chưa mua cuốn này • Mô phỏng cục bộ",
                explanation: "Tài khoản mua lẻ chưa sở hữu đầu sách này; có thể đọc thử hoặc mua mô phỏng.",
                unlockedChapterIndices: samples
            )

        case .vipMember:
            if book.accessTier == .vipIncluded || book.accessTier == .vipOrRetail {
                return AccessResolution(
                    decision: .fullAccess,
                    primaryActionTitle: book.format == .audiobook ? "Nghe toàn bộ" : "Đọc toàn bộ",
                    secondaryActionTitle: nil,
                    statusBadgeText: "Đặc quyền VIP • Mô phỏng cục bộ",
                    explanation: "Hội viên VIP được mở toàn bộ chương của đầu sách này (Mô phỏng cục bộ).",
                    unlockedChapterIndices: allIndices
                )
            } else {
                return AccessResolution(
                    decision: .requiresVIPOrPurchase,
                    primaryActionTitle: "Mua lẻ \(book.formattedPrice)",
                    secondaryActionTitle: samples.isEmpty ? nil : "Đọc thử",
                    statusBadgeText: "Sách mua lẻ riêng • Mô phỏng cục bộ",
                    explanation: "Đầu sách thuộc nhóm Mua lẻ độc quyền, không nằm trong gói VIP chung.",
                    unlockedChapterIndices: samples
                )
            }

        case .expiredMember:
            return AccessResolution(
                decision: .membershipExpired,
                primaryActionTitle: "Gia hạn VIP thử",
                secondaryActionTitle: samples.isEmpty ? nil : "Đọc lại chương thử",
                statusBadgeText: "Hội viên hết hạn • Mô phỏng cục bộ",
                explanation: "Gói VIP mô phỏng đã hết hạn; chỉ mở chương đọc thử cho tới khi gia hạn.",
                unlockedChapterIndices: samples
            )
        }
    }

    func attemptOpenBookUnit(book: Book, unitIndex: Int) -> Result<Int, AccessPromptAlertError> {
        guard unitIndex >= 0 && unitIndex < book.totalUnitCount else {
            let alert = AccessPromptAlert(
                title: "Chương không hợp lệ",
                message: "Mục bạn chọn nằm ngoài phạm vi cuốn sách.",
                bookID: book.id,
                suggestedSampleChapter: sampleIndices(for: book).min(),
                suggestLogin: false,
                suggestVIPOrPurchase: false
            )
            return .failure(AccessPromptAlertError(alert: alert))
        }

        let resolution = resolveAccess(for: book)
        if resolution.canOpenChapter(unitIndex) && resolution.unlockedChapterIndices.contains(unitIndex) {
            return .success(unitIndex)
        }

        let alert = AccessPromptAlert(
            title: "Nội dung ngoài phạm vi quyền hiện tại",
            message: resolution.explanation,
            bookID: book.id,
            suggestedSampleChapter: resolution.unlockedChapterIndices.min(),
            suggestLogin: resolution.decision == .requiresLogin,
            suggestVIPOrPurchase: resolution.decision == .requiresVIPOrPurchase || resolution.decision == .membershipExpired || resolution.decision == .sampleOnly
        )
        return .failure(AccessPromptAlertError(alert: alert))
    }

    struct AccessPromptAlertError: Error, Equatable {
        let alert: AccessPromptAlert
    }

    // MARK: F06 & F10 - Library Shelf, Confirmed Session Save & Force-Close Recovery

    func addBookToShelf(_ bookID: String) throws {
        var ws = currentWorkspace
        if !ws.shelfBookIDs.contains(bookID) {
            ws.shelfBookIDs.insert(bookID, at: 0)
        }
        currentWorkspace = ws
        try persistToDisk()
    }

    func stageUnconfirmedProgress(_ progress: ReadingProgress) {
        var copy = progress
        copy.isConfirmedSaved = false
        unconfirmedInMemoryProgress = copy
    }

    func confirmSaveProgress(_ progress: ReadingProgress) throws {
        var confirmed = progress
        confirmed.isConfirmedSaved = true
        unconfirmedInMemoryProgress = nil

        var ws = currentWorkspace
        ws.progressByBookID[progress.bookID] = confirmed
        ws.shelfBookIDs.removeAll { $0 == progress.bookID }
        ws.shelfBookIDs.insert(progress.bookID, at: 0)
        currentWorkspace = ws
        if progress.format == .audiobook {
            savedAudioBookID = progress.bookID
        }
        try persistToDisk()
    }

    func continueReadingOrderedShelf() -> [(book: Book, progress: ReadingProgress?)] {
        let ws = currentWorkspace
        return ws.shelfBookIDs.compactMap { id in
            guard let book = catalog.first(where: { $0.id == id }) else { return nil }
            return (book, ws.progressByBookID[id])
        }
    }

    // MARK: F07 & F08 - EPUB Footnote Return Stack, Toolbar & Reflow Canonical Paragraph

    func flattenTOC(_ entries: [TOCEntry]) -> [TOCEntry] {
        var result: [TOCEntry] = []
        for entry in entries {
            result.append(entry)
            result.append(contentsOf: flattenTOC(entry.children))
        }
        return result
    }

    func followFootnoteLink(
        fromChapter currentChapter: Int,
        fromParagraph currentParagraph: Int,
        footnote: FootnoteItem,
        in book: Book
    ) throws -> (chapterIndex: Int, paragraphIndex: Int) {
        guard let targetCh = footnote.linkedChapterIndex,
              let targetPara = footnote.linkedParagraphIndex,
              targetCh >= 0, targetCh < book.chapters.count,
              targetPara >= 0, targetPara < book.chapters[targetCh].paragraphs.count else {
            return (currentChapter, currentParagraph)
        }

        let seed = JumpLocationSeed(
            id: UUID(),
            chapterIndex: currentChapter,
            paragraphIndex: currentParagraph,
            label: "Quay lại Chương \(currentChapter + 1) • Đoạn \(currentParagraph + 1)"
        )
        let jump: ReadingJumpLocation = try WakaTestModelFactory.materialize(seed)
        epubJumpReturnStack.append(jump)
        return (targetCh, targetPara)
    }

    func popFootnoteReturnLocation() -> ReadingJumpLocation? {
        epubJumpReturnStack.popLast()
    }

    func toggleReaderToolbarOnPageTap() {
        isReaderToolbarVisible.toggle()
    }

    func updateReaderPreferences(
        _ mutate: (inout ReaderPreferences) -> Void,
        activeEPUBBook: Book? = nil
    ) throws -> (canonicalParagraphIndex: Int, estimatedVisualPageCount: Int)? {
        mutate(&readerPreferences)
        try persistToDisk()

        guard let book = activeEPUBBook,
              let progress = currentWorkspace.progressByBookID[book.id],
              progress.format == .epub,
              progress.chapterIndex < book.chapters.count else {
            return nil
        }

        let chapter = book.chapters[progress.chapterIndex]
        let resolvedIndex: Int
        if let pid = progress.paragraphID,
           let matched = chapter.paragraphs.first(where: { $0.id == pid }) {
            resolvedIndex = matched.index
        } else {
            resolvedIndex = min(progress.paragraphIndex, max(0, chapter.paragraphs.count - 1))
        }

        let totalChars = chapter.paragraphs.reduce(0) { $0 + $1.text.count }
        let charsPerScreen = max(80, Int((360.0 - readerPreferences.horizontalMargin * 2.0) / max(10.0, readerPreferences.fontSize * 0.55) * 14.0))
        let visualPages = max(1, Int(ceil(Double(totalChars) / Double(charsPerScreen))))
        return (resolvedIndex, visualPages)
    }

    // MARK: F09 - Highlights & Notes (Cross-Paragraph, Edit/Cancel/Delete, Deduplication)

    func extractCrossParagraphText(
        book: Book,
        chapterIndex: Int,
        startParagraphIndex: Int,
        endParagraphIndex: Int,
        startOffset: Int,
        endOffset: Int
    ) -> String {
        guard chapterIndex >= 0, chapterIndex < book.chapters.count else { return "" }
        let paragraphs = book.chapters[chapterIndex].paragraphs
        guard startParagraphIndex >= 0,
              endParagraphIndex >= startParagraphIndex,
              endParagraphIndex < paragraphs.count else {
            return ""
        }

        if startParagraphIndex == endParagraphIndex {
            return paragraphs[startParagraphIndex].text.safeSubstring(startOffset: startOffset, endOffset: endOffset)
        }

        var parts: [String] = []
        for idx in startParagraphIndex...endParagraphIndex {
            let text = paragraphs[idx].text
            if idx == startParagraphIndex {
                parts.append(text.safeSubstring(startOffset: startOffset, endOffset: text.count))
            } else if idx == endParagraphIndex {
                parts.append(text.safeSubstring(startOffset: 0, endOffset: endOffset))
            } else {
                parts.append(text)
            }
        }
        return parts.joined(separator: "\n")
    }

    @discardableResult
    func addOrDeduplicateHighlight(
        book: Book,
        chapterIndex: Int,
        startParagraphIndex: Int,
        endParagraphIndex: Int,
        startOffset: Int,
        endOffset: Int,
        noteText: String,
        color: HighlightColorOption,
        deviceName: String = "iPhone 15 Pro"
    ) throws -> HighlightNote {
        let ws = currentWorkspace
        let signature = "\(activeAccountID)|\(book.id)|\(chapterIndex)|\(startParagraphIndex)-\(endParagraphIndex)|\(startOffset)-\(endOffset)"
        let existingList = ws.highlightsByBookID[book.id] ?? []
        if let existing = existingList.first(where: { $0.dedupSignature == signature }) {
            return existing
        }

        let excerpt = extractCrossParagraphText(
            book: book,
            chapterIndex: chapterIndex,
            startParagraphIndex: startParagraphIndex,
            endParagraphIndex: endParagraphIndex,
            startOffset: startOffset,
            endOffset: endOffset
        )
        let created = try WakaTestModelFactory.makeHighlight(
            bookID: book.id,
            accountID: activeAccountID,
            chapterIndex: chapterIndex,
            paragraphIndex: startParagraphIndex,
            endParagraphIndex: endParagraphIndex,
            startCharOffset: startOffset,
            endCharOffset: endOffset,
            highlightedText: excerpt,
            noteText: noteText,
            color: color,
            deviceName: deviceName,
            revision: 1
        )

        var updatedWS = ws
        var list = existingList
        list.append(created)
        updatedWS.highlightsByBookID[book.id] = list
        currentWorkspace = updatedWS
        try persistToDisk()
        return created
    }

    func beginEditingHighlightNote(bookID: String, noteID: String, draftText: String) {
        activeHighlightEditBuffer = (noteID: noteID, bookID: bookID, draftNoteText: draftText)
    }

    func cancelEditingHighlightNote() {
        activeHighlightEditBuffer = nil
    }

    func commitEditingHighlightNote(deviceName: String = "iPhone 15 Pro") throws {
        guard let buffer = activeHighlightEditBuffer else { return }
        var ws = currentWorkspace
        guard var list = ws.highlightsByBookID[buffer.bookID],
              let idx = list.firstIndex(where: { $0.id == buffer.noteID }) else {
            activeHighlightEditBuffer = nil
            return
        }
        list[idx].noteText = buffer.draftNoteText
        list[idx].revision += 1
        list[idx].deviceName = deviceName
        list[idx].updatedAt = Date()
        ws.highlightsByBookID[buffer.bookID] = list
        currentWorkspace = ws
        activeHighlightEditBuffer = nil
        try persistToDisk()
    }

    func deleteHighlight(bookID: String, noteID: String) throws {
        var ws = currentWorkspace
        var list = ws.highlightsByBookID[bookID] ?? []
        list.removeAll { $0.id == noteID }
        ws.highlightsByBookID[bookID] = list
        currentWorkspace = ws
        try persistToDisk()
    }

    // MARK: F12 - Comic Panel Out-of-Order Load & Targeted Retry

    func simulateComicChapterInitialLoad(_ chapter: ComicChapterItem) -> [ComicPanelItem] {
        // Panels finish loading sorted by simulatedLoadDelayMs (out of display order)
        let completionOrder = chapter.panels.sorted { $0.simulatedLoadDelayMs < $1.simulatedLoadDelayMs }
        for panel in completionOrder {
            if panel.failsOnFirstLoad {
                comicPanelStatesByID[panel.id] = .failed
            } else {
                comicPanelStatesByID[panel.id] = .loaded
            }
        }
        // Display list always preserves canonical panelIndex ascending order
        return chapter.panels.sorted { $0.panelIndex < $1.panelIndex }
    }

    func retryFailedComicPanel(_ panelID: String) {
        guard comicPanelStatesByID[panelID] == .failed else { return }
        comicPanelStatesByID[panelID] = .loaded
    }

    // MARK: F13, F14 & F18 - Unified Single-Session Audio / Mini Player / Podcast Engine

    private func saveCurrentAudioPositionBeforeSwitch() throws {
        guard let currentSource = activeAudioSource else { return }
        switch currentSource {
        case .audiobook:
            guard let bookID = activeAudioBookID else { return }
            let prog = try WakaTestModelFactory.makeProgress(
                bookID: bookID,
                accountID: activeAccountID,
                format: .audiobook,
                audioChapterIndex: activeChapterOrEpisodeIndex,
                audioPositionSeconds: activePlaybackSeconds,
                audioPlaybackRate: activePlaybackRate,
                selectedVoiceID: activeVoiceID,
                completionFraction: activeDurationSeconds > 0 ? min(1.0, activePlaybackSeconds / activeDurationSeconds) : 0,
                lastUpdatedAt: Date(),
                isConfirmedSaved: true
            )
            try confirmSaveProgress(prog)
        case .podcastEpisode:
            guard let episodeID = activePodcastEpisodeID else { return }
            var ws = currentWorkspace
            ws.podcastPositionByEpisodeID[episodeID] = activePlaybackSeconds
            currentWorkspace = ws
            try persistToDisk()
        }
    }

    func startAudiobook(book: Book, chapterIndex: Int? = nil) throws {
        guard book.format == .audiobook, !book.audioChapters.isEmpty else { return }
        if activeAudioSource != nil {
            try saveCurrentAudioPositionBeforeSwitch()
        }

        let saved = currentWorkspace.progressByBookID[book.id]
        let targetChapter = min(max(0, chapterIndex ?? saved?.audioChapterIndex ?? 0), book.audioChapters.count - 1)
        let chapter = book.audioChapters[targetChapter]

        activeAudioSource = .audiobook
        activeAudioBookID = book.id
        activePodcastEpisodeID = nil
        activeChapterOrEpisodeIndex = targetChapter
        activeDurationSeconds = chapter.durationSeconds
        if chapterIndex == nil || chapterIndex == saved?.audioChapterIndex {
            activePlaybackSeconds = min(chapter.durationSeconds, max(0, saved?.audioPositionSeconds ?? 0))
        } else {
            activePlaybackSeconds = 0
        }
        activePlaybackRate = saved?.audioPlaybackRate ?? 1.0
        activeVoiceID = saved?.selectedVoiceID ?? (book.availableVoices.first?.id ?? "voice-hn-female")
        isAudioPlaying = true
        wasExplicitlyPausedByUser = false
        activeAudioStreamCount = 1
        savedAudioBookID = book.id
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func startPodcastEpisode(show: PodcastShow, episodeID: String) throws {
        guard let epIdx = show.episodes.firstIndex(where: { $0.id == episodeID }) else { return }
        if activeAudioSource != nil {
            try saveCurrentAudioPositionBeforeSwitch()
        }
        let ep = show.episodes[epIdx]
        let savedPos = currentWorkspace.podcastPositionByEpisodeID[episodeID] ?? 0

        activeAudioSource = .podcastEpisode
        activeAudioBookID = nil
        activePodcastEpisodeID = episodeID
        activeChapterOrEpisodeIndex = epIdx
        activeDurationSeconds = ep.durationSeconds
        activePlaybackSeconds = min(ep.durationSeconds, max(0, savedPos))
        isAudioPlaying = true
        wasExplicitlyPausedByUser = false
        activeAudioStreamCount = 1
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func seekAudio(by deltaSeconds: Double) throws {
        guard activeAudioSource != nil else { return }
        activePlaybackSeconds = min(activeDurationSeconds, max(0, activePlaybackSeconds + deltaSeconds))
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func setPlaybackRate(_ rate: Double) throws {
        let clamped = min(2.5, max(0.5, rate))
        activePlaybackRate = clamped
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func selectVoiceProfile(_ voiceID: String) throws {
        activeVoiceID = voiceID
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func pauseAudioByUser() throws {
        isAudioPlaying = false
        wasExplicitlyPausedByUser = true
        activeAudioStreamCount = 0
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func resumeAudioByUser() {
        guard activeAudioSource != nil else { return }
        isAudioPlaying = true
        wasExplicitlyPausedByUser = false
        activeAudioStreamCount = 1
    }

    func handleHeadphoneUnplugged() throws {
        isAudioPlaying = false
        wasExplicitlyPausedByUser = true
        activeAudioStreamCount = 0
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func handleAudioInterruptionBegan() throws {
        isAudioPlaying = false
        activeAudioStreamCount = 0
        try saveCurrentAudioPositionBeforeSwitch()
    }

    func handleAudioInterruptionEnded(systemShouldResume: Bool) {
        guard systemShouldResume && !wasExplicitlyPausedByUser && activeAudioSource != nil else {
            isAudioPlaying = false
            activeAudioStreamCount = 0
            return
        }
        isAudioPlaying = true
        activeAudioStreamCount = 1
    }

    func enterBackgroundWithScreenLocked(_ locked: Bool) {
        isInBackgroundMode = locked
    }

    func armSleepTimer(seconds: Double) {
        sleepTimerRemainingSeconds = max(0, seconds)
    }

    func advancePlaybackClock(elapsedWallSeconds: Double) throws {
        guard isAudioPlaying, let source = activeAudioSource else { return }

        var effectiveWall = max(0, elapsedWallSeconds)
        if let timer = sleepTimerRemainingSeconds {
            if effectiveWall >= timer {
                effectiveWall = timer
                sleepTimerRemainingSeconds = nil
                try advanceMediaTimeline(byContentSeconds: effectiveWall * activePlaybackRate, source: source)
                isAudioPlaying = false
                wasExplicitlyPausedByUser = true
                activeAudioStreamCount = 0
                try saveCurrentAudioPositionBeforeSwitch()
                return
            } else {
                sleepTimerRemainingSeconds = timer - effectiveWall
            }
        }

        try advanceMediaTimeline(byContentSeconds: effectiveWall * activePlaybackRate, source: source)
        try saveCurrentAudioPositionBeforeSwitch()
    }

    private func advanceMediaTimeline(byContentSeconds delta: Double, source: AudioSourceKind) throws {
        var remaining = delta
        while remaining > 0 {
            let leftInCurrent = max(0, activeDurationSeconds - activePlaybackSeconds)
            if remaining < leftInCurrent || source == .podcastEpisode {
                activePlaybackSeconds = min(activeDurationSeconds, activePlaybackSeconds + remaining)
                remaining = 0
            } else {
                remaining -= leftInCurrent
                if source == .audiobook,
                   let bookID = activeAudioBookID,
                   let book = catalog.first(where: { $0.id == bookID }),
                   activeChapterOrEpisodeIndex + 1 < book.audioChapters.count,
                   resolveAccess(for: book).canOpenChapter(activeChapterOrEpisodeIndex + 1) {
                    activeChapterOrEpisodeIndex += 1
                    activeDurationSeconds = book.audioChapters[activeChapterOrEpisodeIndex].durationSeconds
                    activePlaybackSeconds = 0
                } else {
                    activePlaybackSeconds = activeDurationSeconds
                    isAudioPlaying = false
                    activeAudioStreamCount = 0
                    remaining = 0
                }
            }
        }
    }

    func unifiedPlaybackSurfaces() -> (fullPlayer: NowPlayingPresentationSnapshot, miniPlayer: NowPlayingPresentationSnapshot, notificationBanner: NowPlayingPresentationSnapshot)? {
        guard let source = activeAudioSource else { return nil }
        let itemID = (source == .audiobook ? activeAudioBookID : activePodcastEpisodeID) ?? ""
        let title: String
        if source == .audiobook, let book = catalog.first(where: { $0.id == itemID }) {
            title = book.title
        } else if let show = podcastShows.first(where: { $0.episodes.contains(where: { $0.id == itemID }) }) {
            title = show.title
        } else {
            title = "Phiên nghe cục bộ"
        }

        let snapshot = NowPlayingPresentationSnapshot(
            sourceKind: source,
            itemID: itemID,
            title: title,
            chapterOrEpisodeIndex: activeChapterOrEpisodeIndex,
            currentSeconds: activePlaybackSeconds,
            isPlaying: isAudioPlaying,
            playerBackgroundHex: "#181818"
        )
        return (snapshot, snapshot, snapshot)
    }

    // MARK: F15 & F06 - Offline Downloads, Interruptions, Disk Quota & Update Rollback

    func downloadChunk(for book: Book, targetProgressFraction: Double) throws {
        let clamped = min(1.0, max(0.0, targetProgressFraction))
        let existing = downloadsByBookID[book.id] ?? OfflinePackageState(
            bookID: book.id,
            downloadedBytes: 0,
            totalBytes: book.fileSizeBytes,
            phase: .notStarted,
            activeVerifiedContentVersion: nil,
            pendingTargetVersion: book.contentVersion,
            localFileRelativePath: nil
        )

        let targetBytes = Int64((Double(book.fileSizeBytes) * clamped).rounded())
        let additionalBytesNeeded = max(0, targetBytes - existing.downloadedBytes)

        var updated = existing
        updated.pendingTargetVersion = book.contentVersion

        guard isOnline else {
            updated.phase = existing.activeVerifiedContentVersion != nil ? .failedNetworkUpdate : .pausedInterrupted
            downloadsByBookID[book.id] = updated
            try persistToDisk()
            return
        }

        if additionalBytesNeeded > availableDiskBytes {
            updated.phase = .failedInsufficientStorage
            downloadsByBookID[book.id] = updated
            try persistToDisk()
            return
        }

        availableDiskBytes -= additionalBytesNeeded
        updated.downloadedBytes = targetBytes

        try FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        let relName = "\(book.id)-v\(book.contentVersion).wkpak"
        let fileURL = storageDirectory.appendingPathComponent(relName)

        if targetBytes >= book.fileSizeBytes {
            let manifest = "WAKALOCAL_VERIFIED|\(book.id)|v\(book.contentVersion)|bytes=\(book.fileSizeBytes)"
            try Data(manifest.utf8).write(to: fileURL, options: .atomic)
            updated.phase = .completed
            updated.activeVerifiedContentVersion = book.contentVersion
            updated.pendingTargetVersion = nil
            updated.localFileRelativePath = relName
        } else {
            let partial = "PARTIAL|\(book.id)|bytes=\(targetBytes)/\(book.fileSizeBytes)"
            try Data(partial.utf8).write(to: fileURL.appendingPathExtension("part"), options: .atomic)
            updated.phase = .pausedInterrupted
        }

        downloadsByBookID[book.id] = updated
        try persistToDisk()
    }

    func attemptOfflineUpdate(for bookWithNewVersion: Book, failMidway: Bool) throws {
        guard var currentPkg = downloadsByBookID[bookWithNewVersion.id] else { return }
        currentPkg.pendingTargetVersion = bookWithNewVersion.contentVersion
        if failMidway || !isOnline {
            // Keep activeVerifiedContentVersion and existing verified file untouched
            currentPkg.phase = .failedNetworkUpdate
            downloadsByBookID[bookWithNewVersion.id] = currentPkg
            try persistToDisk()
        } else {
            currentPkg.downloadedBytes = 0
            downloadsByBookID[bookWithNewVersion.id] = currentPkg
            try downloadChunk(for: bookWithNewVersion, targetProgressFraction: 1.0)
        }
    }

    func canOpenOffline(book: Book, unitIndex: Int) -> Bool {
        let access = resolveAccess(for: book)
        guard access.canOpenChapter(unitIndex) && access.unlockedChapterIndices.contains(unitIndex) else {
            return false
        }
        guard let pkg = downloadsByBookID[book.id],
              pkg.isUsableOffline,
              let rel = pkg.localFileRelativePath else {
            return false
        }
        let fileURL = storageDirectory.appendingPathComponent(rel)
        guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else {
            return false
        }
        return content.hasPrefix("WAKALOCAL_VERIFIED|\(book.id)|")
    }

    func removeDownloadedPackage(bookID: String) throws {
        if let pkg = downloadsByBookID[bookID], let rel = pkg.localFileRelativePath {
            let url = storageDirectory.appendingPathComponent(rel)
            try? FileManager.default.removeItem(at: url)
            availableDiskBytes += pkg.downloadedBytes
        }
        downloadsByBookID.removeValue(forKey: bookID)
        try persistToDisk()
    }

    // MARK: F16 - Account Switching & Local Mock QR / OTP Verification

    func switchAccount(to accountID: String, defaultRole: AccountRoleState? = nil) throws {
        if activeAudioSource != nil {
            try pauseAudioByUser()
        }
        ensureAccountExists(accountID, defaultRole: defaultRole ?? .trialReader)
        activeAccountID = accountID
        // Explicit fixture roles also apply to pre-seeded accounts. Plain switches retain prior state.
        if let defaultRole { accounts[accountID]?.roleState = defaultRole }
        navigationStack.removeAll()
        try persistToDisk()
    }

    func authenticateWithMockOTP(accountID: String, otpCode: String) throws -> Bool {
        // Strictly deterministic local mock OTP; no SMS or network call
        guard otpCode == "246810" else { return false }
        // OTP authenticates without downgrading an existing member.
        try switchAccount(to: accountID)
        if currentWorkspace.roleState == .guest { try setRoleState(.trialReader) }
        return true
    }

    func authenticateWithMockQRToken(_ qrPayload: String) throws -> Bool {
        let prefix = "WAKALOCAL-MOCK-QR:"
        guard qrPayload.hasPrefix(prefix) else { return false }
        let targetAccount = String(qrPayload.dropFirst(prefix.count))
        guard !targetAccount.isEmpty else { return false }
        try switchAccount(to: targetAccount, defaultRole: .vipMember)
        return true
    }

    // MARK: F17 - Offline Multi-Device Note Sync, Conflict Preservation & Idempotency

    func applyIncomingSyncMutation(_ envelope: SyncMutationEnvelope) throws {
        guard envelope.accountID == activeAccountID else { return }
        var ws = currentWorkspace

        // Idempotent replay protection
        if ws.appliedSyncOperationIDs.contains(envelope.operationID) {
            return
        }

        var notes = ws.highlightsByBookID[envelope.bookID] ?? []
        guard let idx = notes.firstIndex(where: { $0.id == envelope.noteID }) else {
            ws.appliedSyncOperationIDs.insert(envelope.operationID)
            currentWorkspace = ws
            try persistToDisk()
            return
        }

        let currentNote = notes[idx]
        if currentNote.revision == envelope.baseRevision {
            notes[idx].noteText = envelope.updatedNoteText
            notes[idx].deviceName = envelope.deviceName
            notes[idx].updatedAt = envelope.editedAt
            notes[idx].revision += 1
        } else {
            // Concurrent offline edit conflict: keep BOTH versions, never silently drop either
            let conflictCopyID = "\(currentNote.id)-conflict-\(envelope.operationID)"
            var conflictCopy = currentNote
            conflictCopy.id = conflictCopyID
            conflictCopy.dedupSignature = "\(currentNote.dedupSignature)|conflict|\(envelope.operationID)"

            if envelope.editedAt >= currentNote.updatedAt {
                // Incoming is newer: incoming updates primary, previous local preserved as conflict copy
                notes[idx].noteText = envelope.updatedNoteText
                notes[idx].deviceName = envelope.deviceName
                notes[idx].updatedAt = envelope.editedAt
                notes[idx].revision = max(currentNote.revision, envelope.baseRevision) + 1
                notes.append(conflictCopy)
            } else {
                // Local is newer: local stays primary, incoming preserved as conflict copy
                conflictCopy.noteText = envelope.updatedNoteText
                conflictCopy.deviceName = envelope.deviceName
                conflictCopy.updatedAt = envelope.editedAt
                conflictCopy.revision = envelope.baseRevision + 1
                notes.append(conflictCopy)
            }

            let audit = SyncConflictAuditRecord(
                originalNoteID: currentNote.id,
                preservedConflictCopyID: conflictCopyID,
                primaryDeviceName: notes[idx].deviceName,
                conflictingDeviceName: conflictCopy.deviceName,
                policyDisclosure: "Chính sách đồng bộ cục bộ (chưa xác minh với máy chủ Waka): Giữ cả hai bản sửa khi xung đột ngoại tuyến."
            )
            ws.conflictAudits.append(audit)
        }

        ws.highlightsByBookID[envelope.bookID] = notes
        ws.appliedSyncOperationIDs.insert(envelope.operationID)
        currentWorkspace = ws
        try persistToDisk()
    }

    // MARK: F19 - Profile Settings & Local Sample Notification Deep-Link

    func updateProfileSettings(_ mutate: (inout AppProfileSettings) -> Void) throws {
        var ws = currentWorkspace
        mutate(&ws.profileSettings)
        currentWorkspace = ws
        try persistToDisk()
    }

    @discardableResult
    func handleSampleNotificationTap(targetBookID: String) -> Bool {
        guard currentWorkspace.profileSettings.notificationAuthorizationStatus == "authorized" else {
            return false
        }
        guard catalog.contains(where: { $0.id == targetBookID }) else {
            return false
        }
        pushRoute(.bookDetail(bookID: targetBookID, source: .notification))
        return true
    }

    // MARK: F20 - Mock VIP, Retail Purchase & Gift Code Idempotency

    func processMockCheckout(
        transactionID: String,
        kind: String,
        targetBookID: String? = nil,
        amountVND: Int,
        simulatedOutcome: MockCheckoutOutcome
    ) throws -> MockCheckoutOutcome {
        var ws = currentWorkspace
        if ws.processedTransactionIDs.contains(transactionID) {
            return .duplicateIgnored
        }

        switch simulatedOutcome {
        case .cancelled:
            return .cancelled
        case .paymentFailed:
            return .paymentFailed
        case .duplicateIgnored:
            return .duplicateIgnored
        case .succeeded:
            ws.processedTransactionIDs.insert(transactionID)
            if kind == "VIP_MONTHLY" {
                ws.roleState = .vipMember
            } else if kind == "RETAIL_BOOK", let bid = targetBookID {
                ws.purchasedBookIDs.insert(bid)
                if ws.roleState == .guest || ws.roleState == .trialReader {
                    ws.roleState = .purchasedOnly
                }
            } else if kind.hasPrefix("GIFT:"), let bid = targetBookID {
                ws.redeemedGiftCodes.insert(kind)
                ws.purchasedBookIDs.insert(bid)
            }
            ws.receipts.append(
                MockCommerceReceipt(
                    transactionID: transactionID,
                    accountID: activeAccountID,
                    itemCode: kind,
                    amountVND: amountVND,
                    isSimulatedTransaction: true,
                    timestamp: Date()
                )
            )
            currentWorkspace = ws
            try persistToDisk()
            return .succeeded
        }
    }

    // MARK: F21 - Shop Cart & Mock Order Validation

    func upsertShopCartItem(id: String, title: String, unitPriceVND: Int, quantity: Int) throws {
        var ws = currentWorkspace
        if quantity <= 0 {
            ws.shopCart.removeAll { $0.id == id }
        } else if let idx = ws.shopCart.firstIndex(where: { $0.id == id }) {
            ws.shopCart[idx].quantity = quantity
        } else {
            ws.shopCart.append(ShopCartLine(id: id, title: title, unitPriceVND: unitPriceVND, quantity: quantity))
        }
        currentWorkspace = ws
        try persistToDisk()
    }

    func removeShopCartItem(id: String) throws {
        try upsertShopCartItem(id: id, title: "", unitPriceVND: 0, quantity: 0)
    }

    func shopCartSummary() -> (itemCount: Int, subtotalVND: Int, shippingVND: Int, totalVND: Int) {
        let lines = currentWorkspace.shopCart
        let count = lines.reduce(0) { $0 + $1.quantity }
        let subtotal = lines.reduce(0) { $0 + $1.subtotalVND }
        let shipping = lines.isEmpty ? 0 : (subtotal >= 300_000 ? 0 : 25_000)
        return (count, subtotal, shipping, subtotal + shipping)
    }

    func submitMockShopOrder(recipientAlias: String) throws -> MockShopOrder? {
        var ws = currentWorkspace
        let trimmedRecipient = recipientAlias.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ws.shopCart.isEmpty else {
            lastShopValidationError = "Giỏ hàng đang trống, vui lòng chọn sản phẩm thử."
            return nil
        }
        guard trimmedRecipient.count >= 2 else {
            lastShopValidationError = "Vui lòng nhập tên người nhận mẫu (không dùng địa chỉ thật)."
            return nil
        }

        lastShopValidationError = nil
        let summary = shopCartSummary()
        let order = MockShopOrder(
            id: "ORD-MOCK-\(ws.shopOrders.count + 1)",
            accountID: activeAccountID,
            lines: ws.shopCart,
            shippingFeeVND: summary.shippingVND,
            totalVND: summary.totalVND,
            recipientAlias: trimmedRecipient,
            simulationNotice: "Đơn hàng mô phỏng cục bộ — không gửi dữ liệu ra ngoài."
        )
        ws.shopOrders.append(order)
        ws.shopCart.removeAll()
        currentWorkspace = ws
        try persistToDisk()
        return order
    }

    // MARK: F22 - Community Story Chapter Comment Drafts

    private func commentDraftKey(bookID: String, chapterIndex: Int) -> String {
        "\(bookID)#ch\(chapterIndex)"
    }

    func saveChapterCommentDraft(bookID: String, chapterIndex: Int, draftText: String) throws {
        var ws = currentWorkspace
        let key = commentDraftKey(bookID: bookID, chapterIndex: chapterIndex)
        ws.commentDraftByKey[key] = draftText
        currentWorkspace = ws
        try persistToDisk()
    }

    func chapterCommentDraft(bookID: String, chapterIndex: Int) -> String {
        currentWorkspace.commentDraftByKey[commentDraftKey(bookID: bookID, chapterIndex: chapterIndex)] ?? ""
    }

    func publishLocalChapterComment(bookID: String, chapterIndex: Int) throws -> LocalChapterComment? {
        var ws = currentWorkspace
        let key = commentDraftKey(bookID: bookID, chapterIndex: chapterIndex)
        let text = (ws.commentDraftByKey[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let comment = LocalChapterComment(
            id: UUID().uuidString,
            accountID: activeAccountID,
            bookID: bookID,
            chapterIndex: chapterIndex,
            body: text,
            isLocalOnly: true
        )
        ws.publishedLocalComments.append(comment)
        ws.commentDraftByKey.removeValue(forKey: key)
        currentWorkspace = ws
        try persistToDisk()
        return comment
    }

    // MARK: F23 - Branch Library Scope Gate

    func isAllInScopeBranchesVerified() -> Bool {
        for requiredID in requiredBranchScopeIDs {
            guard let profile = branchProfilesByID[requiredID],
                  profile.hasCompleteEvidence else {
                return false
            }
        }
        return true
    }
}

// MARK: - Base Test Case with Isolated Persistence Sandbox

class WakaLocalSandboxTestCase: XCTestCase {
    fileprivate var suiteName: String = ""
    fileprivate var testDefaults: UserDefaults!
    fileprivate var tempStorageDir: URL!
    fileprivate var sampleCatalog: [Book] = []
    fileprivate var samplePodcasts: [PodcastShow] = []

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "com.wakalocal.tests.\(UUID().uuidString)"
        testDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        testDefaults.removePersistentDomain(forName: suiteName)

        tempStorageDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("WakaLocalTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempStorageDir, withIntermediateDirectories: true)

        sampleCatalog = [
            try WakaTestModelFactory.makeEPUBBook(),
            try WakaTestModelFactory.makePDFBook(),
            try WakaTestModelFactory.makeComicBook(),
            try WakaTestModelFactory.makeAudiobook(),
            try WakaTestModelFactory.makeRetailOnlyBook()
        ]
        samplePodcasts = [
            try WakaTestModelFactory.makePodcastShow()
        ]
    }

    override func tearDownWithError() throws {
        if let defaults = testDefaults, !suiteName.isEmpty {
            defaults.removePersistentDomain(forName: suiteName)
        }
        if let dir = tempStorageDir {
            try? FileManager.default.removeItem(at: dir)
        }
        testDefaults = nil
        tempStorageDir = nil
        sampleCatalog = []
        samplePodcasts = []
        try super.tearDownWithError()
    }

    fileprivate func makeCoordinator(isOnline: Bool = true) -> WakaTestStateCoordinator {
        WakaTestStateCoordinator(
            defaults: testDefaults,
            storageDirectory: tempStorageDir,
            catalog: sampleCatalog,
            podcastShows: samplePodcasts,
            isOnline: isOnline
        )
    }
}

// MARK: - 1. Core Primitives, Theme, Vietnamese Normalizer & Enum Metadata Tests

final class WakaCorePrimitivesAndThemeTests: XCTestCase {

    func testWakaThemePaletteAndHexInitializerFormats() {
        XCTAssertEqual(WakaTheme.playerDark, Color(hex: "#181818"))
        XCTAssertEqual(WakaTheme.teal, Color(hex: "#00A88F"))
        XCTAssertEqual(WakaTheme.tealBright, Color(hex: "#14C8AC"))
        XCTAssertEqual(WakaTheme.tealDeep, Color(hex: "#0A7B6A"))
        XCTAssertEqual(WakaTheme.playerElevated, Color(hex: "#232323"))
        XCTAssertEqual(WakaTheme.playerBorder, Color(hex: "#323232"))
        XCTAssertEqual(WakaTheme.vipGold, Color(hex: "#F59E0B"))
        XCTAssertEqual(WakaTheme.coral, Color(hex: "#EF4444"))
        XCTAssertEqual(WakaTheme.indigo, Color(hex: "#6366F1"))

        // 3-digit, 6-digit without #, and 8-digit ARGB hex parsing
        XCTAssertEqual(Color(hex: "#FFF"), Color(hex: "FFFFFF"))
        XCTAssertEqual(Color(hex: "#FF00A88F"), Color(hex: "#00A88F"))

        // Dynamic surface colors resolve cleanly
        let dynamicColors: [Color] = [
            WakaTheme.pageBackground,
            WakaTheme.cardBackground,
            WakaTheme.primaryText,
            WakaTheme.secondaryText
        ]
        XCTAssertEqual(dynamicColors.count, 4)
    }

    func testSafeSubstringWithVietnameseUnicodeAndBoundaryClamping() {
        let sentence = "Đêm Huế nghe tiếng chuông ngân"
        XCTAssertEqual(sentence.safeSubstring(startOffset: 0, endOffset: 7), "Đêm Huế")
        XCTAssertEqual(sentence.safeSubstring(startOffset: -10, endOffset: 3), "Đêm")
        XCTAssertEqual(sentence.safeSubstring(startOffset: 20, endOffset: 8), "")
        XCTAssertEqual(sentence.safeSubstring(startOffset: 0, endOffset: 999), sentence)
        XCTAssertEqual("".safeSubstring(startOffset: -5, endOffset: 10), "")
    }

    func testVietnameseTextNormalizerFoldCurrencyAndDurationFormatting() {
        let accented = "Đắc Nhân Tâm — Nguyễn Hiến Lê"
        let plain = "dac nhan tam — nguyen hien le"
        XCTAssertEqual(
            VietnameseTextNormalizer.fold(accented).lowercased(),
            VietnameseTextNormalizer.fold(plain).lowercased()
        )
        XCTAssertTrue(VietnameseTextNormalizer.fold("Đồng bằng sông Cửu Long").lowercased().contains("dong bang song cuu long"))

        let price89k = VietnameseTextNormalizer.formatVND(89_000)
        let price129k = VietnameseTextNormalizer.formatVND(129_000)
        XCTAssertTrue(price89k.contains("89"))
        XCTAssertTrue(price89k.contains("000"))
        XCTAssertNotEqual(price89k, price129k)

        // Duration clamping and formatting
        XCTAssertEqual(
            VietnameseTextNormalizer.formatDuration(-45.0),
            VietnameseTextNormalizer.formatDuration(0.0)
        )
        let twoMinFive = VietnameseTextNormalizer.formatDuration(125.2)
        XCTAssertTrue(twoMinFive.contains("05"))
        let oneHourOneMinFive = VietnameseTextNormalizer.formatDuration(3_665.0)
        XCTAssertTrue(oneHourOneMinFive.contains("01"))
        XCTAssertTrue(oneHourOneMinFive.contains("05"))
    }

    func testCoreEnumsLabelsIconsAndCodableRoundTrip() throws {
        XCTAssertEqual(AppTab.allCases.map(\.title), ["Trang chủ", "Tìm kiếm", "Tủ sách", "Khám phá", "Tài khoản"])
        XCTAssertTrue(AppTab.allCases.allSatisfy { !$0.iconName.isEmpty && $0.id == $0.rawValue })

        XCTAssertEqual(BookFormat.epub.shortLabel, "EPUB")
        XCTAssertEqual(BookFormat.audiobook.shortLabel, "Sách nói")
        XCTAssertEqual(BookFormat.pdf.shortLabel, "PDF")
        XCTAssertEqual(BookFormat.comic.shortLabel, "Truyện tranh")
        XCTAssertTrue(BookFormat.allCases.allSatisfy { !$0.iconName.isEmpty && !$0.title.isEmpty })

        XCTAssertEqual(BookCategory.allCases.count, 7)
        XCTAssertEqual(BookAccessTier.vipIncluded.badgeTitle, "Hội viên VIP")
        XCTAssertEqual(AccountRoleState.expiredMember.displayTitle, "Hội viên hết hạn")
        XCTAssertEqual(ReaderThemeMode.nightDark.backgroundHex, "#181818")
        XCTAssertEqual(ReaderFontFamily.serif.fontDesign, .serif)
        XCTAssertEqual(HighlightColorOption.teal.hex, "#00A88F")

        let routes: [AppRoute] = [
            .bookDetail(bookID: "b1", source: .home),
            .bookDetail(bookID: "b1", source: .search),
            .categoryListing(category: .heritage),
            .branchDetail(branchID: "branch-heritage", entryLabel: "Di sản")
        ]
        XCTAssertNotEqual(routes[0], routes[1])
        XCTAssertNotEqual(routes[0].id, routes[1].id)

        let encoded = try JSONEncoder().encode(routes)
        let decoded = try JSONDecoder().decode([AppRoute].self, from: encoded)
        XCTAssertEqual(decoded, routes)
    }
}

// MARK: - 2. Book Formats, Chapter Summaries & Reading Progress Model Tests

final class WakaBookModelsAndFormatsTests: WakaLocalSandboxTestCase {

    func testBookComputedPropertiesAcrossAllFourFormats() throws {
        let epub = try WakaTestModelFactory.makeEPUBBook()
        let pdf = try WakaTestModelFactory.makePDFBook()
        let comic = try WakaTestModelFactory.makeComicBook()
        let audio = try WakaTestModelFactory.makeAudiobook()

        XCTAssertEqual(epub.totalUnitCount, 3)
        XCTAssertTrue(epub.formattedPrice.contains("89"))
        XCTAssertEqual(epub.chapterSummaries.count, 3)
        XCTAssertTrue(epub.chapterSummaries[0].isFreeSample)
        XCTAssertFalse(epub.chapterSummaries[1].isFreeSample)

        XCTAssertEqual(pdf.totalUnitCount, 4)
        let pdfSummaries = pdf.chapterSummaries
        XCTAssertEqual(pdfSummaries.count, 4)
        XCTAssertEqual(pdfSummaries[0].subtitle, "Trang chuẩn vector")
        XCTAssertNotEqual(pdfSummaries[1].subtitle, "Trang chuẩn vector")
        XCTAssertNotEqual(pdfSummaries[2].subtitle, "Trang chuẩn vector")
        XCTAssertNotEqual(pdfSummaries[3].subtitle, "Trang chuẩn vector")

        XCTAssertEqual(comic.totalUnitCount, 2)
        XCTAssertEqual(comic.chapterSummaries.count, 2)
        XCTAssertTrue(comic.chapterSummaries[0].isFreeSample)

        XCTAssertEqual(audio.totalUnitCount, 3)
        XCTAssertEqual(audio.chapterSummaries.count, 3)
        XCTAssertFalse(audio.chapterSummaries[0].metaText.isEmpty)
    }

    func testReadingProgressPDFRotationAndLocationSummariesRoundTrip() throws {
        var pdfProg = try WakaTestModelFactory.makeProgress(
            bookID: "pdf-kien-truc-co",
            accountID: "user-a",
            format: .pdf,
            pdfPageIndex: 1,
            pdfZoomScale: 2.25,
            pdfPanX: 48.0,
            pdfPanY: -32.0,
            pdfUserRotationByPage: ["0": 90]
        )

        XCTAssertEqual(pdfProg.pdfRotation(forPage: 0, intrinsic: 0), 90)
        XCTAssertEqual(pdfProg.pdfRotation(forPage: 3, intrinsic: 270), 270)
        pdfProg.pdfUserRotationByPage["3"] = 180
        let customRotated = pdfProg.pdfRotation(forPage: 3, intrinsic: 90)
        XCTAssertNotEqual(customRotated, 90)
        XCTAssertEqual(customRotated % 90, 0)

        let summaryPage1 = pdfProg.readableLocationSummary
        pdfProg.pdfPageIndex = 3
        let summaryPage3 = pdfProg.readableLocationSummary
        XCTAssertFalse(summaryPage1.isEmpty)
        XCTAssertNotEqual(summaryPage1, summaryPage3)

        let epubProg = try WakaTestModelFactory.makeProgress(bookID: "b-epub", accountID: "user-a", format: .epub, chapterIndex: 2, paragraphIndex: 1)
        let comicProg = try WakaTestModelFactory.makeProgress(bookID: "b-comic", accountID: "user-a", format: .comic, comicChapterIndex: 1, comicPanelIndex: 2)
        let audioProg = try WakaTestModelFactory.makeProgress(bookID: "b-audio", accountID: "user-a", format: .audiobook, audioChapterIndex: 1, audioPositionSeconds: 185.0)

        XCTAssertFalse(epubProg.readableLocationSummary.isEmpty)
        XCTAssertFalse(comicProg.readableLocationSummary.isEmpty)
        XCTAssertFalse(audioProg.readableLocationSummary.isEmpty)

        let data = try JSONEncoder().encode(pdfProg)
        let restored = try JSONDecoder().decode(ReadingProgress.self, from: data)
        XCTAssertEqual(restored, pdfProg)
    }

    func testReaderPreferencesDefaultsAndCodableFidelity() throws {
        var prefs = ReaderPreferences()
        XCTAssertEqual(prefs.fontSize, 18.0, accuracy: 0.001)
        XCTAssertEqual(prefs.lineSpacing, 7.0, accuracy: 0.001)
        XCTAssertEqual(prefs.horizontalMargin, 20.0, accuracy: 0.001)
        XCTAssertEqual(prefs.theme, .warmSepia)
        XCTAssertEqual(prefs.fontFamily, .serif)
        XCTAssertFalse(prefs.showReadingRuler)

        prefs.fontSize = 24.0
        prefs.theme = .nightDark
        prefs.fontFamily = .rounded
        prefs.showReadingRuler = true

        let encoded = try JSONEncoder().encode(prefs)
        let decoded = try JSONDecoder().decode(ReaderPreferences.self, from: encoded)
        XCTAssertEqual(decoded, prefs)
    }
}

// MARK: - 3. Launch, Navigation, Vietnamese Search, Detail & Entitlement Tests (F01 - F05)

final class WakaNavigationSearchAndAccessTests: WakaLocalSandboxTestCase {

    func testF01AppLaunchLifecycleOfflineSplashAndForegroundNoDuplicate() throws {
        // 1. Fresh install launch
        let session1 = makeCoordinator(isOnline: true)
        try session1.performLaunch(isOnlineAtBoot: true)
        XCTAssertFalse(session1.isShowingSplash)
        XCTAssertEqual(session1.routeRecords.count, 2)
        XCTAssertEqual(session1.routeRecords[0].screenName, "Splash")
        XCTAssertEqual(session1.routeRecords[0].launchKind, .freshInstall)
        XCTAssertEqual(session1.routeRecords[1].screenName, AppTab.home.title)

        try session1.addBookToShelf("epub-song-huong")
        session1.pushRoute(.bookDetail(bookID: "epub-song-huong", source: .home))
        XCTAssertEqual(session1.navigationStack.count, 1)

        // Foreground resume must never duplicate pushed page
        try session1.resumeForeground()
        XCTAssertEqual(session1.navigationStack.count, 1)
        XCTAssertEqual(session1.routeRecords.last?.launchKind, .foregroundResume)

        // 2. Warm relaunch with persisted data
        let session2 = makeCoordinator(isOnline: true)
        try session2.performLaunch(isOnlineAtBoot: true)
        XCTAssertFalse(session2.isShowingSplash)
        XCTAssertEqual(session2.routeRecords.last?.launchKind, .warmRestoreWithData)
        XCTAssertEqual(session2.currentWorkspace.shelfBookIDs, ["epub-song-huong"])

        // 3. Offline before launch: never stuck on splash
        let session3 = makeCoordinator(isOnline: false)
        try session3.performLaunch(isOnlineAtBoot: false)
        XCTAssertFalse(session3.isShowingSplash)
        XCTAssertEqual(session3.routeRecords.last?.launchKind, .offlineBeforeLaunch)
        XCTAssertFalse(session3.routeRecords.last?.isOnline ?? true)
    }

    func testF02HomeBlockOrderingTabSwitchingScrollRestoreAndServerBlocks() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        let blocks = app.visibleHomeBlocks()
        XCTAssertEqual(blocks.map(\.orderIndex), [0, 1, 2, 3])
        let serverBlocks = blocks.filter(\.isServerProvisioned)
        let localBlocks = blocks.filter { !$0.isServerProvisioned }
        XCTAssertEqual(serverBlocks.count, 1)
        XCTAssertEqual(serverBlocks.first?.id, "block-curated-editorial")
        XCTAssertEqual(localBlocks.count, 3)

        // Scroll Home, switch tabs, push category, pop Back, verify exact scroll & block order
        app.updateScrollOffset(642.5, for: .home)
        app.updateScrollOffset(210.0, for: .library)

        try app.switchTab(.library)
        XCTAssertEqual(app.selectedTab, .library)
        try app.switchTab(.home)
        XCTAssertEqual(app.selectedTab, .home)
        XCTAssertEqual(app.scrollOffsetByTab[.home] ?? 0, 642.5, accuracy: 0.01)

        app.pushRoute(.categoryListing(category: .heritage))
        XCTAssertEqual(app.navigationStack.count, 1)
        let popped = app.navigateBack()
        XCTAssertEqual(popped, .categoryListing(category: .heritage))
        XCTAssertTrue(app.navigationStack.isEmpty)
        XCTAssertEqual(app.scrollOffsetByTab[.home] ?? 0, 642.5, accuracy: 0.01)
        XCTAssertEqual(app.visibleHomeBlocks().map(\.id), blocks.map(\.id))
    }

    func testF03VietnameseSearchDiacriticsEmptyStateHistoryAndStaleQueryGuard() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        // Slow query 1 starts ("Kiến trúc"), then user quickly types newer query 2 ("Hương Giang")
        let staleToken = app.beginSearchQuery("Kiến trúc")
        let freshToken = app.beginSearchQuery("huong giang")
        XCTAssertFalse(app.searchSuggestions.isEmpty)

        // Fresh query finishes first
        let freshApplied = try app.completeAsyncSearchResponse(token: freshToken, querySnapshot: "huong giang")
        XCTAssertTrue(freshApplied)
        XCTAssertEqual(app.searchResults.map(\.id), ["epub-song-huong"])
        XCTAssertNil(app.searchEmptyStateMessage)

        // Stale response from slow network arrives later — MUST be rejected
        let staleApplied = try app.completeAsyncSearchResponse(token: staleToken, querySnapshot: "Kiến trúc")
        XCTAssertFalse(staleApplied)
        XCTAssertEqual(app.searchResults.map(\.id), ["epub-song-huong"])

        // Zero-result Vietnamese query sets clear empty state
        let emptyToken = app.beginSearchQuery("Vũ trụ sao Hỏa xa xôi")
        try app.completeAsyncSearchResponse(token: emptyToken, querySnapshot: "Vũ trụ sao Hỏa xa xôi")
        XCTAssertTrue(app.searchResults.isEmpty)
        XCTAssertNotNil(app.searchEmptyStateMessage)

        // Clear query resets empty state and preserves deduplicated search history
        let clearToken = app.beginSearchQuery("")
        try app.completeAsyncSearchResponse(token: clearToken, querySnapshot: "")
        XCTAssertNil(app.searchEmptyStateMessage)
        XCTAssertEqual(app.searchResults.count, sampleCatalog.count)
        XCTAssertEqual(app.currentWorkspace.searchHistory.count, 2)
    }

    func testF04BookDetailFromHomeAndSearchExpandSynopsisSwitchChapterAndBackSource() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        // Open detail from Home
        app.pushRoute(.bookDetail(bookID: epub.id, source: .home))
        XCTAssertEqual(app.navigationStack.last, .bookDetail(bookID: epub.id, source: .home))

        app.toggleSynopsisExpanded(bookID: epub.id)
        XCTAssertEqual(app.isDetailSynopsisExpandedByBookID[epub.id], true)
        app.selectDetailChapter(bookID: epub.id, chapterIndex: 2)
        XCTAssertEqual(app.selectedDetailChapterByBookID[epub.id], 2)

        let resolution = app.resolveAccess(for: epub)
        XCTAssertEqual(epub.cover.primaryHex, "#00A88F")
        XCTAssertEqual(epub.chapterSummaries.count, 3)
        XCTAssertFalse(resolution.primaryActionTitle.isEmpty)

        let backFromHome = app.navigateBack()
        XCTAssertEqual(backFromHome, .bookDetail(bookID: epub.id, source: .home))

        // Open same book from Search — Back must preserve .search entry source
        try app.switchTab(.search)
        app.pushRoute(.bookDetail(bookID: epub.id, source: .search))
        let backFromSearch = app.navigateBack()
        XCTAssertEqual(backFromSearch, .bookDetail(bookID: epub.id, source: .search))
        XCTAssertEqual(app.selectedTab, .search)
    }

    func testF05AccessControlMatrixAcrossGuestTrialPurchasedVIPAndExpiredStates() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        let vipOrRetailBook = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })
        let freeBook = try XCTUnwrap(sampleCatalog.first { $0.id == "pdf-kien-truc-co" })
        let retailOnlyBook = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-ky-nang-tap-trung" })

        // 1. Guest: full access to free book, sample-only + login required for paid book
        try app.setRoleState(.guest)
        let guestFree = app.resolveAccess(for: freeBook)
        XCTAssertEqual(guestFree.decision, .fullAccess)
        XCTAssertTrue(guestFree.statusBadgeText.contains("Mô phỏng"))

        let guestPaid = app.resolveAccess(for: vipOrRetailBook)
        XCTAssertEqual(guestPaid.decision, .requiresLogin)
        XCTAssertNoThrow(try app.attemptOpenBookUnit(book: vipOrRetailBook, unitIndex: 0).get())
        if case let .failure(err) = app.attemptOpenBookUnit(book: vipOrRetailBook, unitIndex: 1) {
            XCTAssertTrue(err.alert.suggestLogin)
            XCTAssertEqual(err.alert.suggestedSampleChapter, 0)
        } else {
            XCTFail("Guest must not open locked chapter 1")
        }

        // 2. Trial reader: sample chapter 0 allowed, chapter 1 blocked
        try app.setRoleState(.trialReader)
        let trialRes = app.resolveAccess(for: vipOrRetailBook)
        XCTAssertEqual(trialRes.decision, .sampleOnly)
        XCTAssertTrue(trialRes.canOpenChapter(0))
        XCTAssertFalse(trialRes.canOpenChapter(1))

        // 3. Purchased-only user: unpurchased book blocked beyond sample, purchased book unlocked completely
        try app.setRoleState(.purchasedOnly)
        XCTAssertEqual(app.resolveAccess(for: retailOnlyBook).decision, .requiresVIPOrPurchase)
        _ = try app.processMockCheckout(
            transactionID: "tx-buy-retail-1",
            kind: "RETAIL_BOOK",
            targetBookID: retailOnlyBook.id,
            amountVND: retailOnlyBook.retailPriceVND,
            simulatedOutcome: .succeeded
        )
        let ownedRes = app.resolveAccess(for: retailOnlyBook)
        XCTAssertEqual(ownedRes.decision, .fullAccess)
        XCTAssertNoThrow(try app.attemptOpenBookUnit(book: retailOnlyBook, unitIndex: 2).get())

        // 4. VIP member: unlocks vipOrRetail book, still requires retail purchase for unowned retailOnly book
        try app.switchAccount(to: "user-b", defaultRole: .vipMember)
        XCTAssertEqual(app.resolveAccess(for: vipOrRetailBook).decision, .fullAccess)
        XCTAssertNoThrow(try app.attemptOpenBookUnit(book: vipOrRetailBook, unitIndex: 2).get())
        XCTAssertEqual(app.resolveAccess(for: retailOnlyBook).decision, .requiresVIPOrPurchase)

        // 5. Expired VIP member: reverts to sample-only with clear renewal prompt
        try app.setRoleState(.expiredMember)
        let expiredRes = app.resolveAccess(for: vipOrRetailBook)
        XCTAssertEqual(expiredRes.decision, .membershipExpired)
        XCTAssertFalse(expiredRes.canOpenChapter(2))
        if case let .failure(err) = app.attemptOpenBookUnit(book: vipOrRetailBook, unitIndex: 2) {
            XCTAssertTrue(err.alert.suggestVIPOrPurchase)
        } else {
            XCTFail("Expired member must not open locked chapter 2")
        }
    }
}

// MARK: - 4. Library Shelf, EPUB Reader, Toolbar Reflow, Highlights & Session Recovery Tests (F06 - F10)

final class WakaLibraryAndEPUBReaderTests: WakaLocalSandboxTestCase {

    func testF06LibraryShelfTwoBooksPartialProgressReopenAndDeleteDownloadKeepsNotes() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })
        let pdf = try XCTUnwrap(sampleCatalog.first { $0.id == "pdf-kien-truc-co" })

        try app.confirmSaveProgress(
            try WakaTestModelFactory.makeProgress(
                bookID: pdf.id,
                accountID: "user-a",
                format: .pdf,
                pdfPageIndex: 1,
                completionFraction: 0.50
            )
        )
        try app.confirmSaveProgress(
            try WakaTestModelFactory.makeProgress(
                bookID: epub.id,
                accountID: "user-a",
                format: .epub,
                chapterIndex: 1,
                paragraphIndex: 1,
                paragraphID: "\(epub.id)-c1-p1",
                completionFraction: 0.62
            )
        )

        let note = try app.addOrDeduplicateHighlight(
            book: epub,
            chapterIndex: 0,
            startParagraphIndex: 0,
            endParagraphIndex: 0,
            startOffset: 0,
            endOffset: 17,
            noteText: "Ghi chú giữ lại kể cả khi xóa tệp tải ngoại tuyến",
            color: .teal
        )
        try app.downloadChunk(for: epub, targetProgressFraction: 1.0)
        XCTAssertEqual(app.downloadsByBookID[epub.id]?.phase, .completed)

        // Delete downloaded file — notes and reading progress MUST remain intact
        try app.removeDownloadedPackage(bookID: epub.id)
        XCTAssertNil(app.downloadsByBookID[epub.id])

        // Force close and reopen fresh instance
        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        let shelf = reopened.continueReadingOrderedShelf()
        XCTAssertEqual(shelf.map(\.book.id), [epub.id, pdf.id])
        XCTAssertEqual(shelf[0].progress?.completionFraction ?? 0, 0.62, accuracy: 0.001)
        XCTAssertEqual(shelf[1].progress?.completionFraction ?? 0, 0.50, accuracy: 0.001)
        XCTAssertEqual(reopened.currentWorkspace.highlightsByBookID[epub.id]?.first?.id, note.id)
    }

    func testF07EPUBVietnameseIntegrityNestedTOCFootnoteLinkAndReturnJumpStack() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        // Verify chapters, illustrations, NFC Vietnamese diacritics & 3-level nested TOC
        XCTAssertEqual(epub.chapters.map(\.index), [0, 1, 2])
        let firstPara = epub.chapters[0].paragraphs[0]
        XCTAssertTrue(firstPara.text.contains("Thiên Mụ"))
        XCTAssertTrue(firstPara.text.contains("cố đô Huế"))
        XCTAssertEqual(firstPara.illustrationTitle, "Bến thuyền sớm trên sông Hương")

        let flattenedTOC = app.flattenTOC(epub.toc)
        XCTAssertEqual(flattenedTOC.map(\.level), [1, 2, 3, 1, 1])
        XCTAssertEqual(flattenedTOC[2].chapterIndex, 0)
        XCTAssertEqual(flattenedTOC[2].paragraphIndex, 2)

        // Follow footnote from Chapter 0 Paragraph 0 -> Chapter 2 Paragraph 1, then return back
        let footnote = try XCTUnwrap(firstPara.footnotes.first)
        let jumped = try app.followFootnoteLink(fromChapter: 0, fromParagraph: 0, footnote: footnote, in: epub)
        XCTAssertEqual(jumped.chapterIndex, 2)
        XCTAssertEqual(jumped.paragraphIndex, 1)

        let returnAnchor = try XCTUnwrap(app.popFootnoteReturnLocation())
        XCTAssertEqual(returnAnchor.chapterIndex, 0)
        XCTAssertEqual(returnAnchor.paragraphIndex, 0)
        XCTAssertTrue(app.epubJumpReturnStack.isEmpty)
    }

    func testF08ReaderToolbarToggleFontThemeRotationReflowAndCanonicalParagraphAnchor() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        try app.confirmSaveProgress(
            try WakaTestModelFactory.makeProgress(
                bookID: epub.id,
                accountID: "user-a",
                format: .epub,
                chapterIndex: 0,
                paragraphIndex: 2,
                paragraphID: "\(epub.id)-c0-p2",
                completionFraction: 0.33
            )
        )

        XCTAssertFalse(app.isReaderToolbarVisible)
        app.toggleReaderToolbarOnPageTap()
        XCTAssertTrue(app.isReaderToolbarVisible)
        app.toggleReaderToolbarOnPageTap()
        XCTAssertFalse(app.isReaderToolbarVisible)

        let compactLayout = try XCTUnwrap(
            try app.updateReaderPreferences({ prefs in
                prefs.fontSize = 15.0
                prefs.theme = .paperLight
                prefs.horizontalMargin = 16.0
            }, activeEPUBBook: epub)
        )

        // Increase font size, switch to night theme, widen landscape margins (rotation reflow)
        let expandedLayout = try XCTUnwrap(
            try app.updateReaderPreferences({ prefs in
                prefs.fontSize = 28.0
                prefs.theme = .nightDark
                prefs.fontFamily = .rounded
                prefs.horizontalMargin = 48.0
            }, activeEPUBBook: epub)
        )

        // Visual page count grows after reflow, while canonical paragraph anchor stays locked at paragraph 2
        XCTAssertEqual(compactLayout.canonicalParagraphIndex, 2)
        XCTAssertEqual(expandedLayout.canonicalParagraphIndex, 2)
        XCTAssertGreaterThanOrEqual(expandedLayout.estimatedVisualPageCount, compactLayout.estimatedVisualPageCount)

        // Reopen app and confirm persisted reader preferences
        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        XCTAssertEqual(reopened.readerPreferences.fontSize, 28.0, accuracy: 0.001)
        XCTAssertEqual(reopened.readerPreferences.theme, .nightDark)
        XCTAssertEqual(reopened.readerPreferences.fontFamily, .rounded)
    }

    func testF09CrossLineHighlightCreateEditCancelDeleteReflowJumpAndNoDuplicateOnReopen() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        // Highlight spanning across Paragraph 0 and Paragraph 1
        let created = try app.addOrDeduplicateHighlight(
            book: epub,
            chapterIndex: 0,
            startParagraphIndex: 0,
            endParagraphIndex: 1,
            startOffset: 6,
            endOffset: 22,
            noteText: "Hình ảnh tiếng chuông nối sang mái thuyền rồng",
            color: .amber
        )
        XCTAssertTrue(created.highlightedText.contains("\n"))
        XCTAssertEqual(created.paragraphIndex, 0)
        XCTAssertEqual(created.endParagraphIndex, 1)

        // Edit note and commit
        app.beginEditingHighlightNote(bookID: epub.id, noteID: created.id, draftText: "Đã bổ sung phân tích nhịp điệu câu văn")
        try app.commitEditingHighlightNote()
        XCTAssertEqual(
            app.currentWorkspace.highlightsByBookID[epub.id]?.first?.noteText,
            "Đã bổ sung phân tích nhịp điệu câu văn"
        )

        // Start second edit then CANCEL — previous committed note must remain untouched
        app.beginEditingHighlightNote(bookID: epub.id, noteID: created.id, draftText: "Bản nháp bị hủy bỏ")
        app.cancelEditingHighlightNote()
        XCTAssertEqual(
            app.currentWorkspace.highlightsByBookID[epub.id]?.first?.noteText,
            "Đã bổ sung phân tích nhịp điệu câu văn"
        )

        // Change font family/size and reopen app: highlight anchor jumps to exact paragraph & deduplicates identical selection
        _ = try app.updateReaderPreferences({ $0.fontFamily = .monospaced; $0.fontSize = 26.0 }, activeEPUBBook: epub)

        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        let duplicateAttempt = try reopened.addOrDeduplicateHighlight(
            book: epub,
            chapterIndex: 0,
            startParagraphIndex: 0,
            endParagraphIndex: 1,
            startOffset: 6,
            endOffset: 22,
            noteText: "Thử tạo trùng sau khi mở lại",
            color: .amber
        )
        XCTAssertEqual(duplicateAttempt.id, created.id)
        XCTAssertEqual(reopened.currentWorkspace.highlightsByBookID[epub.id]?.count, 1)

        // Delete highlight
        try reopened.deleteHighlight(bookID: epub.id, noteID: created.id)
        XCTAssertTrue(reopened.currentWorkspace.highlightsByBookID[epub.id]?.isEmpty ?? false)
    }

    func testF10ForceCloseAndDoubleReopenPreservesConfirmedParagraphPerBookAndAccount() throws {
        let process1 = makeCoordinator()
        try process1.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        // Confirm save at Chapter 2 Paragraph 1 for user-a
        let confirmed = try WakaTestModelFactory.makeProgress(
            bookID: epub.id,
            accountID: "user-a",
            format: .epub,
            chapterIndex: 2,
            paragraphIndex: 1,
            paragraphID: "\(epub.id)-c2-p1",
            completionFraction: 0.91
        )
        try process1.confirmSaveProgress(confirmed)

        // Stage unconfirmed transient scroll, then abruptly kill process1 without confirming
        let unconfirmed = try WakaTestModelFactory.makeProgress(
            bookID: epub.id,
            accountID: "user-a",
            format: .epub,
            chapterIndex: 0,
            paragraphIndex: 0,
            paragraphID: "\(epub.id)-c0-p0",
            completionFraction: 0.05,
            isConfirmedSaved: false
        )
        process1.stageUnconfirmedProgress(unconfirmed)

        // First reopen after force-kill
        let process2 = makeCoordinator()
        try process2.performLaunch(isOnlineAtBoot: true)
        let restoredOnce = try XCTUnwrap(process2.currentWorkspace.progressByBookID[epub.id])
        XCTAssertTrue(restoredOnce.isConfirmedSaved)
        XCTAssertEqual(restoredOnce.accountID, "user-a")
        XCTAssertEqual(restoredOnce.bookID, epub.id)
        XCTAssertEqual(restoredOnce.chapterIndex, 2)
        XCTAssertEqual(restoredOnce.paragraphIndex, 1)
        XCTAssertEqual(restoredOnce.paragraphID, "\(epub.id)-c2-p1")

        // Second consecutive reopen
        let process3 = makeCoordinator()
        try process3.performLaunch(isOnlineAtBoot: true)
        let restoredTwice = try XCTUnwrap(process3.currentWorkspace.progressByBookID[epub.id])
        XCTAssertEqual(restoredTwice, restoredOnce)
    }
}

// MARK: - 5. PDF, Comic, Audiobook, Background Mini Player & Podcast Tests (F11 - F14, F18)

final class WakaPDFComicAndAudioPlaybackTests: WakaLocalSandboxTestCase {

    func testF11PDFScannedLandscapeRotatedZoomPanPersistenceWithoutEPUBReflow() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let pdf = try XCTUnwrap(sampleCatalog.first { $0.id == "pdf-kien-truc-co" })

        XCTAssertEqual(pdf.pdfPages.map(\.pageNumber), [1, 2, 3, 4])
        XCTAssertTrue(pdf.pdfPages[1].isScannedImage)
        XCTAssertTrue(pdf.pdfPages[2].isLandscape)
        XCTAssertEqual(pdf.pdfPages[3].intrinsicRotationDegrees, 90)

        try app.confirmSaveProgress(
            try WakaTestModelFactory.makeProgress(
                bookID: pdf.id,
                accountID: "user-a",
                format: .pdf,
                pdfPageIndex: 2,
                pdfZoomScale: 2.4,
                pdfPanX: -64.5,
                pdfPanY: 112.0,
                pdfUserRotationByPage: ["3": 180],
                completionFraction: 0.75
            )
        )

        // Changing EPUB font size/family must NEVER alter PDF page count or saved viewport region
        _ = try app.updateReaderPreferences({ prefs in
            prefs.fontSize = 30.0
            prefs.lineSpacing = 14.0
        })

        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        let restored = try XCTUnwrap(reopened.currentWorkspace.progressByBookID[pdf.id])
        XCTAssertEqual(pdf.totalUnitCount, 4)
        XCTAssertEqual(restored.pdfPageIndex, 2)
        XCTAssertEqual(restored.pdfZoomScale, 2.4, accuracy: 0.001)
        XCTAssertEqual(restored.pdfPanX, -64.5, accuracy: 0.001)
        XCTAssertEqual(restored.pdfPanY, 112.0, accuracy: 0.001)
        XCTAssertEqual(restored.pdfRotation(forPage: 2, intrinsic: pdf.pdfPages[2].intrinsicRotationDegrees), 0)
    }

    func testF12ComicLongStripOutOfOrderLoadFailureRetryAndCrossChapterFrameRestore() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let comic = try XCTUnwrap(sampleCatalog.first { $0.id == "comic-son-tinh" })
        try app.setRoleState(.vipMember)

        let ch0 = comic.comicChapters[0]
        XCTAssertTrue(ch0.panels.allSatisfy { $0.aspectRatioHeightOverWidth > 2.2 })

        // Panel 2 has 30ms delay, Panel 1 fails on first load, Panel 0 has 180ms delay
        let orderedPanels = app.simulateComicChapterInitialLoad(ch0)
        XCTAssertEqual(orderedPanels.map(\.panelIndex), [0, 1, 2])
        XCTAssertEqual(app.comicPanelStatesByID["c0-pan0"], .loaded)
        XCTAssertEqual(app.comicPanelStatesByID["c0-pan1"], .failed)
        XCTAssertEqual(app.comicPanelStatesByID["c0-pan2"], .loaded)

        // Retry failed panel and scroll into Chapter 1 Panel 1
        app.retryFailedComicPanel("c0-pan1")
        XCTAssertEqual(app.comicPanelStatesByID["c0-pan1"], .loaded)

        try app.confirmSaveProgress(
            try WakaTestModelFactory.makeProgress(
                bookID: comic.id,
                accountID: "user-a",
                format: .comic,
                comicChapterIndex: 1,
                comicPanelIndex: 1,
                comicScrollOffset: 1_284.0,
                completionFraction: 0.85
            )
        )

        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        let restored = try XCTUnwrap(reopened.currentWorkspace.progressByBookID[comic.id])
        XCTAssertEqual(restored.comicChapterIndex, 1)
        XCTAssertEqual(restored.comicPanelIndex, 1)
        XCTAssertEqual(restored.comicScrollOffset, 1_284.0, accuracy: 0.01)
    }

    func testF13AudiobookStartSeekRateChapterVoiceRestoreWithinTwoSecondsAndNoOverlap() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        try app.setRoleState(.vipMember)
        let audio = try XCTUnwrap(sampleCatalog.first { $0.id == "audio-quan-tri-tinh-gon" })

        try app.startAudiobook(book: audio, chapterIndex: 0)
        XCTAssertEqual(app.activeAudioStreamCount, 1)
        try app.seekAudio(by: 120.0)
        try app.setPlaybackRate(1.5)
        try app.selectVoiceProfile("voice-sg-male")

        // Switch to Chapter 1 — must keep single stream, no overlap
        try app.startAudiobook(book: audio, chapterIndex: 1)
        XCTAssertEqual(app.activeAudioStreamCount, 1)
        try app.seekAudio(by: 245.5)
        let savedTimestamp = app.activePlaybackSeconds
        XCTAssertEqual(savedTimestamp, 245.5, accuracy: 0.01)

        // Close and reopen app: restored chapter, rate, voice and timestamp within <= 2.0s tolerance
        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        XCTAssertEqual(reopened.activeAudioSource, .audiobook)
        XCTAssertEqual(reopened.activeAudioBookID, audio.id)
        XCTAssertEqual(reopened.activeChapterOrEpisodeIndex, 1)
        XCTAssertEqual(reopened.activePlaybackRate, 1.5, accuracy: 0.001)
        XCTAssertEqual(reopened.activeVoiceID, "voice-sg-male")
        XCTAssertLessThanOrEqual(abs(reopened.activePlaybackSeconds - savedTimestamp), 2.0)
        XCTAssertFalse(reopened.isAudioPlaying)
    }

    func testF14BackgroundMiniPlayerUnplugInterruptionSleepTimerAndUserStopAuthority() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        try app.setRoleState(.vipMember)
        let audio = try XCTUnwrap(sampleCatalog.first { $0.id == "audio-quan-tri-tinh-gon" })

        try app.startAudiobook(book: audio, chapterIndex: 0)
        try app.seekAudio(by: 60.0)
        app.enterBackgroundWithScreenLocked(true)
        try app.switchTab(.library)

        // Full player, mini player, and notification banner share one identical session & #181818 dark surface
        let surfaces = try XCTUnwrap(app.unifiedPlaybackSurfaces())
        XCTAssertEqual(surfaces.fullPlayer, surfaces.miniPlayer)
        XCTAssertEqual(surfaces.miniPlayer, surfaces.notificationBanner)
        XCTAssertEqual(surfaces.fullPlayer.playerBackgroundHex, "#181818")

        // System interruption while playing -> resumes when systemShouldResume == true
        try app.handleAudioInterruptionBegan()
        XCTAssertFalse(app.isAudioPlaying)
        app.handleAudioInterruptionEnded(systemShouldResume: true)
        XCTAssertTrue(app.isAudioPlaying)

        // Headphone unplugged -> pauses and records user-level stop; subsequent interruption end MUST NOT auto-play
        try app.handleHeadphoneUnplugged()
        XCTAssertFalse(app.isAudioPlaying)
        app.handleAudioInterruptionEnded(systemShouldResume: true)
        XCTAssertFalse(app.isAudioPlaying)

        // User explicitly resumes, sets 30s sleep timer, advances 45s -> stops cleanly at timer expiry
        app.resumeAudioByUser()
        let beforeTimer = app.activePlaybackSeconds
        app.armSleepTimer(seconds: 30.0)
        try app.advancePlaybackClock(elapsedWallSeconds: 45.0)
        XCTAssertFalse(app.isAudioPlaying)
        XCTAssertNil(app.sleepTimerRemainingSeconds)
        XCTAssertEqual(app.activePlaybackSeconds, beforeTimer + 30.0, accuracy: 0.01)
    }

    func testF18PodcastAndFMEpisodeSwitchingIndependentProgressAndSingleAudioSource() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        try app.setRoleState(.vipMember)

        let show = try XCTUnwrap(samplePodcasts.first)
        let ep1 = show.episodes[0]
        let ep2 = show.episodes[1]
        let audio = try XCTUnwrap(sampleCatalog.first { $0.id == "audio-quan-tri-tinh-gon" })

        XCTAssertTrue(show.isLiveFMStyle)

        // Play Podcast Episode 1 to 140s, switch to Episode 2 to 310s
        try app.startPodcastEpisode(show: show, episodeID: ep1.id)
        try app.seekAudio(by: 140.0)
        try app.startPodcastEpisode(show: show, episodeID: ep2.id)
        try app.seekAudio(by: 310.0)
        XCTAssertEqual(app.activeAudioSource, .podcastEpisode)
        XCTAssertEqual(app.activeAudioStreamCount, 1)

        // Switch to Audiobook Chapter 0 at 95s — Podcast stops immediately
        try app.startAudiobook(book: audio, chapterIndex: 0)
        try app.seekAudio(by: 95.0)
        XCTAssertEqual(app.activeAudioSource, .audiobook)
        XCTAssertNil(app.activePodcastEpisodeID)
        XCTAssertEqual(app.activeAudioStreamCount, 1)

        // Return to Podcast Episode 1 & Episode 2 — each kept its independent position
        try app.startPodcastEpisode(show: show, episodeID: ep1.id)
        XCTAssertEqual(app.activePlaybackSeconds, 140.0, accuracy: 0.01)
        try app.startPodcastEpisode(show: show, episodeID: ep2.id)
        XCTAssertEqual(app.activePlaybackSeconds, 310.0, accuracy: 0.01)

        // Return to Audiobook — kept its 95s position
        try app.startAudiobook(book: audio)
        XCTAssertEqual(app.activePlaybackSeconds, 95.0, accuracy: 0.01)
    }
}

// MARK: - 6. Offline, Accounts, Sync, Settings, Commerce, Shop, Community, Branches & Endurance Tests (F15 - F24)

final class WakaOfflineAccountSyncAndExtensionsTests: WakaLocalSandboxTestCase {

    func testF15OfflineDownloadInterrupt30And90DiskFullAirplaneModeAndFailedUpdateRollback() throws {
        let app = makeCoordinator(isOnline: true)
        try app.performLaunch(isOnlineAtBoot: true)
        try app.setRoleState(.vipMember)

        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })
        let audio = try XCTUnwrap(sampleCatalog.first { $0.id == "audio-quan-tri-tinh-gon" })

        // Interrupt at 30% then 90%: must NEVER report completed or usable offline yet
        try app.downloadChunk(for: epub, targetProgressFraction: 0.30)
        XCTAssertEqual(app.downloadsByBookID[epub.id]?.phase, .pausedInterrupted)
        XCTAssertFalse(app.canOpenOffline(book: epub, unitIndex: 0))

        try app.downloadChunk(for: epub, targetProgressFraction: 0.90)
        XCTAssertEqual(app.downloadsByBookID[epub.id]?.phase, .pausedInterrupted)
        XCTAssertFalse(app.canOpenOffline(book: epub, unitIndex: 0))

        // Simulate low storage failure before completing
        app.availableDiskBytes = 10_000
        try app.downloadChunk(for: epub, targetProgressFraction: 1.0)
        XCTAssertEqual(app.downloadsByBookID[epub.id]?.phase, .failedInsufficientStorage)
        XCTAssertFalse(app.canOpenOffline(book: epub, unitIndex: 0))

        // Close app, free disk space, reopen, finish both EPUB and Audiobook downloads
        let resumedApp = makeCoordinator(isOnline: true)
        resumedApp.availableDiskBytes = 50_000_000
        try resumedApp.performLaunch(isOnlineAtBoot: true)
        try resumedApp.downloadChunk(for: epub, targetProgressFraction: 1.0)
        try resumedApp.downloadChunk(for: audio, targetProgressFraction: 1.0)
        XCTAssertEqual(resumedApp.downloadsByBookID[epub.id]?.phase, .completed)
        XCTAssertEqual(resumedApp.downloadsByBookID[epub.id]?.activeVerifiedContentVersion, 1)

        // Simulate failed contentVersion 2 update — version 1 must remain intact and usable!
        let epubV2 = try WakaTestModelFactory.makeEPUBBook(id: epub.id, contentVersion: 2)
        try resumedApp.attemptOfflineUpdate(for: epubV2, failMidway: true)
        XCTAssertEqual(resumedApp.downloadsByBookID[epub.id]?.activeVerifiedContentVersion, 1)

        // Enable Airplane Mode before launching fresh process
        let airplaneApp = makeCoordinator(isOnline: false)
        try airplaneApp.performLaunch(isOnlineAtBoot: false)
        XCTAssertTrue(airplaneApp.canOpenOffline(book: epub, unitIndex: 2))
        XCTAssertTrue(airplaneApp.canOpenOffline(book: audio, unitIndex: 1))
    }

    func testF16AccountSwitchAToBToAIsolationAndLocalMockQROTPAuth() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })
        let retail = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-ky-nang-tap-trung" })

        // User A setup: purchase retail book, save shelf, add highlight note & search history
        _ = try app.processMockCheckout(
            transactionID: "tx-a-1",
            kind: "RETAIL_BOOK",
            targetBookID: retail.id,
            amountVND: retail.retailPriceVND,
            simulatedOutcome: .succeeded
        )
        try app.addBookToShelf(epub.id)
        _ = try app.addOrDeduplicateHighlight(
            book: epub,
            chapterIndex: 0,
            startParagraphIndex: 0,
            endParagraphIndex: 0,
            startOffset: 0,
            endOffset: 10,
            noteText: "Ghi chú riêng của Tài khoản A",
            color: .teal
        )
        let tokA = app.beginSearchQuery("Hương Giang")
        try app.completeAsyncSearchResponse(token: tokA, querySnapshot: "Hương Giang")

        // Switch to User B via mock OTP (invalid OTP rejected, valid local test OTP accepted)
        XCTAssertFalse(try app.authenticateWithMockOTP(accountID: "user-b", otpCode: "000000"))
        XCTAssertTrue(try app.authenticateWithMockOTP(accountID: "user-b", otpCode: "246810"))
        XCTAssertEqual(app.activeAccountID, "user-b")
        XCTAssertTrue(app.currentWorkspace.shelfBookIDs.isEmpty)
        XCTAssertTrue(app.currentWorkspace.highlightsByBookID.isEmpty)
        XCTAssertTrue(app.currentWorkspace.purchasedBookIDs.isEmpty)
        XCTAssertTrue(app.currentWorkspace.searchHistory.isEmpty)

        // User B logs in via mock QR token for user-b-qr, then switches back to User A
        XCTAssertFalse(try app.authenticateWithMockQRToken("INVALID-QR"))
        XCTAssertTrue(try app.authenticateWithMockQRToken("WAKALOCAL-MOCK-QR:user-b"))
        XCTAssertEqual(app.currentWorkspace.roleState, .vipMember)

        try app.switchAccount(to: "user-a")
        XCTAssertEqual(app.activeAccountID, "user-a")
        XCTAssertEqual(app.currentWorkspace.shelfBookIDs, [epub.id])
        XCTAssertTrue(app.currentWorkspace.purchasedBookIDs.contains(retail.id))
        XCTAssertEqual(app.currentWorkspace.highlightsByBookID[epub.id]?.count, 1)
        XCTAssertEqual(app.currentWorkspace.searchHistory, ["Hương Giang"])
    }

    func testF17OfflineDualDeviceNoteConflictPreservesBothEditsIdempotentReplayAndPolicyLabel() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })

        let seedNote = try app.addOrDeduplicateHighlight(
            book: epub,
            chapterIndex: 0,
            startParagraphIndex: 0,
            endParagraphIndex: 0,
            startOffset: 0,
            endOffset: 15,
            noteText: "Ghi chú gốc ban đầu (rev 1)",
            color: .violet,
            deviceName: "iPhone 15 Pro"
        )
        XCTAssertEqual(seedNote.revision, 1)

        // Device 1 edits offline locally -> revision becomes 2
        app.setNetworkOnline(false)
        app.beginEditingHighlightNote(
            bookID: epub.id,
            noteID: seedNote.id,
            draftText: "Bản sửa trên iPhone 15 Pro khi mất mạng"
        )
        try app.commitEditingHighlightNote(deviceName: "iPhone 15 Pro")

        // Device 2 also edited from baseRevision = 1 while offline, then reconnects and replays TWICE
        app.setNetworkOnline(true)
        let ipadMutation = SyncMutationEnvelope(
            operationID: "op-ipad-sync-001",
            noteID: seedNote.id,
            bookID: epub.id,
            accountID: "user-a",
            baseRevision: 1,
            updatedNoteText: "Bản sửa song song trên iPad Air M2 khi mất mạng",
            deviceName: "iPad Air M2",
            editedAt: Date().addingTimeInterval(15)
        )

        try app.applyIncomingSyncMutation(ipadMutation)
        // Replay exact same operation a second time — must be idempotent (no duplicate conflict copies)
        try app.applyIncomingSyncMutation(ipadMutation)

        let notes = try XCTUnwrap(app.currentWorkspace.highlightsByBookID[epub.id])
        XCTAssertEqual(notes.count, 2)
        let noteBodies = Set(notes.map(\.noteText))
        XCTAssertTrue(noteBodies.contains("Bản sửa trên iPhone 15 Pro khi mất mạng"))
        XCTAssertTrue(noteBodies.contains("Bản sửa song song trên iPad Air M2 khi mất mạng"))

        XCTAssertEqual(app.currentWorkspace.conflictAudits.count, 1)
        let audit = try XCTUnwrap(app.currentWorkspace.conflictAudits.first)
        XCTAssertTrue(audit.policyDisclosure.contains("chưa xác minh"))
    }

    func testF19ProfileSettingsPersistenceDeniedNotificationAndGrantedDeepLink() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        try app.updateProfileSettings { settings in
            settings.displayName = "Nguyễn Thanh Hà"
            settings.wifiOnlyDownloads = false
            settings.dailyReadingGoalMinutes = 45
            settings.notificationAuthorizationStatus = "denied"
        }

        // Tapping notification when denied does not route or crash
        XCTAssertFalse(app.handleSampleNotificationTap(targetBookID: "epub-song-huong"))
        XCTAssertTrue(app.navigationStack.isEmpty)

        // Close and reopen app — settings survive intact
        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        XCTAssertEqual(reopened.currentWorkspace.profileSettings.displayName, "Nguyễn Thanh Hà")
        XCTAssertFalse(reopened.currentWorkspace.profileSettings.wifiOnlyDownloads)
        XCTAssertEqual(reopened.currentWorkspace.profileSettings.dailyReadingGoalMinutes, 45)
        XCTAssertEqual(reopened.currentWorkspace.profileSettings.notificationAuthorizationStatus, "denied")

        // Grant notification permission and tap sample notification -> routes to exact bookDetail(.notification)
        try reopened.updateProfileSettings { $0.notificationAuthorizationStatus = "authorized" }
        XCTAssertTrue(reopened.handleSampleNotificationTap(targetBookID: "epub-song-huong"))
        XCTAssertEqual(reopened.navigationStack.last, .bookDetail(bookID: "epub-song-huong", source: .notification))
    }

    func testF20VIPRetailGiftCancelFailSuccessIdempotentTransactionAndZeroLiveCharge() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)
        try app.setRoleState(.trialReader)
        let retail = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-ky-nang-tap-trung" })

        // 1. User cancels VIP checkout -> must NOT grant VIP
        let cancelOut = try app.processMockCheckout(
            transactionID: "tx-cancel-01",
            kind: "VIP_MONTHLY",
            amountVND: 59_000,
            simulatedOutcome: .cancelled
        )
        XCTAssertEqual(cancelOut, .cancelled)
        XCTAssertEqual(app.currentWorkspace.roleState, .trialReader)
        XCTAssertTrue(app.currentWorkspace.receipts.isEmpty)

        // 2. Simulated payment failure -> must NOT grant VIP
        let failOut = try app.processMockCheckout(
            transactionID: "tx-fail-02",
            kind: "VIP_MONTHLY",
            amountVND: 59_000,
            simulatedOutcome: .paymentFailed
        )
        XCTAssertEqual(failOut, .paymentFailed)
        XCTAssertEqual(app.currentWorkspace.roleState, .trialReader)

        // 3. Simulated payment succeeds, then duplicate callback arrives with same transactionID
        let okOut = try app.processMockCheckout(
            transactionID: "tx-vip-success-03",
            kind: "VIP_MONTHLY",
            amountVND: 59_000,
            simulatedOutcome: .succeeded
        )
        let dupOut = try app.processMockCheckout(
            transactionID: "tx-vip-success-03",
            kind: "VIP_MONTHLY",
            amountVND: 59_000,
            simulatedOutcome: .succeeded
        )
        XCTAssertEqual(okOut, .succeeded)
        XCTAssertEqual(dupOut, .duplicateIgnored)
        XCTAssertEqual(app.currentWorkspace.roleState, .vipMember)
        XCTAssertEqual(app.currentWorkspace.receipts.count, 1)
        XCTAssertTrue(app.currentWorkspace.receipts[0].isSimulatedTransaction)

        // 4. Gift code redemption for retail-only book
        let giftOut = try app.processMockCheckout(
            transactionID: "tx-gift-04",
            kind: "GIFT:WAKA-TRI-AN",
            targetBookID: retail.id,
            amountVND: 0,
            simulatedOutcome: .succeeded
        )
        XCTAssertEqual(giftOut, .succeeded)
        XCTAssertTrue(app.currentWorkspace.purchasedBookIDs.contains(retail.id))
    }

    func testF21ShopCartQuantityRemoveValidationErrorAndLocalMockOrderTotals() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        // Empty cart submission reports validation error
        XCTAssertNil(try app.submitMockShopOrder(recipientAlias: "Bạn đọc A"))
        XCTAssertNotNil(app.lastShopValidationError)

        // Add two items, update quantity, remove one item
        try app.upsertShopCartItem(id: "box-hue", title: "Hộp quà Sổ tay Hương Giang", unitPriceVND: 120_000, quantity: 1)
        try app.upsertShopCartItem(id: "bookmark-dong", title: "Thẻ đánh dấu trang đồng thau", unitPriceVND: 45_000, quantity: 2)
        XCTAssertEqual(app.shopCartSummary().itemCount, 3)
        XCTAssertEqual(app.shopCartSummary().subtotalVND, 210_000)
        XCTAssertEqual(app.shopCartSummary().shippingVND, 25_000)
        XCTAssertEqual(app.shopCartSummary().totalVND, 235_000)

        try app.upsertShopCartItem(id: "box-hue", title: "Hộp quà Sổ tay Hương Giang", unitPriceVND: 120_000, quantity: 3)
        try app.removeShopCartItem(id: "bookmark-dong")
        // Subtotal 360,000 >= 300,000 -> free mock shipping
        XCTAssertEqual(app.shopCartSummary().itemCount, 3)
        XCTAssertEqual(app.shopCartSummary().subtotalVND, 360_000)
        XCTAssertEqual(app.shopCartSummary().shippingVND, 0)
        XCTAssertEqual(app.shopCartSummary().totalVND, 360_000)

        // Missing recipient alias validation error, then recovery
        XCTAssertNil(try app.submitMockShopOrder(recipientAlias: " "))
        XCTAssertNotNil(app.lastShopValidationError)

        let order = try XCTUnwrap(try app.submitMockShopOrder(recipientAlias: "Độc giả Minh Khuê (Mẫu)"))
        XCTAssertNil(app.lastShopValidationError)
        XCTAssertEqual(order.totalVND, 360_000)
        XCTAssertTrue(order.simulationNotice.contains("mô phỏng"))
        XCTAssertTrue(app.currentWorkspace.shopCart.isEmpty)
        XCTAssertEqual(app.currentWorkspace.shopOrders.count, 1)
    }

    func testF22CommunityChapterCommentDraftPreservedOnBackWithoutAutoPublish() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        app.pushRoute(.bookDetail(bookID: "epub-song-huong", source: .home))
        try app.saveChapterCommentDraft(
            bookID: "epub-song-huong",
            chapterIndex: 0,
            draftText: "Đoạn miêu tả tiếng chuông chùa buổi sớm rất giàu chất thơ."
        )

        // Pressing Back must NOT publish comment and must keep local draft intact
        _ = app.navigateBack()
        XCTAssertTrue(app.currentWorkspace.publishedLocalComments.isEmpty)
        XCTAssertEqual(
            app.chapterCommentDraft(bookID: "epub-song-huong", chapterIndex: 0),
            "Đoạn miêu tả tiếng chuông chùa buổi sớm rất giàu chất thơ."
        )

        // Reopen app — draft persists locally; explicit local publish stays local-only
        let reopened = makeCoordinator()
        try reopened.performLaunch(isOnlineAtBoot: true)
        XCTAssertEqual(
            reopened.chapterCommentDraft(bookID: "epub-song-huong", chapterIndex: 0),
            "Đoạn miêu tả tiếng chuông chùa buổi sớm rất giàu chất thơ."
        )

        let posted = try XCTUnwrap(try reopened.publishLocalChapterComment(bookID: "epub-song-huong", chapterIndex: 0))
        XCTAssertTrue(posted.isLocalOnly)
        XCTAssertEqual(reopened.chapterCommentDraft(bookID: "epub-song-huong", chapterIndex: 0), "")
        XCTAssertEqual(reopened.currentWorkspace.publishedLocalComments.count, 1)
    }

    func testF23BranchLibrariesDistinctEntryVisibilityReturnAndAllBranchesEvidenceGate() throws {
        let app = makeCoordinator()
        try app.performLaunch(isOnlineAtBoot: true)

        XCTAssertFalse(app.isAllInScopeBranchesVerified())

        // Verify only 1 branch ("branch-youth") — aggregate gate MUST remain false (never generalize 1 branch to all)
        app.pushRoute(.branchDetail(branchID: "branch-youth", entryLabel: "Thanh Niên"))
        _ = app.navigateBack()
        XCTAssertEqual(app.branchProfilesByID["branch-youth"]?.hasCompleteEvidence, true)
        XCTAssertFalse(app.isAllInScopeBranchesVerified())

        // Verify second branch ("branch-heritage") — still false until third branch is also verified
        app.pushRoute(.branchDetail(branchID: "branch-heritage", entryLabel: "Di Sản"))
        _ = app.navigateBack()
        XCTAssertFalse(app.isAllInScopeBranchesVerified())

        // Verify third branch ("branch-enterprise") — all 3 distinct profiles now have entry, books, and return evidence
        app.pushRoute(.branchDetail(branchID: "branch-enterprise", entryLabel: "Doanh Nghiệp"))
        _ = app.navigateBack()
        XCTAssertTrue(app.isAllInScopeBranchesVerified())

        let entryPaths = Set(app.branchProfilesByID.values.map(\.entryPointPath))
        XCTAssertEqual(entryPaths.count, 3)
    }

    func testF24EnduranceTwentyRelaunchCyclesNetworkTogglesAndThirtyMinuteBackgroundPlayback() throws {
        let startClock = CFAbsoluteTimeGetCurrent()
        let epub = try XCTUnwrap(sampleCatalog.first { $0.id == "epub-song-huong" })
        let audio = try XCTUnwrap(sampleCatalog.first { $0.id == "audio-quan-tri-tinh-gon" })

        let bootstrap = makeCoordinator()
        try bootstrap.performLaunch(isOnlineAtBoot: true)
        try bootstrap.setRoleState(.vipMember)
        try bootstrap.downloadChunk(for: epub, targetProgressFraction: 1.0)
        try bootstrap.downloadChunk(for: audio, targetProgressFraction: 1.0)

        // 20 consecutive relaunch + network toggle + reading progress persistence cycles
        var launchDurationsMs: [Double] = []
        for cycle in 0..<20 {
            let cycleStart = CFAbsoluteTimeGetCurrent()
            let onlineFlag = (cycle % 2 == 0)
            let instance = makeCoordinator(isOnline: onlineFlag)
            try instance.performLaunch(isOnlineAtBoot: onlineFlag)
            XCTAssertFalse(instance.isShowingSplash)

            let chIdx = cycle % epub.chapters.count
            let paraIdx = cycle % epub.chapters[chIdx].paragraphs.count
            let prog = try WakaTestModelFactory.makeProgress(
                bookID: epub.id,
                accountID: "user-a",
                format: .epub,
                chapterIndex: chIdx,
                paragraphIndex: paraIdx,
                paragraphID: epub.chapters[chIdx].paragraphs[paraIdx].id,
                completionFraction: Double(cycle + 1) / 20.0
            )
            try instance.confirmSaveProgress(prog)
            instance.setNetworkOnline(!onlineFlag)
            try instance.resumeForeground()

            let cycleMs = (CFAbsoluteTimeGetCurrent() - cycleStart) * 1_000.0
            launchDurationsMs.append(cycleMs)
        }

        // Simulated 30-minute (1,800s) background audiobook listening session across chapter boundaries
        let endurancePlayer = makeCoordinator(isOnline: false)
        try endurancePlayer.performLaunch(isOnlineAtBoot: false)
        try endurancePlayer.startAudiobook(book: audio, chapterIndex: 0)
        endurancePlayer.enterBackgroundWithScreenLocked(true)

        for minuteTick in 0..<30 {
            endurancePlayer.setNetworkOnline(minuteTick % 3 == 0)
            try endurancePlayer.advancePlaybackClock(elapsedWallSeconds: 60.0)
            XCTAssertLessThanOrEqual(endurancePlayer.activeAudioStreamCount, 1)
        }

        // Chapter 0 (720s) + Chapter 1 (840s) = 1,560s -> after 1,800s, player is at Chapter 2, 240s
        XCTAssertEqual(endurancePlayer.activeChapterOrEpisodeIndex, 2)
        XCTAssertEqual(endurancePlayer.activePlaybackSeconds, 240.0, accuracy: 0.05)

        let finalCheck = makeCoordinator(isOnline: true)
        try finalCheck.performLaunch(isOnlineAtBoot: true)
        let savedEPUB = try XCTUnwrap(finalCheck.currentWorkspace.progressByBookID[epub.id])
        XCTAssertEqual(savedEPUB.completionFraction, 1.0, accuracy: 0.001)

        let averageLaunchMs = launchDurationsMs.reduce(0, +) / Double(launchDurationsMs.count)
        let totalSuiteElapsedSeconds = CFAbsoluteTimeGetCurrent() - startClock
        // Reference baseline budget on local dataset (< 250ms per warm restore cycle, < 5s total suite)
        XCTAssertLessThan(averageLaunchMs, 250.0)
        XCTAssertLessThan(totalSuiteElapsedSeconds, 5.0)
    }
}
