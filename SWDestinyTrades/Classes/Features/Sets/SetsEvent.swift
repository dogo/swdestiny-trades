enum SetsEvent: AnalyticsEvent, Equatable {
    case setsList(error: String)

    var name: String {
        switch self {
        case .setsList:
            "setsList"
        }
    }

    var parameters: [String: AnalyticsParameterValue] {
        switch self {
        case let .setsList(error):
            ["error": .string(error)]
        }
    }
}
