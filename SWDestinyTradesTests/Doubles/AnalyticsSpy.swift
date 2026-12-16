//
//  AnalyticsSpy.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 15/12/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

@testable import SWDestinyTrades

@MainActor
final class AnalyticsSpy: AnalyticsProtocol {
    private(set) var events: [any AnalyticsEvent] = []

    func log(_ event: any AnalyticsEvent) {
        events.append(event)
    }

    func events<E: AnalyticsEvent>(ofType _: E.Type = E.self) -> [E] {
        events.compactMap { $0 as? E }
    }

    func reset() {
        events.removeAll()
    }
}
