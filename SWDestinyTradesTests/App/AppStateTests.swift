//
//  AppStateTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 08/11/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import FirebaseCore
import Testing

@testable import SWDestinyTrades

@MainActor
final class AppStateTests {

    @Test
    func appLauncher_doesNotConfigureFirebaseDuringTests() {
        #expect(FirebaseApp.app() == nil)
    }

    @Test
    func initialize_registersServicesBeforeTheDatabaseIsReady() {
        let container = TestContainer().container
        let analytics = AnalyticsSpy()
        let sut = AppState(
            dependencyContainer: container,
            makeDatabase: { DatabaseMock() },
            makeAnalytics: { analytics }
        )

        sut.initialize()

        #expect(sut.isInitialized == false)
        #expect(container.resolve(type: HttpClientProtocol.self) is AuthenticatedHttpClient)
        _ = container.resolve(type: AuthServiceProtocol.self)
        _ = container.resolve(type: CardServiceProtocol.self)
        _ = container.resolve(type: SetServiceProtocol.self)
        _ = container.resolve(type: SearchServiceProtocol.self)
        _ = container.resolve(type: DeckServiceProtocol.self)
        _ = container.resolve(type: ImageLoadingService.self)
        #expect(container.resolve(type: AnalyticsProtocol.self) as? AnalyticsSpy === analytics)
    }
}
