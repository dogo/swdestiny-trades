enum ScannerEvent: AnalyticsEvent, Equatable {
    enum Outcome: String, Sendable {
        case recognized
        case unrecognized
        case noCandidate = "no_candidate"
    }

    case completed(outcome: Outcome, candidateCount: Int, recognizedCount: Int)
    case matchChanged
    case manualSearch

    var name: String {
        switch self {
        case .completed:
            "card_scan_completed"
        case .matchChanged:
            "card_scan_match_changed"
        case .manualSearch:
            "card_scan_manual_search"
        }
    }

    var parameters: [String: AnalyticsParameterValue] {
        switch self {
        case let .completed(outcome, candidateCount, recognizedCount):
            [
                "outcome": .string(outcome.rawValue),
                "candidate_count": .int(candidateCount),
                "recognized_count": .int(recognizedCount)
            ]
        case .matchChanged, .manualSearch:
            [:]
        }
    }
}
