//
//  CardScannerViewModel.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 25/06/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import AVFoundation
import CoreGraphics
import SwiftUI

@MainActor
@Observable
final class CardScannerViewModel: BaseViewModel {

    enum CameraState {
        case idle
        case authorized
        case denied
    }

    enum IndexState: Equatable {
        case idle
        case building
        case ready
        case failed
    }

    private(set) var cameraState: CameraState = .idle
    private(set) var indexState: IndexState = .idle
    private(set) var reviewCandidates: [ScanCandidate] = []
    var isReviewPresented = false

    var isReady: Bool {
        indexState == .ready
    }

    var selectedCount: Int {
        reviewCandidates.filter(\.isSelected).count
    }

    var previewSession: AVCaptureSession {
        cameraSession.captureSession
    }

    typealias CameraSessionFactory = @MainActor (@escaping @Sendable (CVPixelBuffer) -> Void) -> any CameraSessionProtocol

    private let pipeline: any ScanFramePipelining
    private let injectedMatcher: CardScanMatching?
    private let makeCameraSession: CameraSessionFactory
    private var cardsByCode: [String: CardDTO] = [:]

    @ObservationIgnored
    lazy var cameraSession: any CameraSessionProtocol = makeCameraSession { [weak self, pipeline] pixelBuffer in
        // Runs on the camera sample queue — cropping + matching stay off the main thread.
        guard let candidates = pipeline.process(pixelBuffer) else { return }
        Task { @MainActor in
            self?.presentReview(for: candidates)
        }
    }

    private var service: CardServiceProtocol {
        dependencyContainer.resolve(type: CardServiceProtocol.self)
    }

    private var database: DatabaseProtocol {
        dependencyContainer.resolve(type: DatabaseProtocol.self)
    }

    init(matcher: CardScanMatching? = nil,
         pipeline: any ScanFramePipelining = ScanFramePipeline(),
         cameraSessionFactory: @escaping CameraSessionFactory = { CameraSession(frameHandler: $0) },
         dependencyContainer: DependencyContainer = .shared) {
        injectedMatcher = matcher
        self.pipeline = pipeline
        makeCameraSession = cameraSessionFactory
        super.init(dependencyContainer: dependencyContainer)
    }

    required init(dependencyContainer: DependencyContainer = .shared) {
        injectedMatcher = nil
        pipeline = ScanFramePipeline()
        makeCameraSession = { CameraSession(frameHandler: $0) }
        super.init(dependencyContainer: dependencyContainer)
    }

    // MARK: - Lifecycle

    func onAppear() async {
        switch cameraSession.authorizationStatus {
        case .authorized:
            cameraState = .authorized
        case .notDetermined:
            cameraState = await cameraSession.requestAccess() ? .authorized : .denied
        default:
            cameraState = .denied
        }

        guard cameraState == .authorized else { return }
        await startCamera()
        await prepareMatcher()
    }

    func onDisappear() {
        let cameraSession = cameraSession
        Task {
            await cameraSession.stop()
        }
    }

    // MARK: - Actions

    /// Captures the current frame: the next frame detects all cards and matches each.
    func capture() {
        guard isReady, !isReviewPresented else { return }
        pipeline.requestCapture()
    }

    func toggle(_ candidate: ScanCandidate) {
        guard let index = reviewCandidates.firstIndex(where: { $0.id == candidate.id }) else { return }
        reviewCandidates[index].isSelected.toggle()
    }

    /// Pick a different match from the candidate's top list (e.g. when the top guess is wrong).
    func choose(_ candidate: ScanCandidate, index: Int) {
        guard let row = reviewCandidates.firstIndex(where: { $0.id == candidate.id }),
              reviewCandidates[row].matches.indices.contains(index) else { return }
        let didChangeMatch = reviewCandidates[row].chosenIndex != index
        reviewCandidates[row].chosenIndex = index
        reviewCandidates[row].isSelected = true
        if didChangeMatch {
            analytics.log(ScannerEvent.matchChanged)
        }
    }

    func recordManualSearch() {
        analytics.log(ScannerEvent.manualSearch)
    }

