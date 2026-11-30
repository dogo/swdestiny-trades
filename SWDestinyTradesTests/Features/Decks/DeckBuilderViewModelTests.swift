//
//  DeckBuilderViewModelTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 27/06/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Foundation
import Testing

@testable import SWDestinyTrades

@MainActor
final class DeckBuilderViewModelTests: BaseTestCase {

    private func makeDeck(name: String = "Test Deck", cards: [CardDTO] = []) -> DeckDTO {
        let deck = DeckDTO()
        deck.name = name
        deck.list = cards
        return deck
    }

    private func makeSUT(deck: DeckDTO?) -> DeckBuilderViewModel {
        DeckBuilderViewModel(deck: deck, dependencyContainer: testContainer.container)
    }

    // MARK: - Initialization

    @Test
    func init_withoutDeck_createsNewEmptyDeck() {
        let sut = DeckBuilderViewModel(dependencyContainer: testContainer.container)

        #expect(sut.isNewDeck)
        #expect(sut.deck.name == "New Deck")
        #expect(sut.isDeckEmpty)
        #expect(sut.deckSections.isEmpty)
    }

    @Test
    func init_withExistingDeck_isNotNew() {
        let sut = makeSUT(deck: makeDeck(cards: [CardDTO.stub(code: "01001")]))

        #expect(sut.isNewDeck == false)
        #expect(sut.isDeckEmpty == false)
    }

    // MARK: - Counts

    @Test
    func counts_reflectDeckList() {
        let sut = makeSUT(deck: makeDeck(cards: [
            CardDTO.stub(code: "01001", quantity: 2),
            CardDTO.stub(code: "01002", quantity: 3)
        ]))

        #expect(sut.totalCardCount == 5)
        #expect(sut.uniqueCardCount == 2)
        #expect(sut.isDeckEmpty == false)
    }

    // MARK: - Sections

    @Test
    func loadDeckData_buildsSectionsCoveringAllCards() {
        let sut = makeSUT(deck: makeDeck(cards: [
            CardDTO.stub(code: "01001", name: "Captain Phasma"),
            CardDTO.stub(code: "01002", name: "Kylo Ren")
        ]))

        let sectionedCodes = sut.deckSections.flatMap { $0.cards.map(\.code) }.sorted()
        #expect(sut.deckSections.isEmpty == false)
        #expect(sectionedCodes == ["01001", "01002"])
    }

    @Test
    func toggleSection_flipsCollapsedState() throws {
        let sut = makeSUT(deck: makeDeck(cards: [CardDTO.stub(code: "01001")]))
        let section = try #require(sut.deckSections.first)
        let original = section.isCollapsed

        sut.toggleSection(section)

        #expect(sut.deckSections.first?.isCollapsed == !original)
    }

    // MARK: - Share text

    @Test
    func prepareShareText_includesDeckAndCardNames() {
        let sut = makeSUT(deck: makeDeck(name: "My Deck", cards: [
            CardDTO.stub(code: "01001", name: "Captain Phasma")
        ]))

        sut.prepareShareText()

        let text = sut.shareText ?? ""
        #expect(text.contains("My Deck"))
        #expect(text.contains("Captain Phasma"))
    }

    // MARK: - Save

    @Test
    func saveDeck_persistsAndClearsNewFlag() async {
        let sut = makeSUT(deck: nil)
        sut.deck.list = [CardDTO.stub(code: "01001")]

        await sut.saveDeck()

        let decks = await testDatabase.fetch(DeckDTO.self, predicate: nil, sorted: nil)
        #expect(decks.count == 1)
        #expect(sut.isNewDeck == false)
    }

    @Test
    func saveDeck_whenSaveFails_enqueuesErrorToast() async {
        testDatabase.stubbedSaveError = DatabaseError.invalidObject
        let sut = makeSUT(deck: makeDeck(cards: [CardDTO.stub(code: "01001")]))

        await sut.saveDeck()

        #expect(sut.toastQueue.current?.type == .error)
    }

    @Test
    func handleViewAppear_newDeckWithCards_persistsAndClearsNewFlag() async {
        let sut = makeSUT(deck: nil)
        sut.deck.list = [CardDTO.stub(code: "01001")]

        await sut.handleViewAppear()

        let decks = await testDatabase.fetch(DeckDTO.self, predicate: nil, sorted: nil)
        #expect(decks.count == 1)
        #expect(sut.isNewDeck == false)
    }

    // MARK: - Mutations (async Task)

