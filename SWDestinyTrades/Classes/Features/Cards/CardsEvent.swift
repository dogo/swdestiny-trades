enum CardsEvent: AnalyticsEvent, Equatable {
    case cardsList(error: String)

    var name: String {
        switch self {
        case .cardsList:
            "cardsList"
        }
    }

    var parameters: [String: AnalyticsParameterValue] {
        switch self {
        case let .cardsList(error):
            ["error": .string(error)]
        }
    }
}
