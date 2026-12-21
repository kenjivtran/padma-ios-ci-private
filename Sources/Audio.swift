import SwiftUI
import AVFoundation
import MediaPlayer
import Network
import UIKit

enum AudioCheckpointPolicy {
    static func accepts(account: String, position: Double, duration: Double, rate: Double) -> Bool {
        !account.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        position.isFinite && duration.isFinite && rate.isFinite &&
        duration > 0 && position >= 0 && position <= duration && rate > 0
    }
}

enum AudioSeekPolicy {
    static func position(_ target: Double, duration: Double) -> Double? {
        guard duration.isFinite, duration > 0, target.isFinite else { return nil }
        return min(duration, max(0, target))
    }
}

struct AudioInterruptionGate {
    private var pendingGeneration: UInt64?

    mutating func begin(generation: UInt64, playing: Bool) {
        if playing { pendingGeneration = generation }
    }

    mutating func cancel() { pendingGeneration = nil }

    mutating func consume(generation: UInt64, userPaused: Bool, allowed: Bool) -> Bool {
        defer { cancel() }
        return pendingGeneration == generation && !userPaused && allowed
    }
}

// MARK: - Formatting & Checksum Utilities

private enum WakaAudioFormat {
    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "00:00" }
        let total = max(0, Int(seconds.rounded(.down)))
        let hrs = total / 3600
        let mins = (total % 3600) / 60
        let secs = total % 60
        if hrs > 0 {
            return String(format: "%d:%02d:%02d", hrs, mins, secs)
        }
        return String(format: "%02d:%02d", mins, secs)
    }

    static func signedDelta(_ seconds: Double) -> String {
        let absVal = abs(seconds)
        return String(format: "%.2fs", absVal)
    }

    static func byteCount(_ bytes: Int64) -> String {
        let clamped = max(Int64(0), bytes)
        if clamped >= 1_048_576 {
            return String(format: "%.2f MB", Double(clamped) / 1_048_576.0)
        }
        if clamped >= 1024 {
            return String(format: "%.0f KB", Double(clamped) / 1024.0)
        }
        return "\(clamped) B"
    }

    static func rateLabel(_ rate: Double) -> String {
        if abs(rate - rate.rounded()) < 0.01 {
            return String(format: "%.1fx", rate)
        }
        if abs(rate * 10 - (rate * 10).rounded()) < 0.01 {
            return String(format: "%.1fx", rate)
        }
        return String(format: "%.2fx", rate)
    }

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0xEDB8_8320
                } else {
                    crc >>= 1
                }
            }
        }
        return ~crc
    }

    static func hasValidWAVHeader(_ data: Data) -> Bool {
        guard data.count > 44 else { return false }
        let riff = String(bytes: data[0..<4], encoding: .ascii)
        let wave = String(bytes: data[8..<12], encoding: .ascii)
        return riff == "RIFF" && wave == "WAVE"
    }
}

// MARK: - Native WAV Audio Fixture Synthesizer

enum WakaAudioFixtureSynthesizer {
    struct AcousticSignature: Hashable {
        let key: String
        let baseFrequencyHz: Double
        let fifthRatio: Double
        let syllableRateHz: Double
        let warmthAmount: Double
        let includeBroadcastChime: Bool
        let sampleRate: Int
        let durationSeconds: Int
    }

    private static var fixtureDirectoryURL: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("WakaLocalAudioFixtures_v1", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func signatureForVoice(_ voice: VoiceProfile, chapterIndex: Int) -> AcousticSignature {
        let lowerRegion = voice.regionLabel.lowercased()
        let lowerId = voice.id.lowercased()
        let baseFreq: Double
        let syllableRate: Double
        let warmth: Double

        if lowerRegion.contains("nam") || lowerRegion.contains("sài gòn") || lowerId.contains("south") {
            baseFreq = 216.0 + Double(chapterIndex % 3) * 5.0
            syllableRate = 3.35
            warmth = 0.42
        } else if lowerRegion.contains("huế") || lowerRegion.contains("trung") || lowerId.contains("central") {
            baseFreq = 176.0 + Double(chapterIndex % 3) * 4.0
            syllableRate = 2.85
            warmth = 0.56
        } else {
            baseFreq = 196.0 + Double(chapterIndex % 3) * 4.5
            syllableRate = 3.10
            warmth = 0.48
        }

        let safeKey = sanitizedFilename("voice_\(voice.id)_ch\(chapterIndex % 4)")
        return AcousticSignature(
            key: safeKey,
            baseFrequencyHz: baseFreq,
            fifthRatio: 1.498,
            syllableRateHz: syllableRate,
            warmthAmount: warmth,
            includeBroadcastChime: false,
            sampleRate: 16_000,
            durationSeconds: 16
        )
    }

    static func signatureForPodcast(show: PodcastShow, episodeNumber: Int) -> AcousticSignature {
        let baseFreq = (show.isLiveFMStyle ? 208.0 : 185.0) + Double(episodeNumber % 4) * 6.0
        let safeKey = sanitizedFilename("podcast_\(show.id)_ep\(episodeNumber % 5)")
        return AcousticSignature(
            key: safeKey,
            baseFrequencyHz: baseFreq,
            fifthRatio: show.isLiveFMStyle ? 1.334 : 1.498,
            syllableRateHz: show.isLiveFMStyle ? 3.45 : 3.05,
            warmthAmount: 0.45,
            includeBroadcastChime: show.isLiveFMStyle,
            sampleRate: 16_000,
            durationSeconds: 16
        )
    }

    static func ensurePlayableFixtureURL(for signature: AcousticSignature) throws -> URL {
        let fileURL = fixtureDirectoryURL.appendingPathComponent("\(signature.key).wav")
        if FileManager.default.fileExists(atPath: fileURL.path),
           let existing = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]),
           WakaAudioFormat.hasValidWAVHeader(existing) {
            return fileURL
        }
        let wavData = synthesizeWAVData(signature: signature)
        try wavData.write(to: fileURL, options: .atomic)
        return fileURL
    }

    static func synthesizeOfflineChapterPackageData(bookID: String, chapter: AudioChapterItem, contentVersion: Int) -> Data {
        let seedHash = abs(bookID.hashValue ^ (chapter.index &* 7919) ^ (contentVersion &* 104_729))
        let baseFreq = 180.0 + Double(seedHash % 55)
        let signature = AcousticSignature(
            key: sanitizedFilename("offline_\(bookID)_v\(contentVersion)_ch\(chapter.index)"),
            baseFrequencyHz: baseFreq,
            fifthRatio: 1.498,
            syllableRateHz: 3.15,
            warmthAmount: 0.50,
            includeBroadcastChime: false,
            sampleRate: 8_000,
            durationSeconds: 12
        )
        return synthesizeWAVData(signature: signature)
    }

    static func synthesizeWAVData(signature: AcousticSignature) -> Data {
        let sampleRate = max(8_000, signature.sampleRate)
        let durationSec = max(4, signature.durationSeconds)
        let totalSamples = sampleRate * durationSec
        let pcmByteCount = totalSamples * 2
        var data = Data(capacity: 44 + pcmByteCount)

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendUInt32LE(&data, UInt32(36 + pcmByteCount))
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendUInt32LE(&data, 16)
        appendUInt16LE(&data, 1) // Linear PCM
        appendUInt16LE(&data, 1) // Mono
        appendUInt32LE(&data, UInt32(sampleRate))
        appendUInt32LE(&data, UInt32(sampleRate * 2))
        appendUInt16LE(&data, 2)
        appendUInt16LE(&data, 16)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendUInt32LE(&data, UInt32(pcmByteCount))

        let twoPi = Double.pi * 2.0
        let invRate = 1.0 / Double(sampleRate)
        let f0 = signature.baseFrequencyHz
        let fFifth = f0 * signature.fifthRatio
        let fOctave = f0 * 2.0
        let fadeSamples = min(sampleRate / 5, 2_400)

        var pcmSamples = [Int16](repeating: 0, count: totalSamples)
        for i in 0..<totalSamples {
            let t = Double(i) * invRate

            // Gentle spoken-sentence cadence: 3.2s sentence with 0.55s breath pause
            let sentencePhase = t.truncatingRemainder(dividingBy: 3.2)
            let breathGate: Double
            if sentencePhase < 2.65 {
                let edgeIn = min(1.0, sentencePhase / 0.12)
                let edgeOut = min(1.0, (2.65 - sentencePhase) / 0.18)
                breathGate = edgeIn * edgeOut
            } else {
                breathGate = 0.04
            }

            // Syllable envelope with natural tonal inflection
            let sylAngle = twoPi * signature.syllableRateHz * t
            let syllablePulse = 0.52 + 0.48 * sin(sylAngle)
            let pitchGlide = 1.0 + 0.025 * sin(twoPi * 0.62 * t) + 0.012 * cos(twoPi * 1.45 * t)

            let voiceFundamental = sin(twoPi * f0 * pitchGlide * t)
            let voiceHarmonic2 = sin(twoPi * (f0 * 2.0 * pitchGlide) * t) * signature.warmthAmount * 0.42
            let voiceHarmonic3 = sin(twoPi * (f0 * 3.0 * pitchGlide) * t) * 0.12
            let voiceSignal = (voiceFundamental + voiceHarmonic2 + voiceHarmonic3) * syllablePulse * breathGate * 0.17

            // Warm quiet ambient bed so narration fixture feels studio-recorded
            let padSignal = (
                sin(twoPi * (f0 * 0.5) * t) * 0.55 +
                sin(twoPi * (fFifth * 0.5) * t) * 0.30 +
                sin(twoPi * fOctave * t) * 0.08
            ) * 0.045

            // Optional soft FM station chime at the start of phrase cycle
            var chimeSignal = 0.0
            if signature.includeBroadcastChime {
                let cyclePos = t.truncatingRemainder(dividingBy: 8.0)
                if cyclePos < 0.45 {
                    let decay = exp(-cyclePos * 7.5)
                    chimeSignal = sin(twoPi * 587.33 * cyclePos) * decay * 0.11
                } else if cyclePos >= 0.45 && cyclePos < 0.95 {
                    let local = cyclePos - 0.45
                    let decay = exp(-local * 6.5)
                    chimeSignal = sin(twoPi * 880.0 * local) * decay * 0.09
                }
            }

            // Click-free loop boundary fade
            var boundaryEnvelope = 1.0
            if i < fadeSamples {
                boundaryEnvelope = Double(i) / Double(fadeSamples)
            } else if i > totalSamples - fadeSamples {
                boundaryEnvelope = Double(totalSamples - i) / Double(fadeSamples)
            }

            let combined = (voiceSignal + padSignal + chimeSignal) * boundaryEnvelope
            let clamped = max(-0.92, min(0.92, combined))
            pcmSamples[i] = Int16((clamped * 32_767.0).rounded()).littleEndian
        }

        pcmSamples.withUnsafeBytes { rawBuffer in
            if let baseAddress = rawBuffer.baseAddress {
                data.append(baseAddress.assumingMemoryBound(to: UInt8.self), count: rawBuffer.count)
            }
        }
        return data
    }

    private static func appendUInt32LE(_ data: inout Data, _ value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendUInt16LE(_ data: inout Data, _ value: UInt16) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func sanitizedFilename(_ input: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let scalars = input.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character("_") }
        return String(scalars)
    }
}

// MARK: - Audio, Offline & Podcast Persistence Models

enum WakaAudioSleepTimerPreset: String, CaseIterable, Identifiable, Codable {
    case off
    case quickTest10s
    case minutes5
    case minutes15
    case minutes30
    case minutes45
    case minutes60
    case endOfChapter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Tắt hẹn giờ"
        case .quickTest10s: return "10 giây (kiểm thử nhanh)"
        case .minutes5: return "5 phút"
        case .minutes15: return "15 phút"
        case .minutes30: return "30 phút"
        case .minutes45: return "45 phút"
        case .minutes60: return "60 phút"
        case .endOfChapter: return "Hết chương / tập hiện tại"
        }
    }

    var shortBadge: String {
        switch self {
        case .off: return "Hẹn giờ"
        case .quickTest10s: return "10s"
        case .minutes5: return "5p"
        case .minutes15: return "15p"
        case .minutes30: return "30p"
        case .minutes45: return "45p"
        case .minutes60: return "60p"
        case .endOfChapter: return "Hết chương"
        }
    }

    var durationSeconds: Double? {
        switch self {
        case .off, .endOfChapter: return nil
        case .quickTest10s: return 10
        case .minutes5: return 300
        case .minutes15: return 900
        case .minutes30: return 1_800
        case .minutes45: return 2_700
        case .minutes60: return 3_600
        }
    }
}

struct WakaAudiobookSavedCheckpoint: Codable, Equatable, Hashable {
    let bookID: String
    let accountID: String
    var chapterIndex: Int
    var positionSeconds: Double
    var durationSeconds: Double
    var playbackRate: Double
    var selectedVoiceID: String
    var savedAt: Date
}

struct WakaPodcastEpisodeProgress: Codable, Equatable, Identifiable, Hashable {
    var id: String { "\(accountID)::\(episodeID)" }
    let episodeID: String
    let showID: String
    let accountID: String
    var positionSeconds: Double
    var durationSeconds: Double
    var playbackRate: Double
    var isCompleted: Bool
    var updatedAt: Date

    var completionFraction: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(1.0, max(0.0, positionSeconds / durationSeconds))
    }
}

enum WakaAudioOfflinePackageStatus: String, Codable, Equatable {
    case notDownloaded
    case downloading
    case pausedPartial
    case completedVerified
    case incompleteCorrupted
    case failedInsufficientStorage
    case failedNetworkOffline

    var displayTitle: String {
        switch self {
        case .notDownloaded: return "Chưa tải ngoại tuyến"
        case .downloading: return "Đang tải về máy..."
        case .pausedPartial: return "Tạm dừng giữa chừng (chưa hoàn tất)"
        case .completedVerified: return "Đã tải & xác minh toàn vẹn"
        case .incompleteCorrupted: return "Thiếu hoặc hỏng tệp — chưa hoàn tất"
        case .failedInsufficientStorage: return "Tạm dừng do hết dung lượng"
        case .failedNetworkOffline: return "Tạm dừng do mất kết nối mạng"
        }
    }

    var isReadyForOfflinePlayback: Bool {
        self == .completedVerified
    }
}

struct WakaOfflineChapterManifestEntry: Codable, Equatable, Identifiable {
    var id: String { "\(chapterIndex)_\(fileName)" }
    let chapterIndex: Int
    let chapterTitle: String
    let isSampleFree: Bool
    let fileName: String
    let expectedBytes: Int64
    var downloadedBytes: Int64
    let expectedCRC32: UInt32
    var isVerifiedOnDisk: Bool
}

struct WakaAudioOfflineBookState: Codable, Equatable, Identifiable {
    var id: String { "\(accountID)::\(bookID)" }
    let bookID: String
    let accountID: String
    var bookTitle: String
    var bookAuthor: String
    var accessTier: BookAccessTier
    var installedVerifiedVersion: Int?
    var activeTargetVersion: Int
    var status: WakaAudioOfflinePackageStatus
    var progressFraction: Double
    var totalExpectedBytes: Int64
    var downloadedBytes: Int64
    var chapters: [WakaOfflineChapterManifestEntry]
    var statusDetailMessage: String
    var preservedPreviousVersionBanner: String?
    var updatedAt: Date

    var hasPlayableVerifiedPackage: Bool {
        if status == .completedVerified { return true }
        return installedVerifiedVersion != nil
    }
}

struct WakaAudioDiagnosticEvent: Codable, Equatable, Identifiable {
    let id: UUID
    let timestamp: Date
    let category: String
    let detail: String
}

// MARK: - Original Vietnamese Audio & Podcast Fixtures

enum WakaAudioSampleCatalog {
    static let speedPresets: [Double] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    static let fallbackVoices: [VoiceProfile] = [
        VoiceProfile(
            id: "vn_north_minh_khue",
            name: "Minh Khuê",
            regionLabel: "Giọng Hà Nội",
            toneDescription: "Truyền cảm, rõ chữ, nhịp đọc văn chương cân bằng",
            speedCalibration: 1.0
        ),
        VoiceProfile(
            id: "vn_south_gia_bao",
            name: "Gia Bảo",
            regionLabel: "Giọng Sài Gòn",
            toneDescription: "Ấm áp, gần gũi, phù hợp tản văn và kỹ năng sống",
            speedCalibration: 1.03
        ),
        VoiceProfile(
            id: "vn_central_ doan_trang",
            name: "Đoan Trang",
            regionLabel: "Giọng Huế",
            toneDescription: "Trầm lắng, sâu sắc, giàu chất thơ di sản",
            speedCalibration: 0.96
        )
    ]

