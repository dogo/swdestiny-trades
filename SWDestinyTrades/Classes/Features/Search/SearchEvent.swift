enum SearchEvent: AnalyticsEvent, Equatable {
    enum Outcome: String, Sendable {
        case results
        case noResults = "no_results"
        case error
    }

    case completed(outcome: Outcome, resultCount: Int)
    case allCards(error: String)

    var name: String {
        switch self {
        case .completed:
            "card_search_completed"
        case .allCards:
            "allCards"
        }
    }

    var parameters: [String: AnalyticsParameterValue] {
        switch self {
        case let .completed(outcome, resultCount):
            [
                "outcome": .string(outcome.rawValue),
                "result_count": .int(resultCount)
            ]
        case let .allCards(error):
            ["error": .string(error), "flow": .string("search")]
        }
    }
}
