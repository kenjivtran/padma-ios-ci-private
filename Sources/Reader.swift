import SwiftUI
import Foundation
import PDFKit
import UIKit
#if canImport(ZIPFoundation)
import ZIPFoundation
#endif

// MARK: - Core Model Safe Factory (Reader.swift)

private enum ReaderCoreFactory {
    private struct ProgressSeed: Encodable {
        let bookID: String
        let accountID: String
        let format: BookFormat
        let chapterIndex: Int
        let paragraphIndex: Int
        let paragraphID: String?
        let pdfPageIndex: Int
        let pdfZoomScale: Double
        let pdfPanX: Double
        let pdfPanY: Double
        let pdfUserRotationByPage: [String: Int]
        let comicChapterIndex: Int
        let comicPanelIndex: Int
        let comicScrollOffset: Double
        let audioChapterIndex: Int
        let audioPositionSeconds: Double
        let audioPlaybackRate: Double
        let selectedVoiceID: String?
        let completionFraction: Double
        let lastUpdatedAt: Date
        let isConfirmedSaved: Bool
    }

    private struct HighlightSeed: Encodable {
        let id: String
        let bookID: String
        let accountID: String
        let chapterIndex: Int
        let paragraphIndex: Int
        let endParagraphIndex: Int
        let startCharOffset: Int
        let endCharOffset: Int
        let highlightedText: String
        let noteText: String
        let color: HighlightColorOption
        let createdAt: Date
        let updatedAt: Date
        let deviceName: String
        let revision: Int
        let dedupSignature: String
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
        let footnotes: [FootnoteItem]
    }

    private struct ChapterSeed: Encodable {
        let id: String
        let index: Int
        let title: String
        let subtitle: String?
        let isSampleFree: Bool
        let estimatedMinutes: Int
        let paragraphs: [BookParagraph]
    }

    private struct TOCSeed: Encodable {
        let id: String
        let title: String
        let level: Int
        let chapterIndex: Int
        let paragraphIndex: Int
        let children: [TOCEntry]
    }

    private struct JumpSeed: Encodable {
        let id: UUID
        let chapterIndex: Int
        let paragraphIndex: Int
        let label: String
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
        let panels: [ComicPanelItem]
    }

    private static let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        return enc
    }()

    private static let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    private static func transcode<S: Encodable, T: Decodable>(_ seed: S, as target: T.Type) -> T {
        do {
            let data = try encoder.encode(seed)
            return try decoder.decode(T.self, from: data)
        } catch {
            let fallbackEncoder = JSONEncoder()
            let fallbackDecoder = JSONDecoder()
            let data = try! fallbackEncoder.encode(seed)
            return try! fallbackDecoder.decode(T.self, from: data)
        }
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
        lastUpdatedAt: Date = Date(),
        isConfirmedSaved: Bool = true
    ) -> ReadingProgress {
        transcode(
            ProgressSeed(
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
            ),
            as: ReadingProgress.self
        )
    }

    static func computeHighlightSignature(
        accountID: String,
        bookID: String,
        chapterIndex: Int,
        paragraphIndex: Int,
        endParagraphIndex: Int,
        startCharOffset: Int,
        endCharOffset: Int,
        highlightedText: String
    ) -> String {
        return HighlightNote.computeSignature(bookID: bookID, accountID: accountID,
            chapterIndex: chapterIndex, paragraphIndex: paragraphIndex, endParagraphIndex: endParagraphIndex,
            startCharOffset: startCharOffset, endCharOffset: endCharOffset)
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
        color: HighlightColorOption,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deviceName: String = UIDevice.current.name,
        revision: Int = 1,
        dedupSignature: String? = nil
    ) -> HighlightNote {
        let sig = dedupSignature ?? computeHighlightSignature(
            accountID: accountID,
            bookID: bookID,
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            endParagraphIndex: endParagraphIndex,
            startCharOffset: startCharOffset,
            endCharOffset: endCharOffset,
            highlightedText: highlightedText
        )
        return transcode(
            HighlightSeed(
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
                dedupSignature: sig
            ),
            as: HighlightNote.self
        )
    }

    static func makeFootnote(
        id: String,
        marker: String,
        noteText: String,
        linkedChapterIndex: Int? = nil,
        linkedParagraphIndex: Int? = nil
    ) -> FootnoteItem {
        transcode(
            FootnoteSeed(
                id: id,
                marker: marker,
                noteText: noteText,
                linkedChapterIndex: linkedChapterIndex,
                linkedParagraphIndex: linkedParagraphIndex
            ),
            as: FootnoteItem.self
        )
    }

    static func makeParagraph(
        id: String,
        index: Int,
        text: String,
        headingLevel: Int? = nil,
        illustrationTitle: String? = nil,
        illustrationSymbol: String? = nil,
        illustrationPaletteHex: [String] = [],
        footnotes: [FootnoteItem] = []
    ) -> BookParagraph {
        transcode(
            ParagraphSeed(
                id: id,
                index: index,
                text: text,
                headingLevel: headingLevel,
                illustrationTitle: illustrationTitle,
                illustrationSymbol: illustrationSymbol,
                illustrationPaletteHex: illustrationPaletteHex,
                footnotes: footnotes
            ),
            as: BookParagraph.self
        )
    }

    static func makeChapter(
        id: String,
        index: Int,
        title: String,
        subtitle: String? = nil,
        isSampleFree: Bool,
        estimatedMinutes: Int,
        paragraphs: [BookParagraph]
    ) -> BookChapter {
        transcode(
            ChapterSeed(
                id: id,
                index: index,
                title: title,
                subtitle: subtitle,
                isSampleFree: isSampleFree,
                estimatedMinutes: estimatedMinutes,
                paragraphs: paragraphs
            ),
            as: BookChapter.self
        )
    }

    static func makeTOC(
        id: String,
        title: String,
        level: Int,
        chapterIndex: Int,
        paragraphIndex: Int,
        children: [TOCEntry] = []
    ) -> TOCEntry {
        transcode(
            TOCSeed(
                id: id,
                title: title,
                level: level,
                chapterIndex: chapterIndex,
                paragraphIndex: paragraphIndex,
                children: children
            ),
            as: TOCEntry.self
        )
    }

    static func makeJumpLocation(
        chapterIndex: Int,
        paragraphIndex: Int,
        label: String
    ) -> ReadingJumpLocation {
        transcode(
            JumpSeed(
                id: UUID(),
                chapterIndex: chapterIndex,
                paragraphIndex: paragraphIndex,
                label: label
            ),
            as: ReadingJumpLocation.self
        )
    }

    static func makePDFPage(
        id: String,
        pageNumber: Int,
        title: String,
        bodySummary: String,
        isScannedImage: Bool,
        isLandscape: Bool,
        intrinsicRotationDegrees: Int,
        diagramLabels: [String]
    ) -> PDFPageItem {
        transcode(
            PDFPageSeed(
                id: id,
                pageNumber: pageNumber,
                title: title,
                bodySummary: bodySummary,
                isScannedImage: isScannedImage,
                isLandscape: isLandscape,
                intrinsicRotationDegrees: intrinsicRotationDegrees,
                diagramLabels: diagramLabels
            ),
            as: PDFPageItem.self
        )
    }

    static func makeComicPanel(
        id: String,
        panelIndex: Int,
        caption: String,
        dialogue: String,
        sceneSymbol: String,
        aspectRatioHeightOverWidth: Double,
        paletteHex: [String],
        simulatedLoadDelayMs: Int,
        failsOnFirstLoad: Bool
    ) -> ComicPanelItem {
        transcode(
            ComicPanelSeed(
                id: id,
                panelIndex: panelIndex,
                caption: caption,
                dialogue: dialogue,
                sceneSymbol: sceneSymbol,
                aspectRatioHeightOverWidth: aspectRatioHeightOverWidth,
                paletteHex: paletteHex,
                simulatedLoadDelayMs: simulatedLoadDelayMs,
                failsOnFirstLoad: failsOnFirstLoad
            ),
            as: ComicPanelItem.self
        )
    }

    static func makeComicChapter(
        id: String,
        index: Int,
        title: String,
        isSampleFree: Bool,
        panels: [ComicPanelItem]
    ) -> ComicChapterItem {
        transcode(
            ComicChapterSeed(
                id: id,
                index: index,
                title: title,
                isSampleFree: isSampleFree,
                panels: panels
            ),
            as: ComicChapterItem.self
        )
    }
}

// MARK: - Supporting Reader Models & Entitlement Engine (F05, F06, F10, F16, F17, F22)

private struct ReaderAccountProfile: Codable, Identifiable, Equatable {
    let id: String
    var displayName: String
    var roleState: AccountRoleState
    var purchasedBookIDs: Set<String>
}

private struct ReaderEntitlementStatus: Equatable {
    let decision: AccessDecisionKind
    let roleState: AccountRoleState
    let isBookPurchased: Bool
    let statusBadgeText: String
    let primaryActionTitle: String
    let secondaryActionTitle: String?
    let explanation: String
    let simulationNotice: String
    let unlockedUnitIndices: Set<Int>

    func canOpenUnit(_ index: Int) -> Bool {
        unlockedUnitIndices.contains(index)
    }

    var firstSampleUnitIndex: Int? {
        unlockedUnitIndices.sorted().first
    }
}

private struct ReaderBookshelfEntry: Codable, Identifiable, Equatable {
    var id: String { "\(accountID)::\(bookID)" }
    let accountID: String
    let bookID: String
    var bookTitle: String
    var format: BookFormat
    var locationSummary: String
    var completionFraction: Double
    var updatedAt: Date
}

private struct ReaderChapterCommentDraft: Codable, Identifiable, Equatable {
    var id: String { "\(accountID)::\(bookID)::ch\(chapterIndex)" }
    let accountID: String
    let bookID: String
    let chapterIndex: Int
    var draftText: String
    var updatedAt: Date
}

private struct ReaderSyncConflictLog: Codable, Identifiable, Equatable {
    let id: String
    let accountID: String
    let bookID: String
    let noteID: String
    let deviceSummary: String
    let policyDescription: String
    let timestamp: Date
}

private struct ReaderDiskSnapshot: Codable {
    var activeAccountID: String
    var accounts: [String: ReaderAccountProfile]
    var progressByKey: [String: ReadingProgress]
    var highlightsByKey: [String: [HighlightNote]]
    var preferencesByAccount: [String: ReaderPreferences]
    var bookshelfByAccount: [String: [ReaderBookshelfEntry]]
    var commentDraftsByKey: [String: ReaderChapterCommentDraft]
    var processedSyncOperationIDs: Set<String>
    var conflictLogs: [ReaderSyncConflictLog]
}

private final class WakaReaderPersistence {
    static let shared = WakaReaderPersistence()

    private let lock = NSLock()
    private let defaultsKey = "waka.local.reader.snapshot.v1"
    private let fileURL: URL

    private let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        return enc
    }()

    private let decoder: JSONDecoder = {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return dec
    }()

    private var snapshot: ReaderDiskSnapshot

    private init() {
        let baseDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = baseDir.appendingPathComponent("WakaLocalReaderStore", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = folder.appendingPathComponent("reader_snapshot_v1.json")

        let defaultAccounts: [String: ReaderAccountProfile] = [
            "acc_user_a": ReaderAccountProfile(
                id: "acc_user_a",
                displayName: "Nguyễn Thảo Linh (Tài khoản A)",
                roleState: .vipMember,
                purchasedBookIDs: []
            ),
            "acc_user_b": ReaderAccountProfile(
                id: "acc_user_b",
                displayName: "Trần Quốc Minh (Tài khoản B)",
                roleState: .trialReader,
                purchasedBookIDs: []
            )
        ]

        let initial = ReaderDiskSnapshot(
            activeAccountID: "acc_user_a",
            accounts: defaultAccounts,
            progressByKey: [:],
            highlightsByKey: [:],
            preferencesByAccount: [:],
            bookshelfByAccount: [:],
            commentDraftsByKey: [:],
            processedSyncOperationIDs: [],
            conflictLogs: []
        )

        if let fileData = try? Data(contentsOf: fileURL),
           let loaded = try? decoder.decode(ReaderDiskSnapshot.self, from: fileData) {
            self.snapshot = Self.sanitized(loaded, fallbackAccounts: defaultAccounts)
        } else if let defaultsData = UserDefaults.standard.data(forKey: defaultsKey),
                  let loaded = try? decoder.decode(ReaderDiskSnapshot.self, from: defaultsData) {
            self.snapshot = Self.sanitized(loaded, fallbackAccounts: defaultAccounts)
        } else {
            self.snapshot = initial
        }
    }

    private static func sanitized(
        _ raw: ReaderDiskSnapshot,
        fallbackAccounts: [String: ReaderAccountProfile]
    ) -> ReaderDiskSnapshot {
        var cleaned = raw
        for (key, profile) in fallbackAccounts where cleaned.accounts[key] == nil {
            cleaned.accounts[key] = profile
        }
        if cleaned.accounts[cleaned.activeAccountID] == nil {
            cleaned.activeAccountID = "acc_user_a"
        }
        for (scopeKey, list) in cleaned.highlightsByKey {
            cleaned.highlightsByKey[scopeKey] = deduplicateHighlights(list)
        }
        return cleaned
    }

    static func deduplicateHighlights(_ notes: [HighlightNote]) -> [HighlightNote] {
        var byID: [String: HighlightNote] = [:]
        var signatureToID: [String: String] = [:]
        var orderedIDs: [String] = []

        for note in notes {
            let canonicalSig = note.dedupSignature.isEmpty
                ? ReaderCoreFactory.computeHighlightSignature(
                    accountID: note.accountID,
                    bookID: note.bookID,
                    chapterIndex: note.chapterIndex,
                    paragraphIndex: note.paragraphIndex,
                    endParagraphIndex: note.endParagraphIndex,
                    startCharOffset: note.startCharOffset,
                    endCharOffset: note.endCharOffset,
                    highlightedText: note.highlightedText
                )
                : note.dedupSignature

            if let existingID = byID[note.id] != nil ? note.id : signatureToID[canonicalSig],
               let existing = byID[existingID] {
                if note.revision > existing.revision || note.updatedAt > existing.updatedAt {
                    byID[existingID] = ReaderCoreFactory.makeHighlight(
                        id: existing.id,
                        bookID: existing.bookID,
                        accountID: existing.accountID,
                        chapterIndex: note.chapterIndex,
                        paragraphIndex: note.paragraphIndex,
                        endParagraphIndex: note.endParagraphIndex,
                        startCharOffset: note.startCharOffset,
                        endCharOffset: note.endCharOffset,
                        highlightedText: note.highlightedText,
                        noteText: note.noteText,
                        color: note.color,
                        createdAt: existing.createdAt,
                        updatedAt: note.updatedAt,
                        deviceName: note.deviceName,
                        revision: max(existing.revision, note.revision),
                        dedupSignature: canonicalSig
                    )
                }
            } else {
                byID[note.id] = note
                signatureToID[canonicalSig] = note.id
                orderedIDs.append(note.id)
            }
        }

        return orderedIDs.compactMap { byID[$0] }.sorted { lhs, rhs in
            if lhs.chapterIndex != rhs.chapterIndex { return lhs.chapterIndex < rhs.chapterIndex }
            if lhs.paragraphIndex != rhs.paragraphIndex { return lhs.paragraphIndex < rhs.paragraphIndex }
            if lhs.startCharOffset != rhs.startCharOffset { return lhs.startCharOffset < rhs.startCharOffset }
            return lhs.createdAt < rhs.createdAt
        }
    }

    private func compositeKey(accountID: String, bookID: String) -> String {
        "\(accountID)::\(bookID)"
    }

    private func flushLocked() {
        guard let encoded = try? encoder.encode(snapshot) else { return }
        try? encoded.write(to: fileURL, options: [.atomic])
        UserDefaults.standard.set(encoded, forKey: defaultsKey)
    }

    func activeAccountProfile(explicitAccountID: String?, explicitRole: AccountRoleState?, explicitPurchased: Bool?, bookID: String) -> ReaderAccountProfile {
        lock.lock()
        defer { lock.unlock() }

        let targetID = explicitAccountID ?? snapshot.activeAccountID
        var profile = snapshot.accounts[targetID] ?? ReaderAccountProfile(
            id: targetID,
            displayName: "Tài khoản \(targetID)",
            roleState: .vipMember,
            purchasedBookIDs: []
        )
        if let explicitRole {
            profile.roleState = explicitRole
        }
        if let explicitPurchased {
            if explicitPurchased {
                profile.purchasedBookIDs.insert(bookID)
            } else {
                profile.purchasedBookIDs.remove(bookID)
            }
        }
        snapshot.accounts[targetID] = profile
        if explicitAccountID == nil {
            snapshot.activeAccountID = targetID
        }
        return profile
    }

    func allAccounts() -> [ReaderAccountProfile] {
        lock.lock()
        defer { lock.unlock() }
        return snapshot.accounts.values.sorted { $0.id < $1.id }
    }

    func switchActiveAccount(to accountID: String) -> ReaderAccountProfile {
        lock.lock()
        defer { lock.unlock() }
        if snapshot.accounts[accountID] == nil {
            snapshot.accounts[accountID] = ReaderAccountProfile(
                id: accountID,
                displayName: "Tài khoản \(accountID)",
                roleState: .trialReader,
                purchasedBookIDs: []
            )
        }
        snapshot.activeAccountID = accountID
        flushLocked()
        return snapshot.accounts[accountID]!
    }

    func updateAccountRole(accountID: String, role: AccountRoleState) -> ReaderAccountProfile {
        lock.lock()
        defer { lock.unlock() }
        var profile = snapshot.accounts[accountID] ?? ReaderAccountProfile(
            id: accountID,
            displayName: "Tài khoản \(accountID)",
            roleState: role,
            purchasedBookIDs: []
        )
        profile.roleState = role
        snapshot.accounts[accountID] = profile
        flushLocked()
        return profile
    }

    func setBookPurchased(accountID: String, bookID: String, purchased: Bool) -> ReaderAccountProfile {
        lock.lock()
        defer { lock.unlock() }
        var profile = snapshot.accounts[accountID] ?? ReaderAccountProfile(
            id: accountID,
            displayName: "Tài khoản \(accountID)",
            roleState: .purchasedOnly,
            purchasedBookIDs: []
        )
        if purchased {
            profile.purchasedBookIDs.insert(bookID)
        } else {
            profile.purchasedBookIDs.remove(bookID)
        }
        snapshot.accounts[accountID] = profile
        flushLocked()
        return profile
    }

    func loadPreferences(accountID: String) -> ReaderPreferences {
        lock.lock()
        defer { lock.unlock() }
        return snapshot.preferencesByAccount[accountID] ?? ReaderPreferences()
    }

    func savePreferences(_ prefs: ReaderPreferences, accountID: String) {
        lock.lock()
        defer { lock.unlock() }
        snapshot.preferencesByAccount[accountID] = prefs
        flushLocked()
    }

    func loadProgress(accountID: String, bookID: String) -> ReadingProgress? {
        lock.lock()
        defer { lock.unlock() }
        let key = compositeKey(accountID: accountID, bookID: bookID)
        guard let stored = snapshot.progressByKey[key],
              stored.accountID == accountID,
              stored.bookID == bookID else {
            return nil
        }
        return stored
    }

    func saveConfirmedProgress(_ progress: ReadingProgress, bookTitle: String) {
        lock.lock()
        defer { lock.unlock() }
        var confirmed = progress
        confirmed.isConfirmedSaved = true
        confirmed.lastUpdatedAt = Date()

        let key = compositeKey(accountID: confirmed.accountID, bookID: confirmed.bookID)
        snapshot.progressByKey[key] = confirmed

        var shelf = snapshot.bookshelfByAccount[confirmed.accountID] ?? []
        shelf.removeAll { $0.bookID == confirmed.bookID }
        shelf.insert(
            ReaderBookshelfEntry(
                accountID: confirmed.accountID,
                bookID: confirmed.bookID,
                bookTitle: bookTitle,
                format: confirmed.format,
                locationSummary: confirmed.readableLocationSummary,
                completionFraction: confirmed.completionFraction,
                updatedAt: confirmed.lastUpdatedAt
            ),
            at: 0
        )
        snapshot.bookshelfByAccount[confirmed.accountID] = shelf
        flushLocked()
    }

    func bookshelfEntries(accountID: String) -> [ReaderBookshelfEntry] {
        lock.lock()
        defer { lock.unlock() }
        return snapshot.bookshelfByAccount[accountID] ?? []
    }

    func reconcileHighlights(accountID: String, bookID: String, library: [HighlightNote], removing: String?) -> [HighlightNote] {
        lock.lock()
        defer { lock.unlock() }
        let key = compositeKey(accountID: accountID, bookID: bookID)
        let stored = snapshot.highlightsByKey[key] ?? []
        let merged = HighlightReconciliation.merge(library: library, reader: stored,
            accountID: accountID, bookID: bookID, removing: removing)
        if merged != stored {
            snapshot.highlightsByKey[key] = merged
            flushLocked()
        }
        return merged
    }

    func loadHighlights(accountID: String, bookID: String) -> [HighlightNote] {
        lock.lock()
        defer { lock.unlock() }
        let key = compositeKey(accountID: accountID, bookID: bookID)
        let list = (snapshot.highlightsByKey[key] ?? []).filter {
            $0.accountID == accountID && $0.bookID == bookID
        }
        let deduped = Self.deduplicateHighlights(list)
        snapshot.highlightsByKey[key] = deduped
        return deduped
    }

    @discardableResult
    func upsertHighlight(_ note: HighlightNote, operationID: String? = nil) -> [HighlightNote] {
        lock.lock()
        defer { lock.unlock() }

        if let operationID {
            if snapshot.processedSyncOperationIDs.contains(operationID) {
                let key = compositeKey(accountID: note.accountID, bookID: note.bookID)
                return snapshot.highlightsByKey[key] ?? []
            }
            snapshot.processedSyncOperationIDs.insert(operationID)
        }

        let key = compositeKey(accountID: note.accountID, bookID: note.bookID)
        var current = snapshot.highlightsByKey[key] ?? []

        let sig = note.dedupSignature.isEmpty
            ? ReaderCoreFactory.computeHighlightSignature(
                accountID: note.accountID,
                bookID: note.bookID,
                chapterIndex: note.chapterIndex,
                paragraphIndex: note.paragraphIndex,
                endParagraphIndex: note.endParagraphIndex,
                startCharOffset: note.startCharOffset,
                endCharOffset: note.endCharOffset,
                highlightedText: note.highlightedText
            )
            : note.dedupSignature

        let sameID = current.firstIndex(where: { $0.id == note.id })
        if let idx = sameID ?? current.firstIndex(where: { $0.dedupSignature == sig }) {
            let existing = current[idx]
            current[idx] = ReaderCoreFactory.makeHighlight(
                id: existing.id,
                bookID: existing.bookID,
                accountID: existing.accountID,
                chapterIndex: note.chapterIndex,
                paragraphIndex: note.paragraphIndex,
                endParagraphIndex: note.endParagraphIndex,
                startCharOffset: note.startCharOffset,
                endCharOffset: note.endCharOffset,
                highlightedText: note.highlightedText,
                noteText: note.noteText,
                color: note.color,
                createdAt: existing.createdAt,
                updatedAt: Date(),
                deviceName: note.deviceName,
                revision: max(existing.revision + 1, note.revision),
                dedupSignature: existing.dedupSignature == sig + "|id:" + existing.id ? existing.dedupSignature : sig
            )
        } else {
            let fresh = ReaderCoreFactory.makeHighlight(
                id: note.id,
                bookID: note.bookID,
                accountID: note.accountID,
                chapterIndex: note.chapterIndex,
                paragraphIndex: note.paragraphIndex,
                endParagraphIndex: note.endParagraphIndex,
                startCharOffset: note.startCharOffset,
                endCharOffset: note.endCharOffset,
                highlightedText: note.highlightedText,
                noteText: note.noteText,
                color: note.color,
                createdAt: note.createdAt,
                updatedAt: note.updatedAt,
                deviceName: note.deviceName,
                revision: note.revision,
                dedupSignature: sig
            )
            current.append(fresh)
        }

        let deduped = Self.deduplicateHighlights(current)
        snapshot.highlightsByKey[key] = deduped
        flushLocked()
        return deduped
    }

    func deleteHighlight(id: String, accountID: String, bookID: String) -> [HighlightNote] {
        lock.lock()
        defer { lock.unlock() }
        let key = compositeKey(accountID: accountID, bookID: bookID)
        var current = snapshot.highlightsByKey[key] ?? []
        current.removeAll { $0.id == id }
        snapshot.highlightsByKey[key] = current
        flushLocked()
        return current
    }

    func applyConcurrentOfflineEditSimulation(
        baseNote: HighlightNote,
        deviceANoteText: String,
        deviceBNoteText: String,
        operationBatchID: String
    ) -> ([HighlightNote], ReaderSyncConflictLog?) {
        lock.lock()
        defer { lock.unlock() }

        let opA = "\(operationBatchID)::deviceA"
        let opB = "\(operationBatchID)::deviceB"
        let key = compositeKey(accountID: baseNote.accountID, bookID: baseNote.bookID)

        if snapshot.processedSyncOperationIDs.contains(opA) && snapshot.processedSyncOperationIDs.contains(opB) {
            return (snapshot.highlightsByKey[key] ?? [], snapshot.conflictLogs.first)
        }

        snapshot.processedSyncOperationIDs.insert(opA)
        snapshot.processedSyncOperationIDs.insert(opB)

        var current = snapshot.highlightsByKey[key] ?? []
        guard let idx = current.firstIndex(where: { $0.id == baseNote.id }) else {
            return (current, nil)
        }

        let existing = current[idx]
        let mergedNoteText = """
        [Thiết bị A - iPhone]: \(deviceANoteText)
        [Thiết bị B - iPad (hợp nhất ngoại tuyến)]: \(deviceBNoteText)
        """

        current[idx] = ReaderCoreFactory.makeHighlight(
            id: existing.id,
            bookID: existing.bookID,
            accountID: existing.accountID,
            chapterIndex: existing.chapterIndex,
            paragraphIndex: existing.paragraphIndex,
            endParagraphIndex: existing.endParagraphIndex,
            startCharOffset: existing.startCharOffset,
            endCharOffset: existing.endCharOffset,
            highlightedText: existing.highlightedText,
            noteText: mergedNoteText,
            color: existing.color,
            createdAt: existing.createdAt,
            updatedAt: Date(),
            deviceName: "Hợp nhất iPhone + iPad",
            revision: existing.revision + 2,
            dedupSignature: existing.dedupSignature
        )

        let log = ReaderSyncConflictLog(
            id: UUID().uuidString,
            accountID: baseNote.accountID,
            bookID: baseNote.bookID,
            noteID: existing.id,
            deviceSummary: "iPhone & iPad cùng sửa ghi chú khi mất mạng (phát lại 2 lần chống trùng)",
            policyDescription: "Chính sách cục bộ (chưa xác minh với máy chủ Waka): Bảo toàn cả hai bản sửa vào cùng ghi chú và khử trùng lặp theo Operation ID.",
            timestamp: Date()
        )

        snapshot.conflictLogs.insert(log, at: 0)
        snapshot.highlightsByKey[key] = Self.deduplicateHighlights(current)
        flushLocked()
        return (snapshot.highlightsByKey[key] ?? [], log)
    }

    func conflictLogs(accountID: String, bookID: String) -> [ReaderSyncConflictLog] {
        lock.lock()
        defer { lock.unlock() }
        return snapshot.conflictLogs.filter { $0.accountID == accountID && $0.bookID == bookID }
    }

    func loadCommentDraft(accountID: String, bookID: String, chapterIndex: Int) -> String {
        lock.lock()
        defer { lock.unlock() }
        let key = "\(accountID)::\(bookID)::ch\(chapterIndex)"
        return snapshot.commentDraftsByKey[key]?.draftText ?? ""
    }

    func saveCommentDraft(accountID: String, bookID: String, chapterIndex: Int, text: String) {
        lock.lock()
        defer { lock.unlock() }
        let key = "\(accountID)::\(bookID)::ch\(chapterIndex)"
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            snapshot.commentDraftsByKey.removeValue(forKey: key)
        } else {
            snapshot.commentDraftsByKey[key] = ReaderChapterCommentDraft(
                accountID: accountID,
                bookID: bookID,
                chapterIndex: chapterIndex,
                draftText: text,
                updatedAt: Date()
            )
        }
        flushLocked()
    }
}