    static let podcastShows: [PodcastShow] = [
        PodcastShow(
            id: "show_tram_doc_dem_fm",
            title: "Trạm Đọc Đêm FM 98.8",
            hostName: "Minh Khuê & Quốc Bảo",
            categoryLabel: "FM Đêm • Tản văn",
            description: "Khung giờ phát thanh đêm dành cho người yêu trang sách Việt, những lá thư phố cổ và giai điệu tĩnh lặng trước giờ nghỉ.",
            cover: CoverArtworkSpec(
                primaryHex: "#0E3B34",
                secondaryHex: "#13222E",
                accentHex: "#14C8AC",
                symbolName: "antenna.radiowaves.left.and.right",
                ornamentPattern: "waves",
                editionTag: "LIVE FM"
            ),
            isLiveFMStyle: true,
            episodes: [
                PodcastEpisode(
                    id: "ep_fm988_01",
                    showID: "show_tram_doc_dem_fm",
                    episodeNumber: 1,
                    title: "Tập 01: Ánh đèn vàng bên khung cửa sổ mùa thu",
                    summary: "Trò chuyện về thói quen đọc chậm 20 phút mỗi tối và cách một cuốn sổ tay nhỏ giữ lại ký ức của phố.",
                    durationSeconds: 390,
                    publishedLabel: "Phát sóng tối nay • 6 phút 30 giây"
                ),
                PodcastEpisode(
                    id: "ep_fm988_02",
                    showID: "show_tram_doc_dem_fm",
                    episodeNumber: 2,
                    title: "Tập 02: Những hiệu sách cũ nằm sâu trong ngõ nhỏ",
                    summary: "Hành trình ghé thăm các tiệm sách gia truyền từ Hà Nội vào Đà Lạt cùng tiếng mưa rơi trên mái ngói.",
                    durationSeconds: 465,
                    publishedLabel: "Thứ Sáu tuần trước • 7 phút 45 giây"
                ),
                PodcastEpisode(
                    id: "ep_fm988_03",
                    showID: "show_tram_doc_dem_fm",
                    episodeNumber: 3,
                    title: "Tập 03: Lá thư gửi người bạn chưa từng gặp mặt",
                    summary: "Đọc thư thính giả gửi về Trạm Đêm chia sẻ những trang sách đã nâng đỡ họ qua năm tháng nhiều biến động.",
                    durationSeconds: 510,
                    publishedLabel: "2 tuần trước • 8 phút 30 giây"
                )
            ]
        ),
        PodcastShow(
            id: "show_ca_phe_sach_tu_duy",
            title: "Cà Phê Sách & Tư Duy Bền Vững",
            hostName: "TS. Trần Hải Đăng",
            categoryLabel: "Kinh tế • Quản trị",
            description: "Phân tích súc tích những ý tưởng quản trị, tài chính cá nhân và năng suất thực tế cho độc giả trẻ Việt Nam.",
            cover: CoverArtworkSpec(
                primaryHex: "#1F2937",
                secondaryHex: "#0F5247",
                accentHex: "#F59E0B",
                symbolName: "cup.and.saucer.fill",
                ornamentPattern: "grid",
                editionTag: "PODCAST"
            ),
            isLiveFMStyle: false,
            episodes: [
                PodcastEpisode(
                    id: "ep_cafe_01",
                    showID: "show_ca_phe_sach_tu_duy",
                    episodeNumber: 1,
                    title: "Tập 01: Làm việc sâu giữa thời đại thông báo liên tục",
                    summary: "Ba nguyên tắc thiết kế khung giờ tập trung không bị gián đoạn cho kỹ sư, biên tập viên và người làm sáng tạo.",
                    durationSeconds: 540,
                    publishedLabel: "Mới cập nhật • 9 phút"
                ),
                PodcastEpisode(
                    id: "ep_cafe_02",
                    showID: "show_ca_phe_sach_tu_duy",
                    episodeNumber: 2,
                    title: "Tập 02: Quy tắc ba chiếc lọ tài chính cho gia đình trẻ",
                    summary: "Cách xây dựng quỹ dự phòng an tâm mà không đánh mất niềm vui học tập và trải nghiệm văn hóa.",
                    durationSeconds: 480,
                    publishedLabel: "5 ngày trước • 8 phút"
                ),
                PodcastEpisode(
                    id: "ep_cafe_03",
                    showID: "show_ca_phe_sach_tu_duy",
                    episodeNumber: 3,
                    title: "Tập 03: Đọc báo cáo kinh doanh như đọc một câu chuyện",
                    summary: "Giải mã các con số khô khan thành dòng chảy chiến lược dễ nhớ qua ví dụ doanh nghiệp bản địa.",
                    durationSeconds: 615,
                    publishedLabel: "12 ngày trước • 10 phút 15 giây"
                )
            ]
        ),
        PodcastShow(
            id: "show_di_san_thanh_am",
            title: "Di Sản Việt Qua Thanh Âm",
            hostName: "Nhà nghiên cứu Lan Phương",
            categoryLabel: "Lịch sử • Văn hóa",
            description: "Khám phá lịch sử làng nghề, kiến trúc đình chùa và âm nhạc dân gian Việt Nam qua lối kể chuyện sống động.",
            cover: CoverArtworkSpec(
                primaryHex: "#3B2314",
                secondaryHex: "#1B3B36",
                accentHex: "#F59E0B",
                symbolName: "building.columns.fill",
                ornamentPattern: "lotus",
                editionTag: "DI SẢN"
            ),
            isLiveFMStyle: false,
            episodes: [
                PodcastEpisode(
                    id: "ep_disan_01",
                    showID: "show_di_san_thanh_am",
                    episodeNumber: 1,
                    title: "Tập 01: Tiếng chuông chiều bên dòng Hương Giang",
                    summary: "Tìm hiểu không gian âm thanh cố đô Huế và nghệ thuật thưởng trà đọc thơ của người xưa.",
                    durationSeconds: 430,
                    publishedLabel: "Chủ Nhật • 7 phút 10 giây"
                ),
                PodcastEpisode(
                    id: "ep_disan_02",
                    showID: "show_di_san_thanh_am",
                    episodeNumber: 2,
                    title: "Tập 02: Nghề làm giấy dó và mộc bản khắc chữ",
                    summary: "Từ vỏ cây dó vùng Kinh Bắc đến những trang sách bền màu hàng thế kỷ trong kho thư tịch cổ.",
                    durationSeconds: 525,
                    publishedLabel: "Tuần trước • 8 phút 45 giây"
                )
            ]
        )
    ]

    static func resolvedChapters(for book: Book) -> [AudioChapterItem] {
        if !book.audioChapters.isEmpty {
            return book.audioChapters
        }
        if !book.chapters.isEmpty {
            return book.chapters.enumerated().map { offset, ch in
                let preview = ch.paragraphs.first?.text ?? book.synopsis
                return AudioChapterItem(
                    id: "\(book.id)_synth_audio_\(offset)",
                    index: offset,
                    title: ch.title,
                    durationSeconds: Double(max(ch.estimatedMinutes, 3)) * 60.0,
                    isSampleFree: ch.isSampleFree || offset < max(1, book.previewChapterCount),
                    transcriptPreview: preview
                )
            }
        }
        return [
            AudioChapterItem(
                id: "\(book.id)_synth_audio_0",
                index: 0,
                title: "Chương 1: Mở đầu — \(book.title)",
                durationSeconds: 240,
                isSampleFree: true,
                transcriptPreview: book.synopsis
            ),
            AudioChapterItem(
                id: "\(book.id)_synth_audio_1",
                index: 1,
                title: "Chương 2: Hành trình chiêm nghiệm",
                durationSeconds: 300,
                isSampleFree: book.accessTier == .free,
                transcriptPreview: "Nội dung sách nói bản địa hóa dành cho trải nghiệm nghe liên tục trên iPhone và iPad."
            )
        ]
    }

    static func resolvedVoices(for book: Book) -> [VoiceProfile] {
        book.availableVoices.isEmpty ? fallbackVoices : book.availableVoices
    }
}

// MARK: - F15 Offline Audio Package & Airplane Mode Manager

@MainActor
final class WakaOfflineAudioManager: ObservableObject {
    static let shared = WakaOfflineAudioManager()

    @Published private(set) var statesByKey: [String: WakaAudioOfflineBookState] = [:]
    @Published private(set) var isSystemNetworkReachable: Bool = true
    @Published var isAirplaneModeSimulated: Bool {
        didSet {
            UserDefaults.standard.set(isAirplaneModeSimulated, forKey: Self.airplaneDefaultsKey)
            handleConnectivityTransition()
        }
    }
    @Published var isLowStorageSimulated: Bool {
        didSet {
            UserDefaults.standard.set(isLowStorageSimulated, forKey: Self.lowStorageDefaultsKey)
        }
    }
    @Published private(set) var recentLogs: [WakaAudioDiagnosticEvent] = []

    private static let airplaneDefaultsKey = "waka.audio.f15.airplaneModeSimulated"
    private static let lowStorageDefaultsKey = "waka.audio.f15.lowStorageSimulated"
    private static let activeAccountDefaultsKey = "waka.activeAccountID"

    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.wakalocal.offline.netmonitor")
    private var activeTasks: [String: Task<Void, Never>] = [:]

    var isEffectivelyOnline: Bool {
        isSystemNetworkReachable && !isAirplaneModeSimulated
    }

    private init() {
        self.isAirplaneModeSimulated = UserDefaults.standard.bool(forKey: Self.airplaneDefaultsKey)
        self.isLowStorageSimulated = UserDefaults.standard.bool(forKey: Self.lowStorageDefaultsKey)
        loadPersistedIndexFromDisk()
        auditAllPackagesOnLaunch()
        startNetworkMonitor()
    }

    var currentAccountID: String {
        let stored = UserDefaults.standard.string(forKey: Self.activeAccountDefaultsKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let stored, !stored.isEmpty {
            return stored
        }
        return "account_primary"
    }

    private var rootOfflineDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("WakaLocalOfflineAudio_v1", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var indexFileURL: URL {
        rootOfflineDirectory.appendingPathComponent("offline_index_v1.json")
    }

    private func bookDirectory(accountID: String, bookID: String) -> URL {
        let safeAcc = sanitizePathSegment(accountID)
        let safeBook = sanitizePathSegment(bookID)
        return rootOfflineDirectory
            .appendingPathComponent(safeAcc, isDirectory: true)
            .appendingPathComponent(safeBook, isDirectory: true)
    }

    private func versionDirectory(accountID: String, bookID: String, version: Int, isStaging: Bool) -> URL {
        let folder = isStaging ? "staging_v\(version)" : "v\(version)"
        return bookDirectory(accountID: accountID, bookID: bookID).appendingPathComponent(folder, isDirectory: true)
    }

    func stateKey(bookID: String, accountID: String? = nil) -> String {
        let acc = accountID ?? currentAccountID
        return "\(acc)::\(bookID)"
    }

    func state(for book: Book, accountID: String? = nil) -> WakaAudioOfflineBookState {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        if let existing = statesByKey[key] {
            return existing
        }
        let chapters = buildExpectedManifest(for: book, contentVersion: book.contentVersion)
        let totalBytes = chapters.reduce(Int64(0)) { $0 + $1.expectedBytes }
        return WakaAudioOfflineBookState(
            bookID: book.id,
            accountID: acc,
            bookTitle: book.title,
            bookAuthor: book.author,
            accessTier: book.accessTier,
            installedVerifiedVersion: nil,
            activeTargetVersion: book.contentVersion,
            status: .notDownloaded,
            progressFraction: 0,
            totalExpectedBytes: totalBytes,
            downloadedBytes: 0,
            chapters: chapters,
            statusDetailMessage: "Chưa tải về thiết bị.",
            preservedPreviousVersionBanner: nil,
            updatedAt: Date()
        )
    }

    func allStatesForAccount(_ accountID: String? = nil) -> [WakaAudioOfflineBookState] {
        let acc = accountID ?? currentAccountID
        return statesByKey.values
            .filter { $0.accountID == acc }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func verifiedOfflineAudioURL(for book: Book, chapterIndex: Int, accountID: String? = nil) -> URL? {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        guard let current = statesByKey[key],
              let verifiedVersion = current.installedVerifiedVersion else {
            return nil
        }

        let dir = versionDirectory(accountID: acc, bookID: book.id, version: verifiedVersion, isStaging: false)
        let fileURL = dir.appendingPathComponent("chapter_\(chapterIndex).wav")
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let fileData = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]),
              WakaAudioFormat.hasValidWAVHeader(fileData) else {
            _ = verifyPackageOnDisk(for: book, accountID: acc)
            return nil
        }

        let entries = current.activeTargetVersion == verifiedVersion && !current.chapters.isEmpty
            ? current.chapters
            : buildExpectedManifest(for: book, contentVersion: verifiedVersion)
        guard let entry = entries.first(where: { $0.chapterIndex == chapterIndex }),
              Int64(fileData.count) == entry.expectedBytes,
              WakaAudioFormat.crc32(fileData) == entry.expectedCRC32 else { return nil }
        return fileURL
    }

    func startDownload(
        for book: Book,
        accountID: String? = nil,
        stopAtFraction: Double? = nil
    ) {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        activeTasks[key]?.cancel()

        var record = state(for: book, accountID: acc)
        if let installed = record.installedVerifiedVersion,
           installed >= book.contentVersion, record.status == .completedVerified {
            activeTasks[key] = nil
            return
        }

        if record.chapters.isEmpty || record.activeTargetVersion != book.contentVersion {
            record.chapters = buildExpectedManifest(for: book, contentVersion: book.contentVersion)
            record.activeTargetVersion = book.contentVersion
            record.totalExpectedBytes = record.chapters.reduce(Int64(0)) { $0 + $1.expectedBytes }
        }

        statesByKey[key] = record
        persistIndexToDisk()
        runTransferTask(
            book: book,
            accountID: acc,
            targetVersion: record.activeTargetVersion,
            isVersionUpdateStaging: record.installedVerifiedVersion != nil && record.installedVerifiedVersion != record.activeTargetVersion,
            stopAtFraction: stopAtFraction,
            simulateMidUpdateFailure: false
        )
    }

    func resumeDownload(for book: Book, accountID: String? = nil) {
        let acc = accountID ?? currentAccountID
        let record = state(for: book, accountID: acc)
        runTransferTask(
            book: book,
            accountID: acc,
            targetVersion: record.activeTargetVersion,
            isVersionUpdateStaging: record.installedVerifiedVersion != nil && record.installedVerifiedVersion != record.activeTargetVersion,
            stopAtFraction: nil,
            simulateMidUpdateFailure: false
        )
    }

    func pauseActiveDownload(for book: Book, accountID: String? = nil) {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        activeTasks[key]?.cancel()
        activeTasks[key] = nil

        guard var record = statesByKey[key] else { return }
        if record.status == .downloading {
            record.status = .pausedPartial
            let pct = Int((record.progressFraction * 100).rounded())
            record.statusDetailMessage = "Đã tạm dừng ở \(pct)%. Dữ liệu tạm được giữ để tải tiếp."
            record.updatedAt = Date()
            statesByKey[key] = record
            persistIndexToDisk()
            appendLog(category: "F15 • Tạm dừng", detail: "\(book.title): tạm dừng ở \(pct)%")
        }
    }

    func attemptVersionUpdate(
        for book: Book,
        accountID: String? = nil,
        simulateFailureAtHalfway: Bool
    ) {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        activeTasks[key]?.cancel()

        let current = state(for: book, accountID: acc)
        let baseInstalled = current.installedVerifiedVersion ?? book.contentVersion
        let nextVersion = baseInstalled + 1

        var updated = current
        updated.activeTargetVersion = nextVersion
        updated.chapters = buildExpectedManifest(for: book, contentVersion: nextVersion)
        updated.totalExpectedBytes = updated.chapters.reduce(Int64(0)) { $0 + $1.expectedBytes }
        statesByKey[key] = updated
        persistIndexToDisk()

        runTransferTask(
            book: book,
            accountID: acc,
            targetVersion: nextVersion,
            isVersionUpdateStaging: current.installedVerifiedVersion != nil,
            stopAtFraction: nil,
            simulateMidUpdateFailure: simulateFailureAtHalfway
        )
    }

    @discardableResult
    func verifyPackageOnDisk(for book: Book, accountID: String? = nil) -> Bool {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        guard var record = statesByKey[key] else { return false }

        let versionToVerify = record.installedVerifiedVersion ?? record.activeTargetVersion
        let hasPendingStagedUpdate = record.installedVerifiedVersion != nil
            && record.activeTargetVersion != versionToVerify
        let dir = versionDirectory(accountID: acc, bookID: book.id, version: versionToVerify, isStaging: false)
        let expectedChapters = buildExpectedManifest(for: book, contentVersion: versionToVerify)

        var allValid = !expectedChapters.isEmpty
        var verifiedBytes: Int64 = 0
        var refreshedEntries: [WakaOfflineChapterManifestEntry] = []

        for var entry in expectedChapters {
            let fileURL = dir.appendingPathComponent(entry.fileName)
            if FileManager.default.fileExists(atPath: fileURL.path),
               let data = try? Data(contentsOf: fileURL),
               Int64(data.count) == entry.expectedBytes,
               WakaAudioFormat.hasValidWAVHeader(data),
               WakaAudioFormat.crc32(data) == entry.expectedCRC32 {
                entry.downloadedBytes = Int64(data.count)
                entry.isVerifiedOnDisk = true
                verifiedBytes += Int64(data.count)
            } else {
                let partialURL = dir.appendingPathComponent("\(entry.fileName).part")
                let partialCount = (try? FileManager.default.attributesOfItem(atPath: partialURL.path)[.size] as? Int64) ?? 0
                entry.downloadedBytes = min(partialCount, entry.expectedBytes)
                entry.isVerifiedOnDisk = false
                verifiedBytes += entry.downloadedBytes
                allValid = false
            }
            refreshedEntries.append(entry)
        }

        if hasPendingStagedUpdate {
            if !allValid {
                record.installedVerifiedVersion = nil
                record.preservedPreviousVersionBanner = nil
                appendLog(category: "F15 • Toàn vẹn", detail: "\(book.title): bản đã cài v\(versionToVerify) bị thiếu/hỏng — thu hồi.")
            }
            record.updatedAt = Date()
            statesByKey[key] = record
            persistIndexToDisk()
            return allValid
        }

        let totalExpected = max(Int64(1), refreshedEntries.reduce(Int64(0)) { $0 + $1.expectedBytes })
        record.chapters = refreshedEntries
        record.totalExpectedBytes = totalExpected
        record.downloadedBytes = min(totalExpected, verifiedBytes)
        record.progressFraction = min(1.0, Double(record.downloadedBytes) / Double(totalExpected))
        record.updatedAt = Date()

        if allValid {
            record.installedVerifiedVersion = versionToVerify
            record.activeTargetVersion = versionToVerify
            record.status = .completedVerified
            record.progressFraction = 1.0
            record.statusDetailMessage = "Đã xác minh đủ \(refreshedEntries.count) tệp chương (v\(versionToVerify), CRC32 hợp lệ)."
        } else {
            if record.installedVerifiedVersion == versionToVerify {
                record.installedVerifiedVersion = nil
                record.preservedPreviousVersionBanner = nil
            }
            if record.status == .completedVerified {
                record.status = .incompleteCorrupted
                record.statusDetailMessage = "Phát hiện tệp chương bị thiếu hoặc hỏng — không công nhận hoàn tất. Nhấn Tải tiếp để khôi phục."
                appendLog(category: "F15 • Toàn vẹn", detail: "\(book.title): phát hiện thiếu tệp, thu hồi trạng thái hoàn tất.")
            }
        }

        statesByKey[key] = record
        persistIndexToDisk()
        return allValid
    }

    func simulateMissingChapterFile(for book: Book, accountID: String? = nil) {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        guard let record = statesByKey[key], let victim = record.chapters.last else { return }
        let targetVer = record.installedVerifiedVersion ?? record.activeTargetVersion
        let dir = versionDirectory(accountID: acc, bookID: book.id, version: targetVer, isStaging: false)
        let victimURL = dir.appendingPathComponent(victim.fileName)
        try? FileManager.default.removeItem(at: victimURL)
        appendLog(category: "F15 • Kiểm thử lỗi", detail: "Đã xóa thử \(victim.fileName) để kiểm tra phát hiện thiếu tệp.")
        _ = verifyPackageOnDisk(for: book, accountID: acc)
    }

    func simulateAppCloseAndRelaunchReload() {
        for (_, task) in activeTasks {
            task.cancel()
        }
        activeTasks.removeAll()
        for key in statesByKey.keys {
            if statesByKey[key]?.status == .downloading {
                statesByKey[key]?.status = .pausedPartial
                let pct = Int(((statesByKey[key]?.progressFraction ?? 0) * 100).rounded())
                statesByKey[key]?.statusDetailMessage = "Phiên tải bị ngắt khi đóng ứng dụng ở \(pct)%. Có thể Tải tiếp."
            }
        }
        persistIndexToDisk()
        statesByKey.removeAll()
        loadPersistedIndexFromDisk()
        auditAllPackagesOnLaunch()
        appendLog(
            category: "F15 • Khởi động lại",
            detail: "Đã nạp lại trạng thái tải từ ổ đĩa (Chế độ máy bay: \(isAirplaneModeSimulated ? "BẬT" : "TẮT"))."
        )
    }

    func deleteDownloadedPackage(for book: Book, accountID: String? = nil) {
        let acc = accountID ?? currentAccountID
        let key = stateKey(bookID: book.id, accountID: acc)
        activeTasks[key]?.cancel()
        activeTasks[key] = nil

        let dir = bookDirectory(accountID: acc, bookID: book.id)
        try? FileManager.default.removeItem(at: dir)
        statesByKey.removeValue(forKey: key)
        persistIndexToDisk()
        appendLog(category: "F15 • Xóa bản tải", detail: "Đã xóa gói âm thanh ngoại tuyến của '\(book.title)' (giữ nguyên ghi chú & tiến độ nghe).")
    }

    // MARK: Private Transfer Pipeline

    private func runTransferTask(
        book: Book,
        accountID: String,
        targetVersion: Int,
        isVersionUpdateStaging: Bool,
        stopAtFraction: Double?,
        simulateMidUpdateFailure: Bool
    ) {
        let key = stateKey(bookID: book.id, accountID: accountID)
        activeTasks[key]?.cancel()
        activeTasks[key] = nil

        guard isEffectivelyOnline else {
            var current = state(for: book, accountID: accountID)
            current.status = .failedNetworkOffline
            if let oldVer = current.installedVerifiedVersion {
                current.preservedPreviousVersionBanner = "Đang ngoại tuyến — vẫn giữ nguyên bản tải v\(oldVer) để nghe."
                current.statusDetailMessage = "Không có mạng để tải v\(targetVersion). Bản v\(oldVer) vẫn sẵn sàng."
            } else {
                current.statusDetailMessage = "Không thể tải khi đang bật Chế độ máy bay hoặc mất mạng."
            }
            current.updatedAt = Date()
            statesByKey[key] = current
            persistIndexToDisk()
            appendLog(category: "F15 • Ngoại tuyến", detail: "Từ chối tải '\(book.title)' vì đang ngoại tuyến.")
            return
        }

        let targetDir = versionDirectory(
            accountID: accountID,
            bookID: book.id,
            version: targetVersion,
            isStaging: isVersionUpdateStaging
        )
        try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)

        let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
        let payloads: [(AudioChapterItem, Data, UInt32)] = chapters.map { ch in
            let data = WakaAudioFixtureSynthesizer.synthesizeOfflineChapterPackageData(
                bookID: book.id,
                chapter: ch,
                contentVersion: targetVersion
            )
            return (ch, data, WakaAudioFormat.crc32(data))
        }

        let totalBytes = max(Int64(1), payloads.reduce(Int64(0)) { $0 + Int64($1.1.count) })

        // Inspect existing bytes on disk so Resume continues from actual offset
        var initialManifest: [WakaOfflineChapterManifestEntry] = []
        var alreadyOnDisk: Int64 = 0

        for (ch, payloadData, crc) in payloads {
            let fileName = "chapter_\(ch.index).wav"
            let finalURL = targetDir.appendingPathComponent(fileName)
            let partURL = targetDir.appendingPathComponent("\(fileName).part")
            let expectedLen = Int64(payloadData.count)

            var existingBytes: Int64 = 0
            var verified = false

            if FileManager.default.fileExists(atPath: finalURL.path),
               let diskData = try? Data(contentsOf: finalURL),
               Int64(diskData.count) == expectedLen,
               WakaAudioFormat.crc32(diskData) == crc {
                existingBytes = expectedLen
                verified = true
            } else if FileManager.default.fileExists(atPath: partURL.path),
                      let partData = try? Data(contentsOf: partURL) {
                existingBytes = min(expectedLen, Int64(partData.count))
            }

            alreadyOnDisk += existingBytes
            initialManifest.append(
                WakaOfflineChapterManifestEntry(
                    chapterIndex: ch.index,
                    chapterTitle: ch.title,
                    isSampleFree: ch.isSampleFree,
                    fileName: fileName,
                    expectedBytes: expectedLen,
                    downloadedBytes: existingBytes,
                    expectedCRC32: crc,
                    isVerifiedOnDisk: verified
                )
            )
        }

        var startingState = state(for: book, accountID: accountID)
        startingState.activeTargetVersion = targetVersion
        startingState.status = .downloading
        startingState.chapters = initialManifest
        startingState.totalExpectedBytes = totalBytes
        startingState.downloadedBytes = alreadyOnDisk
        startingState.progressFraction = min(0.99, Double(alreadyOnDisk) / Double(totalBytes))
        startingState.statusDetailMessage = alreadyOnDisk > 0
            ? "Đang tải tiếp từ \(Int((startingState.progressFraction * 100).rounded()))%..."
            : "Đang tải gói âm thanh v\(targetVersion)..."
        if !isVersionUpdateStaging {
            startingState.preservedPreviousVersionBanner = nil
        }
        startingState.updatedAt = Date()
        statesByKey[key] = startingState
        persistIndexToDisk()

        let stopByteLimit: Int64? = stopAtFraction.map { frac in
            Int64((Double(totalBytes) * min(0.98, max(0.05, frac))).rounded())
        }
        let failureByteLimit: Int64? = simulateMidUpdateFailure
            ? Int64((Double(totalBytes) * 0.55).rounded())
            : nil

        activeTasks[key] = Task { [weak self] in
            guard let self else { return }
            let chunkSize = max(4_096, Int(totalBytes / 24))
            var cumulativeBytes = alreadyOnDisk

            for idx in payloads.indices {
                if Task.isCancelled { return }
                let (_, fullData, expectedCRC) = payloads[idx]
                let fileName = initialManifest[idx].fileName
                let finalURL = targetDir.appendingPathComponent(fileName)
                let partURL = targetDir.appendingPathComponent("\(fileName).part")

                if initialManifest[idx].isVerifiedOnDisk {
                    continue
                }

                var offset = Int(initialManifest[idx].downloadedBytes)
                var workingBuffer = Data()
                if offset > 0, let existingPart = try? Data(contentsOf: partURL) {
                    workingBuffer = existingPart.prefix(offset)
                } else {
                    offset = 0
                }

                while offset < fullData.count {
                    if Task.isCancelled { return }

                    if !self.isEffectivelyOnline {
                        self.handleTransferFailure(
                            key: key,
                            bookTitle: book.title,
                            targetVersion: targetVersion,
                            stagingDir: isVersionUpdateStaging ? targetDir : nil,
                            status: .failedNetworkOffline,
                            reason: "Mất kết nối mạng trong lúc tải ở \(Int((Double(cumulativeBytes) / Double(totalBytes) * 100).rounded()))%."
                        )
                        return
                    }

                    if !self.hasSufficientDiskCapacity(neededBytes: totalBytes - cumulativeBytes) {
                        self.handleTransferFailure(
                            key: key,
                            bookTitle: book.title,
                            targetVersion: targetVersion,
                            stagingDir: isVersionUpdateStaging ? targetDir : nil,
                            status: .failedInsufficientStorage,
                            reason: "Hết dung lượng bộ nhớ thiết bị — dừng an toàn để không ghi tệp lỗi."
                        )
                        return
                    }

                    if let failureByteLimit, cumulativeBytes >= failureByteLimit {
                        self.handleTransferFailure(
                            key: key,
                            bookTitle: book.title,
                            targetVersion: targetVersion,
                            stagingDir: isVersionUpdateStaging ? targetDir : nil,
                            status: .failedNetworkOffline,
                            reason: "Cập nhật gói v\(targetVersion) bị lỗi giữa chừng (55%)."
                        )
                        return
                    }

                    if let stopByteLimit, cumulativeBytes >= stopByteLimit {
                        try? workingBuffer.write(to: partURL, options: .atomic)
                        let pct = Int(((stopAtFraction ?? (Double(cumulativeBytes) / Double(totalBytes))) * 100).rounded())
                        if var paused = self.statesByKey[key] {
                            paused.status = .pausedPartial
                            paused.downloadedBytes = cumulativeBytes
                            paused.progressFraction = Double(cumulativeBytes) / Double(totalBytes)
                            paused.statusDetailMessage = "Đã ngắt tải tại \(pct)% (chưa đủ tệp — không báo hoàn tất). Nhấn Tải tiếp để hoàn thành."
                            paused.updatedAt = Date()
                            self.statesByKey[key] = paused
                            self.persistIndexToDisk()
                        }
                        self.appendLog(category: "F15 • Ngắt tải", detail: "\(book.title): dừng tại mốc \(pct)% theo yêu cầu.")
                        self.activeTasks[key] = nil
                        return
                    }

                    var step = min(chunkSize, fullData.count - offset)
                    if let stopByteLimit {
                        let remainToStop = Int(max(Int64(1), stopByteLimit - cumulativeBytes))
                        step = min(step, remainToStop)
                    }

                    let slice = fullData[offset..<(offset + step)]
                    workingBuffer.append(slice)
                    offset += step
                    cumulativeBytes += Int64(step)

                    try? workingBuffer.write(to: partURL, options: .atomic)

                    if var live = self.statesByKey[key] {
                        live.downloadedBytes = min(totalBytes, cumulativeBytes)
                        live.progressFraction = min(0.99, Double(live.downloadedBytes) / Double(totalBytes))
                        if idx < live.chapters.count {
                            live.chapters[idx].downloadedBytes = Int64(offset)
                        }
                        let pct = Int((live.progressFraction * 100).rounded())
                        live.statusDetailMessage = "Đang tải chương \(idx + 1)/\(payloads.count) (\(pct)%)..."
                        live.updatedAt = Date()
                        self.statesByKey[key] = live
                    }

                    try? await Task.sleep(nanoseconds: 42_000_000)
                }

                // Finalize chapter file only after CRC32 check passes
                guard WakaAudioFormat.crc32(workingBuffer) == expectedCRC,
                      WakaAudioFormat.hasValidWAVHeader(workingBuffer) else {
                    self.handleTransferFailure(
                        key: key,
                        bookTitle: book.title,
                        targetVersion: targetVersion,
                        stagingDir: isVersionUpdateStaging ? targetDir : nil,
                        status: .incompleteCorrupted,
                        reason: "Sai lệch mã kiểm tra CRC32 ở chương \(idx + 1)."
                    )
                    return
                }

                try? workingBuffer.write(to: finalURL, options: .atomic)
                try? FileManager.default.removeItem(at: partURL)

                if var live = self.statesByKey[key], idx < live.chapters.count {
                    live.chapters[idx].downloadedBytes = Int64(fullData.count)
                    live.chapters[idx].isVerifiedOnDisk = true
                    self.statesByKey[key] = live
                    self.persistIndexToDisk()
                }
            }

            // Promote staged update atomically if needed
            let finalVersionDir = self.versionDirectory(
                accountID: accountID,
                bookID: book.id,
                version: targetVersion,
                isStaging: false
            )
            if isVersionUpdateStaging {
                try? FileManager.default.removeItem(at: finalVersionDir)
                try? FileManager.default.moveItem(at: targetDir, to: finalVersionDir)
            }

            if var completed = self.statesByKey[key] {
                let previousInstalled = completed.installedVerifiedVersion
                completed.installedVerifiedVersion = targetVersion
                completed.activeTargetVersion = targetVersion
                completed.preservedPreviousVersionBanner = nil
                self.statesByKey[key] = completed
                let verifiedOK = self.verifyPackageOnDisk(for: book, accountID: accountID)
                if verifiedOK, let previousInstalled, previousInstalled != targetVersion {
                    let oldDir = self.versionDirectory(
                        accountID: accountID,
                        bookID: book.id,
                        version: previousInstalled,
                        isStaging: false
                    )
                    try? FileManager.default.removeItem(at: oldDir)
                }
                self.appendLog(
                    category: "F15 • Hoàn tất",
                    detail: "\(book.title): xác minh thành công gói ngoại tuyến v\(targetVersion)."
                )
            }
            self.activeTasks[key] = nil
        }
    }

