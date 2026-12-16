//
//  FirebaseLogger.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 23/10/18.
//  Copyright © 2018 Diogo Autilio. All rights reserved.
//

import FirebaseAnalytics

struct FirebaseLogger: AnalyticsProtocol {
    func log(_ event: any AnalyticsEvent) {
        let parameters = event.parameters.mapValues(\.rawValue)
        Analytics.logEvent(event.name, parameters: parameters.isEmpty ? nil : parameters)
    }
}