// MARK: - Local Vietnamese Fallback Content & Multi-Level TOC Synthesizer (F07, F11, F12)

private enum WakaLocalFallbackContent {
    static func resolvedChapters(for book: Book) -> [BookChapter] {
        if !book.chapters.isEmpty {
            return book.chapters.sorted { $0.index < $1.index }
        }

        let fn1 = ReaderCoreFactory.makeFootnote(
            id: "\(book.id)-fn-1",
            marker: "[1]",
            noteText: "Chú thích văn bản học: Cụm từ “tiếng chuông ngân qua mặt nước” đối xứng với đoạn kết ở Chương 3 (Đoạn 3). Chạm nút liên kết để nhảy tới đoạn đối chiếu rồi quay về vị trí trước.",
            linkedChapterIndex: 2,
            linkedParagraphIndex: 2
        )
        let fn2 = ReaderCoreFactory.makeFootnote(
            id: "\(book.id)-fn-2",
            marker: "[2]",
            noteText: "Tư liệu địa chí địa phương: Nếp nhà gỗ năm gian vùng đồng bằng Bắc Bộ thường dùng gỗ xoan ngâm bùn qua hai mùa mưa nắng để chống mối mọt.",
            linkedChapterIndex: 1,
            linkedParagraphIndex: 1
        )
        let fn3 = ReaderCoreFactory.makeFootnote(
            id: "\(book.id)-fn-3",
            marker: "[3]",
            noteText: "Đối chiếu ngược về Chương 1 (Đoạn 2): Hình ảnh ngọn đèn dầu lạc nơi hiên gạch mở đầu mạch hồi ức xuyên suốt tác phẩm.",
            linkedChapterIndex: 0,
            linkedParagraphIndex: 1
        )

        let ch0 = ReaderCoreFactory.makeChapter(
            id: "\(book.id)-ch-0",
            index: 0,
            title: "Chương 1: Hương Trầm Đầu Ngõ Nhỏ",
            subtitle: "Mở đầu miễn phí • Bản tiếng Việt chuẩn dấu UTF-8",
            isSampleFree: true,
            estimatedMinutes: 6,
            paragraphs: [
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c0-p0",
                    index: 0,
                    text: "I. Buổi Sớm Sương Giăng Trên Mái Ngói",
                    headingLevel: 1
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c0-p1",
                    index: 1,
                    text: "Buổi sớm đầu thu, làn sương mỏng còn vương trên những tán bàng già cuối phố, mang theo hơi lạnh dịu dàng của mặt hồ vừa thức giấc. Tiếng chuông chùa từ phía bên kia bờ nước ngân dài, trầm ấm và trong trẻo, len qua từng khung cửa sổ gỗ khép hờ.",
                    footnotes: [fn1]
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c0-p2",
                    index: 2,
                    text: "1.1. Ký ức bên hiên gạch cũ",
                    headingLevel: 2
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c0-p3",
                    index: 3,
                    text: "Ông Đồ Nhuận đặt ấm trà sen lên chiếc khay gỗ trắc đã lên nước bóng loáng. Khói trà quyện cùng mùi giấy dó mới phơi khiến căn phòng nhỏ như lắng lại giữa nhịp sống hối hả ngoài kia. Những nét chữ Quốc ngữ đầy đủ thanh sắc — huyền, sắc, hỏi, ngã, nặng — hiện lên rõ ràng trên trang bản thảo.",
                    illustrationTitle: "Minh họa 1.1: Hiên trà sáng thu & chồng bản thảo giấy dó",
                    illustrationSymbol: "cup.and.saucer.fill",
                    illustrationPaletteHex: ["#0A7B6A", "#1F3A3D", "#F59E0B"],
                    footnotes: [fn2]
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c0-p4",
                    index: 4,
                    text: "Ngoài đầu ngõ, tiếng rao cốm non vang lên đều đặn. Mỗi mùa gió heo may trở về, người trong xóm lại nhắc nhau giữ lấy nếp đọc sách chậm rãi mỗi tối, để từng câu chữ thấm sâu vào trí nhớ thay vì trôi tuột theo những dòng tin vội vã."
                )
            ]
        )

        let ch1 = ReaderCoreFactory.makeChapter(
            id: "\(book.id)-ch-1",
            index: 1,
            title: "Chương 2: Bến Đò Chiều Sông Đáy",
            subtitle: "Nhịp nước lên và chuyến đò ngang cuối ngày",
            isSampleFree: book.previewChapterCount > 1 || book.accessTier == .free,
            estimatedMinutes: 8,
            paragraphs: [
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p0",
                    index: 0,
                    text: "I. Con Nước Phù Sa Tháng Chín",
                    headingLevel: 1
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p1",
                    index: 1,
                    text: "Dòng sông Đáy vào độ cuối thu không còn cuồn cuộn sắc đỏ phù sa như hồi tháng Bảy mà chuyển sang màu xanh ngọc trầm tĩnh. Con đò gỗ khẽ nghiêng mình theo nhịp chèo khoan thai của bác Lành, rẽ mặt nước thành hai vệt sóng bạc lấp lánh dưới nắng chiều.",
                    illustrationTitle: "Minh họa 2.1: Bến đò chiều & rặng tre ven đê sông Đáy",
                    illustrationSymbol: "ferry.fill",
                    illustrationPaletteHex: ["#00A88F", "#164E63", "#FBBF24"]
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p2",
                    index: 2,
                    text: "2.1. Cuốn sổ tay bọc vải chàm",
                    headingLevel: 2
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p3",
                    index: 3,
                    text: "Trong túi vải đeo chéo của Liên vẫn giữ nguyên cuốn sổ chép tay những bài đồng dao cổ vùng Sơn Nam Hạ. Từng trang giấy ghi rõ ngày tháng, tên người kể và hoàn cảnh sưu tầm bên bếp lửa mùa đông năm trước."
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p4",
                    index: 4,
                    text: "2.1.1. Lời dặn của người giữ kho sách làng",
                    headingLevel: 3
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c1-p5",
                    index: 5,
                    text: "“Chữ nghĩa quý ở chỗ có người đọc và có người ghi chú tiếp nối,” cụ Từ thường nói vậy mỗi khi mở tủ sách hương ước. Nhờ những dòng ghi chú bên lề ấy, thế hệ sau hiểu được trọn vẹn ngữ cảnh của từng địa danh đã đổi tên theo năm tháng."
                )
            ]
        )

        let ch2 = ReaderCoreFactory.makeChapter(
            id: "\(book.id)-ch-2",
            index: 2,
            title: "Chương 3: Tiếng Chuông Đêm Hồ Tây",
            subtitle: "Khúc vĩ thanh và ánh đèn bên trang sách mở",
            isSampleFree: book.previewChapterCount > 2 || book.accessTier == .free,
            estimatedMinutes: 7,
            paragraphs: [
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c2-p0",
                    index: 0,
                    text: "I. Ánh Đèn Vàng Sau Khung Cửa Gỗ",
                    headingLevel: 1
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c2-p1",
                    index: 1,
                    text: "Đêm xuống thật khẽ. Mặt hồ phẳng lặng như tấm gương đồng khổng lồ phản chiếu dải đèn vàng dọc con đường ven nước. Gió bấc đầu mùa thổi xào xạc qua vòm lá sấu, mang theo hương hoa sữa cuối vụ thoang thoảng."
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c2-p2",
                    index: 2,
                    text: "Tiếng chuông ngân qua mặt nước lại vang lên đúng canh hai, khép lại vòng tuần hoàn của một ngày dài từ buổi sương sớm đầu ngõ cho tới khoảnh khắc tĩnh lặng bên bàn đọc sách đêm khuya.",
                    illustrationTitle: "Minh họa 3.1: Mặt hồ đêm thu & tháp chuông cổ",
                    illustrationSymbol: "moon.stars.fill",
                    illustrationPaletteHex: ["#1E1B4B", "#00A88F", "#F59E0B"],
                    footnotes: [fn3]
                ),
                ReaderCoreFactory.makeParagraph(
                    id: "\(book.id)-c2-p3",
                    index: 3,
                    text: "Liên gấp nhẹ trang sách, đánh dấu lại hai dòng tâm đắc nhất rồi viết thêm vài chữ suy ngẫm riêng. Ngày mai khi mở lại đúng chương này, từng dòng văn vẫn sẽ nằm ngay ngắn chờ cô tiếp tục hành trình."
                )
            ]
        )

        return [ch0, ch1, ch2]
    }

    static func resolvedTOC(for book: Book, chapters: [BookChapter]) -> [TOCEntry] {
        if !book.toc.isEmpty {
            return book.toc
        }

        return chapters.map { chapter in
            var level2Items: [TOCEntry] = []
            var pendingLevel2Title: String?
            var pendingLevel2Para: Int = 0
            var pendingLevel3Children: [TOCEntry] = []

            func flushPendingLevel2(idx: Int) {
                if let title = pendingLevel2Title {
                    level2Items.append(
                        ReaderCoreFactory.makeTOC(
                            id: "\(chapter.id)-toc-l2-\(idx)",
                            title: title,
                            level: 2,
                            chapterIndex: chapter.index,
                            paragraphIndex: pendingLevel2Para,
                            children: pendingLevel3Children
                        )
                    )
                    pendingLevel2Title = nil
                    pendingLevel3Children = []
                }
            }

            for paragraph in chapter.paragraphs {
                guard let hLevel = paragraph.headingLevel else { continue }
                if hLevel <= 2 {
                    flushPendingLevel2(idx: paragraph.index)
                    pendingLevel2Title = paragraph.text
                    pendingLevel2Para = paragraph.index
                } else {
                    pendingLevel3Children.append(
                        ReaderCoreFactory.makeTOC(
                            id: "\(chapter.id)-toc-l3-\(paragraph.index)",
                            title: paragraph.text,
                            level: 3,
                            chapterIndex: chapter.index,
                            paragraphIndex: paragraph.index,
                            children: []
                        )
                    )
                }
            }
            flushPendingLevel2(idx: 999)

            if level2Items.isEmpty && chapter.paragraphs.count > 1 {
                let midIndex = chapter.paragraphs.count / 2
                level2Items.append(
                    ReaderCoreFactory.makeTOC(
                        id: "\(chapter.id)-toc-auto-start",
                        title: "Phần mở đầu chương",
                        level: 2,
                        chapterIndex: chapter.index,
                        paragraphIndex: 0
                    )
                )
                level2Items.append(
                    ReaderCoreFactory.makeTOC(
                        id: "\(chapter.id)-toc-auto-mid",
                        title: "Trọng tâm nội dung",
                        level: 2,
                        chapterIndex: chapter.index,
                        paragraphIndex: midIndex
                    )
                )
            }

            return ReaderCoreFactory.makeTOC(
                id: "\(chapter.id)-toc-root",
                title: chapter.title,
                level: 1,
                chapterIndex: chapter.index,
                paragraphIndex: 0,
                children: level2Items
            )
        }
    }

    static func resolvedPDFPages(for book: Book) -> [PDFPageItem] {
        if !book.pdfPages.isEmpty {
            return book.pdfPages.sorted { $0.pageNumber < $1.pageNumber }
        }

        return [
            ReaderCoreFactory.makePDFPage(
                id: "\(book.id)-pdf-1",
                pageNumber: 1,
                title: "Trang 1: Tổng quan kiến trúc & Bố cục Vector chuẩn",
                bodySummary: "Tài liệu PDF giữ nguyên tọa độ khung trang cố định (Fixed Layout), tuyệt đối không áp dụng quy tắc chia dòng tự động của EPUB. Phóng to và kéo vùng đọc sẽ được lưu chính xác theo tỷ lệ khung trang.",
                isScannedImage: false,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Khối bìa & Mục lục", "Tọa độ Vector 72 DPI", " Vùng neo khung đọc"]
            ),
            ReaderCoreFactory.makePDFPage(
                id: "\(book.id)-pdf-2",
                pageNumber: 2,
                title: "Trang 2: Bản quét tư liệu lưu trữ (Trang ảnh quét)",
                bodySummary: "Bản chụp quét (Scanned Raster Page) mô phỏng tài liệu lưu trữ in thạch bản năm 1928 với nền giấy ngả màu, dấu mộc lưu chiểu và viền quét quang học 300 DPI.",
                isScannedImage: true,
                isLandscape: false,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Dấu lưu chiểu 1928", "Ảnh quét Raster", "Chống vỡ hạt khi Zoom"]
            ),
            ReaderCoreFactory.makePDFPage(
                id: "\(book.id)-pdf-3",
                pageNumber: 3,
                title: "Trang 3: Sơ đồ ngang đối chiếu số liệu (Landscape)",
                bodySummary: "Trang khổ ngang (842 x 595 pt) trình bày bảng tiến độ ba giai đoạn và biểu đồ phân bổ tài nguyên đọc ngoại tuyến trên màn hình rộng.",
                isScannedImage: false,
                isLandscape: true,
                intrinsicRotationDegrees: 0,
                diagramLabels: ["Giai đoạn I: Khởi tạo", "Giai đoạn II: Lưu trữ", "Giai đoạn III: Đồng bộ", "Khổ ngang A4"]
            ),
            ReaderCoreFactory.makePDFPage(
                id: "\(book.id)-pdf-4",
                pageNumber: 4,
                title: "Trang 4: Bản vẽ kỹ thuật xoay góc gốc 90°",
                bodySummary: "Trang có góc xoay nội tại 90 độ trong metadata PDF. Người đọc có thể xoay chỉnh từng trang (-90° / +90°) và hệ thống khôi phục đúng góc xoay cùng vùng phóng to sau khi mở lại.",
                isScannedImage: false,
                isLandscape: false,
                intrinsicRotationDegrees: 90,
                diagramLabels: ["Góc xoay nội tại 90°", "Khôi phục góc xoay riêng", "Giữ đúng vùng Zoom"]
            )
        ]
    }

    static func resolvedComicChapters(for book: Book) -> [ComicChapterItem] {
        if !book.comicChapters.isEmpty {
            return book.comicChapters.sorted { $0.index < $1.index }
        }

        let ch0 = ReaderCoreFactory.makeComicChapter(
            id: "\(book.id)-comic-ch0",
            index: 0,
            title: "Chap 1: Ánh Đèn Lồng Trên Phố Hải Cảng",
            isSampleFree: true,
            panels: [
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c0-k0",
                    panelIndex: 0,
                    caption: "Khung 1 (Ảnh dài dọc 2.3x • Tải chậm 620ms nhưng vẫn giữ đúng vị trí số 1)",
                    dialogue: "“Nhìn kìa! Tín hiệu đèn biển từ tháp canh phía Đông vừa bật sáng giữa màn sương!”",
                    sceneSymbol: "light.beacon.max.fill",
                    aspectRatioHeightOverWidth: 2.3,
                    paletteHex: ["#0F172A", "#0A7B6A", "#F59E0B"],
                    simulatedLoadDelayMs: 620,
                    failsOnFirstLoad: false
                ),
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c0-k1",
                    panelIndex: 1,
                    caption: "Khung 2 (Tải xong sớm 110ms — trái thứ tự so với Khung 1)",
                    dialogue: "“ Giữ vững bánh lái! Con tàu bưu chính không được trễ giờ cập bến!”",
                    sceneSymbol: "sailboat.fill",
                    aspectRatioHeightOverWidth: 1.55,
                    paletteHex: ["#164E63", "#00A88F", "#38BDF8"],
                    simulatedLoadDelayMs: 110,
                    failsOnFirstLoad: false
                ),
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c0-k2",
                    panelIndex: 2,
                    caption: "Khung 3 (Mô phỏng ảnh lỗi lần đầu — bấm Thử tải lại để khôi phục)",
                    dialogue: "“Bản hải đồ cổ giấu trong ống đồng vẫn còn nguyên niêm phong sáp đỏ!”",
                    sceneSymbol: "map.fill",
                    aspectRatioHeightOverWidth: 1.85,
                    paletteHex: ["#312E81", "#6366F1", "#FBBF24"],
                    simulatedLoadDelayMs: 260,
                    failsOnFirstLoad: true
                ),
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c0-k3",
                    panelIndex: 3,
                    caption: "Khung 4 (Ảnh dải dài 2.5x kết chương • Tải nhanh 90ms)",
                    dialogue: "“Phía trước là cầu cảng đá cổ — cuộn tiếp xuống để sang Chap 2!”",
                    sceneSymbol: "sparkles",
                    aspectRatioHeightOverWidth: 2.5,
                    paletteHex: ["#111827", "#0F766E", "#14C8AC"],
                    simulatedLoadDelayMs: 90,
                    failsOnFirstLoad: false
                )
            ]
        )

        let ch1 = ReaderCoreFactory.makeComicChapter(
            id: "\(book.id)-comic-ch1",
            index: 1,
            title: "Chap 2: Bí Mật Dưới Tháp Đồng Hồ",
            isSampleFree: book.previewChapterCount > 1 || book.accessTier == .free,
            panels: [
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c1-k0",
                    panelIndex: 0,
                    caption: "Chap 2 • Khung 1 (Chuyển chương liền mạch khi cuộn dọc)",
                    dialogue: "“Bánh răng đồng hồ điểm đúng mười hai tiếng — cánh cửa hầm thư viện mở ra rồi!”",
                    sceneSymbol: "clock.badge.checkmark.fill",
                    aspectRatioHeightOverWidth: 2.1,
                    paletteHex: ["#1E1B4B", "#4338CA", "#F59E0B"],
                    simulatedLoadDelayMs: 340,
                    failsOnFirstLoad: false
                ),
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c1-k1",
                    panelIndex: 1,
                    caption: "Chap 2 • Khung 2 (Tải trái thứ tự 95ms)",
                    dialogue: "“Tất cả các tập ký sự hàng hải trăm năm trước đều được cất giữ tại đây.”",
                    sceneSymbol: "books.vertical.fill",
                    aspectRatioHeightOverWidth: 1.75,
                    paletteHex: ["#134E4A", "#00A88F", "#FDE68A"],
                    simulatedLoadDelayMs: 95,
                    failsOnFirstLoad: false
                ),
                ReaderCoreFactory.makeComicPanel(
                    id: "\(book.id)-c1-k2",
                    panelIndex: 2,
                    caption: "Chap 2 • Khung 3 (Ảnh dài toàn cảnh 2.4x)",
                    dialogue: "“Hành trình mới chỉ vừa bắt đầu dưới bầu trời sao rực rỡ!”",
                    sceneSymbol: "star.LeadingHalf.filled",
                    aspectRatioHeightOverWidth: 2.4,
                    paletteHex: ["#090D16", "#0A7B6A", "#34D399"],
                    simulatedLoadDelayMs: 210,
                    failsOnFirstLoad: false
                )
            ]
        )

        return [ch0, ch1]
    }
}

// MARK: - Local EPUB 3 Package Builder & UTF-8 XHTML Verifier (F07, F15)

private struct EPUBPackageStatus: Equatable {
    let isPackagedOnDisk: Bool
    let containerKindLabel: String
    let fileSizeBytes: Int64
    let verifiedChapterCount: Int
    let utf8DiacriticsVerified: Bool
}

final class EPUBXHTMLParagraphParser: NSObject, XMLParserDelegate {
    private let blocks: Set<String> = ["p", "h1", "h2", "h3", "figcaption"]
    private var blockDepth = 0
    private var ignoredDepth = 0

    private func tag(_ name: String) -> String {
        String(name.split(separator: ":").last ?? "").lowercased()
    }
    private var textBuffer: String = ""
    private(set) var extractedParagraphs: [String] = []

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = tag(elementName)
        if ignoredDepth > 0 || name == "script" || name == "style" {
            ignoredDepth += 1
        } else if blocks.contains(name) {
            if blockDepth == 0 { textBuffer = "" }
            blockDepth += 1
        } else if name == "br", blockDepth > 0 {
            textBuffer.append("\n")
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if blockDepth > 0 && ignoredDepth == 0 { textBuffer.append(string) }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        self.parser(parser, foundCharacters: String(decoding: CDATABlock, as: UTF8.self))
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if ignoredDepth > 0 {
            ignoredDepth -= 1
            return
        }
        guard blocks.contains(tag(elementName)), blockDepth > 0 else { return }
        blockDepth -= 1
        if blockDepth == 0 {
            let trimmed = textBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                extractedParagraphs.append(trimmed)
            }
            textBuffer = ""
        }
    }
}

private enum WakaEPUBArchiveManager {
    private static var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("WakaLocalEPUBPackages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static func archiveURL(for book: Book) -> URL {
        #if canImport(ZIPFoundation)
        return cacheDirectory.appendingPathComponent("\(book.id)_v\(book.contentVersion).epub")
        #else
        return cacheDirectory.appendingPathComponent("\(book.id)_v\(book.contentVersion)_epub_bundle", isDirectory: true)
        #endif
    }