    private func handleTransferFailure(
        key: String,
        bookTitle: String,
        targetVersion: Int,
        stagingDir: URL?,
        status: WakaAudioOfflinePackageStatus,
        reason: String
    ) {
        if let stagingDir {
            try? FileManager.default.removeItem(at: stagingDir)
        }
        if var record = statesByKey[key] {
            if let oldVerified = record.installedVerifiedVersion {
                record.status = .completedVerified
                record.activeTargetVersion = oldVerified
                record.progressFraction = 1.0
                record.preservedPreviousVersionBanner = "\(reason) Đã giữ nguyên bản cũ v\(oldVerified) đã xác minh để tiếp tục nghe ngoại tuyến."
                record.statusDetailMessage = "Đang dùng bản tải v\(oldVerified) an toàn (bản cập nhật v\(targetVersion) lỗi đã được hủy bỏ)."
                appendLog(
                    category: "F15 • Giữ bản cũ",
                    detail: "\(bookTitle): cập nhật v\(targetVersion) lỗi -> bảo toàn bản v\(oldVerified)."
                )
            } else {
                record.status = status
                record.statusDetailMessage = reason
                appendLog(category: "F15 • Tạm dừng/Lỗi", detail: "\(bookTitle): \(reason)")
            }
            record.updatedAt = Date()
            statesByKey[key] = record
            persistIndexToDisk()
        }
        activeTasks[key] = nil
    }

    private func hasSufficientDiskCapacity(neededBytes: Int64) -> Bool {
        if isLowStorageSimulated {
            return false
        }
        let probeURL = rootOfflineDirectory
        if let values = try? probeURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let available = values.volumeAvailableCapacityForImportantUsage {
            return available > max(neededBytes + 2_097_152, 4_194_304)
        }
        return true
    }

    private func buildExpectedManifest(for book: Book, contentVersion: Int) -> [WakaOfflineChapterManifestEntry] {
        let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
        return chapters.map { ch in
            let data = WakaAudioFixtureSynthesizer.synthesizeOfflineChapterPackageData(
                bookID: book.id,
                chapter: ch,
                contentVersion: contentVersion
            )
            return WakaOfflineChapterManifestEntry(
                chapterIndex: ch.index,
                chapterTitle: ch.title,
                isSampleFree: ch.isSampleFree,
                fileName: "chapter_\(ch.index).wav",
                expectedBytes: Int64(data.count),
                downloadedBytes: 0,
                expectedCRC32: WakaAudioFormat.crc32(data),
                isVerifiedOnDisk: false
            )
        }
    }

    private func auditAllPackagesOnLaunch() {
        for (key, var record) in statesByKey {
            if record.status == .downloading {
                record.status = .pausedPartial
                let pct = Int((record.progressFraction * 100).rounded())
                record.statusDetailMessage = "Tạm dừng ở \(pct)% trước khi đóng ứng dụng. Sẵn sàng Tải tiếp."
            }

            if let ver = record.installedVerifiedVersion {
                let dir = versionDirectory(accountID: record.accountID, bookID: record.bookID, version: ver, isStaging: false)
                var intact = !record.chapters.isEmpty
                for idx in record.chapters.indices {
                    let entry = record.chapters[idx]
                    let fileURL = dir.appendingPathComponent(entry.fileName)
                    if let data = try? Data(contentsOf: fileURL),
                       Int64(data.count) == entry.expectedBytes,
                       WakaAudioFormat.hasValidWAVHeader(data),
                       WakaAudioFormat.crc32(data) == entry.expectedCRC32 {
                        record.chapters[idx].isVerifiedOnDisk = true
                        record.chapters[idx].downloadedBytes = Int64(data.count)
                    } else {
                        record.chapters[idx].isVerifiedOnDisk = false
                        intact = false
                    }
                }
                if !intact {
                    record.installedVerifiedVersion = nil
                    record.status = .incompleteCorrupted
                    record.statusDetailMessage = "Tệp ngoại tuyến trên đĩa bị thiếu khi kiểm tra khởi động — không báo hoàn tất."
                }
            }
            statesByKey[key] = record
        }
        persistIndexToDisk()
    }

    private func startNetworkMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let reachable = (path.status == .satisfied)
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isSystemNetworkReachable != reachable {
                    self.isSystemNetworkReachable = reachable
                    self.handleConnectivityTransition()
                }
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }

    private func handleConnectivityTransition() {
        if !isEffectivelyOnline {
            for (key, task) in activeTasks {
                task.cancel()
                if var record = statesByKey[key], record.status == .downloading {
                    if let oldVer = record.installedVerifiedVersion {
                        record.status = .completedVerified
                        record.activeTargetVersion = oldVer
                        record.preservedPreviousVersionBanner = "Chuyển sang Chế độ máy bay khi đang cập nhật — giữ nguyên bản v\(oldVer)."
                    } else {
                        record.status = .failedNetworkOffline
                        let pct = Int((record.progressFraction * 100).rounded())
                        record.statusDetailMessage = "Đã bật Chế độ máy bay / mất mạng ở \(pct)%. Tắt máy bay để Tải tiếp."
                    }
                    statesByKey[key] = record
                }
            }
            activeTasks.removeAll()
            persistIndexToDisk()
        }
    }

    private func persistIndexToDisk() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let encoded = try? encoder.encode(statesByKey) {
            try? encoded.write(to: indexFileURL, options: .atomic)
        }
    }

    private func loadPersistedIndexFromDisk() {
        guard let data = try? Data(contentsOf: indexFileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([String: WakaAudioOfflineBookState].self, from: data) {
            statesByKey = decoded
        }
    }

    private func appendLog(category: String, detail: String) {
        let event = WakaAudioDiagnosticEvent(id: UUID(), timestamp: Date(), category: category, detail: detail)
        recentLogs.insert(event, at: 0)
        if recentLogs.count > 30 {
            recentLogs.removeLast(recentLogs.count - 30)
        }
    }

    private func sanitizePathSegment(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        let chars = text.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character("_") }
        return chars.isEmpty ? "default" : String(chars)
    }
}

// MARK: - AVAudioPlayer Delegate Proxy

private final class WakaAudioPlayerDelegateProxy: NSObject, AVAudioPlayerDelegate {
    let generation: UInt64
    let onFinish: @Sendable (UInt64, Bool) -> Void

    init(generation: UInt64, onFinish: @escaping @Sendable (UInt64, Bool) -> Void) {
        self.generation = generation
        self.onFinish = onFinish
        super.init()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        onFinish(generation, flag)
    }
}

// MARK: - Unified Native Audio Engine (F13, F14, F18)

@MainActor
final class WakaAudioEngine: ObservableObject {
    static let shared = WakaAudioEngine()

    @Published private(set) var activeSourceKind: AudioSourceKind?
    @Published private(set) var activeBook: Book?
    @Published private(set) var activePodcastShow: PodcastShow?
    @Published private(set) var activePodcastEpisode: PodcastEpisode?

    @Published private(set) var currentChapterIndex: Int = 0
    @Published private(set) var currentSeconds: Double = 0
    @Published private(set) var durationSeconds: Double = 0
    @Published private(set) var playbackRate: Double = 1.0
    @Published private(set) var selectedVoice: VoiceProfile = WakaAudioSampleCatalog.fallbackVoices[0]

    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isPausedByUser: Bool = true
    @Published private(set) var isPlayingFromVerifiedOfflineFile: Bool = false

    @Published private(set) var sleepTimerPreset: WakaAudioSleepTimerPreset = .off
    @Published private(set) var sleepTimerRemainingSeconds: Double?

    @Published var simulatedRoleState: AccountRoleState = .vipMember
    @Published private(set) var activeAccountID: String = "account_primary"

    @Published private(set) var statusBannerMessage: String?
    @Published private(set) var lastRestorePrecisionNote: String?
    @Published private(set) var lastAudiobookContext: Book?
    @Published private(set) var lastPodcastContext: (show: PodcastShow, episode: PodcastEpisode)?
    @Published private(set) var diagnosticEvents: [WakaAudioDiagnosticEvent] = []

    @Published private(set) var audiobookCheckpoints: [String: WakaAudiobookSavedCheckpoint] = [:]
    @Published private(set) var podcastProgressByKey: [String: WakaPodcastEpisodeProgress] = [:]

    private var hardwarePlayer: AVAudioPlayer?
    private var delegateProxy: WakaAudioPlayerDelegateProxy?
    private var playbackGeneration: UInt64 = 0
    private var heartbeatTimer: Timer?
    private var lastTickUptime: TimeInterval?
    private var lastCheckpointSaveUptime: TimeInterval = 0
    private var sleepTimerEndDate: Date?
    private var interruptionGate = AudioInterruptionGate()
    private var artworkCache: [String: MPMediaItemArtwork] = [:]
    private var notificationTokens: [NSObjectProtocol] = []
    private var remoteCommandsConfigured: Bool = false

    private struct PersistedStoreEnvelope: Codable {
        var audiobookCheckpoints: [String: WakaAudiobookSavedCheckpoint]
        var podcastProgressByKey: [String: WakaPodcastEpisodeProgress]
    }

    private var persistenceFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("WakaLocalAudioState_v1", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("playback_checkpoints_v1.json")
    }

