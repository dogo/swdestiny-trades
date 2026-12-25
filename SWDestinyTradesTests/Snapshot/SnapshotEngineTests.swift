//
//  SnapshotEngineTests.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 25/12/26.
//  Copyright © 2026 Diogo Autilio. All rights reserved.
//

import CoreGraphics
import Foundation
import Testing
import UIKit

@MainActor
struct SnapshotEngineTests {

    @Test
    func comparatorHandlesTolerancesSizesAndWideColor() {
        let size = CGSize(width: 10, height: 10)
        let widerSize = CGSize(width: 12, height: 10)
        let base = makeSolidImage(color: UIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1), size: size)
        let slightlyOff = makeSolidImage(color: UIColor(red: 0.51, green: 0.5, blue: 0.5, alpha: 1), size: size)
        let wider = makeSolidImage(color: .gray, size: widerSize)
        let extended = makeSolidImage(
            color: UIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1),
            size: size,
            preferredRange: .extended
        )

        #expect(compare(base, base) == .equal)
        #expect(compare(base, wider) == .differentSizes(reference: size, captured: widerSize))
        #expect(compare(base, slightlyOff) != .equal)
        #expect(compare(base, slightlyOff, perPixel: 0.02) == .equal)
        #expect(compare(base, extended, perPixel: 0.01) == .equal)
        #expect(SnapshotImageComparator.diffImage(reference: base, captured: wider).size == widerSize)
    }

    @Test
    func overallToleranceIncludesExactBoundary() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { $0 < 5 ? [255, 0, 0, 255] : [0, 0, 0, 255] }

        #expect(compare(reference, captured, overall: 0.10) == .equal)
        #expect(compare(reference, captured, overall: 0.05) == .equal)
        #expect(compare(reference, captured, overall: 0.04) == .differentPixels(diffPercentage: 0.05))
    }

    @Test
    func overallToleranceReportsFirstExcessPixel() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { $0 < 50 ? [255, 0, 0, 255] : [0, 0, 0, 255] }

        #expect(compare(reference, captured, overall: 0.10) == .differentPixels(diffPercentage: 0.11))
        #expect(compare(reference, captured, overall: 0.29) == .differentPixels(diffPercentage: 0.30))
    }

    @Test
    func zeroPerPixelToleranceCountsSingleChannelSteps() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { $0 >= 96 ? [0, 1, 0, 255] : [0, 0, 0, 255] }

        #expect(compare(reference, captured, overall: 0.04) == .equal)
        #expect(compare(reference, captured, overall: 0.03) == .differentPixels(diffPercentage: 0.04))
    }

    @Test
    func overallToleranceCountsOnlyPixelsOutsidePerPixelTolerance() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { index in
            if index < 20 {
                return [2, 0, 0, 255]
            }
            return index < 25 ? [255, 0, 0, 255] : [0, 0, 0, 255]
        }

        #expect(compare(reference, captured, perPixel: 0.01, overall: 0.05) == .equal)
        #expect(compare(reference, captured, perPixel: 0.01, overall: 0.04) == .differentPixels(diffPercentage: 0.05))
        #expect(compare(reference, captured, overall: 0.05) == .differentPixels(diffPercentage: 0.06))
    }

    @Test
    func identicalImagesMatchWithAndWithoutTolerances() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage()

        #expect(compare(reference, captured) == .equal)
        #expect(compare(reference, captured, perPixel: 0.02) == .equal)
        #expect(compare(reference, captured, overall: 0.1) == .equal)
        #expect(compare(reference, captured, perPixel: 0.05, overall: 0.1) == .equal)
    }

    @Test
    func zeroTolerancesReportFullMismatchForOnePixel() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { $0 == 99 ? [0, 0, 1, 255] : [0, 0, 0, 255] }

        #expect(compare(reference, captured) == .differentPixels(diffPercentage: 1.0))
    }

    @Test
    func perPixelToleranceIncludesExactBoundaryForEveryChannel() throws {
        let reference = try makeRGBAImage()
        let tolerance = CGFloat(2) / 256
        let atLimit = try makeRGBAImage { _ in [2, 2, 2, 253] }
        #expect(compare(reference, atLimit, perPixel: tolerance) == .equal)
        #expect(compare(reference, atLimit, perPixel: tolerance.nextDown) == .differentPixels(diffPercentage: 0.01))

        let overLimit: [RGBA] = [[3, 0, 0, 255], [0, 3, 0, 255], [0, 0, 3, 255], [0, 0, 0, 252]]
        for pixel in overLimit {
            let captured = try makeRGBAImage { _ in pixel }
            #expect(compare(reference, captured, perPixel: tolerance) == .differentPixels(diffPercentage: 0.01))
        }
    }

    @Test
    func perPixelToleranceExtremesAndInvalidImage() throws {
        let reference = try makeRGBAImage()
        let captured = try makeRGBAImage { _ in [255, 255, 255, 255] }

        #expect(compare(reference, captured, perPixel: 1) == .equal)
        #expect(compare(reference, captured, perPixel: .infinity) == .equal)
        #expect(compare(reference, captured, perPixel: .nan) == .differentPixels(diffPercentage: 0.01))
        #expect(compare(reference, captured, perPixel: -1) == .differentPixels(diffPercentage: 0.01))
        #expect(compare(reference, UIImage(), perPixel: 1) == .invalidImage)
    }

    @Test(arguments: [(1, 1), (3, 3), (7, 5)])
    func oddPixelCountsIncludeTheLastPixel(width: Int, height: Int) throws {
        let count = width * height
        let fraction = 1 / CGFloat(count)
        let reference = try makeRGBAImage(width: width, height: height)
        let captured = try makeRGBAImage(width: width, height: height) {
            $0 == count - 1 ? [0, 0, 1, 255] : [0, 0, 0, 255]
        }

        #expect(compare(reference, reference) == .equal)
        #expect(compare(reference, captured, perPixel: 1 / 256) == .equal)
        #expect(compare(reference, captured, overall: fraction) == .equal)
        #expect(compare(reference, captured, overall: fraction.nextDown) == .differentPixels(diffPercentage: fraction))
    }

    @Test
    func firstExcessPixelInPair() throws {
        let reference = try makeRGBAImage(width: 3, height: 3)
        let captured = try makeRGBAImage(width: 3, height: 3) { $0 < 4 ? [1, 0, 0, 255] : [0, 0, 0, 255] }
        #expect(compare(reference, captured, overall: 2 / 9) == .differentPixels(diffPercentage: 3 / 9))
    }

    @Test
    func chunkBoundariesAndScatteredDifferences() throws {
        let reference = try makeRGBAImage(width: 17, height: 17)
        let singles = [31, 32, 63, 64, 127, 128, 255, 256, 288].map { [$0] }
        for indices in singles + [[62, 63, 64, 65], [0, 100, 200]] {
            let captured = try makeRGBAImage(width: 17, height: 17) {
                indices.contains($0) ? [0, 1, 0, 255] : [0, 0, 0, 255]
            }
            let expected: CGFloat = indices.count == 1 ? 1 / 289 : 3 / 289
            let threshold: CGFloat = indices.count == 1 ? 0.001 : 2 / 289
            #expect(compare(reference, captured, overall: CGFloat(indices.count) / 289) == .equal)
            #expect(compare(reference, captured, overall: threshold) == .differentPixels(diffPercentage: expected))
        }
    }

    @Test
    func fileNameNormalization() {
        let device = SnapshotDeviceContext(
            model: "iPhone",
            osVersion: "27.2",
            screenSize: CGSize(width: 402, height: 874),
            screenScale: 3
        )

        let scaled = SnapshotValidator.buildFileName(
            snapshot: "snap",
            identifier: nil,
            isDeviceAgnostic: false,
            shouldIgnoreScale: false,
            device: device
        )
        #expect(scaled == "snap@3x.png")

        let unscaled = SnapshotValidator.buildFileName(
            snapshot: "my.snap",
            identifier: "id",
            isDeviceAgnostic: false,
            shouldIgnoreScale: true,
            device: device
        )
        #expect(unscaled == "my.snap_id.png")

        let agnostic = SnapshotValidator.buildFileName(
            snapshot: "custom",
            identifier: "suite",
            isDeviceAgnostic: true,
            shouldIgnoreScale: false,
            device: device
        )
        #expect(agnostic == "custom_suite_iPhone_27_2_402x874@3x.png")
    }

    @Test
    func validatorSavesFailureDiffArtifacts() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let refDir = tempDir.appendingPathComponent("ref")
        let diffDir = tempDir.appendingPathComponent("diff")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        view.backgroundColor = .orange

        let recorded = SnapshotValidator.validateSnapshot(
            view,
            snapshot: "mismatch",
            record: true,
            referenceDirectory: refDir.path,
            imageDiffDirectory: diffDir.path,
            perPixelTolerance: 0,
            overallTolerance: 0,
            filename: "DiffSuite.swift"
        )
        #expect(recorded)

        view.backgroundColor = .blue
        var verified = true
        withKnownIssue("Expected snapshot mismatch to record an issue") {
            verified = SnapshotValidator.validateSnapshot(
                view,
                snapshot: "mismatch",
                record: false,
                referenceDirectory: refDir.path,
                imageDiffDirectory: diffDir.path,
                perPixelTolerance: 0,
                overallTolerance: 0,
                filename: "DiffSuite.swift"
            )
        }
        #expect(verified == false)

        let files = try FileManager.default.contentsOfDirectory(
            atPath: diffDir.appendingPathComponent("DiffSuite").path
        )
        #expect(files.contains { $0.hasPrefix("reference_mismatch") })
        #expect(files.contains { $0.hasPrefix("failed_mismatch") })
        #expect(files.contains { $0.hasPrefix("diff_mismatch") })
    }
}

