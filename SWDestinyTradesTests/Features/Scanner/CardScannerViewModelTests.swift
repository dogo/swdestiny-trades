//
//  CardScannerViewModelTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 27/06/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import AVFoundation
import CoreGraphics
import CoreVideo
import Synchronization
import Testing

@testable import SWDestinyTrades

@MainActor
final class CardScannerViewModelTests: BaseTestCase {

    private var sut: CardScannerViewModel!
    private var cameraSession: CameraSessionMock!

    override init() async throws {
        try await super.init()
        sut = makeSUT()
    }

    isolated deinit {
        sut = nil
        cameraSession = nil
    }

    private func makeSUT(matcher: CardScanMatching? = nil,
                         pipeline: any ScanFramePipelining = ScanFramePipeline()) -> CardScannerViewModel {
        CardScannerViewModel(
            matcher: matcher,
            pipeline: pipeline,
            cameraSessionFactory: { [weak self] frameHandler in
                let mock = CameraSessionMock(frameHandler: frameHandler)
                self?.cameraSession = mock
                return mock
            },
            dependencyContainer: testContainer.container
        )
    }

    // MARK: - Default state

    @Test
    func freshViewModel_isNotReadyAndHasNoSelection() {
        #expect(sut.isReady == false)
        #expect(sut.selectedCount == 0)
        #expect(sut.isReviewPresented == false)
    }

    // MARK: - Dismiss review

    @Test
    func dismissReview_clearsPresentationState() {
        sut.isReviewPresented = true

        sut.dismissReview()

        #expect(sut.isReviewPresented == false)
    }

    @Test
    func addSelected_withNoCandidates_dismissesWithoutToast() {
        sut.isReviewPresented = true

        sut.addSelected()

        #expect(sut.isReviewPresented == false)
        #expect(sut.toastQueue.current == nil)
    }

    // MARK: - Capture analytics

    @Test
    func capture_withNoCandidates_reportsNoCandidateAndShowsInfoToast() async {
        mockCardService.retrieveAllCardsResult = [CardDTO.stub(code: "01001")]
        sut = makeSUT(matcher: CardScanMatcherStub(results: []), pipeline: EmptyCapturePipelineStub())
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { !self.analyticsSpy.events.isEmpty }

        #expect(sut.isReviewPresented == false)
        #expect(sut.toastQueue.current?.type == .info)
        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .noCandidate, candidateCount: 0, recognizedCount: 0)
        ])
    }

    @Test
    func capture_withWeakMatch_reportsUnrecognized() async {
        mockCardService.retrieveAllCardsResult = [CardDTO.stub(code: "01001")]
        sut = makeSUT(matcher: CardScanMatcherStub(results: [CardScanMatch(code: "01001", confidence: 0.1)]))
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { self.sut.isReviewPresented }

        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .unrecognized, candidateCount: 1, recognizedCount: 0)
        ])
    }

    @Test
    func capture_withRecognizedMatch_reportsRecognized() async {
        mockCardService.retrieveAllCardsResult = [CardDTO.stub(code: "01001")]
        sut = makeSUT(matcher: CardScanMatcherStub(results: [CardScanMatch(code: "01001", confidence: 0.9)]))
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { self.sut.isReviewPresented }

        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .recognized, candidateCount: 1, recognizedCount: 1)
        ])
    }

    @Test
    func choose_reportsOnlyActualMatchChanges() async throws {
        mockCardService.retrieveAllCardsResult = [
            CardDTO.stub(code: "01001"),
            CardDTO.stub(code: "01002")
        ]
        sut = makeSUT(matcher: CardScanMatcherStub(results: [
            CardScanMatch(code: "01001", confidence: 0.9),
            CardScanMatch(code: "01002", confidence: 0.8)
        ]))
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { self.sut.isReviewPresented }

        let candidate = try #require(sut.reviewCandidates.first)
        sut.choose(candidate, index: 0)
        sut.choose(candidate, index: 1)
        sut.choose(candidate, index: 1)

        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .recognized, candidateCount: 1, recognizedCount: 1),
            .matchChanged
        ])
    }

    @Test
    func choose_withOutOfRangeIndex_isIgnored() async throws {
        mockCardService.retrieveAllCardsResult = [CardDTO.stub(code: "01001")]
        sut = makeSUT(matcher: CardScanMatcherStub(results: [CardScanMatch(code: "01001", confidence: 0.9)]))
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { self.sut.isReviewPresented }

        let candidate = try #require(sut.reviewCandidates.first)
        sut.choose(candidate, index: 5)

        #expect(sut.reviewCandidates.first?.chosenIndex == 0)
        #expect(sut.reviewCandidates.first?.chosenMatch != nil)
        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .recognized, candidateCount: 1, recognizedCount: 1)
        ])
    }

    @Test
    func capture_whileReviewIsPresented_doesNotReplaceTheReview() async throws {
        mockCardService.retrieveAllCardsResult = [CardDTO.stub(code: "01001")]
        sut = makeSUT(matcher: CardScanMatcherStub(results: [CardScanMatch(code: "01001", confidence: 0.9)]))
        await sut.onAppear()

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        await waitUntil { self.sut.isReviewPresented }
        let firstReviewID = try #require(sut.reviewCandidates.first?.id)

        sut.capture()
        cameraSession.emitFrame(TestImage.pixelBuffer)
        try await Task.sleep(for: .milliseconds(200))

        #expect(sut.reviewCandidates.first?.id == firstReviewID)
        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [
            .completed(outcome: .recognized, candidateCount: 1, recognizedCount: 1)
        ])
    }

    @Test
    func recordManualSearch_reportsScannerFallback() {
        sut.recordManualSearch()

        #expect(analyticsSpy.events(ofType: ScannerEvent.self) == [.manualSearch])
    }
}