    private init() {
        if let storedAcc = UserDefaults.standard.string(forKey: "waka.activeAccountID"),
           !storedAcc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.activeAccountID = storedAcc
        }
        loadPersistedState()
        configureAudioSession()
        configureRemoteCommandsIfNeeded()
        installSystemObservers()
        startHeartbeatLoop()
    }

    // MARK: Computed Metadata for Unified Session (Full, Mini, Lock Screen)

    var hasActiveSession: Bool {
        activeSourceKind != nil
    }

    var displayPrimaryTitle: String {
        switch activeSourceKind {
        case .audiobook:
            return activeBook?.title ?? "Sách nói Waka"
        case .podcastEpisode:
            return activePodcastEpisode?.title ?? "Podcast & FM"
        case .none:
            return "Chưa có phiên phát"
        }
    }

    var displaySecondarySubtitle: String {
        switch activeSourceKind {
        case .audiobook:
            if let book = activeBook {
                let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
                let chapterTitle = chapters.indices.contains(currentChapterIndex)
                    ? chapters[currentChapterIndex].title
                    : "Chương \(currentChapterIndex + 1)"
                return "\(chapterTitle) • Giọng \(selectedVoice.name)"
            }
            return "Sách nói"
        case .podcastEpisode:
            if let show = activePodcastShow {
                return "\(show.title) • \(show.hostName)"
            }
            return "Podcast & FM"
        case .none:
            return ""
        }
    }

    var displayCoverSpec: CoverArtworkSpec {
        switch activeSourceKind {
        case .audiobook:
            return activeBook?.cover ?? CoverArtworkSpec(
                primaryHex: "#0A7B6A",
                secondaryHex: "#181818",
                accentHex: "#14C8AC",
                symbolName: "headphones",
                ornamentPattern: "waves",
                editionTag: "AUDIO"
            )
        case .podcastEpisode:
            return activePodcastShow?.cover ?? CoverArtworkSpec(
                primaryHex: "#0E3B34",
                secondaryHex: "#181818",
                accentHex: "#14C8AC",
                symbolName: "antenna.radiowaves.left.and.right",
                ornamentPattern: "waves",
                editionTag: "FM"
            )
        case .none:
            return CoverArtworkSpec(
                primaryHex: "#232323",
                secondaryHex: "#181818",
                accentHex: "#00A88F",
                symbolName: "waveform",
                ornamentPattern: "clean",
                editionTag: "WAKA"
            )
        }
    }

    var progressFraction: Double {
        guard durationSeconds.isFinite, durationSeconds > 0, currentSeconds.isFinite else { return 0 }
        return min(1.0, max(0.0, currentSeconds / durationSeconds))
    }

    private static func safeDuration(_ raw: Double) -> Double {
        guard raw.isFinite, raw > 0 else { return 10.0 }
        return max(10.0, raw)
    }

    private static func safePosition(_ raw: Double, maxDuration: Double) -> Double {
        guard raw.isFinite, maxDuration.isFinite, maxDuration > 0 else { return 0 }
        return min(maxDuration, max(0.0, raw))
    }

    private static func safePlaybackRate(_ raw: Double) -> Double {
        guard raw.isFinite else { return 1.0 }
        return min(2.0, max(0.75, raw))
    }

    // MARK: Account & Entitlement Helpers

    func switchAccount(to accountID: String) {
        let trimmed = accountID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != activeAccountID else { return }
        saveActiveCheckpointImmediately()
        stopAndClearSession()
        lastPodcastContext = nil
        lastAudiobookContext = nil
        playbackRate = 1.0
        activeAccountID = trimmed
        UserDefaults.standard.set(trimmed, forKey: "waka.activeAccountID")
        recordEvent("F16 • Tài khoản", "Chuyển phiên âm thanh sang tài khoản '\(trimmed)' (tách biệt tiến độ & bản tải).")
    }

    func canAccessChapter(
        book: Book,
        chapterIndex: Int,
        explicitResolution: AccessResolution? = nil
    ) -> (allowed: Bool, reason: String?) {
        if let explicitResolution {
            if explicitResolution.canOpenChapter(chapterIndex) {
                return (true, nil)
            }
            return (false, explicitResolution.explanation)
        }

        if book.accessTier == .free {
            return (true, nil)
        }

        let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
        let isSample = (chapters.indices.contains(chapterIndex) && chapters[chapterIndex].isSampleFree)
            || chapterIndex < max(1, book.previewChapterCount)

        switch simulatedRoleState {
        case .vipMember:
            if book.accessTier == .retailOnly {
                return isSample
                    ? (true, nil)
                    : (false, "Sách mua lẻ (mô phỏng): Hội viên VIP cần mở khóa lẻ để nghe chương \(chapterIndex + 1). Bạn có thể nghe chương đọc thử hoặc đổi vai trò sang 'Đã mua lẻ'.")
            }
            return (true, nil)
        case .purchasedOnly:
            if book.accessTier == .vipIncluded {
                return isSample
                    ? (true, nil)
                    : (false, "Sách dành riêng Hội viên VIP (mô phỏng): Chọn chương nghe thử hoặc chuyển trạng thái quyền sang 'Hội viên VIP'.")
            }
            return (true, nil)
        case .trialReader:
            return isSample
                ? (true, nil)
                : (false, "Trạng thái Đọc thử: Chỉ mở các chương nghe thử miễn phí. Không tự mở nội dung ngoài quyền.")
        case .guest:
            return isSample
                ? (true, nil)
                : (false, "Tài khoản Khách: Vui lòng đăng nhập hoặc dùng chương nghe thử miễn phí.")
        case .expiredMember:
            return isSample
                ? (true, nil)
                : (false, "Hội viên đã hết hạn (mô phỏng): Quyền VIP tạm khóa với chương \(chapterIndex + 1), vẫn nghe được chương mẫu miễn phí.")
        }
    }

    // MARK: Audiobook Lifecycle (F13)

    func savedCheckpoint(for book: Book) -> WakaAudiobookSavedCheckpoint? {
        audiobookCheckpoints["\(activeAccountID)::\(book.id)"]
    }

    func prepareBookIfIdle(_ book: Book, explicitResolution: AccessResolution? = nil) {
        syncAccountFromDefaultsIfChanged()
        if activeSourceKind == .audiobook, activeBook?.id == book.id {
            return
        }
        if isPlaying {
            return
        }
        loadAudiobook(book: book, chapterIndex: nil, autoPlay: false, explicitResolution: explicitResolution)
    }

    func loadAudiobook(
        book: Book,
        chapterIndex: Int? = nil,
        autoPlay: Bool,
        explicitResolution: AccessResolution? = nil
    ) {
        syncAccountFromDefaultsIfChanged()

        // Save any active session (Audiobook or Podcast) before switching so no progress is ever lost
        if activeSourceKind != nil {
            saveActiveCheckpointImmediately()
        }

        let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
        let voices = WakaAudioSampleCatalog.resolvedVoices(for: book)
        guard !chapters.isEmpty else { return }

        let saved = savedCheckpoint(for: book)
        let requestedIndex: Int
        let requestedPosition: Double
        var isRestoringSavedChapter: Bool

        if let chapterIndex {
            requestedIndex = max(0, min(chapterIndex, chapters.count - 1))
            if let saved, saved.chapterIndex == requestedIndex {
                requestedPosition = saved.positionSeconds
                isRestoringSavedChapter = true
            } else {
                requestedPosition = 0
                isRestoringSavedChapter = false
            }
        } else if let saved {
            requestedIndex = max(0, min(saved.chapterIndex, chapters.count - 1))
            requestedPosition = saved.positionSeconds
            isRestoringSavedChapter = true
        } else {
            requestedIndex = 0
            requestedPosition = 0
            isRestoringSavedChapter = false
        }

        // Verify entitlement before loading chapter
        let entitlement = canAccessChapter(book: book, chapterIndex: requestedIndex, explicitResolution: explicitResolution)
        var targetIndex = requestedIndex
        var targetPosition = requestedPosition
        var didFallbackFromLockedChapter = false

        if !entitlement.allowed {
            if autoPlay || chapterIndex != nil {
                statusBannerMessage = entitlement.reason
                recordEvent("F05 • Quyền nghe", entitlement.reason ?? "Chương ngoài phạm vi quyền.")
                if activeSourceKind == .audiobook && activeBook?.id == book.id {
                    return
                }
            }
            // Fall back safely to first free sample chapter without erasing saved VIP checkpoint
            if let freeIdx = chapters.firstIndex(where: { $0.isSampleFree }) {
                targetIndex = freeIdx
                targetPosition = 0
                isRestoringSavedChapter = false
                didFallbackFromLockedChapter = true
            } else {
                return
            }
        }

        let chapter = chapters[targetIndex]
        let voice: VoiceProfile
        if let savedVoiceID = saved?.selectedVoiceID,
           let matched = voices.first(where: { $0.id == savedVoiceID }) {
            voice = matched
        } else if voices.contains(where: { $0.id == selectedVoice.id }) {
            voice = selectedVoice
        } else {
            voice = voices[0]
        }

        let rate = saved?.playbackRate ?? playbackRate

        // Offline check (F15): when offline, require verified offline chapter package
        let offlineManager = WakaOfflineAudioManager.shared
        let verifiedOfflineURL = offlineManager.verifiedOfflineAudioURL(
            for: book,
            chapterIndex: targetIndex,
            accountID: activeAccountID
        )

        if !offlineManager.isEffectivelyOnline && verifiedOfflineURL == nil {
            if autoPlay {
                teardownHardwarePlayer()
                activeSourceKind = .audiobook
                activeBook = book
                activePodcastShow = nil
                activePodcastEpisode = nil
                lastAudiobookContext = book
                currentChapterIndex = targetIndex
                let cleanDuration = Self.safeDuration(chapter.durationSeconds)
                durationSeconds = cleanDuration
                currentSeconds = Self.safePosition(targetPosition, maxDuration: cleanDuration)
                selectedVoice = voice
                playbackRate = Self.safePlaybackRate(rate)
                isPlaying = false
                isPausedByUser = true
                isPlayingFromVerifiedOfflineFile = false
                statusBannerMessage = "Đang ở Chế độ ngoại tuyến — Chương \(targetIndex + 1) chưa được tải đầy đủ về máy."
                recordEvent("F15 • Chặn ngoại tuyến", "Không phát '\(chapter.title)' vì thiếu gói tải ngoại tuyến đã xác minh.")
                updateNowPlayingCenter()
                return
            }
        }

        // Guaranteed single audio source: destroy previous player before creating new one
        teardownHardwarePlayer()

        activeSourceKind = .audiobook
        activeBook = book
        activePodcastShow = nil
        activePodcastEpisode = nil
        lastAudiobookContext = book

        currentChapterIndex = targetIndex
        let cleanDuration = Self.safeDuration(chapter.durationSeconds)
        durationSeconds = cleanDuration
        currentSeconds = Self.safePosition(targetPosition, maxDuration: max(0, cleanDuration - 0.25))
        selectedVoice = voice
        playbackRate = Self.safePlaybackRate(rate)
        isPlayingFromVerifiedOfflineFile = (verifiedOfflineURL != nil)

        if isRestoringSavedChapter, let saved {
            let delta = abs(currentSeconds - saved.positionSeconds)
            lastRestorePrecisionNote = "Khôi phục Chương \(targetIndex + 1) tại \(WakaAudioFormat.clock(currentSeconds)) (sai số \(WakaAudioFormat.signedDelta(delta)) ≤ 2s)"
        } else {
            lastRestorePrecisionNote = nil
        }

        let audioURL: URL?
        if let verifiedOfflineURL {
            audioURL = verifiedOfflineURL
        } else {
            let sig = WakaAudioFixtureSynthesizer.signatureForVoice(voice, chapterIndex: targetIndex)
            audioURL = try? WakaAudioFixtureSynthesizer.ensurePlayableFixtureURL(for: sig)
        }

        if let audioURL {
            instantiateHardwarePlayer(url: audioURL, logicalPosition: currentSeconds)
        }

        if autoPlay {
            startHardwarePlayback()
            guard isPlaying else { return }
            recordEvent(
                "F13 • Phát sách nói",
                "\(book.title) — \(chapter.title) (\(isPlayingFromVerifiedOfflineFile ? "Ngoại tuyến đã xác minh" : " Âm thanh gốc cục bộ"))"
            )
        } else {
            isPlaying = false
            isPausedByUser = true
            updateNowPlayingCenter()
        }

        if !didFallbackFromLockedChapter {
            saveActiveCheckpointImmediately()
        }
    }

    func selectChapter(
        _ index: Int,
        in book: Book,
        explicitResolution: AccessResolution? = nil
    ) {
        let shouldPlay = (activeSourceKind == .audiobook && activeBook?.id == book.id) ? isPlaying || true : true
        loadAudiobook(
            book: book,
            chapterIndex: index,
            autoPlay: shouldPlay,
            explicitResolution: explicitResolution
        )
    }

    func selectVoice(_ voice: VoiceProfile, for book: Book) {
        if activeSourceKind != .audiobook || activeBook?.id != book.id {
            selectedVoice = voice
            if var cp = audiobookCheckpoints["\(activeAccountID)::\(book.id)"] {
                cp.selectedVoiceID = voice.id
                cp.savedAt = Date()
                audiobookCheckpoints["\(activeAccountID)::\(book.id)"] = cp
                persistStateToDisk()
            }
            return
        }

        let resumeAfterSwap = isPlaying && !isPausedByUser
        let preservedPosition = currentSeconds
        let preservedChapter = currentChapterIndex

        selectedVoice = voice
        teardownHardwarePlayer()

        let offlineURL = WakaOfflineAudioManager.shared.verifiedOfflineAudioURL(
            for: book,
            chapterIndex: preservedChapter,
            accountID: activeAccountID
        )
        let sig = WakaAudioFixtureSynthesizer.signatureForVoice(voice, chapterIndex: preservedChapter)
        let targetURL = (try? WakaAudioFixtureSynthesizer.ensurePlayableFixtureURL(for: sig)) ?? offlineURL

        if let targetURL {
            instantiateHardwarePlayer(url: targetURL, logicalPosition: preservedPosition)
        }
        currentSeconds = preservedPosition

        if resumeAfterSwap {
            startHardwarePlayback()
            guard isPlaying else { return }
        } else {
            isPlaying = false
            updateNowPlayingCenter()
        }

        statusBannerMessage = "Đã chuyển sang giọng \(voice.name) (\(voice.regionLabel)) — giữ nguyên vị trí \(WakaAudioFormat.clock(preservedPosition))."
        saveActiveCheckpointImmediately()
        recordEvent("F13 • Đổi giọng đọc", "Chuyển giọng \(voice.name) tại \(WakaAudioFormat.clock(preservedPosition)), không phát chồng.")
    }

    // MARK: Podcast & FM Lifecycle (F18)

    func episodeProgress(for episode: PodcastEpisode) -> WakaPodcastEpisodeProgress? {
        podcastProgressByKey["\(activeAccountID)::\(episode.id)"]
    }

    func playPodcastEpisode(_ episode: PodcastEpisode, in show: PodcastShow, autoPlay: Bool = true) {
        syncAccountFromDefaultsIfChanged()
        guard let episodeIndex = PodcastResume.index(of: episode, showID: show.id, episodes: show.episodes) else {
            statusBannerMessage = "Tập không thuộc chương trình hoặc thời lượng không hợp lệ."
            return
        }

        // Save Audiobook or previous Podcast episode progress first, then tear down previous player
        if activeSourceKind != nil {
            saveActiveCheckpointImmediately()
        }
        teardownHardwarePlayer()

        let existing = episodeProgress(for: episode)
        let savedPos = PodcastResume.position(existing?.positionSeconds, completed: existing?.isCompleted ?? false, duration: episode.durationSeconds)






        activeSourceKind = .podcastEpisode
        activeBook = nil
        activePodcastShow = show
        activePodcastEpisode = episode
        lastPodcastContext = (show, episode)
        isPlayingFromVerifiedOfflineFile = false

        currentChapterIndex = episodeIndex
        durationSeconds = episode.durationSeconds
        currentSeconds = savedPos
        playbackRate = PodcastResume.rate(existing?.playbackRate)



        let sig = WakaAudioFixtureSynthesizer.signatureForPodcast(show: show, episodeNumber: episode.episodeNumber)
        if let wavURL = try? WakaAudioFixtureSynthesizer.ensurePlayableFixtureURL(for: sig) {
            instantiateHardwarePlayer(url: wavURL, logicalPosition: currentSeconds)
        }

        if autoPlay {
            startHardwarePlayback()
            guard isPlaying else { return }
            statusBannerMessage = "Đang phát \(show.isLiveFMStyle ? "FM" : "Podcast"): \(episode.title)"
            recordEvent("F18 • Podcast/FM", "Phát '\(episode.title)' tại \(WakaAudioFormat.clock(currentSeconds)) (nguồn phát duy nhất).")
        } else {
            isPlaying = false
            isPausedByUser = true
            updateNowPlayingCenter()
        }

        saveActiveCheckpointImmediately()
    }

    func switchBackToLastAudiobook(explicitResolution: AccessResolution? = nil) {
        syncAccountFromDefaultsIfChanged()
        guard let book = lastAudiobookContext else { return }
        loadAudiobook(book: book, chapterIndex: nil, autoPlay: true, explicitResolution: explicitResolution)
        guard isPlaying, activeSourceKind == .audiobook, activeBook?.id == book.id else { return }
        statusBannerMessage = "Đã quay lại sách nói '\(book.title)' đúng chương & vị trí đã lưu."
        recordEvent("F18 • Chuyển về Sách nói", "Khôi phục '\(book.title)' tại \(WakaAudioFormat.clock(currentSeconds)), đã lưu tiến độ tập Podcast.")
    }

    func switchBackToLastPodcast() {
        syncAccountFromDefaultsIfChanged()
        guard let ctx = lastPodcastContext else { return }
        playPodcastEpisode(ctx.episode, in: ctx.show, autoPlay: true)
    }

    // MARK: Shared Transport Controls (Play, Pause, Seek, Skip, Rate, Next/Prev)

    func togglePlayPause(forBookContext book: Book? = nil, explicitResolution: AccessResolution? = nil) {
        syncAccountFromDefaultsIfChanged()
        if let book, (activeSourceKind != .audiobook || activeBook?.id != book.id) {
            loadAudiobook(book: book, chapterIndex: nil, autoPlay: true, explicitResolution: explicitResolution)
            return
        }

        guard activeSourceKind != nil else { return }

        if isPlaying {
            pauseByUser(reasonNote: nil)
        } else {
            // Re-check offline entitlement if attempting to play while offline
            if activeSourceKind == .audiobook, let activeBook {
                let offlineMgr = WakaOfflineAudioManager.shared
                let offlineURL = offlineMgr.verifiedOfflineAudioURL(
                    for: activeBook,
                    chapterIndex: currentChapterIndex,
                    accountID: activeAccountID
                )
                if !offlineMgr.isEffectivelyOnline && offlineURL == nil {
                    statusBannerMessage = "Đang ngoại tuyến — Chương này chưa có tệp tải ngoại tuyến đã xác minh."
                    return
                }
                let access = canAccessChapter(
                    book: activeBook,
                    chapterIndex: currentChapterIndex,
                    explicitResolution: explicitResolution
                )
                if !access.allowed {
                    statusBannerMessage = access.reason
                    return
                }
            }

            if hardwarePlayer == nil {
                rebuildHardwarePlayerForCurrentSession()
            }
            if currentSeconds >= max(1, durationSeconds - 0.3) {
                seek(to: 0)
            }
            startHardwarePlayback()
        }
    }

    func pauseByUser(reasonNote: String?) {
        interruptionGate.cancel()
        hardwarePlayer?.pause()
        isPlaying = false
        isPausedByUser = true
        lastTickUptime = nil
        if let reasonNote {
            statusBannerMessage = reasonNote
        }
        saveActiveCheckpointImmediately()
        updateNowPlayingCenter()
    }

    func stopAndClearSession() {
        saveActiveCheckpointImmediately()
        teardownHardwarePlayer()
        activeSourceKind = nil
        activeBook = nil
        activePodcastShow = nil
        activePodcastEpisode = nil
        isPlaying = false
        isPausedByUser = true
        currentSeconds = 0
        durationSeconds = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func seek(to targetSeconds: Double) {
        guard let clamped = AudioSeekPolicy.position(targetSeconds, duration: durationSeconds) else { return }
        currentSeconds = clamped

        if let player = hardwarePlayer, player.duration > 0.2 {
            let mapped = clamped.truncatingRemainder(dividingBy: player.duration)
            player.currentTime = max(0, min(mapped, player.duration - 0.05))
        }
        lastTickUptime = ProcessInfo.processInfo.systemUptime
        saveActiveCheckpointImmediately()
        updateNowPlayingCenter()
    }

    func skip(by deltaSeconds: Double) {
        seek(to: currentSeconds + deltaSeconds)
    }

    func setPlaybackRate(_ newRate: Double) {
        guard newRate.isFinite else { return }
        let clamped = min(2.0, max(0.75, newRate))
        playbackRate = clamped
        applyEffectiveRateToHardwarePlayer()
        saveActiveCheckpointImmediately()
        updateNowPlayingCenter()
        recordEvent("F13 • Tốc độ đọc", "Đổi tốc độ phát sang \(WakaAudioFormat.rateLabel(clamped)).")
    }

    func stepToAdjacentTrack(forward: Bool, explicitResolution: AccessResolution? = nil) {
        switch activeSourceKind {
        case .audiobook:
            guard let book = activeBook else { return }
            let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
            let nextIdx = currentChapterIndex + (forward ? 1 : -1)
            guard chapters.indices.contains(nextIdx) else {
                if !forward { seek(to: 0) }
                return
            }
            loadAudiobook(book: book, chapterIndex: nextIdx, autoPlay: isPlaying, explicitResolution: explicitResolution)

        case .podcastEpisode:
            guard let show = activePodcastShow,
                  let ep = activePodcastEpisode,
                  let idx = show.episodes.firstIndex(where: { $0.id == ep.id }) else { return }
            let nextIdx = idx + (forward ? 1 : -1)
            guard show.episodes.indices.contains(nextIdx) else {
                if !forward { seek(to: 0) }
                return
            }
            playPodcastEpisode(show.episodes[nextIdx], in: show, autoPlay: isPlaying)

        case .none:
            break
        }
    }

    // MARK: Sleep Timer (F14)

    func setSleepTimer(_ preset: WakaAudioSleepTimerPreset) {
        sleepTimerPreset = preset
        if let secs = preset.durationSeconds {
            sleepTimerEndDate = Date().addingTimeInterval(secs)
            sleepTimerRemainingSeconds = secs
            statusBannerMessage = "Đã bật hẹn giờ tắt sau \(preset.title)."
            recordEvent("F14 • Hẹn giờ ngủ", "Đặt hẹn giờ: \(preset.title).")
        } else if preset == .endOfChapter {
            sleepTimerEndDate = nil
            sleepTimerRemainingSeconds = max(0, durationSeconds - currentSeconds)
            statusBannerMessage = "Sẽ tự động dừng khi hết chương / tập hiện tại."
            recordEvent("F14 • Hẹn giờ ngủ", "Đặt dừng khi hết chương / tập hiện tại.")
        } else {
            sleepTimerEndDate = nil
            sleepTimerRemainingSeconds = nil
            statusBannerMessage = "Đã tắt hẹn giờ ngủ."
        }
    }

    // MARK: F14 Hardware & Background Lifecycle Handlers (Real + Deterministic Verification)

    func handleHeadphoneUnpluggedEvent() {
        let wasActive = isPlaying
        pauseByUser(reasonNote: "Đã tạm dừng phát do rút tai nghe / ngắt thiết bị âm thanh ngoài.")
        recordEvent(
            "F14 • Rút tai nghe",
            wasActive ? "Tạm dừng ngay khi rút tai nghe và lưu mốc \(WakaAudioFormat.clock(currentSeconds))." : "Đã ở trạng thái dừng khi rút tai nghe."
        )
    }

    func handleAudioInterruptionBegan() {
        let wasPlayingBeforeInterruption = isPlaying && !isPausedByUser
        interruptionGate.begin(generation: playbackGeneration, playing: wasPlayingBeforeInterruption)
        if isPlaying {
            hardwarePlayer?.pause()
            isPlaying = false
            lastTickUptime = nil
            saveActiveCheckpointImmediately()
            updateNowPlayingCenter()
        }
        statusBannerMessage = "Âm thanh tạm ngắt bởi hệ thống (cuộc gọi / cảnh báo)."
        recordEvent(
            "F14 • Ngắt âm thanh",
            "Bắt đầu ngắt âm thanh (trước đó đang phát: \(wasPlayingBeforeInterruption ? "CÓ" : "KHÔNG — người dùng đã dừng"))."
        )
    }

    func handleAudioInterruptionEnded(shouldResumeFromSystem: Bool) {
        guard interruptionGate.consume(generation: playbackGeneration,
                                       userPaused: isPausedByUser,
                                       allowed: shouldResumeFromSystem) else { return }
        startHardwarePlayback()
        guard isPlaying else { return }
        statusBannerMessage = "Đã tiếp tục phát sau khi kết thúc ngắt âm thanh."
        recordEvent("F14 • Khôi phục sau ngắt", "Tiếp tục phát vì phiên đang mở trước khi bị ngắt.")
    }

    func handleScreenLockSimulationCycle() {
        saveActiveCheckpointImmediately()
        updateNowPlayingCenter()
        if isPlaying && !isPausedByUser {
            statusBannerMessage = "Màn hình tắt: phiên âm thanh tiếp tục chạy nền & đồng bộ thông báo khóa màn hình."
            recordEvent("F14 • Khóa màn hình", "Tiếp tục phát nền tại \(WakaAudioFormat.clock(currentSeconds)) trên MPNowPlayingInfoCenter.")
        } else {
            statusBannerMessage = "Màn hình tắt khi đang dừng: tuân thủ trạng thái dừng, không tự kích hoạt phát."
            recordEvent("F14 • Khóa màn hình", "Giữ trạng thái dừng theo lựa chọn người dùng.")
        }
    }

    func clearBanner() {
        statusBannerMessage = nil
    }

    // MARK: Private Hardware & Timer Plumbing

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playback,
            mode: .spokenAudio,
            options: [.allowAirPlay, .allowBluetoothA2DP]
        )
        try? session.setActive(true)
    }

    private func instantiateHardwarePlayer(url: URL, logicalPosition: Double) {
        configureAudioSession()
        playbackGeneration &+= 1
        let gen = playbackGeneration

        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.enableRate = true
        player.numberOfLoops = -1
        player.volume = 0.88

        let proxy = WakaAudioPlayerDelegateProxy(generation: gen) { [weak self] callbackGen, _ in
            Task { @MainActor [weak self] in
                guard let self, self.playbackGeneration == callbackGen else { return }
                self.handleTrackReachedNaturalEnd()
            }
        }
        player.delegate = proxy
        player.prepareToPlay()

        if player.duration > 0.2 {
            let mapped = logicalPosition.truncatingRemainder(dividingBy: player.duration)
            player.currentTime = max(0, min(mapped, player.duration - 0.05))
        }

        delegateProxy = proxy
        hardwarePlayer = player
        applyEffectiveRateToHardwarePlayer()
    }

    private func rebuildHardwarePlayerForCurrentSession() {
        switch activeSourceKind {
        case .audiobook:
            guard let book = activeBook else { return }
            let offlineURL = WakaOfflineAudioManager.shared.verifiedOfflineAudioURL(
                for: book,
                chapterIndex: currentChapterIndex,
                accountID: activeAccountID
            )
            isPlayingFromVerifiedOfflineFile = (offlineURL != nil)
            let targetURL: URL?
            if let offlineURL {
                targetURL = offlineURL
            } else {
                let sig = WakaAudioFixtureSynthesizer.signatureForVoice(selectedVoice, chapterIndex: currentChapterIndex)
                targetURL = try? WakaAudioFixtureSynthesizer.ensurePlayableFixtureURL(for: sig)
            }
            if let targetURL {
                instantiateHardwarePlayer(url: targetURL, logicalPosition: currentSeconds)
            }

        case .podcastEpisode:
            guard let show = activePodcastShow, let ep = activePodcastEpisode else { return }
            let sig = WakaAudioFixtureSynthesizer.signatureForPodcast(show: show, episodeNumber: ep.episodeNumber)
            if let wavURL = try? WakaAudioFixtureSynthesizer.ensurePlayableFixtureURL(for: sig) {
                instantiateHardwarePlayer(url: wavURL, logicalPosition: currentSeconds)
            }

        case .none:
            break
        }
    }

    private func applyEffectiveRateToHardwarePlayer() {
        guard let player = hardwarePlayer else { return }
        let voiceCalibration: Double
        if activeSourceKind == .audiobook,
           selectedVoice.speedCalibration > 0.5,
           selectedVoice.speedCalibration < 1.8 {
            voiceCalibration = selectedVoice.speedCalibration
        } else {
            voiceCalibration = 1.0
        }
        let combined = min(2.0, max(0.5, playbackRate * voiceCalibration))
        player.enableRate = true
        player.rate = Float(combined)
    }

    private func startHardwarePlayback() {
        interruptionGate.cancel()
        configureAudioSession()
        applyEffectiveRateToHardwarePlayer()
        lastTickUptime = ProcessInfo.processInfo.systemUptime
        let started = hardwarePlayer?.play() ?? false
        isPlaying = started
        if !started {
            lastTickUptime = nil
            statusBannerMessage = "Không phát được âm thanh. Vui lòng thử lại."
        }
        isPausedByUser = !started
        updateNowPlayingCenter()
    }

    private func teardownHardwarePlayer() {
        interruptionGate.cancel()
        playbackGeneration &+= 1
        hardwarePlayer?.stop()
        hardwarePlayer?.delegate = nil
        hardwarePlayer = nil
        delegateProxy = nil
        isPlaying = false
        lastTickUptime = nil
    }

    private func startHeartbeatLoop() {
        heartbeatTimer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onHeartbeatTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        heartbeatTimer = timer
    }

    private func onHeartbeatTick() {
        let nowUptime = ProcessInfo.processInfo.systemUptime

        // Update sleep timer countdown
        if let endDate = sleepTimerEndDate {
            let remaining = endDate.timeIntervalSinceNow
            if remaining <= 0 {
                sleepTimerEndDate = nil
                sleepTimerRemainingSeconds = nil
                sleepTimerPreset = .off
                pauseByUser(reasonNote: "Đã tự động tạm dừng theo hẹn giờ ngủ.")
                recordEvent("F14 • Hẹn giờ hoàn tất", "Tự dừng phát khi hết thời gian hẹn giờ tại \(WakaAudioFormat.clock(currentSeconds)).")
                return
            } else {
                sleepTimerRemainingSeconds = remaining
            }
        } else if sleepTimerPreset == .endOfChapter && activeSourceKind != nil {
            sleepTimerRemainingSeconds = max(0, durationSeconds - currentSeconds) / max(0.75, playbackRate)
        }

        guard isPlaying, activeSourceKind != nil else {
            lastTickUptime = nil
            return
        }

        if let prevUptime = lastTickUptime {
            let wallDelta = max(0, min(5.0, nowUptime - prevUptime))
            currentSeconds = min(durationSeconds, currentSeconds + wallDelta * playbackRate)
        }
        lastTickUptime = nowUptime

        if durationSeconds > 0 && currentSeconds >= durationSeconds {
            handleTrackReachedNaturalEnd()
            return
        }
        if nowUptime - lastCheckpointSaveUptime >= 1.0 {
            lastCheckpointSaveUptime = nowUptime
            saveActiveCheckpointImmediately()
        }
    }

    private func handleTrackReachedNaturalEnd() {
        guard durationSeconds.isFinite, durationSeconds > 0 else { return }
        currentSeconds = durationSeconds
        // The sleep path saves through pauseByUser.
        if sleepTimerPreset == .endOfChapter {
            sleepTimerPreset = .off
            sleepTimerRemainingSeconds = nil
            pauseByUser(reasonNote: "Đã dừng phát khi kết thúc chương / tập theo hẹn giờ.")
            recordEvent("F14 • Hết chương", "Dừng phát đúng cuối chương theo hẹn giờ.")
            return
        }

        switch activeSourceKind {
        case .audiobook:
            guard let book = activeBook else {
                pauseByUser(reasonNote: nil)
                return
            }
            let chapters = WakaAudioSampleCatalog.resolvedChapters(for: book)
            let nextIndex = currentChapterIndex + 1
            if chapters.indices.contains(nextIndex) {
                let access = canAccessChapter(book: book, chapterIndex: nextIndex)
                let offlineMgr = WakaOfflineAudioManager.shared
                let hasOfflineNext = offlineMgr.verifiedOfflineAudioURL(
                    for: book,
                    chapterIndex: nextIndex,
                    accountID: activeAccountID
                ) != nil

                if access.allowed && (offlineMgr.isEffectivelyOnline || hasOfflineNext) {
                    loadAudiobook(book: book, chapterIndex: nextIndex, autoPlay: true)
                } else {
                    pauseByUser(
                        reasonNote: !access.allowed
                            ? (access.reason ?? "Chương tiếp theo yêu cầu quyền truy cập.")
                            : "Đang ngoại tuyến — Chương \(nextIndex + 1) chưa được tải về máy."
                    )
                }
            } else {
                pauseByUser(reasonNote: "Đã hoàn tất chương cuối của sách nói.")
            }

        case .podcastEpisode:
            if let ep = activePodcastEpisode, let show = activePodcastShow {
                // Switching episodes and pausing both save the current position.
                if let idx = show.episodes.firstIndex(where: { $0.id == ep.id }),
                   show.episodes.indices.contains(idx + 1) {
                    let next = show.episodes[idx + 1]
                    guard PodcastResume.index(of: next, showID: show.id, episodes: show.episodes) != nil else {
                        pauseByUser(reasonNote: "Tập tiếp theo không hợp lệ.")
                        return
                    }
                    playPodcastEpisode(next, in: show, autoPlay: true)
                } else {
                    pauseByUser(reasonNote: "Đã nghe hết tập cuối trong danh sách kênh này.")
                }
            }

        case .none:
            break
        }
    }

    private func installSystemObservers() {
        let nc = NotificationCenter.default

        let interruptionToken = nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor [weak self] in
                guard let self,
                      let typeRaw,
                      let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
                switch type {
                case .began:
                    self.handleAudioInterruptionBegan()
                case .ended:
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
                    self.handleAudioInterruptionEnded(shouldResumeFromSystem: options.contains(.shouldResume))
                @unknown default:
                    break
                }
            }
        }

        let routeToken = nc.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            let reasonRaw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self,
                      let reasonRaw,
                      let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
                if reason == .oldDeviceUnavailable {
                    self.handleHeadphoneUnpluggedEvent()
                }
            }
        }

        let resignToken = nc.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.saveActiveCheckpointImmediately()
                self.updateNowPlayingCenter()
            }
        }

        let backgroundToken = nc.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.saveActiveCheckpointImmediately()
                self.updateNowPlayingCenter()
            }
        }

        let foregroundToken = nc.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncAccountFromDefaultsIfChanged()
                self.updateNowPlayingCenter()
            }
        }

        notificationTokens = [interruptionToken, routeToken, resignToken, backgroundToken, foregroundToken]
    }

    private func configureRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                if !engine.isPlaying {
                    engine.togglePlayPause()
                }
                return true
            }
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.pauseByUser(reasonNote: nil)
                return true
            }
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.togglePlayPause()
                return true
            }
        }

        center.skipForwardCommand.isEnabled = true
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] event in
            let step = (event as? MPSkipIntervalCommandEvent)?.interval ?? 15
            return Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.skip(by: step)
                return true
            }
        }

        center.skipBackwardCommand.isEnabled = true
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] event in
            let step = (event as? MPSkipIntervalCommandEvent)?.interval ?? 15
            return Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.skip(by: -step)
                return true
            }
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.stepToAdjacentTrack(forward: true)
                return true
            }
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.stepToAdjacentTrack(forward: false)
                return true
            }
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let target = posEvent.positionTime
            return Self.executeRemoteCommand(on: self) { engine in
                guard engine.hasActiveSession else { return false }
                engine.seek(to: target)
                return true
            }
        }
    }

    nonisolated private static func executeRemoteCommand(
        on engine: WakaAudioEngine?,
        action: @MainActor @escaping (WakaAudioEngine) -> Bool
    ) -> MPRemoteCommandHandlerStatus {
        guard let engine else { return .noActionableNowPlayingItem }
        if Thread.isMainThread {
            return MainActor.assumeIsolated {
                action(engine) ? .success : .noActionableNowPlayingItem
            }
        } else {
            Task { @MainActor in
                _ = action(engine)
            }
            return .success
        }
    }

    private func updateNowPlayingCenter() {
        guard let kind = activeSourceKind else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: displaySecondarySubtitle,
            MPMediaItemPropertyAlbumTitle: displayPrimaryTitle,
            MPMediaItemPropertyPlaybackDuration: durationSeconds,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentSeconds,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackRate : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0
        ]

        switch kind {
        case .audiobook:
            info[MPMediaItemPropertyArtist] = activeBook?.narrator ?? activeBook?.author ?? selectedVoice.name
            if let book = activeBook {
                info[MPMediaItemPropertyArtwork] = renderedNowPlayingArtwork(
                    key: "book_\(book.id)",
                    cover: book.cover,
                    title: book.title,
                    subtitle: selectedVoice.name
                )
            }
        case .podcastEpisode:
            info[MPMediaItemPropertyTitle] = activePodcastEpisode?.title ?? "Podcast"
            info[MPMediaItemPropertyAlbumTitle] = activePodcastShow?.title ?? "Waka Podcast & FM"
            info[MPMediaItemPropertyArtist] = activePodcastShow?.hostName ?? "Waka FM"
            if let show = activePodcastShow {
                info[MPMediaItemPropertyArtwork] = renderedNowPlayingArtwork(
                    key: "show_\(show.id)",
                    cover: show.cover,
                    title: show.title,
                    subtitle: show.hostName
                )
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func renderedNowPlayingArtwork(
        key: String,
        cover: CoverArtworkSpec,
        title: String,
        subtitle: String
    ) -> MPMediaItemArtwork {
        if let cached = artworkCache[key] {
            return cached
        }
        if artworkCache.count >= 16 {
            artworkCache.removeAll()
        }

        let size = CGSize(width: 480, height: 480)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            let c1 = UIColor(Color(hex: cover.primaryHex)).cgColor
            let c2 = UIColor(Color(hex: cover.secondaryHex)).cgColor
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [c1, c2] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }

            let accent = UIColor(Color(hex: cover.accentHex)).withAlphaComponent(0.32)
            cg.setStrokeColor(accent.cgColor)
            cg.setLineWidth(3)
            cg.strokeEllipse(in: CGRect(x: 44, y: 44, width: 392, height: 392))
            cg.strokeEllipse(in: CGRect(x: 92, y: 92, width: 296, height: 296))

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .left

            let tagAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .bold),
                .foregroundColor: UIColor(Color(hex: cover.accentHex)),
                .paragraphStyle: paragraph
            ]
            (cover.editionTag.uppercased() as NSString).draw(
                in: CGRect(x: 40, y: 42, width: 400, height: 32),
                withAttributes: tagAttrs
            )

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 36, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraph
            ]
            (title as NSString).draw(
                in: CGRect(x: 40, y: 270, width: 400, height: 120),
                withAttributes: titleAttrs
            )

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .medium),
                .foregroundColor: UIColor(white: 0.85, alpha: 1.0),
                .paragraphStyle: paragraph
            ]
            (subtitle as NSString).draw(
                in: CGRect(x: 40, y: 404, width: 400, height: 40),
                withAttributes: subAttrs
            )
        }

        let artwork = MPMediaItemArtwork(boundsSize: size) { _ in image }
        artworkCache[key] = artwork
        return artwork
    }

    func saveActiveCheckpointImmediately() {
        guard AudioCheckpointPolicy.accepts(account: activeAccountID, position: currentSeconds,
                                            duration: durationSeconds, rate: playbackRate) else { return }
        switch activeSourceKind {
        case .audiobook:
            guard let book = activeBook else { return }
            let key = "\(activeAccountID)::\(book.id)"
            audiobookCheckpoints[key] = WakaAudiobookSavedCheckpoint(
                bookID: book.id,
                accountID: activeAccountID,
                chapterIndex: currentChapterIndex,
                positionSeconds: currentSeconds,
                durationSeconds: durationSeconds,
                playbackRate: playbackRate,
                selectedVoiceID: selectedVoice.id,
                savedAt: Date()
            )
            persistStateToDisk()

        case .podcastEpisode:
            guard let ep = activePodcastEpisode, let show = activePodcastShow else { return }
            let key = "\(activeAccountID)::\(ep.id)"
            let finished = durationSeconds > 0 && currentSeconds >= durationSeconds - 1.0
            podcastProgressByKey[key] = WakaPodcastEpisodeProgress(
                episodeID: ep.id,
                showID: show.id,
                accountID: activeAccountID,
                positionSeconds: currentSeconds,
                durationSeconds: durationSeconds,
                playbackRate: playbackRate,
                isCompleted: finished,
                updatedAt: Date()
            )
            persistStateToDisk()

        case .none:
            break
        }
    }

    private func persistStateToDisk() {
        let envelope = PersistedStoreEnvelope(
            audiobookCheckpoints: audiobookCheckpoints,
            podcastProgressByKey: podcastProgressByKey
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(envelope) {
            try? data.write(to: persistenceFileURL, options: .atomic)
        }
    }

    private func loadPersistedState() {
        guard let data = try? Data(contentsOf: persistenceFileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode(PersistedStoreEnvelope.self, from: data) {
            audiobookCheckpoints = decoded.audiobookCheckpoints
            podcastProgressByKey = decoded.podcastProgressByKey
        }
    }

    private func syncAccountFromDefaultsIfChanged() {
        if let stored = UserDefaults.standard.string(forKey: "waka.activeAccountID"),
           !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           stored != activeAccountID {
            switchAccount(to: stored)
        }
    }

    private func recordEvent(_ category: String, _ detail: String) {
        let item = WakaAudioDiagnosticEvent(id: UUID(), timestamp: Date(), category: category, detail: detail)
        diagnosticEvents.insert(item, at: 0)
        if diagnosticEvents.count > 35 {
            diagnosticEvents.removeLast(diagnosticEvents.count - 35)
        }
    }
}

// MARK: - Main Entry View: AudioView(book: Book)

private let wakaAudioFlatBackdrop = Color(.sRGB, red: 24.0 / 255.0, green: 24.0 / 255.0, blue: 24.0 / 255.0, opacity: 1.0)

struct AudioView: View {
    private enum WorkspaceSection: String, CaseIterable, Identifiable {
        case player = "Trình phát"
        case offline = "Ngoại tuyến"
        case podcast = "Podcast & FM"

        var id: String { rawValue }

        var iconName: String {
            switch self {
            case .player: return "headphones"
            case .offline: return "arrow.down.circle.fill"
            case .podcast: return "antenna.radiowaves.left.and.right"
            }
        }
    }

    private enum RightInspectorTab: String, CaseIterable, Identifiable {
        case chapters = "Chương"
        case offline = "Ngoại tuyến"
        case podcast = "Podcast & FM"
        case backgroundLab = "Phiên & Nền"

        var id: String { rawValue }
    }

    let book: Book
    private let explicitAccessResolution: AccessResolution?
    private let initialAccountOverride: String?

    @ObservedObject private var engine = WakaAudioEngine.shared
    @ObservedObject private var offlineManager = WakaOfflineAudioManager.shared

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var containerWidth: CGFloat = 0

    private var useWideSplitStudio: Bool {
        horizontalSizeClass == .regular && containerWidth >= 820
    }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedSection: WorkspaceSection = .player
    @State private var iPadInspectorTab: RightInspectorTab = .chapters
    @State private var isScrubbing: Bool = false
    @State private var scrubPreviewSeconds: Double = 0

    @State private var showChapterSheet: Bool = false
    @State private var showVoiceSheet: Bool = false
    @State private var showSleepTimerSheet: Bool = false
    @State private var showBackgroundConsoleSheet: Bool = false
    @State private var isCollapsedToMiniShelfPreview: Bool = false

    init(book: Book) {
        self.book = book
        self.explicitAccessResolution = nil
        self.initialAccountOverride = nil
    }

    init(book: Book, accessResolution: AccessResolution?, initialAccountID: String? = nil) {
        self.book = book
        self.explicitAccessResolution = accessResolution
        self.initialAccountOverride = initialAccountID
    }

    private var resolvedChapters: [AudioChapterItem] {
        WakaAudioSampleCatalog.resolvedChapters(for: book)
    }

    private var resolvedVoices: [VoiceProfile] {
        WakaAudioSampleCatalog.resolvedVoices(for: book)
    }

    private var isThisBookActiveInEngine: Bool {
        engine.activeSourceKind == .audiobook && engine.activeBook?.id == book.id
    }

    private var displayedChapterIndex: Int {
        if isThisBookActiveInEngine {
            return min(max(0, engine.currentChapterIndex), max(0, resolvedChapters.count - 1))
        }
        if let saved = engine.savedCheckpoint(for: book) {
            return min(max(0, saved.chapterIndex), max(0, resolvedChapters.count - 1))
        }
        return 0
    }

    private var currentChapter: AudioChapterItem {
        let idx = displayedChapterIndex
        if resolvedChapters.indices.contains(idx) {
            return resolvedChapters[idx]
        }
        return AudioChapterItem(
            id: "fallback",
            index: 0,
            title: book.title,
            durationSeconds: 240,
            isSampleFree: true,
            transcriptPreview: book.synopsis
        )
    }

    private var displayedCurrentSeconds: Double {
        if isScrubbing {
            return scrubPreviewSeconds
        }
        if isThisBookActiveInEngine {
            return engine.currentSeconds
        }
        return engine.savedCheckpoint(for: book)?.positionSeconds ?? 0
    }

    private var displayedDurationSeconds: Double {
        if isThisBookActiveInEngine && engine.durationSeconds > 0 {
            return engine.durationSeconds
        }
        return max(10, currentChapter.durationSeconds)
    }

    private var displayedVoice: VoiceProfile {
        if isThisBookActiveInEngine {
            return engine.selectedVoice
        }
        if let savedID = engine.savedCheckpoint(for: book)?.selectedVoiceID,
           let matched = resolvedVoices.first(where: { $0.id == savedID }) {
            return matched
        }
        return resolvedVoices[0]
    }

    private var offlineState: WakaAudioOfflineBookState {
        offlineManager.state(for: book, accountID: engine.activeAccountID)
    }

    var body: some View {
        ZStack {
            playerBackgroundCanvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topHeaderBar

                if let banner = engine.statusBannerMessage {
                    statusToastBanner(text: banner)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                if isCollapsedToMiniShelfPreview {
                    minimizedShelfPreviewBody
                } else if useWideSplitStudio {
                    iPadStudioLayout
                } else {
                    iPhoneCompactLayout
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { containerWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, newWidth in containerWidth = newWidth }
            }
        )
        .preferredColorScheme(.dark)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if let initialAccountOverride, !initialAccountOverride.isEmpty {
                engine.switchAccount(to: initialAccountOverride)
            }
            engine.prepareBookIfIdle(book, explicitResolution: explicitAccessResolution)
        }
        .onDisappear {
            engine.saveActiveCheckpointImmediately()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .inactive || newPhase == .background {
                engine.saveActiveCheckpointImmediately()
            }
        }
        .sheet(isPresented: $showChapterSheet) {
            chapterSelectionSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showVoiceSheet) {
            voiceSelectionSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSleepTimerSheet) {
            sleepTimerSelectionSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showBackgroundConsoleSheet) {
            NavigationStack {
                backgroundAndEntitlementConsole
                    .padding(16)
                    .background(wakaAudioFlatBackdrop.ignoresSafeArea())
                    .navigationTitle("Kiểm thử Phiên & Nghe nền")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Đóng") { showBackgroundConsoleSheet = false }
                                .foregroundStyle(WakaTheme.tealBright)
                        }
                    }
            }
            .preferredColorScheme(.dark)
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: Background Canvas

    private var playerBackgroundCanvas: some View {
        wakaAudioFlatBackdrop
    }

    // MARK: Top Header

    private var topHeaderBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    engine.saveActiveCheckpointImmediately()
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(WakaTheme.playerElevated, in: Circle())
                        .overlay(Circle().stroke(WakaTheme.playerBorder, lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Đóng màn hình sách nói")
                .accessibilityIdentifier("audio.closeButton")

                VStack(spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(offlineManager.isEffectivelyOnline ? WakaTheme.tealBright : WakaTheme.vipGold)
                            .frame(width: 7, height: 7)
                        Text(offlineManager.isEffectivelyOnline ? "WAKA AUDIO • TRỰC TUYẾN" : "CHẾ ĐỘ NGOẠI TUYẾN")
                            .font(.caption2.weight(.bold))
                            .tracking(0.8)
                            .foregroundStyle(offlineManager.isEffectivelyOnline ? WakaTheme.tealBright : WakaTheme.vipGold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Text(singleSourceStatusSubtitle)
                        .font(.caption2)
                        .foregroundStyle(Color(white: 0.72))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)

                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                        isCollapsedToMiniShelfPreview.toggle()
                    }
                } label: {
                    Image(systemName: isCollapsedToMiniShelfPreview ? "arrow.up.left.and.arrow.down.right" : "rectangle.bottomthird.inset.filled")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isCollapsedToMiniShelfPreview ? WakaTheme.playerDark : WakaTheme.tealBright)
                        .frame(width: 38, height: 38)
                        .background(
                            isCollapsedToMiniShelfPreview ? WakaTheme.tealBright : WakaTheme.playerElevated,
                            in: Circle()
                        )
                        .overlay(Circle().stroke(WakaTheme.playerBorder, lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(isCollapsedToMiniShelfPreview ? "Mở rộng trình phát đầy đủ" : "Thu nhỏ về thanh phát nổi")
                .accessibilityIdentifier("audio.toggleMiniModeButton")

                Button {
                    showBackgroundConsoleSheet = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(WakaTheme.playerElevated, in: Circle())
                        .overlay(Circle().stroke(WakaTheme.playerBorder, lineWidth: 1))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Bảng kiểm thử nghe nền và quyền truy cập")
                .accessibilityIdentifier("audio.consoleButton")
            }
            .padding(.horizontal, 12)
            .frame(height: 56)

            if !useWideSplitStudio && !isCollapsedToMiniShelfPreview {
                HStack(spacing: 6) {
                    ForEach(WorkspaceSection.allCases) { section in
                        let selected = (selectedSection == section)
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedSection = section
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: section.iconName)
                                    .font(.caption.weight(.semibold))
                                Text(section.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .foregroundStyle(selected ? WakaTheme.playerDark : Color(white: 0.86))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                selected ? WakaTheme.tealBright : WakaTheme.playerElevated,
                                in: Capsule()
                            )
                        }
                        .accessibilityIdentifier("audio.sectionTab.\(section.id)")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        }
    }

    private var singleSourceStatusSubtitle: String {
        switch engine.activeSourceKind {
        case .audiobook:
            if engine.activeBook?.id == book.id {
                return engine.isPlayingFromVerifiedOfflineFile
                    ? "Nguồn phát duy nhất: Tệp ngoại tuyến đã xác minh"
                    : "Nguồn phát duy nhất: Sách nói đang mở"
            }
            return "Đang giữ phiên sách nói: \(engine.activeBook?.title ?? "")"
        case .podcastEpisode:
            return "Nguồn phát duy nhất: Podcast/FM (\(engine.activePodcastEpisode?.title ?? ""))"
        case .none:
            return "Sẵn sàng phát âm thanh gốc cục bộ"
        }
    }

    // MARK: iPhone Compact Layout

    private var iPhoneCompactLayout: some View {
        Group {
            switch selectedSection {
            case .player:
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        otherSourceActiveHandoffCard
                        coverStageCard(artworkSize: 218)
                        titleAndBadgesBlock
                        transcriptPreviewCard
                        timelineScrubberBlock
                        primaryTransportBlock
                        secondaryControlStrip
                        inlineChapterQuickCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                }

            case .offline:
                WakaOfflineAudioCenterView(focusedBook: book)

            case .podcast:
                WakaPodcastFMView(shows: WakaAudioSampleCatalog.podcastShows, returnBook: book)
            }
        }
    }

    // MARK: iPad Regular Studio Split Layout

    private var iPadStudioLayout: some View {
        HStack(alignment: .top, spacing: 22) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    otherSourceActiveHandoffCard
                    coverStageCard(artworkSize: 250)
                    titleAndBadgesBlock
                    timelineScrubberBlock
                    primaryTransportBlock
                    secondaryControlStrip
                    transcriptPreviewCard
                }
                .padding(22)
                .background(WakaTheme.playerElevated.opacity(0.65), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(WakaTheme.playerBorder, lineWidth: 1)
                )
            }
            .frame(maxWidth: 470)

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    ForEach(RightInspectorTab.allCases) { tab in
                        let active = (iPadInspectorTab == tab)
                        Button {
                            iPadInspectorTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .foregroundStyle(active ? WakaTheme.playerDark : .white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 9)
                                .frame(maxWidth: .infinity)
                                .background(active ? WakaTheme.tealBright : WakaTheme.playerElevated, in: Capsule())
                        }
                    }
                }

                Group {
                    switch iPadInspectorTab {
                    case .chapters:
                        iPadChapterListPanel
                    case .offline:
                        WakaOfflineAudioCenterView(focusedBook: book)
                    case .podcast:
                        WakaPodcastFMView(shows: WakaAudioSampleCatalog.podcastShows, returnBook: book)
                    case .backgroundLab:
                        ScrollView {
                            backgroundAndEntitlementConsole
                                .padding(4)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WakaTheme.playerElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(WakaTheme.playerBorder, lineWidth: 1)
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 20)
    }

    // MARK: Minimized Shelf + Mini Player Synchronization Mode (F14)

    private var minimizedShelfPreviewBody: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        Image(systemName: "books.vertical.fill")
                            .font(.title3)
                            .foregroundStyle(WakaTheme.tealBright)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Chế độ Tủ sách & Nghe nền (F14)")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text("Thanh phát thu nhỏ bên dưới dùng chung đúng một phiên phát với màn hình đầy đủ và thông báo khóa màn hình.")
                                .font(.caption)
                                .foregroundStyle(Color(white: 0.72))
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    backgroundAndEntitlementConsole
                }
                .padding(16)
            }

            WakaMiniPlayerBar {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    isCollapsedToMiniShelfPreview = false
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }

    // MARK: Player Subcomponents

    @ViewBuilder
    private var otherSourceActiveHandoffCard: some View {
        if engine.hasActiveSession && !isThisBookActiveInEngine {
            HStack(spacing: 12) {
                Image(systemName: "waveform.badge.exclamationmark")
                    .font(.title3)
                    .foregroundStyle(WakaTheme.tealBright)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Đang giữ phiên: \(engine.displayPrimaryTitle)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("Nhấn Phát bên dưới để tự lưu nguồn cũ và chuyển sang sách nói này (không phát chồng).")
                        .font(.caption2)
                        .foregroundStyle(Color(white: 0.75))
                }

                Spacer(minLength: 4)

                if engine.activeSourceKind == .podcastEpisode {
                    Button("Xem FM") {
                        if useWideSplitStudio {
                            iPadInspectorTab = .podcast
                        } else {
                            selectedSection = .podcast
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WakaTheme.tealBright)
                }
            }
            .padding(12)
            .background(WakaTheme.tealDeep.opacity(0.32), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(WakaTheme.teal.opacity(0.6), lineWidth: 1)
            )
        }
    }

    private func coverStageCard(artworkSize: CGFloat) -> some View {
        let activelySpinning = isThisBookActiveInEngine && engine.isPlaying && !reduceMotion

        return ZStack {
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            WakaTheme.tealBright.opacity(activelySpinning ? 0.55 : 0.18),
                            Color(hex: book.cover.accentHex).opacity(0.25),
                            WakaTheme.playerBorder
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
                .frame(width: artworkSize + 34, height: artworkSize + 34)

            WakaAudioCoverArtworkView(
                cover: book.cover,
                title: book.title,
                subtitle: book.author,
                size: CGSize(width: artworkSize * 0.82, height: artworkSize)
            )
            .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 10)
        }
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bìa sách nói \(book.title) của \(book.author)")
    }

    private var titleAndBadgesBlock: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Label(book.accessTier.badgeTitle, systemImage: book.accessTier == .free ? "sparkles" : "crown.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(book.accessTier == .free ? WakaTheme.tealBright : WakaTheme.vipGold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(WakaTheme.playerElevated, in: Capsule())

                if offlineState.hasPlayableVerifiedPackage {
                    Label("Đã tải v\(offlineState.installedVerifiedVersion ?? book.contentVersion)", systemImage: "checkmark.seal.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WakaTheme.tealBright)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(WakaTheme.tealDeep.opacity(0.38), in: Capsule())
                }

                if currentChapter.isSampleFree {
                    Text("Nghe thử")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(WakaTheme.playerBorder, in: Capsule())
                }
            }

            Text(book.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Text("\(book.author) • Giọng đọc: \(displayedVoice.name) (\(displayedVoice.regionLabel))")
                .font(.subheadline)
                .foregroundStyle(Color(white: 0.75))
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Text(currentChapter.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(WakaTheme.tealBright)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            if let precisionNote = engine.lastRestorePrecisionNote, isThisBookActiveInEngine {
                Text(precisionNote)
                    .font(.caption2)
                    .foregroundStyle(Color(white: 0.68))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(WakaTheme.playerElevated, in: Capsule())
            }
        }
    }

    private var transcriptPreviewCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Trích đoạn lời đọc chương \(displayedChapterIndex + 1)", systemImage: "quote.opening")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.tealBright)
                Spacer()
                if isThisBookActiveInEngine && engine.isPlaying {
                    HStack(spacing: 3) {
                        ForEach(0..<4, id: \.self) { bar in
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(WakaTheme.tealBright)
                                .frame(width: 3, height: CGFloat(6 + ((bar * 5) % 11)))
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            Text(currentChapter.transcriptPreview)
                .font(.footnote)
                .foregroundStyle(Color(white: 0.84))
                .lineSpacing(3)
                .lineLimit(3)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
    }

    private var timelineScrubberBlock: some View {
        let maxDuration = max(displayedDurationSeconds, 1.0)
        return VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { min(maxDuration, max(0, displayedCurrentSeconds)) },
                    set: { newVal in
                        scrubPreviewSeconds = newVal
                    }
                ),
                in: 0...maxDuration,
                onEditingChanged: { editing in
                    if editing {
                        isScrubbing = true
                        scrubPreviewSeconds = displayedCurrentSeconds
                    } else {
                        if !isThisBookActiveInEngine {
                            engine.loadAudiobook(
                                book: book,
                                chapterIndex: displayedChapterIndex,
                                autoPlay: false,
                                explicitResolution: explicitAccessResolution
                            )
                        }
                        engine.seek(to: scrubPreviewSeconds)
                        isScrubbing = false
                    }
                }
            )
            .tint(WakaTheme.tealBright)
            .accessibilityLabel("Thanh tua vị trí chương sách nói")
            .accessibilityValue("\(WakaAudioFormat.clock(displayedCurrentSeconds)) trên tổng \(WakaAudioFormat.clock(maxDuration))")
            .accessibilityIdentifier("audio.seekSlider")

            HStack {
                Text(isScrubbing ? "Tua tới \(WakaAudioFormat.clock(scrubPreviewSeconds))" : WakaAudioFormat.clock(displayedCurrentSeconds))
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(isScrubbing ? WakaTheme.tealBright : Color(white: 0.74))

                Spacer()

                Text("-\(WakaAudioFormat.clock(max(0, maxDuration - displayedCurrentSeconds))) / \(WakaAudioFormat.clock(maxDuration))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color(white: 0.65))
            }
        }
    }

    private var primaryTransportBlock: some View {
        let canPrev = displayedChapterIndex > 0
        let canNext = displayedChapterIndex + 1 < resolvedChapters.count
        let activelyPlayingThisBook = isThisBookActiveInEngine && engine.isPlaying

        return HStack(spacing: 22) {
            Button {
                let prevIdx = max(0, displayedChapterIndex - 1)
                engine.selectChapter(prevIdx, in: book, explicitResolution: explicitAccessResolution)
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(canPrev ? .white : Color(white: 0.4))
                    .frame(width: 44, height: 44)
            }
            .disabled(!canPrev)
            .accessibilityLabel("Chương trước")
            .accessibilityIdentifier("audio.prevChapterButton")

            Button {
                if !isThisBookActiveInEngine {
                    engine.loadAudiobook(book: book, chapterIndex: displayedChapterIndex, autoPlay: false, explicitResolution: explicitAccessResolution)
                }
                engine.skip(by: -15)
            } label: {
                Image(systemName: "gobackward.15")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel("Tua lùi 15 giây")
            .accessibilityIdentifier("audio.skipBack15Button")

            Button {
                engine.togglePlayPause(forBookContext: book, explicitResolution: explicitAccessResolution)
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [WakaTheme.tealBright, WakaTheme.teal],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 72, height: 72)
                        .shadow(color: WakaTheme.teal.opacity(0.45), radius: 12, x: 0, y: 6)

                    Image(systemName: activelyPlayingThisBook ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(WakaTheme.playerDark)
                        .offset(x: activelyPlayingThisBook ? 0 : 2)
                }
            }
            .accessibilityLabel(activelyPlayingThisBook ? "Tạm dừng sách nói" : "Phát sách nói")
            .accessibilityIdentifier("audio.playPauseButton")

            Button {
                if !isThisBookActiveInEngine {
                    engine.loadAudiobook(book: book, chapterIndex: displayedChapterIndex, autoPlay: false, explicitResolution: explicitAccessResolution)
                }
                engine.skip(by: 15)
            } label: {
                Image(systemName: "goforward.15")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel("Tua tiến 15 giây")
            .accessibilityIdentifier("audio.skipForward15Button")

            Button {
                let nextIdx = min(resolvedChapters.count - 1, displayedChapterIndex + 1)
                engine.selectChapter(nextIdx, in: book, explicitResolution: explicitAccessResolution)
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(canNext ? .white : Color(white: 0.4))
                    .frame(width: 44, height: 44)
            }
            .disabled(!canNext)
            .accessibilityLabel("Chương tiếp theo")
            .accessibilityIdentifier("audio.nextChapterButton")
        }
    }

    private var compactVoiceTitle: String {
        let trimmed = displayedVoice.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Giọng đọc" }
        let parts = trimmed.split(whereSeparator: \.isWhitespace)
        if trimmed.count <= 11 || parts.count <= 2 {
            return trimmed
        }
        return parts.suffix(2).joined(separator: " ")
    }

    private var secondaryControlStrip: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(WakaAudioSampleCatalog.speedPresets, id: \.self) { rate in
                    Button {
                        engine.setPlaybackRate(rate)
                    } label: {
                        HStack {
                            Text("Tốc độ \(WakaAudioFormat.rateLabel(rate))")
                            if abs(engine.playbackRate - rate) < 0.01 {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                controlPill(
                    icon: "gauge.with.dots.needle.67percent",
                    title: WakaAudioFormat.rateLabel(engine.playbackRate),
                    isHighlighted: abs(engine.playbackRate - 1.0) > 0.01
                )
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Tốc độ đọc hiện tại \(WakaAudioFormat.rateLabel(engine.playbackRate))")
            .accessibilityIdentifier("audio.speedMenu")

            Button {
                showVoiceSheet = true
            } label: {
                controlPill(
                    icon: "person.wave.2.fill",
                    title: compactVoiceTitle,
                    isHighlighted: resolvedVoices.count > 1
                )
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Đổi giọng đọc, hiện tại là \(displayedVoice.name)")
            .accessibilityIdentifier("audio.voicePicker")

            Button {
                showSleepTimerSheet = true
            } label: {
                let timerText: String = {
                    if let rem = engine.sleepTimerRemainingSeconds, engine.sleepTimerPreset != .off {
                        return WakaAudioFormat.clock(rem)
                    }
                    return engine.sleepTimerPreset.shortBadge
                }()
                controlPill(
                    icon: "moon.zzz.fill",
                    title: timerText,
                    isHighlighted: engine.sleepTimerPreset != .off
                )
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Hẹn giờ tắt phát")
            .accessibilityIdentifier("audio.sleepTimerButton")

            Button {
                showChapterSheet = true
            } label: {
                controlPill(
                    icon: "list.bullet",
                    title: "\(displayedChapterIndex + 1)/\(resolvedChapters.count)",
                    isHighlighted: false
                )
            }
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Mở danh sách \(resolvedChapters.count) chương")
            .accessibilityIdentifier("audio.chapterListButton")
        }
    }

    private func controlPill(icon: String, title: String, isHighlighted: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .frame(height: 16)
            Text(title)
                .font(.caption2.monospacedDigit().weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .allowsTightening(true)
        }
        .foregroundStyle(isHighlighted ? WakaTheme.tealBright : .white)
        .padding(.horizontal, 6)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(
            isHighlighted ? WakaTheme.tealDeep.opacity(0.35) : WakaTheme.playerElevated,
            in: shape
        )
        .overlay(
            shape
                .stroke(isHighlighted ? WakaTheme.teal : WakaTheme.playerBorder, lineWidth: 1)
        )
        .contentShape(shape)
    }

    private var inlineChapterQuickCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Danh sách chương (\(resolvedChapters.count))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Button("Xem tất cả") {
                    showChapterSheet = true
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(WakaTheme.tealBright)
            }

            ForEach(resolvedChapters.prefix(4)) { chapter in
                chapterRowButton(chapter)
            }
        }
        .padding(14)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
    }

    private var iPadChapterListPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Danh sách chương sách nói")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(resolvedChapters.count) chương")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.tealBright)
                }
                .padding(.bottom, 4)

                ForEach(resolvedChapters) { chapter in
                    chapterRowButton(chapter)
                }
            }
            .padding(18)
        }
    }

    private func chapterRowButton(_ chapter: AudioChapterItem) -> some View {
        let isCurrent = (chapter.index == displayedChapterIndex)
        let access = engine.canAccessChapter(
            book: book,
            chapterIndex: chapter.index,
            explicitResolution: explicitAccessResolution
        )
        let hasVerifiedOffline = offlineManager.verifiedOfflineAudioURL(
            for: book,
            chapterIndex: chapter.index,
            accountID: engine.activeAccountID
        ) != nil

        return Button {
            engine.selectChapter(chapter.index, in: book, explicitResolution: explicitAccessResolution)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(isCurrent ? WakaTheme.tealBright : WakaTheme.playerDark)
                        .frame(width: 34, height: 34)
                    if !access.allowed {
                        Image(systemName: "lock.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.vipGold)
                    } else if isCurrent && isThisBookActiveInEngine && engine.isPlaying {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.playerDark)
                    } else {
                        Text("\(chapter.index + 1)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isCurrent ? WakaTheme.playerDark : .white)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(chapter.title)
                        .font(.subheadline.weight(isCurrent ? .bold : .medium))
                        .foregroundStyle(isCurrent ? WakaTheme.tealBright : .white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 8) {
                        Text(WakaAudioFormat.clock(chapter.durationSeconds))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color(white: 0.65))

                        if chapter.isSampleFree {
                            Text("Nghe thử")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(WakaTheme.tealBright)
                        } else if !access.allowed {
                            Text("Yêu cầu quyền")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(WakaTheme.vipGold)
                        }

                        if hasVerifiedOffline {
                            Label("Đã tải", systemImage: "arrow.down.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(WakaTheme.tealBright)
                        }
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: isCurrent ? "speaker.wave.2.fill" : "play.circle")
                    .font(.body)
                    .foregroundStyle(isCurrent ? WakaTheme.tealBright : Color(white: 0.6))
            }
            .padding(11)
            .background(
                isCurrent ? WakaTheme.tealDeep.opacity(0.28) : WakaTheme.playerDark.opacity(0.6),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isCurrent ? WakaTheme.teal : WakaTheme.playerBorder, lineWidth: 1)
            )
        }
        .accessibilityIdentifier("audio.chapterRow.\(chapter.index)")
    }

    private func statusToastBanner(text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(WakaTheme.tealBright)
            Text(text)
                .font(.caption)
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Button {
                engine.clearBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color(white: 0.75))
            }
            .accessibilityLabel("Đóng thông báo")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(WakaTheme.teal.opacity(0.65), lineWidth: 1)
        )
    }

    // MARK: Sheets (Chapters, Voices, Sleep Timer, F14/F05 Console)

    private var chapterSelectionSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(resolvedChapters) { chapter in
                        chapterRowButton(chapter)
                    }
                }
                .padding(16)
            }
            .background(wakaAudioFlatBackdrop.ignoresSafeArea())
            .navigationTitle("Chọn chương sách nói")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { showChapterSheet = false }
                        .foregroundStyle(WakaTheme.tealBright)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var voiceSelectionSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Chọn giọng đọc bản địa (giữ nguyên vị trí đang nghe, không phát chồng)")
                        .font(.footnote)
                        .foregroundStyle(Color(white: 0.72))

                    ForEach(resolvedVoices) { voice in
                        let selected = (voice.id == displayedVoice.id)
                        Button {
                            engine.selectVoice(voice, for: book)
                            showVoiceSheet = false
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "person.wave.2")
                                    .font(.title3)
                                    .foregroundStyle(selected ? WakaTheme.tealBright : Color(white: 0.7))

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(voice.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                        Text(voice.regionLabel)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(WakaTheme.tealBright)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(WakaTheme.tealDeep.opacity(0.4), in: Capsule())
                                    }
                                    Text(voice.toneDescription)
                                        .font(.caption)
                                        .foregroundStyle(Color(white: 0.74))
                                        .multilineTextAlignment(.leading)
                                    Text(String(format: "Hệ số nhịp giọng chuẩn: %.2fx", voice.speedCalibration))
                                        .font(.caption2)
                                        .foregroundStyle(Color(white: 0.56))
                                }
                                Spacer()
                            }
                            .padding(13)
                            .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selected ? WakaTheme.tealBright : WakaTheme.playerBorder, lineWidth: 1)
                            )
                        }
                        .accessibilityIdentifier("audio.voiceOption.\(voice.id)")
                    }
                }
                .padding(16)
            }
            .background(wakaAudioFlatBackdrop.ignoresSafeArea())
            .navigationTitle("Đổi giọng đọc")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { showVoiceSheet = false }
                        .foregroundStyle(WakaTheme.tealBright)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var sleepTimerSelectionSheet: some View {
        NavigationStack {
            List {
                ForEach(WakaAudioSleepTimerPreset.allCases) { preset in
                    Button {
                        engine.setSleepTimer(preset)
                        showSleepTimerSheet = false
                    } label: {
                        HStack {
                            Text(preset.title)
                                .foregroundStyle(.white)
                            Spacer()
                            if engine.sleepTimerPreset == preset {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(WakaTheme.tealBright)
                            }
                        }
                    }
                    .listRowBackground(WakaTheme.playerElevated)
                }
            }
            .scrollContentBackground(.hidden)
            .background(wakaAudioFlatBackdrop.ignoresSafeArea())
            .navigationTitle("Hẹn giờ tắt phát (F14)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { showSleepTimerSheet = false }
                        .foregroundStyle(WakaTheme.tealBright)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var backgroundAndEntitlementConsole: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Label("Mô phỏng sự kiện thiết bị & nghe nền (F14)", systemImage: "iphone.radiowaves.left.and.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WakaTheme.tealBright)

                Text("Kiểm chứng rút tai nghe, cuộc gọi ngắt âm thanh, tắt màn hình và tuân thủ trạng thái dừng của người dùng.")
                    .font(.caption)
                    .foregroundStyle(Color(white: 0.72))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    consoleActionButton("Rút tai nghe", icon: "headphones.dots") {
                        engine.handleHeadphoneUnpluggedEvent()
                    }
                    consoleActionButton("Khóa màn hình", icon: "lock.iphone") {
                        engine.handleScreenLockSimulationCycle()
                    }
                    consoleActionButton("Bắt đầu cuộc gọi", icon: "phone.down.waves.left.and.right") {
                        engine.handleAudioInterruptionBegan()
                    }
                    consoleActionButton("Kết thúc cuộc gọi", icon: "phone.arrow.up.right") {
                        engine.handleAudioInterruptionEnded(shouldResumeFromSystem: true)
                    }
                }
            }
            .padding(14)
            .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            if explicitAccessResolution == nil {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Trạng thái quyền đọc / nghe thử (F05 & F15)", systemImage: "person.badge.key.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WakaTheme.vipGold)

                    Picker("Vai trò mô phỏng", selection: $engine.simulatedRoleState) {
                        ForEach(AccountRoleState.allCases) { role in
                            Text(role.displayTitle).tag(role)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(WakaTheme.tealBright)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            if !engine.diagnosticEvents.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nhật ký phiên âm thanh gần nhất")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(white: 0.75))

                    ForEach(engine.diagnosticEvents.prefix(6)) { ev in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ev.category)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WakaTheme.tealBright)
                            Text(ev.detail)
                                .font(.caption2)
                                .foregroundStyle(Color(white: 0.85))
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(14)
                .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func consoleActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(WakaTheme.playerBorder, lineWidth: 1)
            )
        }
    }
}