    private static func xmlEscaped(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func ensureLocalEPUBPackage(for book: Book, chapters: [BookChapter]) -> EPUBPackageStatus {
        if book.id.hasPrefix("disk-") {
            return EPUBPackageStatus(
                isPackagedOnDisk: false,
                containerKindLabel: "Kho EPUB cục bộ UTF-8",
                fileSizeBytes: book.fileSizeBytes,
                verifiedChapterCount: chapters.count,
                utf8DiacriticsVerified: true
            )
        }
        let targetURL = archiveURL(for: book)
        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("epub_stage_\(UUID().uuidString)", isDirectory: true)
        let tempArchiveURL = targetURL.deletingLastPathComponent()
            .appendingPathComponent(".tmp_\(UUID().uuidString).epub")
        defer {
            try? FileManager.default.removeItem(at: stagingDir)
            try? FileManager.default.removeItem(at: tempArchiveURL)
        }

        if !FileManager.default.fileExists(atPath: targetURL.path) {
            do {
                try buildStagingOCF(in: stagingDir, book: book, chapters: chapters)
                #if canImport(ZIPFoundation)
                do {
                    let archive = try Archive(url: tempArchiveURL, accessMode: .create, pathEncoding: .utf8)
                    try archive.addEntry(with: "mimetype", relativeTo: stagingDir, compressionMethod: .none)
                    var relativePaths: [String] = [
                        "META-INF/container.xml",
                        "OEBPS/content.opf",
                        "OEBPS/nav.xhtml"
                    ]
                    for chapter in chapters {
                        relativePaths.append("OEBPS/chapters/ch_\(chapter.index).xhtml")
                    }
                    for rel in relativePaths {
                        try archive.addEntry(with: rel, relativeTo: stagingDir, compressionMethod: .deflate)
                    }
                }
                if FileManager.default.fileExists(atPath: targetURL.path) {
                    _ = try FileManager.default.replaceItemAt(targetURL, withItemAt: tempArchiveURL)
                } else {
                    try FileManager.default.moveItem(at: tempArchiveURL, to: targetURL)
                }
                #else
                try? FileManager.default.removeItem(at: targetURL)
                try FileManager.default.copyItem(at: stagingDir, to: targetURL)
                #endif
            } catch {
                return EPUBPackageStatus(
                    isPackagedOnDisk: false,
                    containerKindLabel: "Bộ nhớ cục bộ UTF-8",
                    fileSizeBytes: 0,
                    verifiedChapterCount: chapters.count,
                    utf8DiacriticsVerified: true
                )
            }
        }

        return verifyLocalEPUBPackage(for: book, chapters: chapters)
    }

    static func verifyLocalEPUBPackage(for book: Book, chapters: [BookChapter]) -> EPUBPackageStatus {
        let targetURL = archiveURL(for: book)
        guard FileManager.default.fileExists(atPath: targetURL.path) else {
            return EPUBPackageStatus(
                isPackagedOnDisk: false,
                containerKindLabel: "Đã xóa bản tải ngoại tuyến (Ghi chú vẫn giữ nguyên)",
                fileSizeBytes: 0,
                verifiedChapterCount: 0,
                utf8DiacriticsVerified: true
            )
        }

        var verifiedCount = 0
        var diacriticsOK = true

        #if canImport(ZIPFoundation)
        if let archive = try? Archive(url: targetURL, accessMode: .read, pathEncoding: .utf8) {
            for chapter in chapters {
                let entryPath = "OEBPS/chapters/ch_\(chapter.index).xhtml"
                if let entry = archive[entryPath] {
                    var data = Data()
                    if (try? archive.extract(entry, consumer: { chunk in data.append(chunk) })) != nil {
                        let parserDelegate = EPUBXHTMLParagraphParser()
                        let xmlParser = XMLParser(data: data)
                        xmlParser.shouldResolveExternalEntities = false
                        xmlParser.delegate = parserDelegate
                        if xmlParser.parse(), !parserDelegate.extractedParagraphs.isEmpty {
                            verifiedCount += 1
                            if let expectedFirst = chapter.paragraphs.first?.text,
                               let parsedFirst = parserDelegate.extractedParagraphs.first,
                               parsedFirst != expectedFirst {
                                diacriticsOK = false
                            }
                        }
                    }
                }
            }
        } else {
            diacriticsOK = false
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: targetURL.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        return EPUBPackageStatus(
            isPackagedOnDisk: true,
            containerKindLabel: "EPUB OCF ZIP (ZIPFoundation 0.9.19)",
            fileSizeBytes: size,
            verifiedChapterCount: verifiedCount,
            utf8DiacriticsVerified: diacriticsOK
        )
        #else
        var totalSize: Int64 = 0
        for chapter in chapters {
            let chapterFile = targetURL.appendingPathComponent("OEBPS/chapters/ch_\(chapter.index).xhtml")
            if let data = try? Data(contentsOf: chapterFile) {
                totalSize += Int64(data.count)
                let parserDelegate = EPUBXHTMLParagraphParser()
                let xmlParser = XMLParser(data: data)
                xmlParser.delegate = parserDelegate
                if xmlParser.parse(), !parserDelegate.extractedParagraphs.isEmpty {
                    verifiedCount += 1
                    if let expectedFirst = chapter.paragraphs.first?.text,
                       let parsedFirst = parserDelegate.extractedParagraphs.first,
                       parsedFirst != expectedFirst {
                        diacriticsOK = false
                    }
                }
            }
        }
        return EPUBPackageStatus(
            isPackagedOnDisk: true,
            containerKindLabel: "EPUB OCF Bundle (UTF-8 XHTML)",
            fileSizeBytes: totalSize,
            verifiedChapterCount: verifiedCount,
            utf8DiacriticsVerified: diacriticsOK
        )
        #endif
    }

    static func deleteOfflinePackageOnly(for book: Book) -> EPUBPackageStatus {
        let targetURL = archiveURL(for: book)
        try? FileManager.default.removeItem(at: targetURL)
        return EPUBPackageStatus(
            isPackagedOnDisk: false,
            containerKindLabel: "Đã xóa tệp tải • Ghi chú & tiến độ được bảo toàn",
            fileSizeBytes: 0,
            verifiedChapterCount: 0,
            utf8DiacriticsVerified: true
        )
    }

    private static func buildStagingOCF(in root: URL, book: Book, chapters: [BookChapter]) throws {
        let metaInf = root.appendingPathComponent("META-INF", isDirectory: true)
        let oebps = root.appendingPathComponent("OEBPS", isDirectory: true)
        let chaptersDir = oebps.appendingPathComponent("chapters", isDirectory: true)
        try FileManager.default.createDirectory(at: metaInf, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: chaptersDir, withIntermediateDirectories: true)

        try Data("application/epub+zip".utf8).write(to: root.appendingPathComponent("mimetype"))

        let containerXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        try Data(containerXML.utf8).write(to: metaInf.appendingPathComponent("container.xml"))

        let manifestItems = chapters.map {
            "<item id=\"ch_\($0.index)\" href=\"chapters/ch_\($0.index).xhtml\" media-type=\"application/xhtml+xml\"/>"
        }.joined(separator: "\n    ")
        let spineItems = chapters.map {
            "<itemref idref=\"ch_\($0.index)\"/>"
        }.joined(separator: "\n    ")

        let opfXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" unique-identifier="BookId" version="3.0" xml:lang="vi">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:identifier id="BookId">\(xmlEscaped(book.id))</dc:identifier>
            <dc:title>\(xmlEscaped(book.title))</dc:title>
            <dc:creator>\(xmlEscaped(book.author))</dc:creator>
            <dc:language>vi</dc:language>
          </metadata>
          <manifest>
            <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
            \(manifestItems)
          </manifest>
          <spine>
            \(spineItems)
          </spine>
        </package>
        """
        try Data(opfXML.utf8).write(to: oebps.appendingPathComponent("content.opf"))

        let navLinks = chapters.map {
            "<li><a href=\"chapters/ch_\($0.index).xhtml\">\(xmlEscaped($0.title))</a></li>"
        }.joined(separator: "\n        ")

        let navXHTML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="vi">
          <head><meta charset="UTF-8"/><title>Mục lục</title></head>
          <body>
            <nav id="toc">
              <ol>
                \(navLinks)
              </ol>
            </nav>
          </body>
        </html>
        """
        try Data(navXHTML.utf8).write(to: oebps.appendingPathComponent("nav.xhtml"))

        for chapter in chapters {
            var bodyLines: [String] = []
            for p in chapter.paragraphs {
                let escaped = xmlEscaped(p.text)
                if let level = p.headingLevel {
                    let clamped = max(1, min(level, 3))
                    bodyLines.append("<h\(clamped) id=\"\(xmlEscaped(p.id))\">\(escaped)</h\(clamped)>")
                } else {
                    bodyLines.append("<p id=\"\(xmlEscaped(p.id))\">\(escaped)</p>")
                }
                if let illTitle = p.illustrationTitle {
                    bodyLines.append("<figure><figcaption>\(xmlEscaped(illTitle))</figcaption></figure>")
                }
            }

            let chapterXHTML = """
            <?xml version="1.0" encoding="UTF-8"?>
            <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="vi">
              <head><meta charset="UTF-8"/><title>\(xmlEscaped(chapter.title))</title></head>
              <body>
                <section>
                  \(bodyLines.joined(separator: "\n      "))
                </section>
              </body>
            </html>
            """
            try Data(chapterXHTML.utf8).write(to: chaptersDir.appendingPathComponent("ch_\(chapter.index).xhtml"))
        }
    }
}

// MARK: - Native PDFKit Document Synthesizer & UIViewRepresentable (F11)

private enum WakaPDFDocumentBuilder {
    static func buildDocument(book: Book, pages: [PDFPageItem], progress: ReadingProgress) -> PDFDocument {
        let doc = PDFDocument()
        for (idx, item) in pages.enumerated() {
            let pageSize = item.isLandscape
                ? CGSize(width: 842, height: 595)
                : CGSize(width: 595, height: 842)

            let singlePagePDFData: Data
            if item.isScannedImage {
                let rasterImage = renderScannedArchivalBitmap(size: pageSize, book: book, item: item)
                let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
                singlePagePDFData = renderer.pdfData { ctx in
                    ctx.beginPage()
                    rasterImage.draw(in: CGRect(origin: .zero, size: pageSize))
                }
            } else {
                let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
                singlePagePDFData = renderer.pdfData { ctx in
                    ctx.beginPage()
                    drawVectorPDFPage(in: ctx.cgContext, size: pageSize, book: book, item: item)
                }
            }

            if let tempDoc = PDFDocument(data: singlePagePDFData),
               let pdfPage = tempDoc.page(at: 0) {
                let effectiveRotation = normalizedPDFRotation(
                    progress.pdfRotation(forPage: idx, intrinsic: item.intrinsicRotationDegrees)
                )
                pdfPage.rotation = effectiveRotation
                doc.insert(pdfPage, at: doc.pageCount)
            }
        }
        return doc
    }

    static func normalizedPDFRotation(_ degrees: Int) -> Int {
        let mod = ((degrees % 360) + 360) % 360
        switch mod {
        case 45..<135: return 90
        case 135..<225: return 180
        case 225..<315: return 270
        default: return 0
        }
    }

    private static func renderScannedArchivalBitmap(size: CGSize, book: Book, item: PDFPageItem) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        return renderer.image { imgCtx in
            let cg = imgCtx.cgContext
            UIColor(red: 0.94, green: 0.90, blue: 0.80, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Simulated archival scan grain & edge vignette
            cg.saveGState()
            UIColor(red: 0.58, green: 0.49, blue: 0.36, alpha: 0.14).setStroke()
            cg.setLineWidth(1.0)
            stride(from: CGFloat(18), to: size.height - 18, by: 14).forEach { y in
                cg.move(to: CGPoint(x: 24, y: y))
                cg.addLine(to: CGPoint(x: size.width - 24, y: y + 0.6))
            }
            cg.strokePath()
            cg.restoreGState()

            let scanBorder = CGRect(x: 26, y: 26, width: size.width - 52, height: size.height - 52)
            UIColor(red: 0.32, green: 0.25, blue: 0.17, alpha: 0.75).setStroke()
            cg.setLineWidth(2.2)
            cg.stroke(scanBorder)

            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont(name: "Georgia-Bold", size: 22) ?? UIFont.boldSystemFont(ofSize: 22),
                .foregroundColor: UIColor(red: 0.18, green: 0.13, blue: 0.08, alpha: 1.0)
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont(name: "Georgia", size: 15) ?? UIFont.systemFont(ofSize: 15),
                .foregroundColor: UIColor(red: 0.24, green: 0.18, blue: 0.12, alpha: 0.95)
            ]

            let titleStr = "TƯ LIỆU QUÉT LƯU TRỮ • TRANG \(item.pageNumber)"
            (titleStr as NSString).draw(in: CGRect(x: 52, y: 56, width: size.width - 104, height: 34), withAttributes: headerAttrs)
            (item.title as NSString).draw(in: CGRect(x: 52, y: 98, width: size.width - 104, height: 60), withAttributes: headerAttrs)
            (item.bodySummary as NSString).draw(in: CGRect(x: 52, y: 170, width: size.width - 104, height: 180), withAttributes: subAttrs)

            // Archival red stamp
            cg.saveGState()
            cg.translateBy(x: size.width - 190, y: 110)
            cg.rotate(by: -0.14)
            let stampRect = CGRect(x: 0, y: 0, width: 136, height: 52)
            UIColor(red: 0.72, green: 0.14, blue: 0.14, alpha: 0.85).setStroke()
            cg.setLineWidth(2.5)
            cg.stroke(stampRect)
            let stampAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 12),
                .foregroundColor: UIColor(red: 0.72, green: 0.14, blue: 0.14, alpha: 0.9)
            ]
            ("BẢN QUÉT RASTER\nWAKA ARCHIVE" as NSString).draw(in: stampRect.insetBy(dx: 10, dy: 9), withAttributes: stampAttrs)
            cg.restoreGState()

            drawDiagramBoxes(in: cg, originY: 370, size: size, labels: item.diagramLabels, isScanned: true)

            let footer = "\(book.title) — Trang quét ảnh #\(item.pageNumber) • Giữ nguyên khung ảnh gốc"
            (footer as NSString).draw(
                in: CGRect(x: 52, y: size.height - 68, width: size.width - 104, height: 26),
                withAttributes: subAttrs
            )
        }
    }

    private static func drawVectorPDFPage(in cg: CGContext, size: CGSize, book: Book, item: PDFPageItem) {
        UIColor.white.setFill()
        cg.fill(CGRect(origin: .zero, size: size))

        // Top teal accent banner
        let bannerRect = CGRect(x: 0, y: 0, width: size.width, height: 74)
        UIColor(red: 0.0, green: 0.66, blue: 0.56, alpha: 1.0).setFill()
        cg.fill(bannerRect)

        let bannerAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 15),
            .foregroundColor: UIColor.white
        ]
        let traitSummary = [
            item.isLandscape ? "KHỔ NGANG LANDSCAPE" : "KHỔ DỌC PORTRAIT",
            item.intrinsicRotationDegrees != 0 ? "GÓC XOAY GỐC \(item.intrinsicRotationDegrees)°" : "VECTOR GỐC 0°"
        ].joined(separator: " • ")
        ("\(book.title.uppercased())  |  \(traitSummary)" as NSString).draw(
            in: CGRect(x: 40, y: 26, width: size.width - 80, height: 26),
            withAttributes: bannerAttrs
        )

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 23),
            .foregroundColor: UIColor(red: 0.09, green: 0.11, blue: 0.14, alpha: 1.0)
        ]
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 15.5),
            .foregroundColor: UIColor(red: 0.20, green: 0.23, blue: 0.28, alpha: 1.0)
        ]

        (item.title as NSString).draw(
            in: CGRect(x: 40, y: 102, width: size.width - 80, height: 64),
            withAttributes: titleAttrs
        )
        (item.bodySummary as NSString).draw(
            in: CGRect(x: 40, y: 174, width: size.width - 80, height: 130),
            withAttributes: bodyAttrs
        )

        drawDiagramBoxes(in: cg, originY: 315, size: size, labels: item.diagramLabels, isScanned: false)

        // Coordinate grid rulers for zoom region verification
        UIColor(red: 0.0, green: 0.66, blue: 0.56, alpha: 0.16).setStroke()
        cg.setLineWidth(1.0)
        let gridRect = CGRect(x: 40, y: size.height - 170, width: size.width - 80, height: 90)
        cg.stroke(gridRect)
        let gridLabelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: UIColor(red: 0.04, green: 0.48, blue: 0.41, alpha: 1.0)
        ]
        ("LƯỚI ĐỊNH VỊ VÙNG ĐỌC PDF (A1 - D4) • Trang \(item.pageNumber) • Không chia dòng kiểu EPUB" as NSString).draw(
            in: gridRect.insetBy(dx: 14, dy: 14),
            withAttributes: gridLabelAttrs
        )
    }

    private static func drawDiagramBoxes(in cg: CGContext, originY: CGFloat, size: CGSize, labels: [String], isScanned: Bool) {
        let items = labels.isEmpty ? ["Khối nội dung A", "Khối nội dung B", "Khối đối chiếu C"] : labels
        let cols = min(max(items.count, 1), size.width > size.height ? 4 : 3)
        let spacing: CGFloat = 16
        let horizontalInset: CGFloat = 44
        let availableW = size.width - horizontalInset * 2 - CGFloat(cols - 1) * spacing
        let boxW = max(90, availableW / CGFloat(cols))
        let boxH: CGFloat = 110

        for (index, label) in items.prefix(cols).enumerated() {
            let x = horizontalInset + CGFloat(index) * (boxW + spacing)
            let rect = CGRect(x: x, y: originY, width: boxW, height: boxH)
            if isScanned {
                UIColor(red: 0.88, green: 0.82, blue: 0.69, alpha: 0.9).setFill()
                UIColor(red: 0.35, green: 0.27, blue: 0.18, alpha: 0.85).setStroke()
            } else {
                UIColor(red: 0.94, green: 0.99, blue: 0.98, alpha: 1.0).setFill()
                UIColor(red: 0.0, green: 0.66, blue: 0.56, alpha: 0.85).setStroke()
            }
            cg.fill(rect)
            cg.setLineWidth(1.6)
            cg.stroke(rect)

            let labelAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 13),
                .foregroundColor: isScanned
                    ? UIColor(red: 0.22, green: 0.16, blue: 0.09, alpha: 1.0)
                    : UIColor(red: 0.05, green: 0.38, blue: 0.33, alpha: 1.0)
            ]
            ("[\(index + 1)] \(label)" as NSString).draw(
                in: rect.insetBy(dx: 10, dy: 14),
                withAttributes: labelAttrs
            )
        }
    }
}

private struct WakaPDFKitContainerView: UIViewRepresentable {
    let document: PDFDocument
    let targetPageIndex: Int
    let targetRelativeZoom: Double
    let targetPanX: Double
    let targetPanY: Double
    let pageRotations: [Int: Int]
    let restoreToken: UUID
    let unlockedPageIndices: Set<Int>
    let onViewportChanged: (_ pageIndex: Int, _ relativeZoom: Double, _ panX: Double, _ panY: Double) -> Void
    let onBlockedPageAttempt: (_ lockedIndex: Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.backgroundColor = UIColor(red: 0.094, green: 0.094, blue: 0.094, alpha: 1.0)
        pdfView.displayMode = .singlePage
        pdfView.displayDirection = .vertical
        pdfView.usePageViewController(false)
        pdfView.autoScales = true
        pdfView.displaysPageBreaks = true
        pdfView.pageBreakMargins = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        pdfView.document = document

        context.coordinator.attach(to: pdfView)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        context.coordinator.parent = self

        if pdfView.document !== document {
            context.coordinator.invalidateRestore()
            pdfView.document = document
        }

        for (idx, deg) in pageRotations {
            if let page = document.page(at: idx) {
                let norm = WakaPDFDocumentBuilder.normalizedPDFRotation(deg)
                if page.rotation != norm {
                    context.coordinator.invalidateRestore()
                    page.rotation = norm
                    pdfView.layoutDocumentView()
                }
            }
        }

        context.coordinator.applyProgrammaticStateIfNeeded(on: pdfView)
    }

    final class Coordinator: NSObject {
        private var offsetObservation: NSKeyValueObservation?
        private weak var observedScroll: UIScrollView?
        private var pendingViewport: DispatchWorkItem?
        private var generation = 0

        func invalidateRestore() {
            appliedRestoreToken = nil
            generation += 1
            pendingViewport?.cancel()
        }

        private func observePan(_ view: PDFView) {
            guard let scroll = findScrollView(in: view), observedScroll !== scroll else { return }
            observedScroll = scroll
            offsetObservation = scroll.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async { [weak self] in self?.queueViewport() }
            }
        }

        private func queueViewport() {
            guard !isApplyingRestore, appliedRestoreToken == parent.restoreToken else { return }
            pendingViewport?.cancel()
            let item = DispatchWorkItem { [weak self] in self?.handleViewportEvent() }
            pendingViewport = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07, execute: item)
        }
        var parent: WakaPDFKitContainerView
        private weak var pdfView: PDFView?
        private var appliedRestoreToken: UUID?
        private var lastProgrammaticPage: Int = -1
        private var lastProgrammaticZoom: Double = -1
        private var isApplyingRestore = false
        private var observers: [NSObjectProtocol] = []

        init(parent: WakaPDFKitContainerView) {
            self.parent = parent
            super.init()
        }

        deinit {
            for obs in observers {
                NotificationCenter.default.removeObserver(obs)
            }
        }

        func attach(to view: PDFView) {
            self.pdfView = view

            let pageObs = NotificationCenter.default.addObserver(
                forName: Notification.Name.PDFViewPageChanged,
                object: view,
                queue: .main
            ) { [weak self] _ in
                self?.queueViewport()
            }

            let scaleObs = NotificationCenter.default.addObserver(
                forName: Notification.Name.PDFViewScaleChanged,
                object: view,
                queue: .main
            ) { [weak self] _ in
                self?.queueViewport()
            }

            observers = [pageObs, scaleObs]

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self, weak view] in
                guard let self, let view else { return }
                self.observePan(view)
                self.applyProgrammaticStateIfNeeded(on: view)
            }
        }

        private func findScrollView(in root: UIView) -> UIScrollView? {
            if let sv = root as? UIScrollView { return sv }
            for sub in root.subviews {
                if let match = findScrollView(in: sub) { return match }
            }
            return nil
        }

        func applyProgrammaticStateIfNeeded(on view: PDFView) {
            guard let doc = view.document, doc.pageCount > 0 else { return }
            guard view.bounds.width > 10, view.bounds.height > 10 else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self, weak view] in
                    guard let self, let view else { return }
                    self.applyProgrammaticStateIfNeeded(on: view)
                }
                return
            }

            observePan(view)
            let needsFullRestore = appliedRestoreToken != parent.restoreToken
            guard let safeIndex = PDFResume.page(parent.targetPageIndex, count: doc.pageCount, allowed: parent.unlockedPageIndices) else { return }
            let currentIdx: Int = {
                if let cp = view.currentPage {
                    return doc.index(for: cp)
                }
                return 0
            }()

            if needsFullRestore || currentIdx != safeIndex || abs(lastProgrammaticZoom - parent.targetRelativeZoom) > 0.04 {
                isApplyingRestore = true
                generation += 1
                let currentGeneration = generation
                pendingViewport?.cancel()
                appliedRestoreToken = parent.restoreToken
                lastProgrammaticPage = safeIndex
                lastProgrammaticZoom = parent.targetRelativeZoom

                if let page = doc.page(at: safeIndex), view.currentPage !== page {
                    view.go(to: page)
                }

                view.layoutDocumentView()
                let fitScale = max(view.scaleFactorForSizeToFit, 0.25)
                view.minScaleFactor = fitScale * 0.75
                view.maxScaleFactor = fitScale * 5.0

                let clampedRel = max(0.8, min(parent.targetRelativeZoom, 4.5))
                let desiredScale = fitScale * CGFloat(clampedRel)
                if abs(view.scaleFactor - desiredScale) > 0.01 {
                    view.scaleFactor = desiredScale
                }

                if needsFullRestore, let sv = findScrollView(in: view) {
                    sv.layoutIfNeeded()
                    let maxOffsetX = max(0, sv.contentSize.width - sv.bounds.width)
                    let maxOffsetY = max(0, sv.contentSize.height - sv.bounds.height)
                    let targetX = CGFloat(max(0, min(parent.targetPanX, 1))) * maxOffsetX
                    let targetY = CGFloat(max(0, min(parent.targetPanY, 1))) * maxOffsetY
                    sv.setContentOffset(CGPoint(x: targetX, y: targetY), animated: false)
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                    guard let self, self.generation == currentGeneration else { return }
                    self.isApplyingRestore = false
                }
            }
        }

        private func handleViewportEvent() {
            guard !isApplyingRestore, appliedRestoreToken == parent.restoreToken,
                  let view = pdfView,
                  let doc = view.document,
                  let currentPage = view.currentPage else { return }

            let pageIndex = doc.index(for: currentPage)
            guard pageIndex >= 0, pageIndex < doc.pageCount else { return }

            if !parent.unlockedPageIndices.contains(pageIndex) {
                let fallbackIdx = parent.unlockedPageIndices.sorted().last ?? 0
                if let safePage = doc.page(at: fallbackIdx) {
                    isApplyingRestore = true
                    view.go(to: safePage)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                        self?.isApplyingRestore = false
                    }
                }
                parent.onBlockedPageAttempt(pageIndex)
                return
            }

            let fitScale = max(view.scaleFactorForSizeToFit, 0.25)
            let relZoom = Double(max(0.75, min(view.scaleFactor / fitScale, 5.0)))

            var normX = 0.0
            var normY = 0.0
            if let sv = findScrollView(in: view) {
                let maxX = max(1, sv.contentSize.width - sv.bounds.width)
                let maxY = max(1, sv.contentSize.height - sv.bounds.height)
                normX = sv.contentSize.width > sv.bounds.width + 2
                    ? Double(max(0, min(sv.contentOffset.x / maxX, 1)))
                    : 0.0
                normY = sv.contentSize.height > sv.bounds.height + 2
                    ? Double(max(0, min(sv.contentOffset.y / maxY, 1)))
                    : 0.0
            }

            lastProgrammaticPage = pageIndex
            lastProgrammaticZoom = relZoom
            parent.onViewportChanged(pageIndex, relZoom, normX, normY)
        }
    }
}

// MARK: - Out-of-Order Comic Async Panel Loader with Retry (F12)

enum ComicPanelLoadPhase: Equatable {
    case loading(attempt: Int)
    case loaded(arrivalRank: Int, elapsedMs: Int)
    case failed(message: String)
}

@MainActor
final class WakaComicPanelLoader: ObservableObject {
    @Published private(set) var phaseByPanelID: [String: ComicPanelLoadPhase] = [:]
    @Published private(set) var arrivalOrderLog: [String] = []

    private var retryAttemptsByID: [String: Int] = [:]
    private var activeTasks: [String: Task<Void, Never>] = [:]
    private var allowedIDs = Set<String>()
    private var completionCounter: Int = 0

    func startLoadingChapters(_ chapters: [ComicChapterItem], unlockedIndices: Set<Int>) {
        let allowed = Set(chapters.filter { unlockedIndices.contains($0.index) }
            .flatMap { $0.panels.map { $0.id } })
        for id in allowedIDs.subtracting(allowed) {
            activeTasks.removeValue(forKey: id)?.cancel()
            phaseByPanelID[id] = nil
            retryAttemptsByID[id] = nil
        }
        allowedIDs = allowed
        for chapter in chapters where unlockedIndices.contains(chapter.index) {
            for panel in chapter.panels.sorted(by: { $0.panelIndex < $1.panelIndex }) {
                if phaseByPanelID[panel.id] == nil {
                    scheduleLoad(for: panel, isRetry: false)
                }
            }
        }
    }

    func retryPanel(_ panel: ComicPanelItem) {
        scheduleLoad(for: panel, isRetry: true)
    }

    func retryAllFailed(in chapters: [ComicChapterItem], unlockedIndices: Set<Int>) {
        for chapter in chapters where unlockedIndices.contains(chapter.index) {
            for panel in chapter.panels {
                if case .failed = phaseByPanelID[panel.id] {
                    scheduleLoad(for: panel, isRetry: true)
                }
            }
        }
    }

    func forceSimulateError(on panel: ComicPanelItem) {
        guard allowedIDs.contains(panel.id) else { return }
        activeTasks.removeValue(forKey: panel.id)?.cancel()
        phaseByPanelID[panel.id] = .failed(message: "Ảnh khung #\(panel.panelIndex + 1) bị gián đoạn đường truyền (Mô phỏng F12).")
    }

    func cancelAll() {
        for task in activeTasks.values {
            task.cancel()
        }
        for id in activeTasks.keys { phaseByPanelID[id] = nil }
        activeTasks.removeAll()
        allowedIDs.removeAll()
        phaseByPanelID.removeAll()
        retryAttemptsByID.removeAll()
        arrivalOrderLog.removeAll()
        completionCounter = 0
    }

