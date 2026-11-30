//
//  EliteToggleButton.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 11/01/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import SwiftUI

struct EliteToggleButton: View {
    @Binding var dicePerCopy: Int
    let maxDicePerCopy: Int
    let onToggle: (Int) -> Void

    var body: some View {
        Button {
            dicePerCopy = dicePerCopy < maxDicePerCopy ? dicePerCopy + 1 : 1
            onToggle(dicePerCopy)
        } label: {
            Text(dicePerCopy > 1 ? "\(L10n.elite) (\(dicePerCopy))" : L10n.nonElite)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 15)
                        .fill(dicePerCopy > 1 ? Color.primary : Color.clear)
                        .stroke(Color.primary, lineWidth: 1)
                )
                .foregroundStyle(dicePerCopy > 1 ? Color(.systemBackground) : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(maxDicePerCopy < 2)
    }
}
