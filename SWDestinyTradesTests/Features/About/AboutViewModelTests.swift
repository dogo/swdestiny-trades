//
//  AboutViewModelTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 14/03/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Foundation
import Testing

@testable import SWDestinyTrades

@MainActor
final class AboutViewModelTests {

    private var sut: AboutViewModel!
    private var coordinatorMock: NavigationCoordinatorMock!

    init() {
        coordinatorMock = NavigationCoordinatorMock()
        sut = AboutViewModel()
    }

    isolated deinit {
        sut = nil
        coordinatorMock = nil
    }

    @Test
    func openWebsiteNavigatesToWebview() throws {
        sut.openWebsite(using: coordinatorMock)

        let expectedURL = try #require(URL(string: L10n.swdestinydbWebsite))
        #expect(coordinatorMock.didNavigate(to: .webview(url: expectedURL)))
    }

    @Test
    func openWebsiteNavigatesOnce() throws {
        sut.openWebsite(using: coordinatorMock)

        let expectedURL = try #require(URL(string: L10n.swdestinydbWebsite))
        #expect(coordinatorMock.navigationCallCount(to: .webview(url: expectedURL)) == 1)
    }

    @Test
    func openPrivacyPolicyNavigatesToThePublishedPolicy() throws {
        sut.openPrivacyPolicy(using: coordinatorMock)

        let expectedURL = try #require(URL(string: "https://dogo.github.io/swdestiny-trades/privacy-policy"))
        #expect(coordinatorMock.didNavigate(to: .webview(url: expectedURL)))
    }
}