    private func scheduleLoad(for panel: ComicPanelItem, isRetry: Bool) {
        guard allowedIDs.contains(panel.id) else { return }
        activeTasks.removeValue(forKey: panel.id)?.cancel()
        let attempt = (retryAttemptsByID[panel.id] ?? 0) + (isRetry ? 1 : 0)
        retryAttemptsByID[panel.id] = attempt
        phaseByPanelID[panel.id] = .loading(attempt: attempt + 1)

        let delayMs = max(50, min(panel.simulatedLoadDelayMs, 1500))
        let shouldFail = panel.failsOnFirstLoad && attempt == 0

        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            guard !Task.isCancelled, let self, self.allowedIDs.contains(panel.id) else { return }
            self.activeTasks[panel.id] = nil
            if shouldFail {
                self.phaseByPanelID[panel.id] = .failed(
                    message: "Không thể giải mã khung tranh #\(panel.panelIndex + 1). Chạm để tải lại đúng vị trí."
                )
            } else {
                self.completionCounter += 1
                let rank = self.completionCounter
                self.phaseByPanelID[panel.id] = .loaded(arrivalRank: rank, elapsedMs: delayMs)
                let entry = "#\(rank): Khung \(panel.panelIndex + 1) (\(delayMs)ms)"
                if !self.arrivalOrderLog.contains(entry) {
                    self.arrivalOrderLog.append(entry)
                }
            }
        }
        activeTasks[panel.id] = task
    }
}

// MARK: - Viewport & Reflow Preference Keys (F08, F10, F12)

private struct ParagraphFrameRecord: Equatable {
    let paragraphIndex: Int
    let paragraphID: String
    let minY: CGFloat
    let height: CGFloat
}

private struct ParagraphFramePreferenceKey: PreferenceKey {
    static var defaultValue: [ParagraphFrameRecord] = []
    static func reduce(value: inout [ParagraphFrameRecord], nextValue: () -> [ParagraphFrameRecord]) {
        value.append(contentsOf: nextValue())
    }
}

private struct ComicFrameRecord: Equatable {
    let chapterIndex: Int
    let panelIndex: Int
    let minY: CGFloat
    let height: CGFloat
}

private struct ComicFramePreferenceKey: PreferenceKey {
    static var defaultValue: [ComicFrameRecord] = []
    static func reduce(value: inout [ComicFrameRecord], nextValue: () -> [ComicFrameRecord]) {
        value.append(contentsOf: nextValue())
    }
}

// MARK: - Reader ViewModel (F05 – F12 Orchestrator)

@MainActor
private final class WakaReaderViewModel: ObservableObject {
    let book: Book
    let chapters: [BookChapter]
    let tocEntries: [TOCEntry]
    let pdfPages: [PDFPageItem]
    let comicChapters: [ComicChapterItem]

    @Published var accountProfile: ReaderAccountProfile
    @Published var allAccounts: [ReaderAccountProfile] = []
    @Published var entitlement: ReaderEntitlementStatus

    @Published var preferences: ReaderPreferences
    @Published var showToolbars: Bool = true
    @Published var readingRulerY: CGFloat = 240

    // EPUB State (F07, F08, F10)
    @Published var currentChapterIndex: Int = 0
    @Published var currentParagraphIndex: Int = 0
    @Published var scrollCommandTargetID: String?
    @Published var scrollCommandNonce: UUID = UUID()
    @Published var jumpHistoryStack: [ReadingJumpLocation] = []
    @Published var activeFootnote: FootnoteItem?
    var paragraphProgressLabel: String {
        let count = currentChapter?.paragraphs.count ?? 0
        guard count > 0 else { return "" }
        return "Đoạn \(currentParagraphIndex + 1) / \(count)"
    }
    @Published var pulsedParagraphIndex: Int?
    @Published var epubPackageStatus: EPUBPackageStatus

    // Highlights & Notes (F09, F17)
    @Published var highlights: [HighlightNote] = []
    @Published var activeHighlightDraft: HighlightEditorDraft?
    @Published var conflictBannerMessage: String?
    @Published var conflictLogs: [ReaderSyncConflictLog] = []

    // PDF State (F11)
    @Published var pdfPageIndex: Int = 0
    @Published var pdfZoomScale: Double = 1.0
    @Published var pdfPanX: Double = 0.0
    @Published var pdfPanY: Double = 0.0
    @Published var pdfUserRotationByPage: [String: Int] = [:]
    @Published var pdfRestoreToken: UUID = UUID()
    @Published var pdfDocument: PDFDocument = PDFDocument()

    // Comic State (F12)
    @Published var comicChapterIndex: Int = 0
    @Published var comicPanelIndex: Int = 0
    @Published var comicScrollOffset: Double = 0.0
    @Published var comicScrollTargetID: String?
    @Published var comicScrollNonce: UUID = UUID()

    // Save Confirmation, Locked Gate & Local Comment Draft (F05, F10, F22)
    @Published var isConfirmedSaved: Bool = true
    @Published var lastConfirmedSaveTime: Date = Date()
    @Published var lockedAttemptUnitIndex: Int?
    @Published var blockedGateModalIndex: Int?
    private var draftFeedbackTask: Task<Void, Never>?
    @Published var chapterCommentDraft: String = "" {
        didSet {
            draftFeedbackTask?.cancel()
            commentDraftSavedToast = false
        }
    }
    @Published var commentDraftSavedToast: Bool = false
    @Published var sessionReloadCount: Int = 1

    private var isRestoringSession: Bool = true
    private var restoreTask: Task<Void, Never>?

    private func finishRestoreAfter(_ delay: UInt64) {
        restoreTask?.cancel()
        restoreTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            guard !Task.isCancelled else { return }
            self?.isRestoringSession = false
        }
    }
    private var saveDebounceTask: Task<Void, Never>?
    private let persistence = WakaReaderPersistence.shared

    struct HighlightEditorDraft: Identifiable, Equatable {
        let id: String
        let existingNoteID: String?
        let chapterIndex: Int
        let startParagraphIndex: Int
        var endParagraphIndex: Int
        var startCharOffset: Int
        var endCharOffset: Int
        var color: HighlightColorOption
        var noteText: String
        let originalNoteSnapshot: String
        let originalColorSnapshot: HighlightColorOption
    }

    init(
        book: Book,
        initialChapterOverride: Int?,
        initialParagraphOverride: Int?,
        explicitAccountID: String?,
        explicitRoleState: AccountRoleState?,
        explicitIsPurchased: Bool?
    ) {
        self.book = book
        let resolvedCh = WakaLocalFallbackContent.resolvedChapters(for: book)
        self.chapters = resolvedCh
        self.tocEntries = WakaLocalFallbackContent.resolvedTOC(for: book, chapters: resolvedCh)
        self.pdfPages = WakaLocalFallbackContent.resolvedPDFPages(for: book)
        self.comicChapters = WakaLocalFallbackContent.resolvedComicChapters(for: book)

        let profile = WakaReaderPersistence.shared.activeAccountProfile(
            explicitAccountID: explicitAccountID,
            explicitRole: explicitRoleState,
            explicitPurchased: explicitIsPurchased,
            bookID: book.id
        )
        self.accountProfile = profile
        self.allAccounts = WakaReaderPersistence.shared.allAccounts()
        self.preferences = WakaReaderPersistence.shared.loadPreferences(accountID: profile.id)
        self.entitlement = Self.computeEntitlement(
            book: book,
            profile: profile,
            chapters: resolvedCh,
            pdfPages: self.pdfPages,
            comicChapters: self.comicChapters
        )
        self.epubPackageStatus = WakaEPUBArchiveManager.ensureLocalEPUBPackage(for: book, chapters: resolvedCh)

        loadAccountScopedState(initialChapterOverride: initialChapterOverride, initialParagraphOverride: initialParagraphOverride)
    }

    static func computeEntitlement(
        book: Book,
        profile: ReaderAccountProfile,
        chapters: [BookChapter],
        pdfPages: [PDFPageItem],
        comicChapters: [ComicChapterItem]
    ) -> ReaderEntitlementStatus {
        let totalCount: Int
        let sampleIndices: Set<Int>

        switch book.format {
        case .epub:
            totalCount = max(chapters.count, 1)
            var freeSet = Set(chapters.enumerated().filter { $0.element.isSampleFree }.map { $0.offset })
            for idx in 0..<min(max(book.previewChapterCount, 1), totalCount) {
                freeSet.insert(idx)
            }
            sampleIndices = freeSet
        case .pdf:
            totalCount = max(pdfPages.count, 1)
            let previewPages = min(max(book.previewChapterCount, 2), totalCount)
            sampleIndices = Set(0..<previewPages)
        case .comic:
            totalCount = max(comicChapters.count, 1)
            var freeSet = Set(comicChapters.enumerated().filter { $0.element.isSampleFree }.map { $0.offset })
            for idx in 0..<min(max(book.previewChapterCount, 1), totalCount) {
                freeSet.insert(idx)
            }
            sampleIndices = freeSet
        case .audiobook:
            let count = max(book.audioChapters.count, chapters.count, 1)
            totalCount = count
            sampleIndices = Set(0..<min(max(book.previewChapterCount, 1), count))
        }

        let allIndices = Set(0..<totalCount)
        let isPurchased = profile.purchasedBookIDs.contains(book.id)
        let simNotice = "Chế độ mô phỏng cục bộ: Không phát sinh giao dịch tiền thật hoặc gọi máy chủ bên ngoài."

        if book.accessTier == .free {
            return ReaderEntitlementStatus(
                decision: .fullAccess,
                roleState: profile.roleState,
                isBookPurchased: true,
                statusBadgeText: "Miễn phí • Đầy đủ quyền",
                primaryActionTitle: "Đọc toàn bộ",
                secondaryActionTitle: nil,
                explanation: "Đầu sách miễn phí cho mọi trạng thái người dùng.",
                simulationNotice: simNotice,
                unlockedUnitIndices: allIndices
            )
        }

        switch profile.roleState {
        case .guest:
            return ReaderEntitlementStatus(
                decision: .requiresLogin,
                roleState: .guest,
                isBookPurchased: false,
                statusBadgeText: "Khách • Chỉ đọc thử",
                primaryActionTitle: "Đăng nhập tài khoản thử (Mô phỏng)",
                secondaryActionTitle: "Quay về phần Đọc thử miễn phí",
                explanation: "Bạn đang ở trạng thái Khách. Chỉ các phần đọc thử được mở; cần đăng nhập để mua lẻ hoặc kích hoạt Hội viên VIP.",
                simulationNotice: simNotice,
                unlockedUnitIndices: sampleIndices
            )

        case .trialReader:
            if isPurchased {
                return ReaderEntitlementStatus(
                    decision: .fullAccess,
                    roleState: .trialReader,
                    isBookPurchased: true,
                    statusBadgeText: "Đã mở khóa mua lẻ (Mô phỏng)",
                    primaryActionTitle: "Đọc toàn bộ",
                    secondaryActionTitle: nil,
                    explanation: "Tài khoản đã sở hữu quyền đọc đầu sách này trên dữ liệu thử nghiệm.",
                    simulationNotice: simNotice,
                    unlockedUnitIndices: allIndices
                )
            }
            return ReaderEntitlementStatus(
                decision: .sampleOnly,
                roleState: .trialReader,
                isBookPurchased: false,
                statusBadgeText: "Đọc thử • Giới hạn chương mẫu",
                primaryActionTitle: book.accessTier == .retailOnly
                    ? "Mua lẻ \(book.formattedPrice) (Mô phỏng)"
                    : "Kích hoạt Hội viên VIP (Mô phỏng)",
                secondaryActionTitle: "Đọc chương mẫu miễn phí",
                explanation: "Tài khoản Đọc thử chỉ mở được các phần mẫu được cấp quyền. Không mở nhầm chương khóa.",
                simulationNotice: simNotice,
                unlockedUnitIndices: sampleIndices
            )

        case .purchasedOnly:
            let eligibleByRetailRole = isPurchased || book.accessTier == .retailOnly || book.accessTier == .vipOrRetail
            if eligibleByRetailRole {
                return ReaderEntitlementStatus(
                    decision: .fullAccess,
                    roleState: .purchasedOnly,
                    isBookPurchased: true,
                    statusBadgeText: "Đã mua lẻ • Toàn quyền đọc",
                    primaryActionTitle: "Đọc toàn bộ",
                    secondaryActionTitle: nil,
                    explanation: "Tài khoản Đã mua lẻ có toàn quyền đọc nội dung và đồng bộ ghi chú cục bộ.",
                    simulationNotice: simNotice,
                    unlockedUnitIndices: allIndices
                )
            }
            return ReaderEntitlementStatus(
                decision: .requiresVIPOrPurchase,
                roleState: .purchasedOnly,
                isBookPurchased: false,
                statusBadgeText: "Yêu cầu Hội viên VIP",
                primaryActionTitle: "Nâng cấp Hội viên VIP (Mô phỏng)",
                secondaryActionTitle: "Đọc chương mẫu miễn phí",
                explanation: "Đầu sách này thuộc kho Hội viên VIP chuyên biệt, chưa nằm trong danh mục mua lẻ của tài khoản.",
                simulationNotice: simNotice,
                unlockedUnitIndices: sampleIndices
            )

        case .vipMember:
            if book.accessTier == .retailOnly && !isPurchased {
                return ReaderEntitlementStatus(
                    decision: .requiresVIPOrPurchase,
                    roleState: .vipMember,
                    isBookPurchased: false,
                    statusBadgeText: "Hội viên VIP • Sách mua lẻ riêng",
                    primaryActionTitle: "Mua lẻ \(book.formattedPrice) (Mô phỏng)",
                    secondaryActionTitle: "Đọc phần mẫu miễn phí",
                    explanation: "Sách thuộc nhóm Mua lẻ độc quyền (ngoài gói VIP). Cần mở khóa mua lẻ mô phỏng để đọc chương khóa.",
                    simulationNotice: simNotice,
                    unlockedUnitIndices: sampleIndices
                )
            }
            return ReaderEntitlementStatus(
                decision: .fullAccess,
                roleState: .vipMember,
                isBookPurchased: isPurchased,
                statusBadgeText: "Hội viên VIP • Toàn quyền",
                primaryActionTitle: "Đọc toàn bộ",
                secondaryActionTitle: nil,
                explanation: "Hội viên VIP còn hạn được mở toàn bộ chương, trang PDF và truyện tranh.",
                simulationNotice: simNotice,
                unlockedUnitIndices: allIndices
            )

        case .expiredMember:
            if isPurchased && (book.accessTier == .retailOnly || book.accessTier == .vipOrRetail) {
                return ReaderEntitlementStatus(
                    decision: .fullAccess,
                    roleState: .expiredMember,
                    isBookPurchased: true,
                    statusBadgeText: "VIP hết hạn • Giữ sách đã mua lẻ",
                    primaryActionTitle: "Đọc toàn bộ",
                    secondaryActionTitle: nil,
                    explanation: "Gói VIP đã hết hạn nhưng bạn vẫn giữ toàn quyền với đầu sách đã mua lẻ.",
                    simulationNotice: simNotice,
                    unlockedUnitIndices: allIndices
                )
            }
            return ReaderEntitlementStatus(
                decision: .membershipExpired,
                roleState: .expiredMember,
                isBookPurchased: false,
                statusBadgeText: "Hội viên hết hạn • Khóa chương VIP",
                primaryActionTitle: "Gia hạn Hội viên VIP (Mô phỏng)",
                secondaryActionTitle: "Về chương đọc thử miễn phí",
                explanation: "Thời hạn Hội viên VIP đã kết thúc. Tiến độ & ghi chú cũ vẫn được bảo toàn nhưng các chương VIP tạm khóa cho tới khi gia hạn.",
                simulationNotice: simNotice,
                unlockedUnitIndices: sampleIndices
            )
        }
    }

    func loadAccountScopedState(initialChapterOverride: Int? = nil, initialParagraphOverride: Int? = nil) {
        isRestoringSession = true
        lockedAttemptUnitIndex = nil
        blockedGateModalIndex = nil

        allAccounts = persistence.allAccounts()
        preferences = persistence.loadPreferences(accountID: accountProfile.id)
        entitlement = Self.computeEntitlement(
            book: book,
            profile: accountProfile,
            chapters: chapters,
            pdfPages: pdfPages,
            comicChapters: comicChapters
        )
        highlights = persistence.loadHighlights(accountID: accountProfile.id, bookID: book.id)
        reconcileNotes()
        conflictLogs = persistence.conflictLogs(accountID: accountProfile.id, bookID: book.id)

        let saved = persistence.loadProgress(accountID: accountProfile.id, bookID: book.id)

        switch book.format {
        case .epub, .audiobook:
            let requestedChapter = initialChapterOverride ?? saved?.chapterIndex ?? 0
            let clampedChapter = max(0, min(requestedChapter, max(chapters.count - 1, 0)))
            let sameChapter = saved?.chapterIndex == clampedChapter
            let paragraphs = chapters[safe: clampedChapter]?.paragraphs ?? []
            let restored = (saved?.paragraphID).flatMap { id in paragraphs.firstIndex { $0.id == id } }
            let targetParagraph = ReaderTarget.paragraph(requested: initialParagraphOverride,
                saved: restored ?? saved?.paragraphIndex, sameChapter: sameChapter, count: paragraphs.count)

            if entitlement.canOpenUnit(clampedChapter) {
                currentChapterIndex = clampedChapter
                currentParagraphIndex = targetParagraph
                lockedAttemptUnitIndex = nil
            } else {
                currentChapterIndex = entitlement.firstSampleUnitIndex ?? 0
                currentParagraphIndex = 0
                lockedAttemptUnitIndex = clampedChapter
            }

            chapterCommentDraft = persistence.loadCommentDraft(
                accountID: accountProfile.id,
                bookID: book.id,
                chapterIndex: currentChapterIndex
            )

            if let anchorID = currentChapter?.paragraphs[safe: currentParagraphIndex]?.id {
                scrollCommandTargetID = anchorID
                scrollCommandNonce = UUID()
            }

        case .pdf:
            let requestedPage = initialChapterOverride ?? saved?.pdfPageIndex ?? 0
            let clampedPage = max(0, min(requestedPage, max(pdfPages.count - 1, 0)))
            pdfUserRotationByPage = saved?.pdfUserRotationByPage ?? [:]
            pdfZoomScale = max(0.85, min(saved?.pdfZoomScale ?? 1.0, 4.5))
            pdfPanX = max(0.0, min(saved?.pdfPanX ?? 0.0, 1.0))
            pdfPanY = max(0.0, min(saved?.pdfPanY ?? 0.0, 1.0))

            if entitlement.canOpenUnit(clampedPage) {
                pdfPageIndex = clampedPage
                lockedAttemptUnitIndex = nil
            } else {
                pdfPageIndex = entitlement.firstSampleUnitIndex ?? 0
                lockedAttemptUnitIndex = clampedPage
            }

            let snapshotProgress = buildCurrentProgressSnapshot()
            pdfDocument = WakaPDFDocumentBuilder.buildDocument(
                book: book,
                pages: pdfPages,
                progress: snapshotProgress
            )
            pdfRestoreToken = UUID()

        case .comic:
            let requestedComicCh = initialChapterOverride ?? saved?.comicChapterIndex ?? 0
            let clampedCh = max(0, min(requestedComicCh, max(comicChapters.count - 1, 0)))
            let maxPanel = max((comicChapters[safe: clampedCh]?.panels.count ?? 1) - 1, 0)
            let clampedPanel = saved?.comicChapterIndex != clampedCh ? 0 : max(0, min(saved?.comicPanelIndex ?? 0, maxPanel))

            if entitlement.canOpenUnit(clampedCh) {
                comicChapterIndex = clampedCh
                comicPanelIndex = clampedPanel
                comicScrollOffset = saved?.comicChapterIndex == clampedCh ? (saved?.comicScrollOffset ?? 0.0) : 0.0
                lockedAttemptUnitIndex = nil
            } else {
                comicChapterIndex = entitlement.firstSampleUnitIndex ?? 0
                comicPanelIndex = 0
                comicScrollOffset = 0.0
                lockedAttemptUnitIndex = clampedCh
            }

            comicScrollTargetID = comicPanelAnchorID(chapterIndex: comicChapterIndex, panelIndex: comicPanelIndex)
            comicScrollNonce = UUID()
        }

        isConfirmedSaved = saved?.isConfirmedSaved ?? true
        lastConfirmedSaveTime = saved?.lastUpdatedAt ?? Date()

        finishRestoreAfter(380_000_000)
    }

    var currentChapter: BookChapter? {
        chapters.first(where: { $0.index == currentChapterIndex }) ?? chapters[safe: currentChapterIndex]
    }

    func comicPanelAnchorID(chapterIndex: Int, panelIndex: Int) -> String {
        "comic-anchor-\(chapterIndex)-\(panelIndex)"
    }

    // MARK: - F05 & F16 Entitlement & Account Actions

    func selectRoleState(_ role: AccountRoleState) {
        flushConfirmedProgressImmediately()
        accountProfile = persistence.updateAccountRole(accountID: accountProfile.id, role: role)
        entitlement = Self.computeEntitlement(
            book: book,
            profile: accountProfile,
            chapters: chapters,
            pdfPages: pdfPages,
            comicChapters: comicChapters
        )
        enforceActiveLocationEntitlement()
    }

    func performPrimaryEntitlementUnlockSimulation() {
        switch entitlement.decision {
        case .requiresLogin:
            accountProfile = persistence.updateAccountRole(accountID: accountProfile.id, role: .trialReader)
        case .sampleOnly, .requiresVIPOrPurchase:
            if book.accessTier == .retailOnly {
                accountProfile = persistence.setBookPurchased(accountID: accountProfile.id, bookID: book.id, purchased: true)
            } else {
                accountProfile = persistence.updateAccountRole(accountID: accountProfile.id, role: .vipMember)
            }
        case .membershipExpired:
            accountProfile = persistence.updateAccountRole(accountID: accountProfile.id, role: .vipMember)
        case .fullAccess:
            break
        }

        entitlement = Self.computeEntitlement(
            book: book,
            profile: accountProfile,
            chapters: chapters,
            pdfPages: pdfPages,
            comicChapters: comicChapters
        )

        if let pending = blockedGateModalIndex ?? lockedAttemptUnitIndex, entitlement.canOpenUnit(pending) {
            blockedGateModalIndex = nil
            lockedAttemptUnitIndex = nil
            openUnitIfEntitled(pending, paragraphIndex: 0)
        }
    }

    func toggleSimulatedBookPurchase() {
        let next = !accountProfile.purchasedBookIDs.contains(book.id)
        accountProfile = persistence.setBookPurchased(accountID: accountProfile.id, bookID: book.id, purchased: next)
        entitlement = Self.computeEntitlement(
            book: book,
            profile: accountProfile,
            chapters: chapters,
            pdfPages: pdfPages,
            comicChapters: comicChapters
        )
        enforceActiveLocationEntitlement()
    }

    func switchAccount(to targetAccountID: String) {
        flushConfirmedProgressImmediately()
        saveCurrentCommentDraftLocally()
        accountProfile = persistence.switchActiveAccount(to: targetAccountID)
        loadAccountScopedState(initialChapterOverride: nil)
    }

    private func enforceActiveLocationEntitlement() {
        switch book.format {
        case .epub, .audiobook:
            if !entitlement.canOpenUnit(currentChapterIndex) {
                saveCurrentCommentDraftLocally()
                lockedAttemptUnitIndex = currentChapterIndex
                currentChapterIndex = entitlement.firstSampleUnitIndex ?? 0
                currentParagraphIndex = 0
                chapterCommentDraft = persistence.loadCommentDraft(
                    accountID: accountProfile.id, bookID: book.id, chapterIndex: currentChapterIndex
                )
                if let firstID = currentChapter?.paragraphs.first?.id {
                    scrollCommandTargetID = firstID
                    scrollCommandNonce = UUID()
                }
            } else {
                lockedAttemptUnitIndex = nil
                blockedGateModalIndex = nil
            }
        case .pdf:
            if !entitlement.canOpenUnit(pdfPageIndex) {
                lockedAttemptUnitIndex = pdfPageIndex
                pdfPageIndex = entitlement.firstSampleUnitIndex ?? 0
                pdfRestoreToken = UUID()
            } else {
                lockedAttemptUnitIndex = nil
                blockedGateModalIndex = nil
            }
        case .comic:
            if !entitlement.canOpenUnit(comicChapterIndex) {
                lockedAttemptUnitIndex = comicChapterIndex
                comicChapterIndex = entitlement.firstSampleUnitIndex ?? 0
                comicPanelIndex = 0
                comicScrollTargetID = comicPanelAnchorID(chapterIndex: comicChapterIndex, panelIndex: 0)
                comicScrollNonce = UUID()
            } else {
                lockedAttemptUnitIndex = nil
                blockedGateModalIndex = nil
            }
        }
    }

    // MARK: - F07 & F08 EPUB Navigation & Reflow Re-measurement

    func openUnitIfEntitled(_ unitIndex: Int, paragraphIndex: Int = 0, recordReturnLabel: String? = nil) {
        guard entitlement.canOpenUnit(unitIndex) else {
            blockedGateModalIndex = unitIndex
            lockedAttemptUnitIndex = unitIndex
            return
        }

        blockedGateModalIndex = nil
        lockedAttemptUnitIndex = nil

        switch book.format {
        case .epub, .audiobook:
            if let label = recordReturnLabel {
                let jump = ReaderCoreFactory.makeJumpLocation(
                    chapterIndex: currentChapterIndex,
                    paragraphIndex: currentParagraphIndex,
                    label: label
                )
                jumpHistoryStack.append(jump)
            }
            saveCurrentCommentDraftLocally()
            isRestoringSession = true
            currentChapterIndex = max(0, min(unitIndex, max(chapters.count - 1, 0)))
            let maxPara = max((currentChapter?.paragraphs.count ?? 1) - 1, 0)
            currentParagraphIndex = max(0, min(paragraphIndex, maxPara))
            chapterCommentDraft = persistence.loadCommentDraft(
                accountID: accountProfile.id,
                bookID: book.id,
                chapterIndex: currentChapterIndex
            )

            if let targetID = currentChapter?.paragraphs[safe: currentParagraphIndex]?.id {
                scrollCommandTargetID = targetID
                scrollCommandNonce = UUID()
            }
            flushConfirmedProgressImmediately()
            finishRestoreAfter(280_000_000)

        case .pdf:
            pdfPageIndex = max(0, min(unitIndex, max(pdfPages.count - 1, 0)))
            pdfPanX = 0
            pdfPanY = 0
            pdfRestoreToken = UUID()
            flushConfirmedProgressImmediately()

        case .comic:
            isRestoringSession = true
            comicChapterIndex = max(0, min(unitIndex, max(comicChapters.count - 1, 0)))
            comicPanelIndex = max(0, paragraphIndex)
            comicScrollTargetID = comicPanelAnchorID(chapterIndex: comicChapterIndex, panelIndex: comicPanelIndex)
            comicScrollNonce = UUID()
            flushConfirmedProgressImmediately()
            finishRestoreAfter(280_000_000)
        }
    }

    func jumpToChapterBoundary(isStart: Bool) {
        guard let chapter = currentChapter, !chapter.paragraphs.isEmpty else { return }
        let targetIndex = isStart ? 0 : (chapter.paragraphs.count - 1)
        isRestoringSession = true
        currentParagraphIndex = targetIndex
        if let targetID = chapter.paragraphs[safe: targetIndex]?.id {
            scrollCommandTargetID = targetID
            scrollCommandNonce = UUID()
        }
        flushConfirmedProgressImmediately()
        finishRestoreAfter(240_000_000)
    }

    func followFootnoteCrossLink(_ footnote: FootnoteItem) {
        let destChapter = footnote.linkedChapterIndex ?? currentChapterIndex
        let destParagraph = footnote.linkedParagraphIndex ?? 0
        let originLabel = "Ch.\(currentChapterIndex + 1) • Đoạn \(currentParagraphIndex + 1)"
        activeFootnote = nil
        openUnitIfEntitled(destChapter, paragraphIndex: destParagraph, recordReturnLabel: originLabel)
        pulseParagraph(destParagraph)
    }

    func popReturnJumpLocation() {
        guard let previous = jumpHistoryStack.last else { return }
        openUnitIfEntitled(previous.chapterIndex, paragraphIndex: previous.paragraphIndex, recordReturnLabel: nil)
        guard blockedGateModalIndex == nil else { return }
        _ = jumpHistoryStack.popLast()
        pulseParagraph(currentParagraphIndex)
    }

    func pulseParagraph(_ index: Int) {
        pulsedParagraphIndex = index
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if self?.pulsedParagraphIndex == index {
                self?.pulsedParagraphIndex = nil
            }
        }
    }

    func updatePreferences(_ mutate: (inout ReaderPreferences) -> Void) {
        let anchoredParagraphIdx = currentParagraphIndex
        let anchoredID = currentChapter?.paragraphs[safe: anchoredParagraphIdx]?.id

        isRestoringSession = true
        mutate(&preferences)
        persistence.savePreferences(preferences, accountID: accountProfile.id)

        if let anchoredID {
            scrollCommandTargetID = anchoredID
            scrollCommandNonce = UUID()
        }

        finishRestoreAfter(280_000_000)
    }

    func handleContainerSizeChange(_ newSize: CGSize) {
        guard book.format == .epub, newSize.width > 40 else { return }
        isRestoringSession = true
        if let anchorID = currentChapter?.paragraphs[safe: currentParagraphIndex]?.id {
            scrollCommandTargetID = anchorID
            scrollCommandNonce = UUID()
        }
        finishRestoreAfter(280_000_000)
    }

    func didRestoreParagraph(nonce: UUID, target: String) {
        guard scrollCommandNonce == nonce, scrollCommandTargetID == target else { return }
        isRestoringSession = true
        scrollCommandTargetID = nil
        // Defer geometry updates until the actual scroll has settled, even after slow layout.
        finishRestoreAfter(220_000_000)
    }

    func handleParagraphFramesMeasured(_ records: [ParagraphFrameRecord], viewportHeight: CGFloat) {
        guard !records.isEmpty, viewportHeight.isFinite, viewportHeight > 60 else { return }

        guard !isRestoringSession, scrollCommandTargetID == nil else { return }

        guard let chapter = currentChapter else { return }
        let visibleCandidates = records.filter { record in
            EPUBAnchor.visible(top: record.minY, height: record.height, viewport: viewportHeight)
                && chapter.paragraphs[safe: record.paragraphIndex]?.id == record.paragraphID
        }
        if let topParagraph = visibleCandidates.min(by: { $0.minY < $1.minY }) {
            if topParagraph.paragraphIndex != currentParagraphIndex {
                currentParagraphIndex = topParagraph.paragraphIndex
                scheduleDebouncedProgressSave()
            }
        }
    }

    // MARK: - F09 & F17 Highlights & Notes Management

    func beginNewHighlight(for paragraph: BookParagraph, spanTwoParagraphs: Bool = false) {
        let totalChars = paragraph.text.count
        let endParaIdx: Int
        let defaultStart = 0
        let defaultEnd: Int

        if spanTwoParagraphs,
           let chapter = currentChapter,
           let nextPara = chapter.paragraphs[safe: paragraph.index + 1] {
            endParaIdx = nextPara.index
            defaultEnd = min(max(24, nextPara.text.count / 2), nextPara.text.count)
        } else {
            endParaIdx = paragraph.index
            defaultEnd = min(totalChars, max(min(totalChars, 96), min(totalChars, Int(Double(totalChars) * 0.65))))
        }

        activeHighlightDraft = HighlightEditorDraft(
            id: UUID().uuidString,
            existingNoteID: nil,
            chapterIndex: currentChapterIndex,
            startParagraphIndex: paragraph.index,
            endParagraphIndex: endParaIdx,
            startCharOffset: defaultStart,
            endCharOffset: defaultEnd,
            color: .teal,
            noteText: "",
            originalNoteSnapshot: "",
            originalColorSnapshot: .teal
        )
    }

    func beginEditingExistingHighlight(_ note: HighlightNote) {
        activeHighlightDraft = HighlightEditorDraft(
            id: note.id,
            existingNoteID: note.id,
            chapterIndex: note.chapterIndex,
            startParagraphIndex: note.paragraphIndex,
            endParagraphIndex: note.endParagraphIndex,
            startCharOffset: note.startCharOffset,
            endCharOffset: note.endCharOffset,
            color: note.color,
            noteText: note.noteText,
            originalNoteSnapshot: note.noteText,
            originalColorSnapshot: note.color
        )
    }

    func cancelHighlightEditorWithoutSaving() {
        activeHighlightDraft = nil
    }

    func extractDraftHighlightedText(_ draft: HighlightEditorDraft) -> String {
        guard draft.chapterIndex >= 0,
              let chapter = chapters.first(where: { $0.index == draft.chapterIndex }) ?? chapters[safe: draft.chapterIndex] else { return "" }
        let original = highlights.first { $0.id == draft.existingNoteID && $0.bookID == book.id && $0.accountID == accountProfile.id }
        return HighlightRangePolicy.excerpt(
            first: draft.startParagraphIndex, last: draft.endParagraphIndex,
            start: draft.startCharOffset, end: draft.endCharOffset,
            count: chapter.paragraphs.count, original: original, chapterIndex: draft.chapterIndex
        ) { chapter.paragraphs[$0].text }
    }

    func commitHighlightDraft() {
        guard let draft = activeHighlightDraft else { return }
        let excerpt = extractDraftHighlightedText(draft)
        guard !excerpt.isEmpty else { return }

        let noteID = draft.existingNoteID ?? draft.id
        let existingRev = highlights.first(where: { $0.id == noteID })?.revision ?? 0

        let note = ReaderCoreFactory.makeHighlight(
            id: noteID,
            bookID: book.id,
            accountID: accountProfile.id,
            chapterIndex: draft.chapterIndex,
            paragraphIndex: draft.startParagraphIndex,
            endParagraphIndex: draft.endParagraphIndex,
            startCharOffset: draft.startCharOffset,
            endCharOffset: draft.endCharOffset,
            highlightedText: excerpt,
            noteText: draft.noteText.trimmingCharacters(in: .whitespacesAndNewlines),
            color: draft.color,
            createdAt: highlights.first(where: { $0.id == noteID })?.createdAt ?? Date(),
            updatedAt: Date(),
            deviceName: UIDevice.current.name,
            revision: existingRev + 1
        )

        highlights = persistence.upsertHighlight(note)
        reconcileNotes()
        activeHighlightDraft = nil
    }

    func deleteHighlight(_ note: HighlightNote) {
        guard note.accountID == accountProfile.id, note.bookID == book.id,
              highlights.contains(note) else { return }
        highlights = persistence.deleteHighlight(id: note.id, accountID: accountProfile.id, bookID: book.id)
        reconcileNotes(removing: note.id)
        if activeHighlightDraft?.existingNoteID == note.id {
            activeHighlightDraft = nil
        }
    }

    func jumpToHighlight(_ note: HighlightNote) {
        openUnitIfEntitled(note.chapterIndex, paragraphIndex: note.paragraphIndex)
        pulseParagraph(note.paragraphIndex)
    }

    func simulateTwoDeviceOfflineConflictAndReplayTwice(_ note: HighlightNote) {
        let batchID = "offline-conflict-\(note.id)-rev\(note.revision)"
        let textA = note.noteText.isEmpty ? "Ghi chú sửa trên iPhone khi mất mạng" : "\(note.noteText) (sửa trên iPhone)"
        let textB = "Bổ sung đối chiếu tư liệu trên iPad khi ngoại tuyến"

        // First replay
        let (firstPass, log) = persistence.applyConcurrentOfflineEditSimulation(
            baseNote: note,
            deviceANoteText: textA,
            deviceBNoteText: textB,
            operationBatchID: batchID
        )
        // Second identical replay (F17: gửi lại cùng thao tác hai lần — không nhân đôi thao tác)
        let (secondPass, _) = persistence.applyConcurrentOfflineEditSimulation(
            baseNote: note,
            deviceANoteText: textA,
            deviceBNoteText: textB,
            operationBatchID: batchID
        )

        highlights = secondPass.isEmpty ? firstPass : secondPass
        reconcileNotes()
        conflictLogs = persistence.conflictLogs(accountID: accountProfile.id, bookID: book.id)
        if let log {
            conflictBannerMessage = log.policyDescription
        }
    }

    // MARK: - F11 PDF Controls

    var currentPDFPageRotations: [Int: Int] {
        let snap = buildCurrentProgressSnapshot()
        var map: [Int: Int] = [:]
        for (idx, item) in pdfPages.enumerated() {
            map[idx] = snap.pdfRotation(forPage: idx, intrinsic: item.intrinsicRotationDegrees)
        }
        return map
    }

    func handlePDFViewportUpdate(pageIndex: Int, relativeZoom: Double, panX: Double, panY: Double) {
        guard !isRestoringSession else { return }
        var changed = false
        guard pageIndex >= 0, pageIndex < pdfPages.count,
              relativeZoom.isFinite, panX.isFinite, panY.isFinite else { return }
        if pdfPageIndex != pageIndex {
            pdfPageIndex = pageIndex
            changed = true
        }
        if abs(pdfZoomScale - relativeZoom) > 0.02 {
            pdfZoomScale = relativeZoom
            changed = true
        }
        if abs(pdfPanX - panX) > 0.015 || abs(pdfPanY - panY) > 0.015 {
            pdfPanX = panX
            pdfPanY = panY
            changed = true
        }
        if changed {
            scheduleDebouncedProgressSave()
        }
    }

    func adjustPDFZoom(by delta: Double, resetToFit: Bool = false) {
        if resetToFit {
            pdfZoomScale = 1.0
            pdfPanX = 0.0
            pdfPanY = 0.0
        } else {
            pdfZoomScale = max(0.85, min(pdfZoomScale + delta, 4.0))
        }
        pdfRestoreToken = UUID()
        flushConfirmedProgressImmediately()
    }

    func rotateCurrentPDFPage(clockwise: Bool) {
        guard let item = pdfPages[safe: pdfPageIndex] else { return }
        let snap = buildCurrentProgressSnapshot()
        let currentDeg = snap.pdfRotation(forPage: pdfPageIndex, intrinsic: item.intrinsicRotationDegrees)
        let nextDeg = WakaPDFDocumentBuilder.normalizedPDFRotation(currentDeg + (clockwise ? 90 : -90))
        pdfUserRotationByPage["\(pdfPageIndex)"] = nextDeg
        pdfRestoreToken = UUID()
        flushConfirmedProgressImmediately()
    }

    // MARK: - F12 Comic Scroll Tracking

    func handleComicFramesMeasured(_ records: [ComicFrameRecord]) {
        guard !isRestoringSession, !records.isEmpty else { return }
        let visible = records.filter {
            $0.minY.isFinite && $0.height.isFinite && $0.height > 0 &&
            $0.minY + $0.height > 0 && entitlement.canOpenUnit($0.chapterIndex)
        }
        if let top = visible.min(by: { $0.minY < $1.minY }) {
            let offset = Double(max(0, -top.minY))
            if top.chapterIndex != comicChapterIndex || top.panelIndex != comicPanelIndex ||
                abs(offset - comicScrollOffset) >= 4 {
                comicChapterIndex = top.chapterIndex
                comicPanelIndex = top.panelIndex
                comicScrollOffset = offset
                scheduleDebouncedProgressSave()
            }
        }
    }

    // MARK: - F06, F10, F15, F22 Session Save, Double Reopen Simulation & Offline Cache

    private func computeCompletionFraction() -> Double {
        switch book.format {
        case .epub, .audiobook:
            let totalChapters = Double(max(chapters.count, 1))
            let totalParas = Double(max(currentChapter?.paragraphs.count ?? 1, 1))
            let paraFrac = Double(currentParagraphIndex + 1) / totalParas
            return min(1.0, max(0.02, (Double(currentChapterIndex) + paraFrac) / totalChapters))
        case .pdf:
            return min(1.0, max(0.02, Double(pdfPageIndex + 1) / Double(max(pdfPages.count, 1))))
        case .comic:
            let totalCh = Double(max(comicChapters.count, 1))
            let panelsInCh = Double(max(comicChapters[safe: comicChapterIndex]?.panels.count ?? 1, 1))
            let pFrac = Double(comicPanelIndex + 1) / panelsInCh
            return min(1.0, max(0.02, (Double(comicChapterIndex) + pFrac) / totalCh))
        }
    }

    private func buildCurrentProgressSnapshot() -> ReadingProgress {
        let canonicalParaID = currentChapter?.paragraphs[safe: currentParagraphIndex]?.id
        return ReaderCoreFactory.makeProgress(
            bookID: book.id,
            accountID: accountProfile.id,
            format: book.format,
            chapterIndex: currentChapterIndex,
            paragraphIndex: currentParagraphIndex,
            paragraphID: canonicalParaID,
            pdfPageIndex: pdfPageIndex,
            pdfZoomScale: pdfZoomScale,
            pdfPanX: pdfPanX,
            pdfPanY: pdfPanY,
            pdfUserRotationByPage: pdfUserRotationByPage,
            comicChapterIndex: comicChapterIndex,
            comicPanelIndex: comicPanelIndex,
            comicScrollOffset: comicScrollOffset,
            audioChapterIndex: currentChapterIndex,
            audioPositionSeconds: 0.0,
            audioPlaybackRate: 1.0,
            selectedVoiceID: book.availableVoices.first?.id,
            completionFraction: computeCompletionFraction(),
            lastUpdatedAt: Date(),
            isConfirmedSaved: true
        )
    }

    private var saveDebounceGeneration: UInt64 = 0

    func scheduleDebouncedProgressSave() {
        saveDebounceGeneration &+= 1
        saveDebounceTask?.cancel()
        saveDebounceTask = nil
        guard lockedAttemptUnitIndex == nil else { return }
        isConfirmedSaved = false
        let expectedContext = (saveDebounceGeneration, accountProfile.id, book.id, sessionReloadCount)
        saveDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 320_000_000)
            guard !Task.isCancelled, let self, !self.isConfirmedSaved,
                  (self.saveDebounceGeneration, self.accountProfile.id, self.book.id, self.sessionReloadCount) == expectedContext else { return }
            self.flushConfirmedProgressImmediately()
        }
    }

    var onNotesChanged: ((String, String, String?) -> [HighlightNote]?)?

    func reconcileNotes(removing: String? = nil) {
        if let synced = onNotesChanged?(accountProfile.id, book.id, removing) {
            highlights = synced
        }
    }

    var onCheckpoint: ((ReadingProgress) -> Void)?

    func flushConfirmedProgressImmediately() {
        saveDebounceGeneration &+= 1
        saveDebounceTask?.cancel()
        saveDebounceTask = nil
        guard lockedAttemptUnitIndex == nil else { return }
        let snap = buildCurrentProgressSnapshot()
        persistence.saveConfirmedProgress(snap, bookTitle: book.title)
        onCheckpoint?(snap)
        isConfirmedSaved = true
        lastConfirmedSaveTime = snap.lastUpdatedAt
    }

    func simulateForceCloseAndDoubleReopen() {
        flushConfirmedProgressImmediately()
        saveCurrentCommentDraftLocally()
        // Cycle 1 reopen from disk
        loadAccountScopedState(initialChapterOverride: nil)
        // Cycle 2 reopen from disk (verifies 1st reopen did not clobber canonical paragraph/zoom/panel)
        loadAccountScopedState(initialChapterOverride: nil)
        sessionReloadCount += 2
    }

    func deleteOfflineCachePreservingNotes() {
        epubPackageStatus = WakaEPUBArchiveManager.deleteOfflinePackageOnly(for: book)
        highlights = persistence.loadHighlights(accountID: accountProfile.id, bookID: book.id)
        reconcileNotes()
    }

    func rebuildOfflineCache() {
        epubPackageStatus = WakaEPUBArchiveManager.ensureLocalEPUBPackage(for: book, chapters: chapters)
    }

    func saveCurrentCommentDraftLocally() {
        persistence.saveCommentDraft(
            accountID: accountProfile.id,
            bookID: book.id,
            chapterIndex: currentChapterIndex,
            text: chapterCommentDraft
        )
    }

    func saveCommentDraftWithFeedback() {
        saveCurrentCommentDraftLocally()
        draftFeedbackTask?.cancel()
        commentDraftSavedToast = true
        draftFeedbackTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: 1_800_000_000) } catch { return }
            self?.commentDraftSavedToast = false
        }
    }
}

