//
//  DeckCardRowView.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 11/01/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import SwiftUI

struct DeckCardRowView: View {
    let card: CardDTO
    let onTap: () -> Void
    let onQuantityChange: (Int) -> Void
    let onDiceChange: (Int) -> Void
    let onRemove: () -> Void

    @State private var quantity: Int
    @State private var dicePerCopy: Int

    init(card: CardDTO, onTap: @escaping () -> Void, onQuantityChange: @escaping (Int) -> Void, onDiceChange: @escaping (Int) -> Void, onRemove: @escaping () -> Void) {
        self.card = card
        self.onTap = onTap
        self.onQuantityChange = onQuantityChange
        self.onDiceChange = onDiceChange
        self.onRemove = onRemove
        _quantity = State(initialValue: card.quantity)
        _dicePerCopy = State(initialValue: card.dicePerCopy)
    }

    var body: some View {
        HStack {
            CardInfoButton(card: card, quantity: quantity, onTap: onTap)
            DeckQuantityControl(card: card, quantity: $quantity, dicePerCopy: $dicePerCopy, onQuantityChange: onQuantityChange, onDiceChange: onDiceChange)
        }
        .onChange(of: card.dicePerCopy) { _, newValue in
            dicePerCopy = newValue
        }
        .padding(.vertical, 4)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(L10n.delete, systemImage: "trash", role: .destructive, action: onRemove)
                .tint(ColorPalette.red)
        }
    }
}
