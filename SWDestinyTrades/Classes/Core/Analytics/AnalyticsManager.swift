//
//  AnalyticsManager.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 23/10/18.
//  Copyright © 2018 Diogo Autilio. All rights reserved.
//

final class AnalyticsManager: AnalyticsProtocol {
    static let disabled = AnalyticsManager(loggers: [])

    private let loggers: [any AnalyticsProtocol]

    init(loggers: [any AnalyticsProtocol]) {
        self.loggers = loggers
    }

    func log(_ event: any AnalyticsEvent) {
        loggers.forEach { $0.log(event) }
    }
}