// MARK: - Safe Collection Subscript Helper (Private to Reader.swift)

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Public Entry Point: ReaderView(book: Book)

struct ReaderView: View {
    @EnvironmentObject private var library: AppState
    let book: Book

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @StateObject private var viewModel: WakaReaderViewModel
    @StateObject private var comicLoader = WakaComicPanelLoader()

    @State private var showTOCSheet = false
    @State private var showTypographySheet = false
    @State private var showNotesDrawer = false
    @State private var pendingEditNote: HighlightNote?
    @State private var showSessionEntitlementSheet = false

    init(
        book: Book,
        initialChapterIndex: Int? = nil,
        initialParagraphIndex: Int? = nil,
        accountID: String? = nil,
        roleState: AccountRoleState? = nil,
        isPurchased: Bool? = nil
    ) {
        self.book = book
        _viewModel = StateObject(
            wrappedValue: WakaReaderViewModel(
                book: book,
                initialChapterOverride: initialChapterIndex,
                initialParagraphOverride: initialParagraphIndex,
                explicitAccountID: accountID,
                explicitRoleState: roleState,
                explicitIsPurchased: isPurchased
            )
        )
    }

    private var activeCanvasBackground: Color {
        switch book.format {
        case .epub, .audiobook:
            return Color(hex: viewModel.preferences.theme.backgroundHex)
        case .pdf, .comic:
            return WakaTheme.playerDark
        }
    }

    private var activeCanvasForeground: Color {
        switch book.format {
        case .epub, .audiobook:
            return Color(hex: viewModel.preferences.theme.foregroundHex)
        case .pdf, .comic:
            return Color(hex: "#F2F2F2")
        }
    }

