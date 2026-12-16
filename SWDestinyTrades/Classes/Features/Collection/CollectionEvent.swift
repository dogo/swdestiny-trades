enum CollectionEvent: AnalyticsEvent, Equatable {
    case allCards(error: String)

    var name: String {
        switch self {
        case .allCards:
            "allCards"
        }
    }

    var parameters: [String: AnalyticsParameterValue] {
        switch self {
        case let .allCards(error):
            ["error": .string(error), "flow": .string("collection")]
        }
    }
}
