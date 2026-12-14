//
//  CollectionContent.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 11/01/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import SwiftUI

struct CollectionContent: View {
    let viewModel: UserCollectionViewModel

    @Environment(NavigationCoordinator.self) private var navigationCoordinator: NavigationCoordinator

    var body: some View {
        List(viewModel.filteredItems) { card in
            CollectionCardRowView(card: card) { updatedCard, quantity in
                Task {
                    await viewModel.updateCardQuantity(updatedCard, quantity: quantity)
                }
            } onTap: {
                navigationCoordinator.navigate(to: .cardDetail(viewModel.filteredItems, card))
            } onRemove: { card in
                viewModel.removeCard(card)
            }
            .listRowSeparator(.visible)
        }
        .listStyle(.plain)
        .overlay {
            if viewModel.isLoading, viewModel.items.isEmpty {
                LoadingView()
            } else if viewModel.filteredItems.isEmpty, !viewModel.isLoading {
                if viewModel.searchText.isEmpty {
                    ContentUnavailableView(L10n.noCardsFound,
                                           systemImage: "rectangle.stack",
                                           description: Text(L10n.collectionEmpty))
                } else {
                    ContentUnavailableView.search
                }
            }
        }
        .onAppear {
            Task { await viewModel.refreshCollection() }
            if viewModel.availableSets.isEmpty {
                viewModel.loadAvailableSets()
            }
        }
    }
}