// MARK: - ScanCandidate

@MainActor
final class ScanCandidateTests {

    private func result(code: String, confidence: Float) -> ScannedCardResult {
        ScannedCardResult(card: CardDTO.stub(code: code), confidence: confidence)
    }

    @Test
    func isRecognized_trueWhenMatchesPresent() {
        let candidate = ScanCandidate(
            crop: TestImage.solid,
            matches: [result(code: "01001", confidence: 0.9)],
            chosenIndex: 0,
            isSelected: false
        )

        #expect(candidate.isRecognized)
    }

    @Test
    func isRecognized_falseWhenNoMatches() {
        let candidate = ScanCandidate(crop: TestImage.solid, matches: [], chosenIndex: 0, isSelected: false)

        #expect(candidate.isRecognized == false)
    }

    @Test
    func chosenMatch_returnsMatchAtChosenIndex() {
        let candidate = ScanCandidate(
            crop: TestImage.solid,
            matches: [result(code: "01001", confidence: 0.9), result(code: "01002", confidence: 0.7)],
            chosenIndex: 1,
            isSelected: true
        )

        #expect(candidate.chosenMatch?.card.code == "01002")
    }

    @Test
    func chosenMatch_outOfBounds_returnsNil() {
        let candidate = ScanCandidate(
            crop: TestImage.solid,
            matches: [result(code: "01001", confidence: 0.9)],
            chosenIndex: 5,
            isSelected: false
        )

        #expect(candidate.chosenMatch == nil)
    }
}

// MARK: - ScannedCardResult

@MainActor
final class ScannedCardResultTests {

    @Test
    func confidencePercent_roundsToInteger() {
        let result = ScannedCardResult(card: CardDTO.stub(), confidence: 0.846)
        #expect(result.confidencePercent == 85)
    }

    @Test
    func confidencePercent_clampsOutOfRange() {
        #expect(ScannedCardResult(card: CardDTO.stub(), confidence: 1.5).confidencePercent == 100)
        #expect(ScannedCardResult(card: CardDTO.stub(), confidence: -0.5).confidencePercent == 0)
    }

    @Test
    func confidencePercent_nanIsZero() {
        #expect(ScannedCardResult(card: CardDTO.stub(), confidence: .nan).confidencePercent == 0)
    }
}

// MARK: - Test doubles

private final class CameraSessionMock: CameraSessionProtocol {
    nonisolated(unsafe) let captureSession = AVCaptureSession()
    let authorizationStatus: AVAuthorizationStatus
    private let frameHandler: @Sendable (CVPixelBuffer) -> Void

    init(authorizationStatus: AVAuthorizationStatus = .authorized,
         frameHandler: @escaping @Sendable (CVPixelBuffer) -> Void) {
        self.authorizationStatus = authorizationStatus
        self.frameHandler = frameHandler
    }

    func requestAccess() async -> Bool {
        authorizationStatus == .authorized
    }

    func start() async {}

    func stop() async {}

    func emitFrame(_ pixelBuffer: CVPixelBuffer) {
        frameHandler(pixelBuffer)
    }
}

private final class CardScanMatcherStub: CardScanMatching {
    let results: [CardScanMatch]

    init(results: [CardScanMatch]) {
        self.results = results
    }

    func matches(_ image: CGImage, limit: Int) -> [CardScanMatch] {
        Array(results.prefix(limit))
    }
}

private final class EmptyCapturePipelineStub: ScanFramePipelining {
    private let state = Mutex<(matcher: CardScanMatching?, captureRequested: Bool)>((nil, false))

    var matcher: CardScanMatching? {
        get { state.withLock { $0.matcher } }
        set { state.withLock { $0.matcher = newValue } }
    }

    func requestCapture() {
        state.withLock { $0.captureRequested = true }
    }

    func process(_ pixelBuffer: CVPixelBuffer) -> [ScanFramePipeline.Candidate]? {
        state.withLock { state in
            guard state.captureRequested else { return nil }
            state.captureRequested = false
            return []
        }
    }
}

// MARK: - Test image helper

private enum TestImage {
    /// A 1x1 opaque CGImage for value-type tests that just need a non-nil crop.
    static let solid: CGImage = {
        let context = CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return context.makeImage()!
    }()

    /// A small 16x16 BGRA CVPixelBuffer for driving `ScanFramePipeline` in unit tests.
    static var pixelBuffer: CVPixelBuffer {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(
            kCFAllocatorDefault,
            16,
            16,
            kCVPixelFormatType_32BGRA,
            nil,
            &buffer
        )
        return buffer!
    }
}