    var body: some View {
        GeometryReader { outerGeo in
            ZStack {
                activeCanvasBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    if viewModel.showToolbars {
                        topReaderChromeBar
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    if let lockedIdx = viewModel.lockedAttemptUnitIndex {
                        entitlementLockedBanner(lockedIndex: lockedIdx)
                    }

                    if let conflictMsg = viewModel.conflictBannerMessage {
                        conflictPolicyBanner(message: conflictMsg)
                    }

                    mainFormatCanvas(viewportSize: outerGeo.size)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if viewModel.showToolbars {
                        bottomReaderChromeBar
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

                if book.format == .epub && viewModel.preferences.showReadingRuler {
                    focusReadingRulerOverlay(viewportHeight: outerGeo.size.height)
                        .allowsHitTesting(false)
                }

                if !viewModel.jumpHistoryStack.isEmpty {
                    floatingReturnJumpPill
                }
            }
            .animation(.easeInOut(duration: 0.18), value: viewModel.showToolbars)
            .onChange(of: outerGeo.size, initial: true) { oldSize, newSize in
                guard newSize.width > 1, newSize.height > 1 else { return }
                if abs(oldSize.width - newSize.width) > 1 || abs(oldSize.height - newSize.height) > 1 || oldSize == .zero {
                    viewModel.handleContainerSizeChange(newSize)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbarColorScheme(readerColorScheme, for: .navigationBar)
        .statusBarHidden((book.format == .epub || book.format == .audiobook) && !viewModel.showToolbars)
        .environment(\.colorScheme, readerColorScheme)
        .preferredColorScheme(readerColorScheme)
        .onAppear {
            viewModel.onNotesChanged = { [weak library = self.library] account, bookID, deleted in
                guard let library, library.activeAccountID == account else { return nil }
                return library.reconcileNotes(bookID: bookID, removing: deleted)
            }
            viewModel.reconcileNotes()
            viewModel.onCheckpoint = { [weak library = self.library] progress in
                library?.receiveReaderCheckpoint(progress)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .inactive || newPhase == .background {
                viewModel.flushConfirmedProgressImmediately()
                viewModel.saveCurrentCommentDraftLocally()
            }
        }
        .onDisappear {
            viewModel.flushConfirmedProgressImmediately()
            viewModel.saveCurrentCommentDraftLocally()
            comicLoader.cancelAll()
        }
        .sheet(isPresented: $showTOCSheet) {
            ReaderTOCDrawerSheet(viewModel: viewModel)
                .environment(\.colorScheme, readerColorScheme)
                .preferredColorScheme(readerColorScheme)
        }
        .sheet(isPresented: $showTypographySheet) {
            ReaderTypographyControlsSheet(viewModel: viewModel)
                .presentationDetents(readerModalDetents)
                .presentationDragIndicator(.visible)
                .environment(\.colorScheme, readerColorScheme)
                .preferredColorScheme(readerColorScheme)
        }
        .sheet(isPresented: $showNotesDrawer, onDismiss: {
            guard let pending = pendingEditNote else { return }
            pendingEditNote = nil
            guard viewModel.activeHighlightDraft == nil,
                  let current = viewModel.highlights.first(where: {
                      $0.id == pending.id && $0.bookID == pending.bookID && $0.accountID == pending.accountID
                  }) else { return }
            viewModel.beginEditingExistingHighlight(current)
        }) {
            ReaderHighlightsDrawerSheet(viewModel: viewModel) { note in
                pendingEditNote = note
                showNotesDrawer = false
            }
            .environment(\.colorScheme, readerColorScheme)
            .preferredColorScheme(readerColorScheme)
        }
        .sheet(isPresented: $showSessionEntitlementSheet) {
            ReaderEntitlementSessionInspectorSheet(viewModel: viewModel)
                .environment(\.colorScheme, readerColorScheme)
                .preferredColorScheme(readerColorScheme)
        }
        .sheet(item: $viewModel.activeFootnote) { footnote in
            ReaderFootnoteDetailSheet(
                footnote: footnote,
                onFollowLink: { viewModel.followFootnoteCrossLink(footnote) },
                onClose: { viewModel.activeFootnote = nil }
            )
            .presentationDetents(readerModalDetents)
            .presentationDragIndicator(.visible)
            .environment(\.colorScheme, readerColorScheme)
            .preferredColorScheme(readerColorScheme)
        }
        .sheet(item: $viewModel.activeHighlightDraft) { initialDraft in
            ReaderHighlightEditorSheet(viewModel: viewModel, initialDraft: initialDraft)
                .presentationDetents(readerModalDetents)
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled(true)
                .environment(\.colorScheme, readerColorScheme)
                .preferredColorScheme(readerColorScheme)
        }
        .sheet(
            item: Binding(
                get: { viewModel.blockedGateModalIndex.map(ReaderGateItem.init(id:)) },
                set: { viewModel.blockedGateModalIndex = $0?.id }
            )
        ) { gate in
            ReaderEntitlementGateModal(
                viewModel: viewModel,
                lockedIndex: gate.id
            )
            .presentationDetents(readerModalDetents)
            .environment(\.colorScheme, readerColorScheme)
            .preferredColorScheme(readerColorScheme)
        }
    }

    // MARK: - Top & Bottom Waka Reader Chrome Bars (#181818 Dark + Teal Accents)
    private struct ReaderGateItem: Identifiable { let id: Int }

    private var readerColorScheme: ColorScheme {
        switch book.format {
        case .pdf, .comic:
            return .dark
        case .epub, .audiobook:
            return viewModel.preferences.theme == .nightDark ? .dark : .light
        }
    }

    private var isDarkChrome: Bool { readerColorScheme == .dark }

    private var chromeSurface: Color {
        isDarkChrome ? Color(hex: "#181818") : activeCanvasBackground
    }

    private var chromeElevated: Color {
        isDarkChrome ? WakaTheme.playerElevated : activeCanvasForeground.opacity(0.08)
    }

    private var chromeBorder: Color {
        isDarkChrome ? WakaTheme.playerBorder : activeCanvasForeground.opacity(0.14)
    }

    private var chromeHairlineHeight: CGFloat {
        isDarkChrome ? 1 : 0.5
    }

    private var chromePrimaryForeground: Color {
        isDarkChrome ? Color.white : activeCanvasForeground
    }

    private var chromeSecondaryForeground: Color {
        isDarkChrome ? Color(hex: "#B8B8B8") : activeCanvasForeground.opacity(0.68)
    }

    private var chromeMutedForeground: Color {
        isDarkChrome ? Color(hex: "#666666") : activeCanvasForeground.opacity(0.38)
    }

    private var chromeDisabledForeground: Color {
        isDarkChrome ? Color.gray : activeCanvasForeground.opacity(0.35)
    }

    private var chromeAccentForeground: Color {
        isDarkChrome ? WakaTheme.tealBright : WakaTheme.teal
    }

    private var chromeWarningForeground: Color {
        isDarkChrome ? WakaTheme.vipGold : Color(hex: "#B45309")
    }

    private var readerModalDetents: Set<PresentationDetent> {
        horizontalSizeClass == .regular ? [.large] : [.medium, .large]
    }

    private static func containsTibetanScript(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x0F00...0x0FFF).contains($0.value) }
    }

    private var compactEpub: Bool { book.format == .epub && horizontalSizeClass != .regular }


    private var readerIconSide: CGFloat { book.format == .epub && !compactEpub ? 44 : 34 }

    private var topReaderChromeBar: some View {
        Group {
            if book.format == .epub {
                ViewThatFits(in: .horizontal) {
                    topChromeSingleRow
                    topChromeReflowedStack
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    topChromeSingleRow
                    topChromeTwoRowCompact
                    topChromeReflowedStack
                }
            }
        }
        .frame(maxWidth: book.format == .epub ? 960 : .infinity)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background {
            chromeSurface
                .ignoresSafeArea(edges: [.top, .horizontal])
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(chromeBorder)
                .frame(height: chromeHairlineHeight)
        }
    }

    private var topChromeSingleRow: some View {
        HStack(spacing: compactEpub ? 6 : 10) {
            topChromeCloseButton(fixedHorizontal: true)
            topChromeCoverBadge
            topChromeTitleBlock(lineLimit: 1, minTitleWidth: 120, idealTitleWidth: 160)
                .layoutPriority(1)
            Spacer(minLength: 4)
            topChromeEntitlementButton(fixedHorizontal: true)
            topChromeTrailingButtons
        }
    }

    private var topChromeTwoRowCompact: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                topChromeCloseButton(fixedHorizontal: true)
                topChromeCoverBadge
                topChromeTitleBlock(lineLimit: 2, minTitleWidth: 120, idealTitleWidth: 150)
                    .layoutPriority(1)
            }
            HStack(spacing: 6) {
                topChromeEntitlementButton(fixedHorizontal: true)
                Spacer(minLength: 6)
                topChromeTrailingButtons
            }
        }
    }

    private var topChromeReflowedStack: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                topChromeCloseButton(fixedHorizontal: false)
                Spacer(minLength: 4)
                if book.format == .epub {
                    topChromeEntitlementButton(fixedHorizontal: true)
                }
                topChromeTrailingButtons
            }
            HStack(spacing: 8) {
                topChromeCoverBadge
                topChromeTitleBlock(lineLimit: 2)
            }
            if book.format != .epub {
                topChromeEntitlementButton(fixedHorizontal: false)
            }
        }
    }

    private func topChromeCloseButton(fixedHorizontal: Bool) -> some View {
        Button {
            viewModel.flushConfirmedProgressImmediately()
            viewModel.saveCurrentCommentDraftLocally()
            dismiss()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                if book.format != .epub {
                    Text("Đóng")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle(chromePrimaryForeground)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(chromeElevated, in: Capsule())
        }
        .fixedSize(horizontal: fixedHorizontal, vertical: false)
        .accessibilityLabel("Đóng trình đọc và lưu vị trí")
    }

    @ViewBuilder
    private var topChromeCoverBadge: some View {
        if book.format != .epub {
            ReaderMiniCoverBadge(spec: book.cover, size: CGSize(width: 28, height: 38))
                .accessibilityHidden(true)
        }
    }

    private func topChromeTitleBlock(
        lineLimit: Int,
        minTitleWidth: CGFloat? = nil,
        idealTitleWidth: CGFloat? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(book.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(chromePrimaryForeground)
                .lineLimit(lineLimit)
                .fixedSize(horizontal: false, vertical: true)
                .frame(
                    minWidth: minTitleWidth,
                    idealWidth: idealTitleWidth,
                    maxWidth: .infinity,
                    alignment: .leading
                )

            if book.format != .epub {
                topChromeStatusSubtitle
            }
        }
    }

    private var topChromeStatusDot: some View {
        Circle()
            .fill(viewModel.isConfirmedSaved ? chromeAccentForeground : chromeWarningForeground)
            .frame(width: 6, height: 6)
    }

    private var topChromeStatusSubtitle: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                topChromeStatusDot
                Text(viewModel.isConfirmedSaved ? "Đã lưu xác nhận" : "Đang lưu vị trí...")
                    .font(.caption2)
                    .foregroundStyle(chromeSecondaryForeground)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text("•")
                    .font(.caption2)
                    .foregroundStyle(chromeMutedForeground)
                    .lineLimit(1)
                    .fixedSize()
                Text(book.format.shortLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(chromeAccentForeground)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    topChromeStatusDot
                    Text(viewModel.isConfirmedSaved ? "Đã lưu xác nhận" : "Đang lưu vị trí...")
                        .font(.caption2)
                        .foregroundStyle(chromeSecondaryForeground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Text(book.format.shortLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(chromeAccentForeground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func topChromeEntitlementButton(fixedHorizontal: Bool) -> some View {
        Button {
            showSessionEntitlementSheet = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: viewModel.entitlement.decision == .fullAccess ? "checkmark.shield.fill" : "lock.shield.fill")
                    .font(.caption)
                if book.format != .epub {
                    Text(viewModel.accountProfile.roleState.displayTitle)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .foregroundStyle(viewModel.entitlement.decision == .fullAccess ? chromeAccentForeground : chromeWarningForeground)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(chromeElevated, in: Capsule())
            .overlay(
                Capsule().stroke(chromeBorder, lineWidth: isDarkChrome ? 1 : 0.75)
            )
        }
        .fixedSize(horizontal: fixedHorizontal, vertical: false)
        .accessibilityLabel("Quyền đọc hiện tại: \(viewModel.accountProfile.roleState.displayTitle). Chạm để đổi trạng thái hoặc tài khoản thử.")
    }

    @ViewBuilder
    private var topChromeTrailingButtons: some View {
        Button {
            showTOCSheet = true
        } label: {
            Image(systemName: "list.bullet.indent")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(chromePrimaryForeground)
                .frame(width: readerIconSide, height: readerIconSide)
                .background(chromeElevated, in: Circle())
        }
        .accessibilityLabel("Mục lục nhiều cấp")

        Button {
            showNotesDrawer = true
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "highlighter")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(chromePrimaryForeground)
                    .frame(width: readerIconSide, height: readerIconSide)
                    .background(chromeElevated, in: Circle())

                if !viewModel.highlights.isEmpty {
                    Text("\(viewModel.highlights.count)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(isDarkChrome ? Color.black : Color.white)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(chromeAccentForeground, in: Capsule())
                        .offset(x: 4, y: -4)
                }
            }
        }
        .accessibilityIdentifier("reader.notesDrawer")
        .accessibilityLabel("Danh sách đánh dấu và ghi chú, hiện có \(viewModel.highlights.count) mục")

        if book.format == .epub || book.format == .audiobook {
            Button {
                showTypographySheet = true
            } label: {
                Text("Aa")
                    .font(.system(size: 14, weight: .bold, design: .serif))
                    .foregroundStyle(chromeAccentForeground)
                    .lineLimit(1)
                    .frame(width: readerIconSide, height: readerIconSide)
                    .background(chromeElevated, in: Circle())
            }
            .accessibilityLabel("Bảng chỉnh cỡ chữ, phông chữ và màu nền")
        }
    }

    @ViewBuilder
    private var bottomReaderChromeBar: some View {
        VStack(spacing: 8) {
            switch book.format {
            case .epub, .audiobook:
                epubBottomControls
            case .pdf:
                pdfBottomControls
            case .comic:
                comicBottomControls
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            chromeSurface
                .ignoresSafeArea(edges: [.bottom, .horizontal])
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(chromeBorder)
                .frame(height: chromeHairlineHeight)
        }
    }

    private var epubBottomControls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(viewModel.currentChapter?.title ?? "Chương \(viewModel.currentChapterIndex + 1)")
                    .accessibilityIdentifier("reader.chapterPosition")
                    .accessibilityValue(Text(viewModel.paragraphProgressLabel))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(chromePrimaryForeground)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if !compactEpub && !viewModel.paragraphProgressLabel.isEmpty {
                    Text(viewModel.paragraphProgressLabel)
                        .font(.caption2)
                        .foregroundStyle(chromeAccentForeground)
                        .lineLimit(1)
                }
            }

            ViewThatFits(in: .horizontal) {
                if !compactEpub {
                    epubSingleRowControls(compact: false)
                }
                epubSingleRowControls(compact: true)
                epubStackedControls
            }
        }
        .frame(maxWidth: 880)
    }

    private func epubSingleRowControls(compact: Bool) -> some View {
        HStack(spacing: 0) {
            epubPrevChapterButton(compact: compact)
            Spacer(minLength: compact ? 4 : 16)
            HStack(spacing: compact ? 6 : 12) {
                epubBoundaryButton(
                    title: "Đầu chương",
                    accessibilityTitle: "Chuyển về đầu chương hiện tại",
                    isStart: true,
                    compact: compact
                )
                epubBoundaryButton(
                    title: "Cuối chương",
                    accessibilityTitle: "Chuyển tới cuối chương hiện tại",
                    isStart: false,
                    compact: compact
                )
            }
            Spacer(minLength: compact ? 4 : 16)
            epubNextChapterButton(compact: compact)
        }
    }

    private var epubStackedControls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                epubBoundaryButton(
                    title: "Đầu chương",
                    accessibilityTitle: "Chuyển về đầu chương hiện tại",
                    isStart: true,
                    compact: true,
                    expand: true
                )
                epubBoundaryButton(
                    title: "Cuối chương",
                    accessibilityTitle: "Chuyển tới cuối chương hiện tại",
                    isStart: false,
                    compact: true,
                    expand: true
                )
            }
            HStack(spacing: 6) {
                epubPrevChapterButton(compact: true, expand: true)
                epubNextChapterButton(compact: true, expand: true)
            }
        }
    }

    private func epubPrevChapterButton(compact: Bool, expand: Bool = false) -> some View {
        Button {
            let prev = viewModel.currentChapterIndex - 1
            if prev >= 0 {
                viewModel.openUnitIfEntitled(prev, paragraphIndex: 0)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "backward.end.fill")
                if !compact {
                    Text("Chương trước")
                        .lineLimit(1)
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(minWidth: 44, maxWidth: expand ? CGFloat.infinity : nil, minHeight: 44)
            .background(chromeElevated, in: Capsule())
            .contentShape(Rectangle())
        }
        .disabled(viewModel.currentChapterIndex <= 0)
        .foregroundStyle(viewModel.currentChapterIndex <= 0 ? chromeDisabledForeground : chromePrimaryForeground)
        .accessibilityLabel("Chương trước")
    }

    private func epubBoundaryButton(
        title: LocalizedStringKey,
        accessibilityTitle: LocalizedStringKey,
        isStart: Bool,
        compact: Bool,
        expand: Bool = false
    ) -> some View {
        Button {
            viewModel.jumpToChapterBoundary(isStart: isStart)
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(chromePrimaryForeground)
                .lineLimit(1)
                .minimumScaleFactor(expand ? 0.75 : 1.0)
                .padding(.horizontal, compact ? 8 : 10)
                .padding(.vertical, 7)
                .frame(minWidth: 44, maxWidth: expand ? CGFloat.infinity : nil, minHeight: 44)
                .background(chromeElevated, in: Capsule())
                .contentShape(Rectangle())
        }
        .accessibilityLabel(accessibilityTitle)
    }

    private func epubNextChapterButton(compact: Bool, expand: Bool = false) -> some View {
        Button {
            let next = viewModel.currentChapterIndex + 1
            if next < viewModel.chapters.count {
                viewModel.openUnitIfEntitled(next, paragraphIndex: 0)
            }
        } label: {
            HStack(spacing: 4) {
                if !compact {
                    Text("Chương sau")
                        .lineLimit(1)
                }
                if !viewModel.entitlement.canOpenUnit(viewModel.currentChapterIndex + 1)
                    && viewModel.currentChapterIndex + 1 < viewModel.chapters.count {
                    Image(systemName: "lock.fill")
                } else {
                    Image(systemName: "forward.end.fill")
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, compact ? 10 : 11)
            .padding(.vertical, 7)
            .frame(minWidth: 44, maxWidth: expand ? CGFloat.infinity : nil, minHeight: 44)
            .background(
                viewModel.currentChapterIndex + 1 < viewModel.chapters.count
                    ? WakaTheme.teal
                    : chromeElevated,
                in: Capsule()
            )
            .contentShape(Rectangle())
        }
        .disabled(viewModel.currentChapterIndex + 1 >= viewModel.chapters.count)
        .foregroundStyle(viewModel.currentChapterIndex + 1 >= viewModel.chapters.count ? chromeDisabledForeground : Color.white)
        .accessibilityLabel("Chương tiếp theo")
    }

    private var pdfBottomControls: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Trang \(viewModel.pdfPageIndex + 1)/\(viewModel.pdfPages.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)

                if let pageItem = viewModel.pdfPages[safe: viewModel.pdfPageIndex] {
                    HStack(spacing: 5) {
                        if pageItem.isScannedImage {
                            pdfTraitBadge("Trang quét", color: WakaTheme.vipGold)
                        }
                        if pageItem.isLandscape {
                            pdfTraitBadge("Trang ngang", color: WakaTheme.tealBright)
                        }
                        let rot = viewModel.currentPDFPageRotations[viewModel.pdfPageIndex] ?? 0
                        if rot != 0 {
                            pdfTraitBadge("Xoay \(rot)°", color: WakaTheme.indigo)
                        }
                    }
                }

                Spacer()

                Text("Bố cục PDF cố định • Zoom \(Int((viewModel.pdfZoomScale * 100).rounded()))%")
                    .font(.caption2)
                    .foregroundStyle(Color(hex: "#BDBDBD"))
            }

            HStack(spacing: 8) {
                Button {
                    if viewModel.pdfPageIndex > 0 {
                        viewModel.openUnitIfEntitled(viewModel.pdfPageIndex - 1)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(WakaTheme.playerElevated, in: Circle())
                }
                .disabled(viewModel.pdfPageIndex <= 0)
                .accessibilityLabel("Trang PDF trước")

                Button {
                    viewModel.adjustPDFZoom(by: -0.25)
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(WakaTheme.playerElevated, in: Capsule())
                }
                .accessibilityLabel("Thu nhỏ trang PDF")

                Button {
                    viewModel.adjustPDFZoom(by: 0, resetToFit: true)
                } label: {
                    Text("Vừa khung")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WakaTheme.tealBright)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(WakaTheme.playerElevated, in: Capsule())
                }
                .accessibilityLabel("Đặt lại thu phóng vừa khung màn hình")

                Button {
                    viewModel.adjustPDFZoom(by: 0.4)
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(WakaTheme.playerElevated, in: Capsule())
                }
                .accessibilityLabel("Phóng to trang PDF")

                Button {
                    viewModel.rotateCurrentPDFPage(clockwise: true)
                } label: {
                    Label("Xoay 90°", systemImage: "rotate.right.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(WakaTheme.playerElevated, in: Capsule())
                }
                .accessibilityLabel("Xoay trang PDF hiện tại thêm 90 độ")

                Spacer(minLength: 2)

                Button {
                    if viewModel.pdfPageIndex + 1 < viewModel.pdfPages.count {
                        viewModel.openUnitIfEntitled(viewModel.pdfPageIndex + 1)
                    }
                } label: {
                    HStack(spacing: 3) {
                        if !viewModel.entitlement.canOpenUnit(viewModel.pdfPageIndex + 1)
                            && viewModel.pdfPageIndex + 1 < viewModel.pdfPages.count {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .frame(height: 32)
                    .background(WakaTheme.teal, in: Capsule())
                }
                .disabled(viewModel.pdfPageIndex + 1 >= viewModel.pdfPages.count)
                .accessibilityLabel("Trang PDF tiếp theo")
            }
        }
    }

    private func pdfTraitBadge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.black)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color, in: Capsule())
    }

    private var comicBottomControls: some View {
        let hasFailures = comicLoader.phaseByPanelID.values.contains {
            if case .failed = $0 { return true }
            return false
        }

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Chap \(viewModel.comicChapterIndex + 1)/\(viewModel.comicChapters.count) • Khung #\(viewModel.comicPanelIndex + 1)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                if !comicLoader.arrivalOrderLog.isEmpty {
                    Text("Thứ tự tải xong: \(comicLoader.arrivalOrderLog.suffix(2).joined(separator: " → "))")
                        .font(.caption2)
                        .foregroundStyle(Color(hex: "#B0B0B0"))
                        .lineLimit(1)
                }
            }

            Spacer()

            if hasFailures {
                Button {
                    comicLoader.retryAllFailed(
                        in: viewModel.comicChapters,
                        unlockedIndices: viewModel.entitlement.unlockedUnitIndices
                    )
                } label: {
                    Label("Tải lại ảnh lỗi", systemImage: "arrow.clockwise.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(WakaTheme.vipGold, in: Capsule())
                }
                .accessibilityLabel("Thử tải lại tất cả khung truyện tranh bị lỗi")
            }

            Button {
                let nextCh = viewModel.comicChapterIndex + 1
                if nextCh < viewModel.comicChapters.count {
                    viewModel.openUnitIfEntitled(nextCh, paragraphIndex: 0)
                }
            } label: {
                Text("Sang Chap tiếp")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(WakaTheme.teal, in: Capsule())
            }
            .disabled(viewModel.comicChapterIndex + 1 >= viewModel.comicChapters.count)
        }
    }

    // MARK: - Banners & Overlays (F05, F07, F08, F17)

    private func entitlementLockedBanner(lockedIndex: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.lock.fill")
                .foregroundStyle(WakaTheme.vipGold)

            VStack(alignment: .leading, spacing: 2) {
                Text("Đã chặn mở mục #\(lockedIndex + 1) nằm ngoài quyền (\(viewModel.entitlement.statusBadgeText))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                Text(viewModel.entitlement.simulationNotice)
                    .font(.caption2)
                    .foregroundStyle(Color(hex: "#CCCCCC"))
            }

            Spacer()

            Button {
                viewModel.blockedGateModalIndex = lockedIndex
            } label: {
                Text("Mở quyền")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(WakaTheme.tealBright, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color(hex: "#261F10"))
    }

    private func conflictPolicyBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.triangle.merge")
                .foregroundStyle(WakaTheme.tealBright)
            Text(message)
                .font(.caption2)
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer()
            Button {
                viewModel.conflictBannerMessage = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(Color.gray)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color(hex: "#122B27"))
    }

    private func focusReadingRulerOverlay(viewportHeight: CGFloat) -> some View {
        let clampedY = max(90, min(viewModel.readingRulerY, viewportHeight - 100))
        return ZStack(alignment: .trailing) {
            Rectangle()
                .fill(WakaTheme.teal.opacity(0.14))
                .frame(height: 44)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(WakaTheme.tealBright)
                        .frame(height: 2)
                }

            Image(systemName: "line.3.horizontal")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(7)
                .background(WakaTheme.tealDeep, in: Circle())
                .padding(.trailing, 12)
        }
        .position(x: UIScreen.main.bounds.width / 2, y: clampedY)
        .gesture(
            DragGesture()
                .onChanged { value in
                    viewModel.readingRulerY = value.location.y
                }
        )
        .accessibilityLabel("Thước đọc tập trung, kéo lên xuống để di chuyển")
    }

    private var floatingReturnJumpPill: some View {
        VStack {
            Spacer()
            if let last = viewModel.jumpHistoryStack.last {
                Button {
                    viewModel.popReturnJumpLocation()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.body.weight(.bold))
                        Text("Quay về vị trí trước (\(last.label))")
                            .font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(WakaTheme.tealDeep, in: Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                }
                .padding(.bottom, viewModel.showToolbars ? 86 : 24)
                .accessibilityLabel("Quay về vị trí đọc trước khi theo liên kết: \(last.label)")
            }
        }
    }

    // MARK: - Format Dispatch Canvas

    @ViewBuilder
    private func mainFormatCanvas(viewportSize: CGSize) -> some View {
        switch book.format {
        case .epub, .audiobook:
            if book.format == .epub, viewModel.preferences.horizontalPaging == true,
               let chapter = viewModel.currentChapter, !chapter.paragraphs.isEmpty {
                let requestedMargin = CGFloat(viewModel.preferences.horizontalMargin)
                let effectiveMargin = viewportSize.width < 360
                    ? min(requestedMargin, max(12, (viewportSize.width - 240) / 2))
                    : requestedMargin
                EPUBPageCanvas(
                    count: chapter.paragraphs.count,
                    width: viewportSize.width > viewportSize.height ? 800 : 740,
                    margin: effectiveMargin,
                    anchor: viewModel.currentParagraphIndex,
                    onSelect: { index in
                        guard chapter.id == viewModel.currentChapter?.id else { return }
                        viewModel.currentParagraphIndex = index
                        viewModel.scheduleDebouncedProgressSave()
                    },
                    toggle: { viewModel.showToolbars.toggle() },
                    block: { index in
                        VStack(alignment: .leading, spacing: 18) {
                            if index == 0 { epubChapterHeader(chapter: chapter) }
                            epubParagraphBlock(paragraph: chapter.paragraphs[index])
                        }
                    },
                    footer: { epubChapterFooterSection(chapter: chapter) }
                )
                .id(chapter.id)
                .foregroundStyle(activeCanvasForeground)
            } else {
                epubReflowCanvas(viewportSize: viewportSize)
            }
        case .pdf:
            pdfFixedLayoutCanvas
        case .comic:
            comicWebtoonCanvas(viewportSize: viewportSize)
        }
    }

    // MARK: - F07, F08, F09, F10 EPUB Reflow Reader Canvas

    private func epubReflowCanvas(viewportSize: CGSize) -> some View {
        let requestedMargin = CGFloat(viewModel.preferences.horizontalMargin)
        let horizontalMargin = viewportSize.width < 360
            ? min(requestedMargin, max(12, (viewportSize.width - 240) / 2))
            : requestedMargin
        let tablet = horizontalSizeClass == .regular && viewportSize.width >= 640
        let landscape = viewportSize.width > viewportSize.height
        let maxReadableWidth: CGFloat = tablet ? (landscape ? 800 : 740) : .infinity

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    if let chapter = viewModel.currentChapter {
                        epubChapterHeader(chapter: chapter)

                        ForEach(chapter.paragraphs) { paragraph in
                            epubParagraphBlock(paragraph: paragraph)
                                .id(paragraph.id)
                                .background(
                                    GeometryReader { paraGeo in
                                        Color.clear.preference(
                                            key: ParagraphFramePreferenceKey.self,
                                            value: [
                                                ParagraphFrameRecord(
                                                    paragraphIndex: paragraph.index,
                                                    paragraphID: paragraph.id,
                                                    minY: paraGeo.frame(in: .named("EPUBScrollSpace")).minY,
                                                    height: paraGeo.size.height
                                                )
                                            ]
                                        )
                                    }
                                )
                        }

                        epubChapterFooterSection(chapter: chapter)
                    }
                }
                .padding(.horizontal, horizontalMargin)
                .padding(.vertical, tablet ? (landscape ? 32 : 44) : 24)
                .frame(maxWidth: maxReadableWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.showToolbars.toggle()
                    }
                }
            }
            .clipped()
            .coordinateSpace(name: "EPUBScrollSpace")
            .onPreferenceChange(ParagraphFramePreferenceKey.self) { records in
                viewModel.handleParagraphFramesMeasured(records, viewportHeight: viewportSize.height)
            }
            .task(id: viewModel.scrollCommandNonce) { @MainActor in
                let nonce = viewModel.scrollCommandNonce
                guard let target = viewModel.scrollCommandTargetID else { return }
                do { try await Task.sleep(nanoseconds: 60_000_000) } catch { return }
                guard !Task.isCancelled, viewModel.scrollCommandNonce == nonce,
                      viewModel.scrollCommandTargetID == target,
                      viewModel.currentChapter?.paragraphs.contains(where: { $0.id == target }) == true else { return }
                proxy.scrollTo(target, anchor: .top)
                viewModel.didRestoreParagraph(nonce: nonce, target: target)
            }
        }
    }

    private func epubChapterHeader(chapter: BookChapter) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(chapter.isSampleFree ? "CHƯƠNG ĐỌC THỬ" : "CHƯƠNG BẢN QUYỀN")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WakaTheme.teal)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(WakaTheme.teal.opacity(0.14), in: Capsule())

                Text("~\(chapter.estimatedMinutes) phút đọc")
                    .font(.caption)
                    .foregroundStyle(activeCanvasForeground.opacity(0.65))

            }

            Text(chapter.title)
                .font(.system(
                    size: viewModel.preferences.fontSize + 6,
                    weight: .bold,
                    design: viewModel.preferences.fontFamily.fontDesign
                ))
                .foregroundStyle(activeCanvasForeground)
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let subtitle = chapter.subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(
                        size: max(14, viewModel.preferences.fontSize - 2),
                        weight: .medium,
                        design: viewModel.preferences.fontFamily.fontDesign
                    ))
                    .foregroundStyle(activeCanvasForeground.opacity(0.72))
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
                .overlay(activeCanvasForeground.opacity(0.16))
                .padding(.top, 4)
        }
    }

    private func epubParagraphBlock(paragraph: BookParagraph) -> some View {
        let matchingHighlights = viewModel.highlights.filter {
            $0.chapterIndex == viewModel.currentChapterIndex
                && $0.paragraphIndex <= paragraph.index
                && paragraph.index <= $0.endParagraphIndex
        }
        let isPulsed = viewModel.pulsedParagraphIndex == paragraph.index

        return VStack(alignment: .leading, spacing: 10) {
            if paragraph.text.isEmpty && paragraph.illustrationURL != nil {
                EmptyView()
            } else if let headingLevel = paragraph.headingLevel {
                let addSize: Double = headingLevel == 1 ? 4.0 : (headingLevel == 2 ? 2.0 : 0.5)
                Text(attributedParagraphText(paragraph: paragraph, matchingHighlights: matchingHighlights))
                    .font(.system(
                        size: viewModel.preferences.fontSize + addSize,
                        weight: .bold,
                        design: viewModel.preferences.fontFamily.fontDesign
                    ))
                    .foregroundStyle(activeCanvasForeground)
                    .lineSpacing(CGFloat(viewModel.preferences.lineSpacing * 0.7))
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            } else {
                let hasTibetan = Self.containsTibetanScript(paragraph.text)
                let baseSpacing = CGFloat(viewModel.preferences.lineSpacing) * (horizontalSizeClass == .regular ? 1.12 : 1)
                let effectiveSpacing = hasTibetan ? max(baseSpacing, ceil(viewModel.preferences.fontSize * 0.52)) : baseSpacing
                Text(attributedParagraphText(paragraph: paragraph, matchingHighlights: matchingHighlights))
                    .font(.system(
                        size: viewModel.preferences.fontSize,
                        weight: .regular,
                        design: hasTibetan ? .default : viewModel.preferences.fontFamily.fontDesign
                    ))
                    .foregroundStyle(activeCanvasForeground)
                    .lineSpacing(effectiveSpacing)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if paragraph.illustrationURL != nil {
                LocalEPUBImageView(paragraph: paragraph)
                    .frame(maxWidth: .infinity)
            } else if let illTitle = paragraph.illustrationTitle {
                epubInlineIllustrationCard(
                    title: illTitle,
                    symbol: paragraph.illustrationSymbol ?? "photo.artframe",
                    paletteHex: paragraph.illustrationPaletteHex
                )
            }

            if !paragraph.footnotes.isEmpty {
                ReaderWrappingRowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(paragraph.footnotes) { footnote in
                        Button {
                            viewModel.activeFootnote = footnote
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "text.bubble.fill")
                                    .font(.caption2)
                                Text("Chú thích \(footnote.marker)")
                                    .font(.caption.weight(.semibold))
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(WakaTheme.teal)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(
                                WakaTheme.teal.opacity(0.13),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                        }
                        .accessibilityLabel("Mở chú thích \(footnote.marker)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }


            if viewModel.showToolbars {

            ForEach(matchingHighlights.filter { $0.paragraphIndex == paragraph.index }) { note in
                inlineSavedNoteCard(note: note)
            }
            }
        }
        .padding(isPulsed ? 10 : 2)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isPulsed ? WakaTheme.teal.opacity(0.16) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isPulsed ? WakaTheme.tealBright : Color.clear, lineWidth: isPulsed ? 1.5 : 0)
        )
        .contextMenu {
            Button {
                viewModel.beginNewHighlight(for: paragraph, spanTwoParagraphs: false)
            } label: {
                Label("Tô sáng qua 2 dòng & Ghi chú", systemImage: "highlighter")
            }
            Button {
                viewModel.beginNewHighlight(for: paragraph, spanTwoParagraphs: true)
            } label: {
                Label("Tô sáng nối 2 đoạn liên tiếp", systemImage: "text.append")
            }
        }
    }

    private func attributedParagraphText(paragraph: BookParagraph, matchingHighlights: [HighlightNote]) -> AttributedString {
        var attributed = AttributedString(paragraph.text)
        let total = paragraph.text.count
        guard total > 0, !matchingHighlights.isEmpty else { return attributed }

        for note in matchingHighlights {
            let startOffset: Int
            let endOffset: Int

            if note.paragraphIndex == note.endParagraphIndex {
                startOffset = max(0, min(note.startCharOffset, total))
                endOffset = max(startOffset, min(note.endCharOffset, total))
            } else if paragraph.index == note.paragraphIndex {
                startOffset = max(0, min(note.startCharOffset, total))
                endOffset = total
            } else if paragraph.index == note.endParagraphIndex {
                startOffset = 0
                endOffset = max(0, min(note.endCharOffset, total))
            } else {
                startOffset = 0
                endOffset = total
            }

            guard startOffset < endOffset else { continue }
            let strStart = paragraph.text.index(paragraph.text.startIndex, offsetBy: startOffset)
            let strEnd = paragraph.text.index(paragraph.text.startIndex, offsetBy: endOffset)
            if let attrStart = AttributedString.Index(strStart, within: attributed),
               let attrEnd = AttributedString.Index(strEnd, within: attributed),
               attrStart < attrEnd {
                attributed[attrStart..<attrEnd].backgroundColor = Color(hex: note.color.hex).opacity(0.32)
                attributed[attrStart..<attrEnd].underlineStyle = .single
            }
        }
        return attributed
    }

    private func epubInlineIllustrationCard(title: String, symbol: String, paletteHex: [String]) -> some View {
        let c1 = Color(hex: paletteHex[safe: 0] ?? "#0A7B6A")
        let c2 = Color(hex: paletteHex[safe: 1] ?? "#181818")
        let c3 = Color(hex: paletteHex[safe: 2] ?? "#F59E0B")

        return VStack(alignment: .leading, spacing: 0) {
            ZStack {
                LinearGradient(colors: [c1, c2], startPoint: .topLeading, endPoint: .bottomTrailing)

                Circle()
                    .fill(c3.opacity(0.22))
                    .frame(width: 140, height: 140)
                    .offset(x: 70, y: -30)

                VStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.hierarchical)

                    Text("TRANH MINH HỌA TRONG SÁCH EPUB")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 26)
            }
            .frame(maxWidth: .infinity, minHeight: 168)
            .clipped()

            EPUBInlineIllustrationCaptionLayout {
                Image(systemName: "photo.fill")
                    .font(.caption)
                    .foregroundStyle(WakaTheme.teal)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(activeCanvasForeground.opacity(0.85))
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(activeCanvasForeground.opacity(0.06))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(activeCanvasForeground.opacity(0.14), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Ảnh minh họa EPUB: \(title)")
    }

    private struct EPUBInlineIllustrationCaptionLayout<Content: View>: View {
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        let content: Content
        init(@ViewBuilder content: () -> Content) { self.content = content() }

        var body: some View {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout { content }
        }
    }

    private struct ReaderWrappingRowLayout: Layout {
        var horizontalSpacing: CGFloat = 8
        var verticalSpacing: CGFloat = 8

        func sizeThatFits(
            proposal: ProposedViewSize,
            subviews: Subviews,
            cache: inout ()
        ) -> CGSize {
            let maxWidth = proposal.width ?? .infinity
            var currentX: CGFloat = 0
            var currentY: CGFloat = 0
            var rowHeight: CGFloat = 0
            var maxRowWidth: CGFloat = 0

            for subview in subviews {
                let itemProposal = ProposedViewSize(
                    width: maxWidth.isFinite ? maxWidth : nil,
                    height: nil
                )
                let size = subview.sizeThatFits(itemProposal)
                if currentX > 0 && currentX + horizontalSpacing + size.width > maxWidth {
                    maxRowWidth = max(maxRowWidth, currentX)
                    currentX = 0
                    currentY += rowHeight + verticalSpacing
                    rowHeight = 0
                }
                if currentX > 0 {
                    currentX += horizontalSpacing
                }
                currentX += size.width
                rowHeight = max(rowHeight, size.height)
            }
            maxRowWidth = max(maxRowWidth, currentX)
            let totalHeight = subviews.isEmpty ? 0 : currentY + rowHeight
            return CGSize(
                width: maxWidth.isFinite ? maxWidth : maxRowWidth,
                height: totalHeight
            )
        }

        func placeSubviews(
            in bounds: CGRect,
            proposal: ProposedViewSize,
            subviews: Subviews,
            cache: inout ()
        ) {
            let maxWidth = bounds.width
            var currentX = bounds.minX
            var currentY = bounds.minY
            var rowHeight: CGFloat = 0

            for subview in subviews {
                let itemProposal = ProposedViewSize(width: maxWidth, height: nil)
                let size = subview.sizeThatFits(itemProposal)
                if currentX > bounds.minX && (currentX - bounds.minX) + horizontalSpacing + size.width > maxWidth {
                    currentX = bounds.minX
                    currentY += rowHeight + verticalSpacing
                    rowHeight = 0
                }
                if currentX > bounds.minX {
                    currentX += horizontalSpacing
                }
                subview.place(
                    at: CGPoint(x: currentX, y: currentY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: min(size.width, maxWidth), height: size.height)
                )
                currentX += size.width
                rowHeight = max(rowHeight, size.height)
            }
        }
    }

    private func inlineSavedNoteCard(note: HighlightNote) -> some View {
        let accent = Color(hex: note.color.hex)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(note.noteText.isEmpty ? "Đánh dấu màu \(note.color.title)" : "Ghi chú")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                Button("Sửa") {
                    viewModel.beginEditingExistingHighlight(note)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(WakaTheme.teal)
                .lineLimit(1)

                HighlightDeleteConfirmationButton(note: note, onDelete: viewModel.deleteHighlight)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WakaTheme.coral)
                    .lineLimit(1)
            }

            if !note.noteText.isEmpty {
                Text(note.noteText)
                    .font(.caption)
                    .foregroundStyle(activeCanvasForeground.opacity(0.88))
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 14)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(accent)
                .frame(width: 4)
        }
        .padding(10)
        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private func epubChapterFooterSection(chapter: BookChapter) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider()
                .overlay(activeCanvasForeground.opacity(0.16))

            epubChapterNavigationStack { fixedHorizontal in
                if chapter.index > 0 {
                    Button {
                        viewModel.openUnitIfEntitled(chapter.index - 1, paragraphIndex: 0)
                    } label: {
                        Label("Chương trước", systemImage: "arrow.left")
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: fixedHorizontal, vertical: true)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(activeCanvasForeground.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .foregroundStyle(activeCanvasForeground)
                }

                if chapter.index + 1 < viewModel.chapters.count {
                    let nextUnlocked = viewModel.entitlement.canOpenUnit(chapter.index + 1)
                    Button {
                        viewModel.openUnitIfEntitled(chapter.index + 1, paragraphIndex: 0)
                    } label: {
                        HStack(spacing: 6) {
                            Text("Chương sau")
                            Image(systemName: nextUnlocked ? "arrow.right" : "lock.fill")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: fixedHorizontal, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(nextUnlocked ? WakaTheme.teal : WakaTheme.vipGold, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }

            if viewModel.showToolbars {
                // F22 Local Chapter Comment Draft (Back never posts externally)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Cảm nhận của bạn", systemImage: "square.and.pencil")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(activeCanvasForeground.opacity(0.8))
                        Spacer()
                        if viewModel.commentDraftSavedToast {
                            Text("Đã lưu")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WakaTheme.teal)
                        }
                    }

                    TextField("Viết về chương này…", text: $viewModel.chapterCommentDraft, axis: .vertical)
                        .accessibilityIdentifier("reader.chapterDraft")
                        .lineLimit(2...4)
                        .font(.footnote)
                        .padding(10)
                        .background(activeCanvasForeground.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(activeCanvasForeground)

                    HStack {
                        Text("Bản nháp chỉ lưu trên thiết bị này.")
                            .font(.caption2)
                            .foregroundStyle(activeCanvasForeground.opacity(0.55))
                        Spacer()
                        Button("Lưu nháp") {
                            viewModel.saveCommentDraftWithFeedback()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(WakaTheme.teal, in: Capsule())
                    }
                }
                .padding(12)
                .background(activeCanvasForeground.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.top, 12)
    }

    private func epubChapterNavigationStack<Content: View>(@ViewBuilder content: (Bool) -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { content(true) }
            VStack(spacing: 10) { content(false) }
        }
    }

    // MARK: - F11 Native PDFKit Fixed-Layout Reader Canvas

    private var pdfFixedLayoutCanvas: some View {
        VStack(spacing: 0) {
            WakaPDFKitContainerView(
                document: viewModel.pdfDocument,
                targetPageIndex: viewModel.pdfPageIndex,
                targetRelativeZoom: viewModel.pdfZoomScale,
                targetPanX: viewModel.pdfPanX,
                targetPanY: viewModel.pdfPanY,
                pageRotations: viewModel.currentPDFPageRotations,
                restoreToken: viewModel.pdfRestoreToken,
                unlockedPageIndices: viewModel.entitlement.unlockedUnitIndices,
                onViewportChanged: { pageIdx, zoom, panX, panY in
                    viewModel.handlePDFViewportUpdate(pageIndex: pageIdx, relativeZoom: zoom, panX: panX, panY: panY)
                },
                onBlockedPageAttempt: { lockedPage in
                    viewModel.blockedGateModalIndex = lockedPage
                    viewModel.lockedAttemptUnitIndex = lockedPage
                }
            )
            .accessibilityIdentifier("reader.pdf.canvas")
            .onTapGesture(count: 1) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.showToolbars.toggle()
                }
            }

            if viewModel.showToolbars {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(viewModel.pdfPages.enumerated()), id: \.element.id) { idx, page in
                            let isUnlocked = viewModel.entitlement.canOpenUnit(idx)
                            let isSelected = viewModel.pdfPageIndex == idx
                            Button {
                                viewModel.openUnitIfEntitled(idx)
                            } label: {
                                HStack(spacing: 6) {
                                    if !isUnlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                            .foregroundStyle(WakaTheme.vipGold)
                                    }
                                    Text("Tr.\(page.pageNumber)")
                                        .font(.caption.weight(.bold))
                                    if page.isScannedImage {
                                        Image(systemName: "scanner.fill")
                                            .font(.caption2)
                                    } else if page.isLandscape {
                                        Image(systemName: "rectangle.landscape.rotate")
                                            .font(.caption2)
                                    } else if page.intrinsicRotationDegrees != 0 {
                                        Image(systemName: "rotate.right")
                                            .font(.caption2)
                                    }
                                }
                                .foregroundStyle(isSelected ? .black : .white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(
                                    isSelected ? WakaTheme.tealBright : WakaTheme.playerElevated,
                                    in: Capsule()
                                )
                            }
                            .accessibilityLabel("Chuyển tới trang PDF \(page.pageNumber): \(page.title)")
                            .accessibilityIdentifier("reader.pdf.pageChip.\(page.pageNumber)")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .background(Color(hex: "#1E1E1E"))
            }
        }
    }

    // MARK: - F12 Comic / Webtoon Continuous Vertical Reader Canvas

    private func comicWebtoonCanvas(viewportSize: CGSize) -> some View {
        let stripWidth = min(max(viewportSize.width, 320), horizontalSizeClass == .regular ? 680 : viewportSize.width)

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.comicChapters) { chapter in
                        if viewModel.entitlement.canOpenUnit(chapter.index) {
                            comicChapterHeaderBanner(chapter: chapter)

                            ForEach(chapter.panels.sorted(by: { $0.panelIndex < $1.panelIndex })) { panel in
                                let anchorID = viewModel.comicPanelAnchorID(
                                    chapterIndex: chapter.index,
                                    panelIndex: panel.panelIndex
                                )
                                let exactHeight = max(220, stripWidth * CGFloat(max(0.9, panel.aspectRatioHeightOverWidth)))

                                comicPanelSlotView(
                                    chapter: chapter,
                                    panel: panel,
                                    width: stripWidth,
                                    height: exactHeight
                                )
                                .id(anchorID)
                                .background(
                                    GeometryReader { panelGeo in
                                        Color.clear.preference(
                                            key: ComicFramePreferenceKey.self,
                                            value: [
                                                ComicFrameRecord(
                                                    chapterIndex: chapter.index,
                                                    panelIndex: panel.panelIndex,
                                                    minY: panelGeo.frame(in: .named("ComicScrollSpace")).minY,
                                                    height: panelGeo.size.height
                                                )
                                            ]
                                        )
                                    }
                                )
                            }
                        } else {
                            comicLockedChapterInlineCard(chapter: chapter)
                                .padding(16)
                        }
                    }
                }
                .frame(maxWidth: stripWidth)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.showToolbars.toggle()
                    }
                }
            }
            .coordinateSpace(name: "ComicScrollSpace")
            .accessibilityIdentifier("reader.comic.scrollView")
            .onPreferenceChange(ComicFramePreferenceKey.self) { records in
                viewModel.handleComicFramesMeasured(records)
            }
            .onAppear {
                comicLoader.startLoadingChapters(
                    viewModel.comicChapters,
                    unlockedIndices: viewModel.entitlement.unlockedUnitIndices
                )
                if let targetID = viewModel.comicScrollTargetID {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        proxy.scrollTo(targetID, anchor: .top)
                    }
                }
            }
            .onChange(of: viewModel.entitlement.unlockedUnitIndices) { _, newUnlocked in
                comicLoader.startLoadingChapters(viewModel.comicChapters, unlockedIndices: newUnlocked)
            }
            .onChange(of: viewModel.comicScrollNonce) { _, _ in
                if let targetID = viewModel.comicScrollTargetID {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        proxy.scrollTo(targetID, anchor: .top)
                    }
                }
            }
        }
    }

    private func comicChapterHeaderBanner(chapter: ComicChapterItem) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("CHƯƠNG TRUYỆN TRANH #\(chapter.index + 1)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WakaTheme.tealBright)
                Text(chapter.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
            }
            Spacer()
            Text("\(chapter.panels.count) khung tranh")
                .font(.caption)
                .foregroundStyle(Color(hex: "#AAAAAA"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(WakaTheme.playerElevated)
    }

    private func comicPanelSlotView(
        chapter: ComicChapterItem,
        panel: ComicPanelItem,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let phase = comicLoader.phaseByPanelID[panel.id] ?? .loading(attempt: 1)

        return ZStack {
            switch phase {
            case let .loading(attempt):
                ZStack {
                    Color(hex: "#202020")
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(WakaTheme.tealBright)
                        Text("Đang tải Khung #\(panel.panelIndex + 1) (Lần \(attempt) • \(panel.simulatedLoadDelayMs)ms)")
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#B5B5B5"))
                        Text("Giữ nguyên vị trí khung #\(panel.panelIndex + 1) khi tải trái thứ tự")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: "#787878"))
                    }
                    .padding()
                }

            case let .failed(message):
                ZStack {
                    Color(hex: "#25191B")
                    VStack(spacing: 14) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(WakaTheme.coral)

                        Text("Khung tranh #\(panel.panelIndex + 1) tải lỗi")
                            .font(.headline)
                            .foregroundStyle(.white)

                        Text(message)
                            .font(.caption)
                            .foregroundStyle(Color(hex: "#D4D4D4"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)

                        Button {
                            comicLoader.retryPanel(panel)
                        } label: {
                            Label("Thử tải lại ảnh lỗi", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(WakaTheme.teal, in: Capsule())
                        }
                        .accessibilityLabel("Thử tải lại khung tranh số \(panel.panelIndex + 1)")
                        .accessibilityIdentifier("reader.comic.retry.\(panel.panelIndex + 1)")
                    }
                    .padding(20)
                }

            case let .loaded(arrivalRank, elapsedMs):
                let c1 = Color(hex: panel.paletteHex[safe: 0] ?? "#0F172A")
                let c2 = Color(hex: panel.paletteHex[safe: 1] ?? "#0A7B6A")
                let c3 = Color(hex: panel.paletteHex[safe: 2] ?? "#F59E0B")

                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [c1, c2, c1.opacity(0.95)], startPoint: .top, endPoint: .bottom)

                    // Dramatic comic atmosphere circles & diagonal beams
                    Circle()
                        .fill(c3.opacity(0.24))
                        .frame(width: width * 0.62, height: width * 0.62)
                        .offset(x: width * 0.34, y: height * 0.14)

                    VStack(spacing: 22) {
                        HStack {
                            Text("Khung #\(panel.panelIndex + 1) • Tải xong thứ #\(arrivalRank) (\(elapsedMs)ms)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.55), in: Capsule())

                            Spacer()

                            Menu {
                                Button("Mô phỏng lỗi ảnh khung này") {
                                    comicLoader.forceSimulateError(on: panel)
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(.white.opacity(0.75))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 14)

                        Spacer()

                        Image(systemName: panel.sceneSymbol)
                            .font(.system(size: 74, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: c3.opacity(0.5), radius: 18)

                        // Speech bubble
                        Text(panel.dialogue)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "#141414"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 14)
                            .background(.white, in: RoundedRectangle(cornerRadius: 20))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(Color.black, lineWidth: 2)
                            )
                            .padding(.horizontal, 24)

                        Spacer()

                        // Narration caption strip at bottom of panel
                        Text(panel.caption)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(Color.black.opacity(0.72))
                    }
                }
            }
        }
        .frame(width: width, height: height)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.black)
                .frame(height: 3)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Chap \(chapter.index + 1), khung tranh \(panel.panelIndex + 1). \(panel.caption)")
    }

    private func comicLockedChapterInlineCard(chapter: ComicChapterItem) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.rectangle.stack.fill")
                .font(.system(size: 34))
                .foregroundStyle(WakaTheme.vipGold)
            Text("\(chapter.title) đang khóa quyền đọc")
                .font(.headline)
                .foregroundStyle(.white)
            Text(viewModel.entitlement.explanation)
                .font(.caption)
                .foregroundStyle(Color(hex: "#CCCCCC"))
                .multilineTextAlignment(.center)
            Button {
                viewModel.blockedGateModalIndex = chapter.index
            } label: {
                Text(viewModel.entitlement.primaryActionTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(WakaTheme.tealBright, in: Capsule())
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(WakaTheme.playerElevated, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(WakaTheme.playerBorder, lineWidth: 1)
        )
    }
}