    func addSelected() {
        let cards = reviewCandidates.filter(\.isSelected).compactMap(\.chosenMatch).map(\.card)
        guard !cards.isEmpty else {
            dismissReview()
            return
        }
        Task { @MainActor in
            let writer = CollectionCardWriter(database: database)
            var added = 0
            for card in cards {
                // Skip duplicates / failures silently; the summary reports what landed.
                guard await (try? writer.addToCollection(card)) != nil else { continue }
                added += 1
            }
            toastQueue.enqueue(title: L10n.cardAdded, message: L10n.scanAddedSummary(added), type: .success)
            dismissReview()
        }
    }

    func dismissReview() {
        isReviewPresented = false
        reviewCandidates = []
    }

    // MARK: - Camera pipeline

    private func startCamera() async {
        await cameraSession.start()
    }

    private func presentReview(for candidates: [ScanFramePipeline.Candidate]) {
        // A capture armed before the sheet appeared must not replace (or re-count) the open review.
        guard !isReviewPresented else { return }
        guard !candidates.isEmpty else {
            analytics.log(ScannerEvent.completed(outcome: .noCandidate, candidateCount: 0, recognizedCount: 0))
            toastQueue.enqueue(title: L10n.scanNoCardDetected, message: L10n.scanPointAtCards, type: .info)
            return
        }
        let review = candidates.map { candidate in
            let matches = candidate.matches.compactMap { match in
                cardsByCode[match.code].map { card in
                    ScannedCardResult(card: card, confidence: match.confidence)
                }
            }
            let best = matches.first?.confidence ?? 0
            // Too weak to be a real card → unrecognized (drives the "Not recognized" + manual-search UX).
            guard best >= EmbeddingCardMatcher.recognitionThreshold else {
                return ScanCandidate(crop: candidate.crop, matches: [], chosenIndex: 0, isSelected: false)
            }
            let confident = best >= EmbeddingCardMatcher.defaultThreshold
            return ScanCandidate(crop: candidate.crop, matches: matches, chosenIndex: 0, isSelected: confident)
        }
        reviewCandidates = review
        isReviewPresented = true
        let recognizedCount = review.count(where: \.isRecognized)
        analytics.log(ScannerEvent.completed(
            outcome: recognizedCount == 0 ? .unrecognized : .recognized,
            candidateCount: review.count,
            recognizedCount: recognizedCount
        ))
    }

    // MARK: - Matcher

    private func prepareMatcher() async {
        guard pipeline.matcher == nil else { return }

        // Feedback while the catalog loads, otherwise the screen looks idle (button disabled).
        indexState = .building

        let needsBundledMatcher = injectedMatcher == nil
        async let bundledMatcher = needsBundledMatcher ? Self.loadBundledMatcher() : nil

        let cards = await (try? service.retrieveAllCards()) ?? []
        cardsByCode = Dictionary(cards.map { ($0.code, $0) }) { first, _ in first }

        // Without the catalog no match can be resolved to a card, even with a working matcher.
        guard !cards.isEmpty else {
            indexState = .failed
            return
        }

        let loadedMatcher: CardScanMatching? = await bundledMatcher
        guard let matcher = injectedMatcher ?? loadedMatcher else {
            indexState = .failed
            return
        }

        pipeline.matcher = matcher
        indexState = .ready
    }

    @concurrent
    private static func loadBundledMatcher() async -> EmbeddingCardMatcher? {
        guard let embedder = MobileCLIPEmbedder.bundled(),
              let url = Bundle.main.url(forResource: "card-embeddings", withExtension: "swdx"),
              let entries = try? CardEmbeddingIndex.load(from: url),
              !entries.isEmpty else {
            return nil
        }

        return EmbeddingCardMatcher(embedder: embedder, index: CardEmbeddingIndex(entries: entries))
    }
}

/// One card from a capture, shown in the review sheet, with the top matches to choose from.
struct ScanCandidate: Identifiable {
    let id = UUID()
    let crop: CGImage
    let matches: [ScannedCardResult]
    var chosenIndex: Int
    var isSelected: Bool

    var isRecognized: Bool {
        !matches.isEmpty
    }

    var chosenMatch: ScannedCardResult? {
        matches.indices.contains(chosenIndex) ? matches[chosenIndex] : nil
    }
}
