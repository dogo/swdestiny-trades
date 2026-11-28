//
//  APIError.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 16/08/19.
//  Copyright © 2019 Diogo Autilio. All rights reserved.
//

import Foundation

enum APIError: Error, LocalizedError, Equatable {
    case invalidData
    case responseUnsuccessful
    case serverError
    case badRequest(Data)
    case unauthorized
    case keyNotFound(key: CodingKey, context: String)
    case valueNotFound(type: Any.Type, context: String)
    case typeMismatch(type: Any.Type, context: String)
    case dataCorrupted(context: String)

    var errorDescription: String? {
        switch self {
        case .invalidData:
            return "Invalid Data"
        case .responseUnsuccessful:
            return "Response Unsuccessful"
        case .serverError:
            return "Server Error"
        case let .badRequest(data):
            return Body(data: data)?.errorDescription ?? "Bad Request"
        case .unauthorized:
            return "Unauthorized"
        case let .keyNotFound(key, context):
            return "Could not find key \(key) in JSON: \(context)"
        case let .valueNotFound(type, context):
            return "Could not find type \(type) in JSON: \(context)"
        case let .typeMismatch(type, context):
            return "Type mismatch for type \(type) in JSON: \(context)"
        case let .dataCorrupted(context):
            return "Data found to be corrupted in JSON: \(context)"
        }
    }

    struct Body: Decodable {
        let error: String
        let errorDescription: String?

        init?(data: Data) {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            guard let decoded = try? decoder.decode(Self.self, from: data) else { return nil }
            self = decoded
        }
    }

    static func == (lhs: APIError, rhs: APIError) -> Bool {
        switch (lhs, rhs) {
        case (.invalidData, .invalidData),
             (.responseUnsuccessful, .responseUnsuccessful),
             (.serverError, .serverError),
             (.unauthorized, .unauthorized):
            return true
        case let (.badRequest(lhsBody), .badRequest(rhsBody)):
            return lhsBody == rhsBody
        case let (.keyNotFound(lhsKey, lhsContext), .keyNotFound(rhsKey, rhsContext)):
            return lhsKey.stringValue == rhsKey.stringValue && lhsContext == rhsContext
        case let (.valueNotFound(lhsType, lhsContext), .valueNotFound(rhsType, rhsContext)),
             let (.typeMismatch(lhsType, lhsContext), .typeMismatch(rhsType, rhsContext)):
            return lhsType == rhsType && lhsContext == rhsContext
        case let (.dataCorrupted(lhsContext), .dataCorrupted(rhsContext)):
            return lhsContext == rhsContext
        default:
            return false
        }
    }
}
