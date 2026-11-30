//
//  DeckGraphViewModelTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 27/06/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Testing

@testable import SWDestinyTrades

@MainActor
final class DeckGraphViewModelTests: BaseTestCase {

    private func card(type: String, cost: Int, quantity: Int, dieFaces: [String] = []) -> CardDTO {
        let card = CardDTO.stub(typeCode: type, cost: cost, quantity: quantity)
        card.dieFaces = dieFaces
        return card
    }

    private func makeSUT(cards: [CardDTO]) async -> DeckGraphViewModel {
        let deck = DeckDTO()
        deck.list = cards
        let sut = DeckGraphViewModel(deck: deck, dependencyContainer: testContainer.container)
        await waitUntil { !sut.isLoading }
        return sut
    }

    // MARK: - Bar chart (card types)

    @Test
    func generateGraphData_buildsCardTypeCountsByQuantity() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 2),
            card(type: "support", cost: 3, quantity: 1),
            card(type: "event", cost: 2, quantity: 1)
        ])

        // [upgrades, supports, events, plots, downgrades]
        #expect(sut.cardTypeData == [2, 1, 1, 0, 0])
        #expect(sut.hasData)
    }

    @Test
    func generateGraphData_emptyDeck_hasNoData() async {
        let sut = await makeSUT(cards: [])

        #expect(sut.hasData == false)
        #expect(sut.cardTypeData.isEmpty)
    }

    @Test
    func generateGraphData_noChartableTypes_returnsEmptyBarData() async {
        let sut = await makeSUT(cards: [
            card(type: "character", cost: 2, quantity: 1)
        ])

        #expect(sut.cardTypeData.isEmpty)
        #expect(sut.hasData) // deck is not empty, even if no bar-chartable types
    }

    // MARK: - Line chart (card costs)

    @Test
    func generateGraphData_buildsCostHistogramExcludingCharacters() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 2),
            card(type: "event", cost: 2, quantity: 1),
            card(type: "support", cost: 3, quantity: 1),
            card(type: "character", cost: 3, quantity: 1) // excluded from cost histogram
        ])

        // Index = cost (0...maxCost=3); character at cost 3 is excluded.
        #expect(sut.cardCostData == [0, 2, 1, 1])
    }

    // MARK: - Radar chart (dice faces)

    @Test
    func generateGraphData_countsDiceFaces() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 2, dieFaces: ["2MD"])
        ])

        #expect(sut.diceFaceData.count == sut.diceSeriesNames.count)
        #expect(sut.diceFaceData.allSatisfy { $0.count == sut.diceFaceLabels.count })
        #expect(sut.diceFaceData[0][0] == 2)
    }

    @Test
    func generateGraphData_parsesFacesLikeARH() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 1, dieFaces: ["Re", "1Ri", "+2RD", "X1MD", "2R1", "-", "Sp"])
        ])

        let labels = ["Melee", "Ranged", "Indirect", "Focus", "Disrupt", "Reroll", "Shield", "Discard", "Resource", "Special", "Blank"]
        #expect(sut.diceFaceLabels == labels)
        #expect(sut.diceFaceData[0] == [1, 1, 0, 0, 0, 1, 0, 0, 2, 1, 1])
    }

    @Test
    func generateGraphData_buildsDirectFacesAndDiceSeries() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 2, dieFaces: ["1MD", "2MD", "+1MD", "1Sh", "-", "-"])
        ])

        #expect(sut.diceFaceData[0][0] == 6)
        #expect(sut.diceFaceData[1][0] == 4)
        #expect(sut.diceFaceData[2][0] == 2)
        #expect(sut.diceFaceData[0][10] == 4)
        #expect(sut.diceFaceData[2][10] == 2)
    }

    @Test
    func generateGraphData_countsBothDiceOfAnEliteCharacter() async {
        let elite = card(type: "character", cost: 0, quantity: 1, dieFaces: ["1MD", "1Sh"])
        elite.isElite = true
        let sut = await makeSUT(cards: [elite])

        #expect(sut.diceFaceData[0][0] == 2)
        #expect(sut.diceFaceData[0][6] == 2)
    }

    // MARK: - Chart helpers

    @Test(arguments: [1, 2, 3])
    func generateGraphData_countsEveryCharacterDieInAllRadarSeries(dicePerCopy: Int) async {
        let character = card(type: "character", cost: 0, quantity: 1, dieFaces: ["1MD", "2MD", "+1MD", "1Sh", "-", "-"])
        character.dicePerCopy = dicePerCopy
        let sut = await makeSUT(cards: [character])

        #expect(sut.diceFaceData[0] == [3 * dicePerCopy, 0, 0, 0, 0, 0, dicePerCopy, 0, 0, 0, 2 * dicePerCopy])
        #expect(sut.diceFaceData[1] == [2 * dicePerCopy, 0, 0, 0, 0, 0, dicePerCopy, 0, 0, 0, 2 * dicePerCopy])
        #expect(sut.diceFaceData[2] == [dicePerCopy, 0, 0, 0, 0, 0, dicePerCopy, 0, 0, 0, dicePerCopy])
        #expect(sut.cardTypeData.isEmpty)
        #expect(sut.cardCostData == [0])
    }

    @Test
    func generateGraphData_cardWithoutDie_doesNotCountStaleFaces() async {
        let noDie = card(type: "event", cost: 1, quantity: 2, dieFaces: ["1MD"])
        noDie.hasDie = false
        let sut = await makeSUT(cards: [noDie])

        #expect(sut.diceFaceData.allSatisfy { $0.allSatisfy { $0 == 0 } })
    }

    @Test
    func getChartTitle_returnsLocalizedTitles() async {
        let sut = await makeSUT(cards: [])

        #expect(sut.getChartTitle(for: .cardTypes) == L10n.cardTypes)
        #expect(sut.getChartTitle(for: .cardCosts) == L10n.cardCost)
        #expect(sut.getChartTitle(for: .diceSymbols) == L10n.diceSymbols)
    }

    @Test
    func hasChartData_reflectsComputedData() async {
        let sut = await makeSUT(cards: [
            card(type: "upgrade", cost: 1, quantity: 1)
        ])

        #expect(sut.hasChartData(for: .cardTypes))
        #expect(sut.hasChartData(for: .cardCosts))
    }

    @Test
    func refresh_recomputesData() async {
        let sut = await makeSUT(cards: [card(type: "upgrade", cost: 1, quantity: 1)])

        sut.deck.list = []
        sut.refresh()
        await waitUntil { !sut.isLoading && !sut.hasData }

        #expect(sut.hasData == false)
    }
}
