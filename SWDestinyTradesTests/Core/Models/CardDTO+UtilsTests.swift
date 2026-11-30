//
//  CardDTO+UtilsTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 23/08/24.
//  Copyright © 2024 Diogo Autilio. All rights reserved.
//

import SwiftUI
import Testing

@testable import SWDestinyTrades

@MainActor
final class CardDTOTests {

    @Test(arguments: ["10", "12/15", "14/18/22"])
    func diceTiers_followPointOptions(points: String) {
        let card = CardDTO.stub(points: points)

        #expect(card.maxDicePerCopy == points.split(separator: "/").count)
    }

    @Test
    func copying_preservesThreeDice() {
        let card = CardDTO.stub(points: "14/18/22")
        card.dicePerCopy = 3

        let copy = CardDTO(copying: card)

        #expect(copy.dicePerCopy == 3)
        #expect(copy.totalDice == 3)
    }

    @Test
    func test_factionColor() {
        let testCases: [(factionCode: String, expectedColor: Color)] = [
            ("red", ColorPalette.red),
            ("yellow", ColorPalette.yellow),
            ("blue", ColorPalette.blue),
            ("gray", ColorPalette.gray),
            ("unknown", Color.clear)
        ]

        for testCase in testCases {
            let cardDTO = CardDTO.stub(factionCode: testCase.factionCode)
            #expect(cardDTO.factionColor() == testCase.expectedColor, "Faction color for code \(testCase.factionCode) did not match expected color.")
        }
    }
}