    @Test
    func removeCard_removesFromDeckAndReorganizes() async {
        let card1 = CardDTO.stub(code: "01001")
        let card2 = CardDTO.stub(code: "01002")
        let sut = makeSUT(deck: makeDeck(cards: [card1, card2]))

        sut.removeCard(card1)
        await waitUntil { sut.deck.list.count == 1 }

        #expect(sut.deck.list.map(\.code) == ["01002"])
        #expect(sut.uniqueCardCount == 1)
    }

    @Test
    func updateCardQuantity_updatesCountAndReorganizes() async {
        let card = CardDTO.stub(code: "01001", quantity: 1)
        let sut = makeSUT(deck: makeDeck(cards: [card]))

        sut.updateCardQuantity(card, quantity: 4)
        await waitUntil { sut.totalCardCount == 4 }

        #expect(sut.totalCardCount == 4)
    }

    @Test(arguments: [1, 2, 3])
    func updateCharacterDice_persistsSelectedTier(dicePerCopy: Int) async {
        let card = CardDTO.stub(code: "01001", points: "14/18/22")
        let sut = makeSUT(deck: makeDeck(cards: [card]))

        sut.updateCharacterDice(card, dicePerCopy: dicePerCopy)
        await waitUntil { card.dicePerCopy == dicePerCopy }

        #expect(card.dicePerCopy == dicePerCopy)
    }

    // MARK: - Remote decks

    @Test
    func updateCardQuantity_remoteDeck_savesToAccount() async {
        let deckService = DeckServiceMock()
        registerMock(DeckServiceProtocol.self) { deckService }
        let card = CardDTO.stub(code: "01001", quantity: 1)
        let deck = makeDeck(cards: [card])
        deck.id = "arh-12"
        let sut = makeSUT(deck: deck)

        sut.updateCardQuantity(card, quantity: 2)
        await waitUntil { deckService.savedRemoteIDs == [12] }

        #expect(sut.totalCardCount == 2)
    }

    @Test
    func removeCard_remoteDeckSaveFails_restoresCardAndShowsErrorToast() async {
        let deckService = DeckServiceMock()
        deckService.error = APIError.badRequest(Data(#"{"error":"invalid_request","error_description":"Slots missing"}"#.utf8))
        registerMock(DeckServiceProtocol.self) { deckService }
        let card = CardDTO.stub(code: "01001")
        let deck = makeDeck(cards: [card])
        deck.id = "arh-12"
        let sut = makeSUT(deck: deck)

        sut.removeCard(card)
        await waitUntil { sut.toastQueue.current != nil }

        #expect(sut.deck.list.map(\.code) == ["01001"])
        #expect(sut.toastQueue.current?.type == .error)
        #expect(sut.toastQueue.current?.message == "Slots missing")
    }

    @Test
    func updateCardQuantity_remoteDeckSaveFails_restoresQuantity() async {
        let deckService = DeckServiceMock()
        deckService.error = APIError.serverError
        registerMock(DeckServiceProtocol.self) { deckService }
        let card = CardDTO.stub(code: "01001", quantity: 1)
        let deck = makeDeck(cards: [card])
        deck.id = "arh-12"
        let sut = makeSUT(deck: deck)

        sut.updateCardQuantity(card, quantity: 2)
        await waitUntil { sut.toastQueue.current != nil }

        #expect(card.quantity == 1)
        #expect(sut.totalCardCount == 1)
    }

    @Test
    func updateCharacterDice_remoteDeckSaveFails_restoresThreeDice() async {
        let deckService = DeckServiceMock()
        deckService.error = APIError.serverError
        registerMock(DeckServiceProtocol.self) { deckService }
        let card = CardDTO.stub(code: "01001", points: "14/18/22")
        card.dicePerCopy = 3
        let deck = makeDeck(cards: [card])
        deck.id = "arh-12"
        let sut = makeSUT(deck: deck)

        sut.updateCharacterDice(card, dicePerCopy: 1)
        await waitUntil { sut.toastQueue.current != nil }

        #expect(card.dicePerCopy == 3)
    }

    @Test
    func updateCharacterDice_rejectsUnavailableTier() {
        let card = CardDTO.stub(points: "12/15")
        let sut = makeSUT(deck: makeDeck(cards: [card]))

        sut.updateCharacterDice(card, dicePerCopy: 3)

        #expect(card.dicePerCopy == 1)
    }

    @Test
    func prepareShareText_preservesThreeDiceWithoutChangingCardCounts() {
        let card = CardDTO.stub(name: "Din Djarin", points: "14/18/22")
        card.dicePerCopy = 3
        let sut = makeSUT(deck: makeDeck(cards: [card]))

        sut.prepareShareText()

        #expect(sut.shareText?.contains("3 Din Djarin") == true)
        #expect(sut.totalCardCount == 1)
        #expect(sut.uniqueCardCount == 1)
    }
}
