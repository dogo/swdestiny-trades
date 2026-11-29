//
//  CameraSessionTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 29/11/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import Testing

@testable import SWDestinyTrades

final class CameraSessionTests {

    @Test
    func start_withoutACamera_leavesTheSessionStopped() async {
        let session = CameraSession { _ in }

        await session.start()

        #expect(!session.captureSession.isRunning)
    }
}