// MARK: - Mini Cover Artwork Renderer (Private to Reader.swift)

private struct ReaderMiniCoverBadge: View {
    let spec: CoverArtworkSpec
    let size: CGSize

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: spec.primaryHex), Color(hex: spec.secondaryHex)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: spec.symbolName)
                .font(.system(size: min(size.width, size.height) * 0.44, weight: .semibold))
                .foregroundStyle(Color(hex: spec.accentHex))
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(0.22), lineWidth: 0.8)
        )
    }
}

// MARK: - F07 Multi-Level TOC Sheet

private struct ReaderTOCDrawerSheet: View {
    @ObservedObject var viewModel: WakaReaderViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var expandedIDs: Set<String> = []
    @State private var didInitializeExpansion = false

    private var activeEntryID: String? {
        var chapterEntries: [(order: Int, entry: TOCEntry)] = []
        var counter = 0
        func visit(_ nodes: [TOCEntry]) {
            for node in nodes {
                if node.chapterIndex == viewModel.currentChapterIndex {
                    chapterEntries.append((counter, node))
                }
                counter += 1
                visit(node.children)
            }
        }
        visit(viewModel.tocEntries)
        guard !chapterEntries.isEmpty else { return nil }
        let targetParagraph = max(0, viewModel.currentParagraphIndex)
        let eligible = chapterEntries.filter { $0.entry.paragraphIndex <= targetParagraph }
        if let best = eligible.max(by: {
            $0.entry.paragraphIndex != $1.entry.paragraphIndex
                ? $0.entry.paragraphIndex < $1.entry.paragraphIndex
                : $0.order < $1.order
        }) {
            return best.entry.id
        }
        return chapterEntries.min(by: {
            $0.entry.paragraphIndex != $1.entry.paragraphIndex
                ? $0.entry.paragraphIndex < $1.entry.paragraphIndex
                : $0.order < $1.order
        })?.entry.id
    }

    private var visibleTOCRows: [TOCEntry] {
        var out: [TOCEntry] = []
        func appendVisible(_ nodes: [TOCEntry]) {
            for node in nodes {
                out.append(node)
                if expandedIDs.contains(node.id) && !node.children.isEmpty {
                    appendVisible(node.children)
                }
            }
        }
        appendVisible(viewModel.tocEntries)
        return out
    }

    private func ancestors(of targetID: String, in nodes: [TOCEntry]) -> Set<String> {
        var path: [String] = []
        func dfs(_ items: [TOCEntry], current: [String]) -> Bool {
            for item in items {
                if item.id == targetID {
                    path = current
                    return true
                }
                if dfs(item.children, current: current + [item.id]) {
                    return true
                }
            }
            return false
        }
        _ = dfs(nodes, current: [])
        return Set(path)
    }