// MARK: - F14 Floating Mini Player Bar (Shared Across App & Audio Shelf)

struct WakaMiniPlayerBar: View {
    @ObservedObject private var engine = WakaAudioEngine.shared
    private let onExpandFullPlayer: (() -> Void)?
    @State private var showBuiltInExpandedSheet: Bool = false

    init() {
        self.onExpandFullPlayer = nil
    }

    init(onExpandFullPlayer: (() -> Void)?) {
        self.onExpandFullPlayer = onExpandFullPlayer
    }

    private var clampedProgressFraction: CGFloat {
        let raw = Double(engine.progressFraction)
        guard raw.isFinite else { return 0 }
        return CGFloat(min(max(raw, 0), 1))
    }

    private var miniSecondaryTimeline: String {
        let clock = WakaAudioFormat.clock(engine.currentSeconds)
        return engine.displaySecondarySubtitle.isEmpty ? clock : "\(engine.displaySecondarySubtitle) • \(clock)"
    }

    var body: some View {
        if engine.hasActiveSession {
            VStack(spacing: 0) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(WakaTheme.playerBorder)
                        Rectangle()
                            .fill(WakaTheme.tealBright)
                            .frame(width: max(0, geo.size.width * clampedProgressFraction))
                    }
                }
                .frame(height: 3)

