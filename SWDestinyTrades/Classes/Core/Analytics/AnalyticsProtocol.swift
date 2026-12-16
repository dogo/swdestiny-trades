//
//  AnalyticsProtocol.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 23/10/18.
//  Copyright © 2018 Diogo Autilio. All rights reserved.
//

import Foundation

enum AnalyticsParameterValue: Equatable, Sendable {
    case string(String)
    case int(Int)

    var rawValue: Any {
        switch self {
        case let .string(value):
            value
        case let .int(value):
            value
        }
    }
}

protocol AnalyticsEvent: Sendable {
    var name: String { get }
    var parameters: [String: AnalyticsParameterValue] { get }
}

extension AnalyticsEvent {
    var parameters: [String: AnalyticsParameterValue] {
        [:]
    }
}

/// Maps errors to short, stable, low-cardinality codes for analytics parameters.
enum AnalyticsError {
    /// Google Analytics' limit for string parameter values.
    static let maxLength = 100

    static func code(for error: Error) -> String {
        String(rawCode(for: error).prefix(maxLength))
    }

    private static func rawCode(for error: Error) -> String {
        switch error {
        case let apiError as APIError:
            "api.\(apiError.analyticsCode)"
        case let urlError as URLError:
            "url.\(urlError.code.rawValue)"
        case let decodingError as DecodingError:
            "decoding.\(decodingError.analyticsCode)"
        default:
            "\((error as NSError).domain):\((error as NSError).code)"
        }
    }
}

private extension APIError {
    var analyticsCode: String {
        switch self {
        case .invalidData:
            "invalid_data"
        case .responseUnsuccessful:
            "response_unsuccessful"
        case .serverError:
            "server_error"
        case .badRequest:
            "bad_request"
        case .unauthorized:
            "unauthorized"
        case .keyNotFound:
            "key_not_found"
        case .valueNotFound:
            "value_not_found"
        case .typeMismatch:
            "type_mismatch"
        case .dataCorrupted:
            "data_corrupted"
        }
    }
}

private extension DecodingError {
    var analyticsCode: String {
        switch self {
        case .typeMismatch:
            "type_mismatch"
        case .valueNotFound:
            "value_not_found"
        case .keyNotFound:
            "key_not_found"
        case .dataCorrupted:
            "data_corrupted"
        @unknown default:
            "unknown"
        }
    }
}

protocol AnalyticsProtocol {
    func log(_ event: any AnalyticsEvent)
}

extension AnalyticsProtocol {
    func logFailure(_ makeEvent: (String) -> some AnalyticsEvent, error: Error) {
        guard !Task.isCancelled, !ConcurrencyError.isCancellation(error) else { return }
        log(makeEvent(AnalyticsError.code(for: error)))
    }
}
