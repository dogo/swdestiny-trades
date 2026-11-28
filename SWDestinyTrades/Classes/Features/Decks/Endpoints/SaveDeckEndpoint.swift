//
//  SaveDeckEndpoint.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 10/11/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Foundation

struct SaveDeckEndpoint: EndpointProtocol {
    let remoteID: Int
    let bodyParameters: BodyParameters?

    init(remoteID: Int, deck: DeckDTO) {
        self.remoteID = remoteID
        var slots: [String: [String: Int]] = [:]
        for card in deck.list {
            let dice = card.hasDie ? card.quantity * (card.isElite ? 2 : 1) : 0
            slots[card.code] = ["quantity": card.quantity, "dice": dice]
        }
        let affiliationCode = deck.list.map(\.affiliationCode).first { $0 == "hero" || $0 == "villain" } ?? "neutral"
        bodyParameters = [
            "name": deck.name,
            "affiliation_code": affiliationCode,
            "slots": slots
        ]
    }

    var path: String {
        "/api/deck/save/\(remoteID)"
    }

    var method: HttpMethod {
        .put
    }

    var headers: HttpHeaders? {
        ["Content-Type": "application/json"]
    }

    var needsToken: Bool {
        true
    }
}