                HStack(spacing: 11) {
                    Button {
                        if let onExpandFullPlayer {
                            onExpandFullPlayer()
                        } else {
                            showBuiltInExpandedSheet = true
                        }
                    } label: {
                        HStack(spacing: 10) {
                            WakaAudioCoverArtworkView(
                                cover: engine.displayCoverSpec,
                                title: engine.displayPrimaryTitle,
                                subtitle: "",
                                size: CGSize(width: 40, height: 46)
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(engine.activeSourceKind == .podcastEpisode ? "PODCAST/FM" : "SÁCH NÓI")
                                        .font(.system(size: 9, weight: .heavy))
                                        .foregroundStyle(WakaTheme.tealBright)
                                    if engine.sleepTimerPreset != .off {
                                        Text(
                                            engine.sleepTimerRemainingSeconds.map {
                                                "• Hẹn giờ \(WakaAudioFormat.clock($0))"
                                            } ?? "• Hẹn giờ"
                                        )
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(WakaTheme.vipGold)
                                    }
                                }
                                Text(engine.displayPrimaryTitle)
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(miniSecondaryTimeline)
                                    .font(.caption2)
                                    .foregroundStyle(Color(white: 0.72))
                                    .lineLimit(1)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    Button {
                        engine.togglePlayPause()
                    } label: {
                        Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(WakaTheme.playerDark)
                            .frame(width: 36, height: 36)
                            .background(WakaTheme.tealBright, in: Circle())
                    }
                    .accessibilityLabel(engine.isPlaying ? "Tạm dừng trên thanh thu nhỏ" : "Phát trên thanh thu nhỏ")

                    Button {
                        engine.skip(by: 15)
                    } label: {
                        Image(systemName: "goforward.15")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Tua nhanh 15 giây")

                    Button {
                        engine.stopAndClearSession()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(white: 0.72))
                            .frame(width: 28, height: 28)
                    }
                    .accessibilityLabel("Đóng thanh phát thu nhỏ")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .background(wakaAudioFlatBackdrop, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(WakaTheme.playerBorder, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.45), radius: 12, x: 0, y: 5)
            .accessibilityIdentifier("audio.miniPlayerBar")
            .onChange(of: engine.hasActiveSession) { _, active in
                if !active {
                    showBuiltInExpandedSheet = false
                }
            }
            .sheet(isPresented: $showBuiltInExpandedSheet) {
                if engine.activeSourceKind != .podcastEpisode, let book = engine.activeBook {
                    AudioView(book: book)
                        .preferredColorScheme(.dark)
                } else {
                    NavigationStack {
                        WakaPodcastFMView()
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button("Đóng") { showBuiltInExpandedSheet = false }
                                        .foregroundStyle(WakaTheme.tealBright)
                                }
                            }
                    }
                    .preferredColorScheme(.dark)
                }
            }
        }
    }
}

