//
//  AnalyticsTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 15/12/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Foundation
import Testing

@testable import SWDestinyTrades

@MainActor
final class AnalyticsTests {

    @Test
    func analyticsManager_forwardsEventsToAllLoggers() {
        let first = AnalyticsSpy()
        let second = AnalyticsSpy()
        let manager = AnalyticsManager(loggers: [first, second])

        manager.log(ScannerEvent.manualSearch)

        #expect(first.events(ofType: ScannerEvent.self) == [.manualSearch])
        #expect(second.events(ofType: ScannerEvent.self) == [.manualSearch])
    }

    @Test
    func logFailure_formatsErrorCodeAndSkipsCancellations() {
        let spy = AnalyticsSpy()

        spy.logFailure(SetsEvent.setsList, error: CancellationError())
        spy.logFailure(SetsEvent.setsList, error: ConcurrencyError.taskCancelled)
        spy.logFailure(SetsEvent.setsList, error: APIError.invalidData)

        #expect(spy.events(ofType: SetsEvent.self) == [.setsList(error: "api.invalid_data")])
    }

    @Test
    func errorCode_isStableAndKeepsTheSource() {
        #expect(AnalyticsError.code(for: APIError.invalidData) == "api.invalid_data")
        #expect(AnalyticsError.code(for: APIError.badRequest(Data())) == "api.bad_request")
        #expect(AnalyticsError.code(for: APIError.unauthorized) == "api.unauthorized")
        #expect(AnalyticsError.code(for: URLError(.timedOut)) == "url.-1001")
        #expect(AnalyticsError.code(for: NSError(domain: NSURLErrorDomain, code: -1009)) == "url.-1009")
        #expect(AnalyticsError.code(for: DecodingError.dataCorrupted(
            .init(codingPath: [], debugDescription: "")
        )) == "decoding.data_corrupted")
        #expect(AnalyticsError.code(for: NSError(domain: "A", code: 7)) == "A:7")
        #expect(AnalyticsError.code(for: NSError(domain: "B", code: 7)) == "B:7")
    }

    @Test
    func errorCode_isLimitedToTheAnalyticsValueLength() {
        let error = NSError(domain: String(repeating: "d", count: 300), code: 1)

        // Google Analytics truncates/rejects string parameter values above 100 characters.
        #expect(AnalyticsError.code(for: error).count == 100)
    }

    @Test
    func searchEvent_wireContract() {
        let resultsEvent = SearchEvent.completed(outcome: .results, resultCount: 3)
        #expect(resultsEvent.name == "card_search_completed")
        #expect(resultsEvent.parameters == [
            "outcome": .string("results"),
            "result_count": .int(3)
        ])

        let noResultsEvent = SearchEvent.completed(outcome: .noResults, resultCount: 0)
        #expect(noResultsEvent.parameters == [
            "outcome": .string("no_results"),
            "result_count": .int(0)
        ])

        let failureEvent = SearchEvent.allCards(error: "APIError:1")
        #expect(failureEvent.name == "allCards")
        #expect(failureEvent.parameters == ["error": .string("APIError:1"), "flow": .string("search")])

        let errorEvent = SearchEvent.completed(outcome: .error, resultCount: 0)
        #expect(errorEvent.parameters == ["outcome": .string("error"), "result_count": .int(0)])
    }

    @Test
    func scannerEvent_wireContract() {
        let completed = ScannerEvent.completed(outcome: .noCandidate, candidateCount: 0, recognizedCount: 0)
        #expect(completed.name == "card_scan_completed")
        #expect(completed.parameters == [
            "outcome": .string("no_candidate"),
            "candidate_count": .int(0),
            "recognized_count": .int(0)
        ])

        #expect(ScannerEvent.matchChanged.name == "card_scan_match_changed")
        #expect(ScannerEvent.matchChanged.parameters.isEmpty)
        #expect(ScannerEvent.manualSearch.name == "card_scan_manual_search")
        #expect(ScannerEvent.manualSearch.parameters.isEmpty)

        let recognized = ScannerEvent.completed(outcome: .recognized, candidateCount: 1, recognizedCount: 1)
        #expect(recognized.parameters["outcome"] == .string("recognized"))
        let unrecognized = ScannerEvent.completed(outcome: .unrecognized, candidateCount: 1, recognizedCount: 0)
        #expect(unrecognized.parameters["outcome"] == .string("unrecognized"))
    }

    @Test
    func restoredFailureEvents_wireContract() {
        #expect(SetsEvent.setsList(error: "E:1").name == "setsList")
        #expect(SetsEvent.setsList(error: "E:1").parameters == ["error": .string("E:1")])

        #expect(CardsEvent.cardsList(error: "E:1").name == "cardsList")
        #expect(CardsEvent.cardsList(error: "E:1").parameters == ["error": .string("E:1")])

        #expect(CollectionEvent.allCards(error: "E:1").name == "allCards")
        #expect(CollectionEvent.allCards(error: "E:1").parameters == [
            "error": .string("E:1"),
            "flow": .string("collection")
        ])

        #expect(DeckEvent.allCards(error: "E:1").name == "allCards")
        #expect(DeckEvent.allCards(error: "E:1").parameters == ["error": .string("E:1"), "flow": .string("deck")])
    }
}