    var body: some View {
        NavigationStack {
            List {
                switch viewModel.book.format {
                case .epub, .audiobook:
                    let currentID = activeEntryID
                    Section("Mục lục nhiều cấp (\(max(viewModel.chapters.count, viewModel.book.totalUnitCount)) chương)") {
                        ForEach(visibleTOCRows) { row in
                            tocFlatRow(entry: row, activeID: currentID)
                        }
                    }
                case .pdf:
                    Section("Danh sách trang PDF (\(viewModel.pdfPages.count) trang)") {
                        ForEach(Array(viewModel.pdfPages.enumerated()), id: \.element.id) { idx, page in
                            let unlocked = viewModel.entitlement.canOpenUnit(idx)
                            Button {
                                dismiss()
                                viewModel.openUnitIfEntitled(idx)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(page.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                        Text(page.bodySummary)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if !unlocked {
                                        Image(systemName: "lock.fill")
                                            .foregroundStyle(WakaTheme.vipGold)
                                    } else if viewModel.pdfPageIndex == idx {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(WakaTheme.teal)
                                    }
                                }
                            }
                        }
                    }
                case .comic:
                    Section("Danh sách Chap Truyện tranh") {
                        ForEach(viewModel.comicChapters) { ch in
                            let unlocked = viewModel.entitlement.canOpenUnit(ch.index)
                            Button {
                                dismiss()
                                viewModel.openUnitIfEntitled(ch.index, paragraphIndex: 0)
                            } label: {
                                HStack {
                                    Text(ch.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(viewModel.comicChapterIndex == ch.index ? WakaTheme.teal : .primary)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    if !unlocked {
                                        Image(systemName: "lock.fill")
                                            .foregroundStyle(WakaTheme.vipGold)
                                    } else if viewModel.comicChapterIndex == ch.index {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(WakaTheme.teal)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .accessibilityIdentifier("reader.toc.drawer")
            .navigationTitle("Mục lục")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
            .onAppear {
                if !didInitializeExpansion {
                    didInitializeExpansion = true
                    var initial = Set(viewModel.tocEntries.map(\.id))
                    if let currentID = activeEntryID {
                        initial.formUnion(ancestors(of: currentID, in: viewModel.tocEntries))
                    }
                    expandedIDs = initial
                }
            }
        }
    }

    @ViewBuilder
    private func tocFlatRow(entry: TOCEntry, activeID: String?) -> some View {
        let unlocked = viewModel.entitlement.canOpenUnit(entry.chapterIndex)
        let isCurrent = (entry.id == activeID)
        let isExpanded = expandedIDs.contains(entry.id)

        HStack(spacing: 8) {
            if !entry.children.isEmpty {
                Button {
                    if isExpanded {
                        expandedIDs.remove(entry.id)
                    } else {
                        expandedIDs.insert(entry.id)
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WakaTheme.teal)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isExpanded ? "Thu gọn \(entry.title)" : "Mở rộng \(entry.title)")
            } else {
                Spacer().frame(width: 28)
            }

            Button {
                let sameSpot = viewModel.currentChapterIndex == entry.chapterIndex
                    && viewModel.currentParagraphIndex == entry.paragraphIndex
                let returnLabel: String? = sameSpot
                    ? nil
                    : "Ch.\(viewModel.currentChapterIndex + 1) • Đoạn \(viewModel.currentParagraphIndex + 1)"
                dismiss()
                viewModel.openUnitIfEntitled(
                    entry.chapterIndex,
                    paragraphIndex: entry.paragraphIndex,
                    recordReturnLabel: returnLabel
                )
            } label: {
                HStack {
                    Text(entry.title)
                        .font(entry.level == 1 ? .subheadline.weight(.bold) : .footnote)
                        .foregroundStyle(isCurrent ? WakaTheme.teal : .primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if !unlocked {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.vipGold)
                    } else if isCurrent {
                        Image(systemName: "bookmark.fill")
                            .font(.caption)
                            .foregroundStyle(WakaTheme.teal)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, min(CGFloat(max(0, entry.level - 1)) * 16, 48))
    }
}

// MARK: - F08 Typography, Theme & Reflow Controls Sheet

private struct ReaderTypographyControlsSheet: View {
    @ObservedObject var viewModel: WakaReaderViewModel
    @Environment(\.dismiss) private var dismiss

    @ScaledMetric(relativeTo: .caption) private var themeWidth: CGFloat = 76

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.book.format == .epub {
                    Section {
                        Picker("Cách đọc", selection: Binding(
                            get: { viewModel.preferences.horizontalPaging ?? false },
                            set: { enabled in viewModel.updatePreferences { $0.horizontalPaging = enabled } }
                        )) {
                            Text("Cuộn dọc").tag(false)
                            Text("Lật ngang").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Section("Màu nền") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: min(themeWidth, 160)), spacing: 8, alignment: .top)], spacing: 10) {
                        ForEach(ReaderThemeMode.allCases) { theme in
                            let selected = viewModel.preferences.theme == theme
                            Button {
                                viewModel.updatePreferences { $0.theme = theme }
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(Color(hex: theme.backgroundHex))
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Circle().stroke(
                                                selected ? WakaTheme.teal : Color.gray.opacity(0.4),
                                                lineWidth: selected ? 3 : 1
                                            )
                                        )
                                    Text(theme.title)
                                        .font(.caption2.weight(selected ? .bold : .regular))
                                        .foregroundStyle(selected ? WakaTheme.teal : .primary)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Cỡ chữ và phông chữ") {
                    HStack(spacing: 0) {
                        Button {
                            viewModel.updatePreferences {
                                $0.fontSize = max(14, $0.fontSize - 2)
                            }
                        } label: {
                            Text("A-")
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .padding(.horizontal, 6)
                                .frame(minWidth: 48, minHeight: 44)
                                .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.preferences.fontSize <= 14)
                        .opacity(viewModel.preferences.fontSize <= 14 ? 0.45 : 1)
                        .accessibilityLabel("Giảm cỡ chữ")

                        Spacer(minLength: 8)
                        Text("\(Int(viewModel.preferences.fontSize)) pt")
                            .font(.headline.monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .layoutPriority(1)
                            .accessibilityIdentifier("reader.fontSize")
                        Spacer(minLength: 8)

                        Button {
                            viewModel.updatePreferences {
                                $0.fontSize = min(32, $0.fontSize + 2)
                            }
                        } label: {
                            Text("A+")
                                .font(.headline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .padding(.horizontal, 6)
                                .frame(minWidth: 48, minHeight: 44)
                                .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel.preferences.fontSize >= 32)
                        .opacity(viewModel.preferences.fontSize >= 32 ? 0.45 : 1)
                        .accessibilityLabel("Tăng cỡ chữ")
                    }

                    Picker("Phông chữ", selection: Binding(
                        get: { viewModel.preferences.fontFamily },
                        set: { newFont in viewModel.updatePreferences { $0.fontFamily = newFont } }
                    )) {
                        ForEach(ReaderFontFamily.allCases) { family in
                            Text(family.title).tag(family)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("Bố cục trang") {
                    VStack(alignment: .leading) {
                        Text("Giãn dòng: \(Int(viewModel.preferences.lineSpacing)) pt")
                            .font(.caption)
                        Slider(
                            value: Binding(
                                get: { viewModel.preferences.lineSpacing },
                                set: { val in viewModel.updatePreferences { $0.lineSpacing = val } }
                            ),
                            in: 2...16,
                            step: 1
                        )
                        .tint(WakaTheme.teal)
                    }

                    VStack(alignment: .leading) {
                        Text("Lề ngang: \(Int(viewModel.preferences.horizontalMargin)) pt")
                            .font(.caption)
                        Slider(
                            value: Binding(
                                get: { viewModel.preferences.horizontalMargin },
                                set: { val in viewModel.updatePreferences { $0.horizontalMargin = val } }
                            ),
                            in: 12...48,
                            step: 4
                        )
                        .tint(WakaTheme.teal)
                    }

                    Toggle("Hiện thước đọc tập trung", isOn: Binding(
                        get: { viewModel.preferences.showReadingRuler },
                        set: { flag in viewModel.updatePreferences { $0.showReadingRuler = flag } }
                    ))
                    .tint(WakaTheme.teal)
                }

            }
            .navigationTitle("Tùy chỉnh trang đọc")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                }
            }
        }
    }
}

// MARK: - F07 Footnote Sheet

private struct ReaderFootnoteDetailSheet: View {
    let footnote: FootnoteItem
    let onFollowLink: () -> Void
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(footnote.noteText)
                        .font(.body)
                        .lineSpacing(5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("reader.footnote.body")
                    if let chapter = footnote.linkedChapterIndex, chapter >= 0 {
                        let safeParagraph = max(0, footnote.linkedParagraphIndex ?? 0)
                        Button(action: onFollowLink) {
                            Label("Đến chương \(chapter + 1), đoạn \(safeParagraph + 1)",
                                  systemImage: "arrow.up.right")
                                .font(.body.weight(.semibold))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityIdentifier("reader.footnote.follow")
                    }
                }
                .frame(maxWidth: 580, alignment: .leading)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("reader.footnote.scrollView")
            .navigationTitle("Chú thích \(footnote.marker)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng", action: onClose)
                        .accessibilityIdentifier("reader.footnote.close")
                }
            }
        }
    }
}

// MARK: - F09 & F17 Multi-Line Highlight Editor & Highlights Drawer

enum HighlightRangePolicy {
    static func excerpt(first: Int, last: Int, start: Int, end: Int,
                        count: Int, original: HighlightNote? = nil, chapterIndex: Int? = nil,
                        text: (Int) -> String) -> String {
        guard first >= 0, first <= last, last < count, start >= 0, end >= 0 else { return "" }
        var chunks: [String] = []
        for index in first...last {
            let paragraph = text(index)
            let lower = index == first ? start : 0
            let upper = index == last ? end : paragraph.count
            guard lower <= upper, upper <= paragraph.count else { return "" }
            chunks.append(paragraph.safeSubstring(startOffset: lower, endOffset: upper))
        }
        guard chunks.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return "" }
        // Keep a saved quotation intact when only its annotation or color changes.
        if let original, original.chapterIndex == chapterIndex,
           original.paragraphIndex == first, original.endParagraphIndex == last,
           original.startCharOffset == start, original.endCharOffset == end,
           !original.highlightedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return original.highlightedText
        }
        return chunks.joined(separator: " / ")
    }

    static func endOffset(start: Int, targetLength: Int, spanning: Bool) -> Int {
        let length = max(0, targetLength)
        let minimum = spanning ? 0 : min(length, max(0, start)) + 8
        return min(length, max(80, minimum))
    }
}

private struct HighlightDeleteConfirmationButton: View {
    let note: HighlightNote
    let onDelete: (HighlightNote) -> Void
    @State private var pending: HighlightNote?

    var body: some View {
        Button("Xóa", role: .destructive) { pending = note }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("reader.delete." + note.id)
            .alert("Xóa đánh dấu và ghi chú?", isPresented: Binding(
                get: { pending != nil },
                set: { if !$0 { pending = nil } }
            ), presenting: pending) { selected in
                Button("Xóa", role: .destructive) { onDelete(selected) }
                Button("Hủy", role: .cancel) {}
            } message: { selected in
                Text(String(selected.highlightedText.prefix(100)))
            }
    }
}

private struct ReaderHighlightEditorSheet: View {
    @State private var confirmingDelete = false
    @State private var confirmingDiscard = false
    @ObservedObject var viewModel: WakaReaderViewModel
    @State var initialDraft: WakaReaderViewModel.HighlightEditorDraft

    var body: some View {
        NavigationStack {
            if let draft = viewModel.activeHighlightDraft {
                let chapter = viewModel.chapters.first { $0.index == draft.chapterIndex }
                    ?? viewModel.chapters[safe: draft.chapterIndex]
                let excerpt = viewModel.extractDraftHighlightedText(draft)
                let startParaText = chapter?.paragraphs[safe: draft.startParagraphIndex]?.text ?? ""
                let endParaText = chapter?.paragraphs[safe: draft.endParagraphIndex]?.text ?? startParaText
                let nextParaExists = chapter?.paragraphs[safe: draft.startParagraphIndex + 1] != nil

                Form {
                    Section("Phạm vi tô sáng") {
                        Text(excerpt.isEmpty ? "Hãy chọn lại đoạn văn trước khi lưu." : "“\(excerpt)”")
                            .font(.subheadline.italic())
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(hex: draft.color.hex).opacity(0.24), in: RoundedRectangle(cornerRadius: 10))

                        if nextParaExists {
                            Toggle("Tô sáng kéo dài qua đoạn kế tiếp", isOn: Binding(
                                get: { draft.endParagraphIndex > draft.startParagraphIndex },
                                set: { spanNext in
                                    var updated = draft
                                    updated.endParagraphIndex = draft.startParagraphIndex + (spanNext ? 1 : 0)
                                    guard let paragraph = chapter?.paragraphs[safe: updated.endParagraphIndex] else { return }
                                    updated.endCharOffset = HighlightRangePolicy.endOffset(
                                        start: draft.startCharOffset, targetLength: paragraph.text.count, spanning: spanNext
                                    )
                                    viewModel.activeHighlightDraft = updated
                                }
                            ))
                            .tint(WakaTheme.teal)
                        }

                        if startParaText.count > 10 {
                            Stepper(
                                "Điểm bắt đầu: ký tự \(draft.startCharOffset)",
                                value: Binding(
                                    get: { draft.startCharOffset },
                                    set: { newVal in
                                        let maxStart = draft.endParagraphIndex == draft.startParagraphIndex
                                            ? max(0, draft.endCharOffset - 8)
                                            : max(0, startParaText.count - 4)
                                        viewModel.activeHighlightDraft?.startCharOffset = max(0, min(newVal, maxStart))
                                    }
                                ),
                                in: 0...max(0, startParaText.count - 4),
                                step: 8
                            )
                        }

                        if endParaText.count > 8 {
                            Stepper(
                                "Điểm kết thúc: ký tự \(draft.endCharOffset)",
                                value: Binding(
                                    get: { draft.endCharOffset },
                                    set: { newVal in
                                        let minEnd = draft.endParagraphIndex == draft.startParagraphIndex
                                            ? min(endParaText.count, draft.startCharOffset + 8)
                                            : 6
                                        viewModel.activeHighlightDraft?.endCharOffset = max(minEnd, min(newVal, endParaText.count))
                                    }
                                ),
                                in: 6...max(6, endParaText.count),
                                step: 12
                            )
                        }
                    }

                    Section("Màu đánh dấu") {
                        HStack(spacing: 14) {
                            ForEach(HighlightColorOption.allCases) { option in
                                Button {
                                    viewModel.activeHighlightDraft?.color = option
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(Color(hex: option.hex))
                                            .frame(width: 22, height: 22)
                                        Text(option.title)
                                            .font(.caption.weight(draft.color == option ? .bold : .regular))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        draft.color == option ? Color(hex: option.hex).opacity(0.2) : Color.clear,
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Section("Nội dung ghi chú") {
                        TextField("Nhập suy ngẫm hoặc ghi chú bên lề...", text: Binding(
                            get: { draft.noteText },
                            set: { viewModel.activeHighlightDraft?.noteText = $0 }
                        ), axis: .vertical)
                        .lineLimit(3...6)
                    }

                    if let existingID = draft.existingNoteID,
                       let existingNote = viewModel.highlights.first(where: { $0.id == existingID }) {
                        Section {
                            Button(role: .destructive) {
                                confirmingDelete = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "trash.fill")
                                    Text("Xóa đánh dấu & ghi chú này")
                                }
                                .foregroundStyle(.red)
                            }
                            .tint(.red)
                            .accessibilityIdentifier("reader.editor.delete." + existingID)
                            .confirmationDialog("Xóa đánh dấu và ghi chú?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Xóa", role: .destructive) { viewModel.deleteHighlight(existingNote) }
                                Button("Hủy", role: .cancel) {}
                            }
                        }
                    }
                }
                .navigationTitle(draft.existingNoteID == nil ? "Thêm đánh dấu" : "Sửa ghi chú")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Hủy") {
                            if draft != initialDraft {
                                confirmingDiscard = true
                            } else {
                                viewModel.cancelHighlightEditorWithoutSaving()
                            }
                        }
                        .accessibilityIdentifier("reader.editor.cancel")
                        .confirmationDialog("Bỏ thay đổi chưa lưu?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                            Button("Bỏ thay đổi", role: .destructive) { viewModel.cancelHighlightEditorWithoutSaving() }
                            Button("Tiếp tục sửa", role: .cancel) {}
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Lưu") {
                            viewModel.commitHighlightDraft()
                        }
                        .disabled(excerpt.isEmpty)
                        .fontWeight(.bold)
                    }
                }
            }
        }
    }
}

private struct ReaderHighlightsDrawerSheet: View {
    @ObservedObject var viewModel: WakaReaderViewModel
    let onEdit: (HighlightNote) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if viewModel.highlights.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "highlighter")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Chưa có đánh dấu nào cho tài khoản \(viewModel.accountProfile.displayName)")
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                            Text("Nhấn giữ một đoạn văn trong sách để tô sáng và ghi chú.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    }
                } else {
                    Section("Đoạn đã đánh dấu") {
                        ForEach(viewModel.highlights) { note in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color(hex: note.color.hex))
                                        .frame(width: 10, height: 10)
                                    Text("Chương \(note.chapterIndex + 1) • Đoạn #\(note.paragraphIndex + 1)")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.teal)
                                }

                                Text("“\(note.highlightedText)”")
                                    .font(.footnote.italic())
                                    .lineLimit(3)

                                if !note.noteText.isEmpty {
                                    Text(note.noteText)
                                        .font(.footnote)
                                        .foregroundStyle(.primary)
                                        .padding(8)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                                }

                                HStack(spacing: 14) {
                                    Button("Nhảy tới đoạn") {
                                        dismiss()
                                        viewModel.jumpToHighlight(note)
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(WakaTheme.teal)

                                    Button("Sửa") { onEdit(note) }
                                    .accessibilityIdentifier("reader.drawer.edit." + note.id)
                                    .font(.caption.weight(.semibold))

                                    Spacer()

                                    HighlightDeleteConfirmationButton(note: note, onDelete: viewModel.deleteHighlight)
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.borderless)
                            }
                            #if DEBUG
                            .contextMenu {
                                Button("Mô phỏng xung đột 2 máy (F17)") {
                                    viewModel.simulateTwoDeviceOfflineConflictAndReplayTwice(note)
                                }
                            }
                            #endif
                            .padding(.vertical, 4)
                        }
                    }
                }

                if !viewModel.conflictLogs.isEmpty {
                    Section("Nhật ký hợp nhất xung đột cục bộ (F17)") {
                        ForEach(viewModel.conflictLogs) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.deviceSummary)
                                    .font(.caption.weight(.bold))
                                Text(item.policyDescription)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Đánh dấu & Ghi chú")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

// MARK: - F05, F06, F10, F15, F16 Entitlement Gate & Session Inspector Sheets

private struct ReaderEntitlementGateModal: View {
    @ObservedObject var viewModel: WakaReaderViewModel
    let lockedIndex: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(WakaTheme.vipGold)
                    .padding(.top, 12)

                Text("Nội dung Mục #\(lockedIndex + 1) nằm ngoài quyền hiện tại")
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)

                Text(viewModel.entitlement.statusBadgeText)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WakaTheme.teal)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(WakaTheme.teal.opacity(0.14), in: Capsule())

                Text(viewModel.entitlement.explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)

                Text(viewModel.entitlement.simulationNotice)
                    .font(.caption)
                    .foregroundStyle(WakaTheme.vipGold)
                    .multilineTextAlignment(.center)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(WakaTheme.vipGold.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))

                Button {
                    viewModel.performPrimaryEntitlementUnlockSimulation()
                    dismiss()
                } label: {
                    Text(viewModel.entitlement.primaryActionTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(WakaTheme.teal, in: RoundedRectangle(cornerRadius: 12))
                }

                if let secondary = viewModel.entitlement.secondaryActionTitle,
                   let sampleIdx = viewModel.entitlement.firstSampleUnitIndex {
                    Button {
                        dismiss()
                        viewModel.openUnitIfEntitled(sampleIdx, paragraphIndex: 0)
                    } label: {
                        Text(secondary)
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Color.secondary.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    }
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("Kiểm tra quyền đọc (F05)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

private struct ReaderEntitlementSessionInspectorSheet: View {
    @ObservedObject var viewModel: WakaReaderViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Trạng thái quyền đọc mẫu (F05 — Dịch vụ mô phỏng)") {
                    ForEach(AccountRoleState.allCases) { role in
                        Button {
                            viewModel.selectRoleState(role)
                        } label: {
                            HStack {
                                Text(role.displayTitle)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if viewModel.accountProfile.roleState == role {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(WakaTheme.teal)
                                }
                            }
                        }
                    }

                    Toggle(
                        "Đánh dấu đã mua lẻ cuốn này (Mô phỏng)",
                        isOn: Binding(
                            get: { viewModel.accountProfile.purchasedBookIDs.contains(viewModel.book.id) },
                            set: { _ in viewModel.toggleSimulatedBookPurchase() }
                        )
                    )
                    .tint(WakaTheme.teal)

                    Text(viewModel.entitlement.simulationNotice)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("Đổi tài khoản thử nghiệm (F16 — Không lẫn tiến độ & ghi chú)") {
                    ForEach(viewModel.allAccounts) { account in
                        Button {
                            viewModel.switchAccount(to: account.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(account.displayName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("Quyền: \(account.roleState.displayTitle)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if account.id == viewModel.accountProfile.id {
                                    Text("Đang dùng")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WakaTheme.teal)
                                }
                            }
                        }
                    }
                }

                Section("Khôi phục phiên & Buộc đóng mở lại 2 lần (F10)") {
                    HStack {
                        Text("Trạng thái lưu tiến độ")
                        Spacer()
                        Text(viewModel.isConfirmedSaved ? "Đã xác nhận trên đĩa" : "Đang chờ lưu")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(viewModel.isConfirmedSaved ? WakaTheme.teal : WakaTheme.vipGold)
                    }

                    HStack {
                        Text("Số vòng nạp phiên")
                        Spacer()
                        Text("\(viewModel.sessionReloadCount) lần")
                            .font(.caption.monospacedDigit())
                    }

                    Button {
                        viewModel.simulateForceCloseAndDoubleReopen()
                    } label: {
                        Label("Chốt lưu, mô phỏng buộc đóng & Mở lại 2 lần", systemImage: "arrow.triangle.2.circlepath.circle.fill")
                            .foregroundStyle(WakaTheme.teal)
                    }
                }

                Section("Gói EPUB cục bộ & Tải ngoại tuyến (F06, F07, F15)") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.epubPackageStatus.containerKindLabel)
                            .font(.caption.weight(.bold))
                        Text("Chương xác minh XML UTF-8: \(viewModel.epubPackageStatus.verifiedChapterCount) • Ghi chú hiện có: \(viewModel.highlights.count)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if viewModel.epubPackageStatus.isPackagedOnDisk {
                        Button(role: .destructive) {
                            viewModel.deleteOfflineCachePreservingNotes()
                        } label: {
                            Label("Xóa bản tải ngoại tuyến (Giữ nguyên toàn bộ ghi chú)", systemImage: "trash")
                        }
                    } else {
                        Button {
                            viewModel.rebuildOfflineCache()
                        } label: {
                            Label("Đóng gói lại tệp EPUB cục bộ", systemImage: "arrow.down.circle.fill")
                        }
                    }
                }
            }
            .navigationTitle("Quyền đọc & Phiên lưu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}

enum HighlightReconciliation {
    static func merge(library: [HighlightNote], reader: [HighlightNote], accountID: String,
                      bookID: String, removing: String?) -> [HighlightNote] {
        var result: [HighlightNote] = []
        var index: [String: Int] = [:]
        for var note in library + reader where note.accountID == accountID && note.bookID == bookID {
            guard note.id != removing else { continue }
            note.dedupSignature = HighlightNote.computeSignature(bookID: bookID, accountID: accountID,
                chapterIndex: note.chapterIndex, paragraphIndex: note.paragraphIndex,
                endParagraphIndex: note.endParagraphIndex, startCharOffset: note.startCharOffset,
                endCharOffset: note.endCharOffset)
            if let i = index[note.id] {
                let old = result[i]
                if note.revision > old.revision || (note.revision == old.revision && note.updatedAt > old.updatedAt) {
                    result[i] = note
                }
            } else {
                index[note.id] = result.count
                result.append(note)
            }
        }
        // Keep distinct annotations on the same passage, even after a restart.
        var used = Set<String>()
        return result.map { item in
            var note = item
            if !used.insert(note.dedupSignature).inserted {
                note.dedupSignature += "|id:" + note.id
            }
            return note
        }
    }

    static func sync(accountID: String, bookID: String, library: [HighlightNote], removing: String?) -> [HighlightNote] {
        WakaReaderPersistence.shared.reconcileHighlights(accountID: accountID, bookID: bookID, library: library, removing: removing)
    }
}

enum PDFResume {
    static func page(_ requested: Int, count: Int, allowed: Set<Int>) -> Int? {
        guard count > 0 else { return nil }
        if requested >= 0 && requested < count && allowed.contains(requested) { return requested }
        return allowed.filter { $0 >= 0 && $0 < count }.min()
    }
}

enum EPUBPageBreaks {
    static func ranges(heights: [CGFloat], capacity: CGFloat, spacing: CGFloat = 18) -> [Range<Int>] {
        guard capacity.isFinite, capacity > 0, !heights.isEmpty else { return [] }
        var output: [Range<Int>] = []
        var first = 0
        var used: CGFloat = 0
        for (index, height) in heights.enumerated() {
            guard height.isFinite, height > 0 else { return [] }
            if index > first && used + spacing + height > capacity {
                output.append(first..<index)
                first = index
                used = 0
            }
            used += (first == index ? 0 : spacing) + height
        }
        output.append(first..<heights.count)
        return output
    }
}

private struct EPUBHeightKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] { [:] }
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

private struct EPUBPageCanvas<Block: View, Footer: View>: View {
    let count: Int
    let width: CGFloat
    let margin: CGFloat
    let anchor: Int
    let onSelect: (Int) -> Void
    let toggle: () -> Void
    let block: (Int) -> Block
    let footer: () -> Footer
    @State private var heights: [Int: CGFloat] = [:]

    var body: some View {
        GeometryReader { geo in
            let measuredHeights = heights
            let measured = (0..<count).map { measuredHeights[$0] ?? 0 }
            let pages = EPUBPageBreaks.ranges(heights: measured, capacity: geo.size.height - 76)
            let selected = pages.firstIndex { $0.contains(anchor) } ?? 0
            ZStack {
                VStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { i in
                        block(i)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .background(GeometryReader { item in
                                Color.clear.preference(key: EPUBHeightKey.self, value: [i: ceil(item.size.height)])
                            })
                    }
                }
                .padding(.horizontal, margin)
                .frame(width: min(geo.size.width, width))
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: 0)
                .hidden().accessibilityHidden(true).allowsHitTesting(false)
                .onPreferenceChange(EPUBHeightKey.self) { heights = $0 }

                if pages.isEmpty {
                    ProgressView()
                } else {
                    VStack(spacing: 0) {
                        TabView(selection: Binding(get: { selected }, set: { index in
                            guard pages.indices.contains(index), index != selected,
                                  heights == measuredHeights else { return }
                            onSelect(pages[index].lowerBound)
                        })) {
                            ForEach(pages.indices, id: \.self) { page in
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 18) {
                                        ForEach(pages[page], id: \.self) { i in
                                            block(i).frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                        if page == pages.count - 1 { footer() }
                                    }
                                    .padding(.horizontal, margin)
                                    .padding(.vertical, 22)
                                    .frame(width: min(geo.size.width, width), alignment: .leading)
                                    .frame(maxWidth: .infinity, minHeight: max(0, geo.size.height - 32), alignment: .top)
                                    .contentShape(Rectangle())
                                    .onTapGesture(perform: toggle)
                                }
                                .accessibilityHidden(page != selected)
                                .tag(page)
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .id(pages)
                        Text("\(selected + 1) / \(pages.count)")
                            .font(.caption.monospacedDigit())
                            .frame(height: 32)
                            .accessibilityIdentifier("reader.pageNumber")
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

enum EPUBAnchor {
    static func visible(top: CGFloat, height: CGFloat, viewport: CGFloat) -> Bool {
        top.isFinite && height.isFinite && viewport.isFinite && viewport > 0 && height > 0 &&
            top < viewport && top + height > 0.5
    }
}