// MARK: - F15 Offline Audio Download & Airplane Mode View

struct WakaOfflineAudioCenterView: View {
    let focusedBook: Book?

    @ObservedObject private var offlineManager = WakaOfflineAudioManager.shared
    @ObservedObject private var engine = WakaAudioEngine.shared

    init() {
        self.focusedBook = nil
    }

    init(focusedBook: Book?) {
        self.focusedBook = focusedBook
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                connectivityAndStorageCard

                if let book = focusedBook {
                    focusedBookDownloadCard(book: book)
                }

                otherAccountPackagesSection

                if !offlineManager.recentLogs.isEmpty {
                    offlineAuditLogSection
                }
            }
            .padding(16)
        }
        .background(wakaAudioFlatBackdrop)
    }

    private var connectivityAndStorageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    offlineManager.isEffectivelyOnline ? "Mạng sẵn sàng tải gói ngoại tuyến" : "Đang bật Chế độ Máy bay / Mất mạng",
                    systemImage: offlineManager.isEffectivelyOnline ? "wifi" : "airplane"
                )
                .font(.subheadline.weight(.bold))
                .foregroundStyle(offlineManager.isEffectivelyOnline ? WakaTheme.tealBright : WakaTheme.vipGold)

                Spacer()
            }

            Toggle(isOn: $offlineManager.isAirplaneModeSimulated) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Chế độ Máy bay (lưu qua lần mở lại)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Kiểm chứng mở ứng dụng khi mất mạng và nghe lại gói đã xác minh đủ quyền.")
                        .font(.caption2)
                        .foregroundStyle(Color(white: 0.7))
                }
            }
            .tint(WakaTheme.vipGold)
            .accessibilityIdentifier("offline.airplaneToggle")

            Toggle(isOn: $offlineManager.isLowStorageSimulated) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mô phỏng hết dung lượng bộ nhớ")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Dừng ghi tệp an toàn khi thiếu bộ nhớ, không tạo bản hoàn tất giả.")
                        .font(.caption2)
                        .foregroundStyle(Color(white: 0.7))
                }
            }
            .tint(WakaTheme.coral)
            .accessibilityIdentifier("offline.lowStorageToggle")

            Button {
                offlineManager.simulateAppCloseAndRelaunchReload()
            } label: {
                Label("Mô phỏng đóng ứng dụng & nạp lại từ đĩa", systemImage: "arrow.clockwise.icloud")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(WakaTheme.playerBorder, lineWidth: 1)
                    )
            }
            .accessibilityIdentifier("offline.relaunchReloadButton")
        }
        .padding(14)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
    }

    private func focusedBookDownloadCard(book: Book) -> some View {
        let st = offlineManager.state(for: book, accountID: engine.activeAccountID)
        let pct = Int((st.progressFraction * 100).rounded())

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                WakaAudioCoverArtworkView(
                    cover: book.cover,
                    title: book.title,
                    subtitle: book.author,
                    size: CGSize(width: 56, height: 74)
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(st.status.displayTitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(statusAccentColor(st.status))
                    Text("\(WakaAudioFormat.byteCount(st.downloadedBytes)) / \(WakaAudioFormat.byteCount(st.totalExpectedBytes)) • Tiến độ \(pct)%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Color(white: 0.72))
                }
                Spacer()
            }

            ProgressView(value: st.progressFraction)
                .tint(statusAccentColor(st.status))

            Text(st.statusDetailMessage)
                .font(.caption)
                .foregroundStyle(Color(white: 0.85))

            if let preserved = st.preservedPreviousVersionBanner {
                HStack(spacing: 8) {
                    Image(systemName: "shield.checkered")
                        .foregroundStyle(WakaTheme.tealBright)
                    Text(preserved)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WakaTheme.tealDeep.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            // Primary download & deterministic 30% / 90% interruption controls
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                Button {
                    offlineManager.startDownload(for: book, accountID: engine.activeAccountID, stopAtFraction: nil)
                } label: {
                    offlineActionLabel("Tải đủ 100%", icon: "arrow.down.circle.fill", primary: true)
                }
                .accessibilityIdentifier("offline.downloadButton")

                if st.status == .pausedPartial || st.status == .failedNetworkOffline || st.status == .failedInsufficientStorage || st.status == .incompleteCorrupted {
                    Button {
                        offlineManager.resumeDownload(for: book, accountID: engine.activeAccountID)
                    } label: {
                        offlineActionLabel("Tải tiếp (\(pct)%)", icon: "play.fill", primary: true)
                    }
                    .accessibilityIdentifier("offline.resumeButton")
                } else if st.status == .downloading {
                    Button {
                        offlineManager.pauseActiveDownload(for: book, accountID: engine.activeAccountID)
                    } label: {
                        offlineActionLabel("Tạm dừng ngay", icon: "pause.fill", primary: false)
                    }
                } else {
                    Button {
                        _ = offlineManager.verifyPackageOnDisk(for: book, accountID: engine.activeAccountID)
                    } label: {
                        offlineActionLabel("Xác minh CRC32", icon: "checkmark.shield", primary: false)
                    }
                }

                Button {
                    offlineManager.startDownload(for: book, accountID: engine.activeAccountID, stopAtFraction: 0.30)
                } label: {
                    offlineActionLabel("Tải & ngắt ở 30%", icon: "scissors", primary: false)
                }
                .accessibilityIdentifier("offline.interrupt30Button")

                Button {
                    offlineManager.startDownload(for: book, accountID: engine.activeAccountID, stopAtFraction: 0.90)
                } label: {
                    offlineActionLabel("Tải & ngắt ở 90%", icon: "scissors.badge.ellipsis", primary: false)
                }
                .accessibilityIdentifier("offline.interrupt90Button")
            }

            if st.hasPlayableVerifiedPackage {
                HStack(spacing: 8) {
                    Button {
                        offlineManager.attemptVersionUpdate(
                            for: book,
                            accountID: engine.activeAccountID,
                            simulateFailureAtHalfway: true
                        )
                    } label: {
                        offlineActionLabel("Cập nhật v+1 lỗi (giữ bản cũ)", icon: "arrow.triangle.2.circlepath.circle", primary: false)
                    }

                    Button {
                        offlineManager.simulateMissingChapterFile(for: book, accountID: engine.activeAccountID)
                    } label: {
                        offlineActionLabel("Thử thiếu 1 tệp", icon: "doc.badge.gearshape", primary: false)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        engine.loadAudiobook(book: book, chapterIndex: nil, autoPlay: true)
                    } label: {
                        offlineActionLabel("Phát bản ngoại tuyến", icon: "headphones", primary: true)
                    }

                    Button(role: .destructive) {
                        offlineManager.deleteDownloadedPackage(for: book, accountID: engine.activeAccountID)
                    } label: {
                        offlineActionLabel("Xóa gói tải", icon: "trash", primary: false)
                    }
                }
            }

            // Per-chapter file integrity table
            VStack(alignment: .leading, spacing: 6) {
                Text("Trạng thái tệp từng chương trên ổ đĩa")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(white: 0.72))

                ForEach(st.chapters) { ch in
                    HStack(spacing: 8) {
                        Image(systemName: ch.isVerifiedOnDisk ? "checkmark.circle.fill" : "clock.badge.exclamationmark")
                            .font(.caption)
                            .foregroundStyle(ch.isVerifiedOnDisk ? WakaTheme.tealBright : WakaTheme.vipGold)
                        Text(ch.chapterTitle)
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        Text("\(WakaAudioFormat.byteCount(ch.downloadedBytes))/\(WakaAudioFormat.byteCount(ch.expectedBytes))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color(white: 0.65))
                    }
                }
            }
            .padding(10)
            .background(WakaTheme.playerDark, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(15)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var otherAccountPackagesSection: some View {
        let others = offlineManager.allStatesForAccount(engine.activeAccountID)
            .filter { $0.bookID != focusedBook?.id }
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Các gói âm thanh khác của tài khoản hiện tại")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)

                ForEach(others) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.bookTitle)
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.white)
                            Text(item.status.displayTitle)
                                .font(.caption2)
                                .foregroundStyle(statusAccentColor(item.status))
                        }
                        Spacer()
                        Text("\(Int((item.progressFraction * 100).rounded()))%")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(WakaTheme.tealBright)
                    }
                    .padding(12)
                    .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    private var offlineAuditLogSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nhật ký kiểm định ngoại tuyến (F15)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(white: 0.72))

            ForEach(offlineManager.recentLogs.prefix(6)) { log in
                HStack(alignment: .top, spacing: 8) {
                    Text(log.category)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WakaTheme.tealBright)
                        .frame(width: 112, alignment: .leading)
                    Text(log.detail)
                        .font(.caption2)
                        .foregroundStyle(Color(white: 0.85))
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func offlineActionLabel(_ text: String, icon: String, primary: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
            Text(text)
                .font(.caption.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(primary ? WakaTheme.playerDark : .white)
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(
            primary ? WakaTheme.tealBright : WakaTheme.playerDark,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(primary ? WakaTheme.tealBright : WakaTheme.playerBorder, lineWidth: 1)
        )
    }

    private func statusAccentColor(_ status: WakaAudioOfflinePackageStatus) -> Color {
        switch status {
        case .completedVerified: return WakaTheme.tealBright
        case .downloading: return WakaTheme.teal
        case .pausedPartial, .failedNetworkOffline: return WakaTheme.vipGold
        case .incompleteCorrupted, .failedInsufficientStorage: return WakaTheme.coral
        case .notDownloaded: return Color(white: 0.65)
        }
    }
}

// MARK: - F18 Podcast & Live FM Studio View

struct WakaPodcastFMView: View {
    let shows: [PodcastShow]
    let returnBook: Book?

    @ObservedObject private var engine = WakaAudioEngine.shared
    @State private var selectedShowID: String = ""
    @State private var isScrubbingPodcast: Bool = false
    @State private var podcastScrubPreview: Double = 0

    init() {
        self.shows = WakaAudioSampleCatalog.podcastShows
        self.returnBook = nil
    }

    init(shows: [PodcastShow], returnBook: Book? = nil) {
        self.shows = shows.isEmpty ? WakaAudioSampleCatalog.podcastShows : shows
        self.returnBook = returnBook
    }

    private var activeSelectedShow: PodcastShow {
        if let found = shows.first(where: { $0.id == selectedShowID }) {
            return found
        }
        if let activeShow = engine.activePodcastShow,
           let matched = shows.first(where: { $0.id == activeShow.id }) {
            return matched
        }
        return shows[0]
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                audiobookHandoffCard

                if engine.activeSourceKind == .podcastEpisode {
                    nowPlayingPodcastControlCard
                }

                showCarouselSelector

                selectedShowHeaderCard(activeSelectedShow)

                episodeListCard(for: activeSelectedShow)
            }
            .padding(16)
        }
        .background(wakaAudioFlatBackdrop)
        .onAppear {
            if selectedShowID.isEmpty {
                selectedShowID = engine.activePodcastShow?.id ?? shows.first?.id ?? ""
            }
        }
    }

    @ViewBuilder
    private var audiobookHandoffCard: some View {
        let candidateBook = returnBook ?? engine.lastAudiobookContext
        if let candidateBook {
            let saved = engine.savedCheckpoint(for: candidateBook)
            let isAudiobookCurrentlyPlaying = (engine.activeSourceKind == .audiobook && engine.activeBook?.id == candidateBook.id)

            HStack(spacing: 12) {
                Image(systemName: "headphones.circle.fill")
                    .font(.title2)
                    .foregroundStyle(WakaTheme.tealBright)

                VStack(alignment: .leading, spacing: 3) {
                    Text(isAudiobookCurrentlyPlaying ? "Đang phát sách nói: \(candidateBook.title)" : "Quay lại sách nói: \(candidateBook.title)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let saved {
                        Text("Tiến độ lưu riêng: Chương \(saved.chapterIndex + 1) • \(WakaAudioFormat.clock(saved.positionSeconds))")
                            .font(.caption2)
                            .foregroundStyle(Color(white: 0.75))
                    } else {
                        Text("Chuyển đổi tức thì giữa Podcast/FM và Sách nói, không tồn tại hai nguồn phát.")
                            .font(.caption2)
                            .foregroundStyle(Color(white: 0.75))
                    }
                }

                Spacer(minLength: 6)

                if !isAudiobookCurrentlyPlaying {
                    Button {
                        engine.loadAudiobook(book: candidateBook, chapterIndex: nil, autoPlay: true)
                    } label: {
                        Text("Phát sách nói")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WakaTheme.playerDark)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(WakaTheme.tealBright, in: Capsule())
                    }
                    .accessibilityIdentifier("podcast.returnToAudiobookButton")
                }
            }
            .padding(13)
            .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(WakaTheme.teal.opacity(0.6), lineWidth: 1)
            )
        }
    }

    private var nowPlayingPodcastControlCard: some View {
        let maxDur = max(engine.durationSeconds, 1.0)
        let shownSec = isScrubbingPodcast ? podcastScrubPreview : engine.currentSeconds

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(engine.activePodcastShow?.isLiveFMStyle == true ? "ĐANG PHÁT SÓNG FM" : "ĐANG PHÁT PODCAST")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(WakaTheme.playerDark)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(WakaTheme.tealBright, in: Capsule())

                Spacer()

                Text("Nguồn phát duy nhất")
                    .font(.caption2)
                    .foregroundStyle(Color(white: 0.7))
            }

            Text(engine.activePodcastEpisode?.title ?? "")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)

            Slider(
                value: Binding(
                    get: { min(maxDur, max(0, shownSec)) },
                    set: { podcastScrubPreview = $0 }
                ),
                in: 0...maxDur,
                onEditingChanged: { editing in
                    if editing {
                        isScrubbingPodcast = true
                        podcastScrubPreview = engine.currentSeconds
                    } else {
                        engine.seek(to: podcastScrubPreview)
                        isScrubbingPodcast = false
                    }
                }
            )
            .tint(WakaTheme.tealBright)

            HStack {
                Text(WakaAudioFormat.clock(shownSec))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Color(white: 0.72))
                Spacer()

                HStack(spacing: 18) {
                    Button { engine.stepToAdjacentTrack(forward: false) } label: {
                        Image(systemName: "backward.end.fill").foregroundStyle(.white)
                    }
                    Button { engine.skip(by: -15) } label: {
                        Image(systemName: "gobackward.15").foregroundStyle(.white)
                    }
                    Button { engine.togglePlayPause() } label: {
                        Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title)
                            .foregroundStyle(WakaTheme.tealBright)
                    }
                    Button { engine.skip(by: 15) } label: {
                        Image(systemName: "goforward.15").foregroundStyle(.white)
                    }
                    Button { engine.stepToAdjacentTrack(forward: true) } label: {
                        Image(systemName: "forward.end.fill").foregroundStyle(.white)
                    }
                }

                Spacer()
                Text(WakaAudioFormat.clock(maxDur))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Color(white: 0.72))
            }
        }
        .padding(14)
        .background(WakaTheme.tealDeep.opacity(0.26), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WakaTheme.tealBright.opacity(0.6), lineWidth: 1)
        )
    }

    private var showCarouselSelector: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Kênh Podcast & Đài FM Waka")
                .font(.headline)
                .foregroundStyle(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(shows) { show in
                        let selected = (show.id == activeSelectedShow.id)
                        Button {
                            selectedShowID = show.id
                        } label: {
                            HStack(spacing: 10) {
                                WakaAudioCoverArtworkView(
                                    cover: show.cover,
                                    title: show.title,
                                    subtitle: show.hostName,
                                    size: CGSize(width: 48, height: 48)
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 5) {
                                        if show.isLiveFMStyle {
                                            Text("FM")
                                                .font(.system(size: 9, weight: .black))
                                                .foregroundStyle(WakaTheme.playerDark)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(WakaTheme.vipGold, in: Capsule())
                                        }
                                        Text(show.categoryLabel)
                                            .font(.caption2)
                                            .foregroundStyle(WakaTheme.tealBright)
                                    }
                                    Text(show.title)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(show.hostName)
                                        .font(.caption2)
                                        .foregroundStyle(Color(white: 0.7))
                                        .lineLimit(1)
                                }
                            }
                            .padding(10)
                            .frame(width: 245, alignment: .leading)
                            .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selected ? WakaTheme.tealBright : WakaTheme.playerBorder, lineWidth: selected ? 1.5 : 1)
                            )
                        }
                    }
                }
            }
        }
    }

    private func selectedShowHeaderCard(_ show: PodcastShow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(show.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(show.episodes.count) tập")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.tealBright)
            }
            Text("Dẫn chương trình: \(show.hostName)")
                .font(.caption.weight(.medium))
                .foregroundStyle(Color(white: 0.78))
            Text(show.description)
                .font(.caption)
                .foregroundStyle(Color(white: 0.7))
        }
        .padding(14)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func episodeListCard(for show: PodcastShow) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Danh sách tập (tiến độ lưu độc lập từng tập)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)

            ForEach(show.episodes) { episode in
                let isCurrentEpisode = (engine.activeSourceKind == .podcastEpisode && engine.activePodcastEpisode?.id == episode.id)
                let savedEp = engine.episodeProgress(for: episode)
                let livePos = isCurrentEpisode ? engine.currentSeconds : (savedEp?.positionSeconds ?? 0)
                let frac = episode.durationSeconds > 0 ? min(1.0, max(0, livePos / episode.durationSeconds)) : 0

                Button {
                    if isCurrentEpisode {
                        engine.togglePlayPause()
                    } else {
                        engine.playPodcastEpisode(episode, in: show, autoPlay: true)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: (isCurrentEpisode && engine.isPlaying) ? "pause.circle.fill" : "play.circle.fill")
                                .font(.title2)
                                .foregroundStyle(isCurrentEpisode ? WakaTheme.tealBright : .white)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(episode.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(isCurrentEpisode ? WakaTheme.tealBright : .white)
                                    .multilineTextAlignment(.leading)

                                Text(episode.summary)
                                    .font(.caption)
                                    .foregroundStyle(Color(white: 0.74))
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(episode.publishedLabel)
                                        .font(.caption2)
                                        .foregroundStyle(Color(white: 0.6))

                                    if isCurrentEpisode ? frac >= 1 : savedEp?.isCompleted == true {
                                        Text("• Đã nghe xong")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(WakaTheme.tealBright)
                                    } else if livePos > 0.5 {
                                        Text("• Đang nghe \(WakaAudioFormat.clock(livePos)) / \(WakaAudioFormat.clock(episode.durationSeconds))")
                                            .font(.caption2.monospacedDigit().weight(.semibold))
                                            .foregroundStyle(WakaTheme.vipGold)
                                    }
                                }
                            }
                            Spacer(minLength: 0)
                        }

                        if frac > 0.005 {
                            ProgressView(value: frac)
                                .tint(WakaTheme.tealBright)
                        }
                    }
                    .padding(13)
                    .background(
                        isCurrentEpisode ? WakaTheme.tealDeep.opacity(0.28) : WakaTheme.playerElevated,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isCurrentEpisode ? WakaTheme.tealBright : WakaTheme.playerBorder, lineWidth: 1)
                    )
                }
                .accessibilityIdentifier("podcast.episodeRow.\(episode.id)")
            }
        }
    }
}