// MARK: - Helpers

private typealias RGBA = SIMD4<UInt8>

private func compare(
    _ reference: UIImage,
    _ captured: UIImage,
    perPixel: CGFloat = 0,
    overall: CGFloat = 0
) -> SnapshotComparisonResult {
    SnapshotImageComparator.compare(
        reference: reference,
        captured: captured,
        perPixelTolerance: perPixel,
        overallTolerance: overall
    )
}

@MainActor
private func makeSolidImage(
    color: UIColor,
    size: CGSize,
    preferredRange: UIGraphicsImageRendererFormat.Range = .standard
) -> UIImage {
    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1
    format.opaque = true
    format.preferredRange = preferredRange
    return UIGraphicsImageRenderer(size: size, format: format).image { context in
        color.setFill()
        context.fill(CGRect(origin: .zero, size: size))
    }
}

/// Specify premultiplied bytes to avoid UIColor rounding. By default each pixel represents one percent.
private func makeRGBAImage(
    width: Int = 10,
    height: Int = 10,
    _ pixel: (Int) -> RGBA = { _ in [0, 0, 0, 255] }
) throws -> UIImage {
    let pixels = (0 ..< (width * height)).map(pixel)
    let data = pixels.withUnsafeBytes { Data($0) }
    let provider = try #require(CGDataProvider(data: data as CFData))
    let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let image = try #require(CGImage(
        width: width,
        height: height,
        bitsPerComponent: 8,
        bitsPerPixel: 32,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider,
        decode: nil,
        shouldInterpolate: false,
        intent: .defaultIntent
    ))
    return UIImage(cgImage: image)
}
