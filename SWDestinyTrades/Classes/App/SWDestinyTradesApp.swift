//
//  SWDestinyTradesApp.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 11/01/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import SwiftUI

@main
struct SWDestinyTradesApp: App {
    @State private var appState = AppState()

    init() {
        _ = AnalyticsManager.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(appState)
                .environment(\.dependencyContainer, appState.dependencyContainer)
                .onAppear {
                    if !appState.isInitialized, !appState.isLoading {
                        appState.initialize()
                    }
                }
        }
    }
}