// MARK: - Private Vector Cover Artwork Renderer

private struct WakaAudioCoverArtworkView: View {
    let cover: CoverArtworkSpec
    let title: String
    let subtitle: String
    let size: CGSize

    var body: some View {
        let compact = size.width < 65
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    Color(hex: cover.primaryHex),
                    Color(hex: cover.secondaryHex)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                Circle()
                    .stroke(Color(hex: cover.accentHex).opacity(0.26), lineWidth: compact ? 1 : 2)
                    .frame(width: geo.size.width * 0.9, height: geo.size.width * 0.9)
                    .offset(x: geo.size.width * 0.28, y: -geo.size.height * 0.15)
            }

            if compact {
                Image(systemName: cover.symbolName.isEmpty ? "headphones" : cover.symbolName)
                    .font(.system(size: min(size.width, size.height) * 0.42, weight: .semibold))
                    .foregroundStyle(Color(hex: cover.accentHex))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(cover.editionTag.uppercased())
                            .font(.system(size: 9, weight: .heavy))
                            .tracking(0.8)
                            .foregroundStyle(Color(hex: cover.accentHex))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.32), in: Capsule())
                        Spacer()
                        Image(systemName: cover.symbolName.isEmpty ? "headphones" : cover.symbolName)
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Color(hex: cover.accentHex))
                    }

                    Spacer()

                    Text(title)
                        .font(.system(size: max(12, size.width * 0.095), weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(3)

                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: max(10, size.width * 0.068), weight: .medium))
                            .foregroundStyle(Color(white: 0.85))
                            .lineLimit(1)
                    }
                }
                .padding(max(8, size.width * 0.08))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: compact ? 8 : 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 8 : 16, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        )
    }
}

enum PodcastResume {
    static func index(of episode: PodcastEpisode, showID: String, episodes: [PodcastEpisode]) -> Int? {
        guard episode.showID == showID, episode.episodeNumber > 0,
              episode.durationSeconds.isFinite, episode.durationSeconds > 0 else { return nil }
        return episodes.firstIndex(of: episode)
    }

    static func position(_ saved: Double?, completed: Bool, duration: Double) -> Double {
        guard !completed, let saved, saved.isFinite, saved > 0,
              duration.isFinite, saved < duration - 2 else { return 0 }
        return saved
    }

    static func rate(_ value: Double?) -> Double {
        guard let value, value.isFinite, value >= 0.75 else { return 1 }
        return min(2, value)
    }
}
