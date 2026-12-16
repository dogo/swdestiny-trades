//
//  SWDestinyTradesApp.swift
//  SWDestiny Trades
//
//  Created by Diogo Autilio on 11/01/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import FirebaseCore
import SwiftUI

@main
enum AppLauncher {
    static func main() {
        if NSClassFromString("XCTestCase") != nil {
            TestApp.main()
        } else {
            SWDestinyTradesApp.main()
        }
    }
}

private struct TestApp: App {
    var body: some Scene {
        WindowGroup {
            EmptyView()
        }
    }
}

struct SWDestinyTradesApp: App {
    @State private var appState = AppState()

    init() {
        FirebaseApp.configure()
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
