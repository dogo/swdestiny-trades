//
//  SnapshotImageComparator.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 12/12/23.
//  Copyright © 2023 Diogo Autilio. All rights reserved.
//

import CoreGraphics
import UIKit

enum SnapshotComparisonResult {
    case equal
    case differentSizes(reference: CGSize, captured: CGSize)
    case differentPixels(diffPercentage: CGFloat)
    case invalidImage
}

enum SnapshotImageComparator {

    static func compare(
        reference: UIImage,
        captured: UIImage,
        perPixelTolerance: CGFloat,
        overallTolerance: CGFloat
    ) -> SnapshotComparisonResult {
        guard let refCG = reference.cgImage, let capCG = captured.cgImage else {
            return .invalidImage
        }

        let width = refCG.width
        let height = refCG.height
        guard width == capCG.width, height == capCG.height else {
            return .differentSizes(
                reference: CGSize(width: width, height: height),
                captured: CGSize(width: capCG.width, height: capCG.height)
            )
        }

        guard let refBytes = extractRGBABytes(from: refCG),
              let capBytes = extractRGBABytes(from: capCG) else {
            return .invalidImage
        }

        if overallTolerance == 0, perPixelTolerance == 0 {
            return refBytes == capBytes ? .equal : .differentPixels(diffPercentage: 1.0)
        }

        return comparePixelBuffers(
            reference: refBytes,
            captured: capBytes,
            pixelCount: width * height,
            perPixelTolerance: perPixelTolerance,
            overallTolerance: overallTolerance
        )
    }

    static func diffImage(reference: UIImage, captured: UIImage) -> UIImage {
        let size = CGSize(
            width: max(reference.size.width, captured.size.width),
            height: max(reference.size.height, captured.size.height)
        )
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = max(reference.scale, captured.scale)

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let cgContext = context.cgContext
            reference.draw(in: CGRect(origin: .zero, size: reference.size))
            cgContext.setAlpha(0.5)
            cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
            captured.draw(in: CGRect(origin: .zero, size: captured.size))
            cgContext.setBlendMode(.difference)
            cgContext.setFillColor(UIColor.white.cgColor)
            cgContext.fill(CGRect(origin: .zero, size: reference.size))
            cgContext.endTransparencyLayer()
        }
    }

    // MARK: - Private

    private static func extractRGBABytes(from cgImage: CGImage) -> [UInt8]? {
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = width * 4
        let totalBytes = height * bytesPerRow
        guard totalBytes > 0 else {
            return []
        }

        var bytes = [UInt8](repeating: 0, count: totalBytes)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        let drew = bytes.withUnsafeMutableBytes { ptr -> Bool in
            guard let context = CGContext(
                data: ptr.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) else {
                return false
            }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }

        return drew ? bytes : nil
    }

    private static func comparePixelBuffers(
        reference: [UInt8],
        captured: [UInt8],
        pixelCount: Int,
        perPixelTolerance: CGFloat,
        overallTolerance: CGFloat
    ) -> SnapshotComparisonResult {
        var diffPixelCount = 0

        for index in 0 ..< pixelCount {
            let offset = index * 4
            let refRed = reference[offset]
            let refGreen = reference[offset + 1]
            let refBlue = reference[offset + 2]
            let refAlpha = reference[offset + 3]

            let capRed = captured[offset]
            let capGreen = captured[offset + 1]
            let capBlue = captured[offset + 2]
            let capAlpha = captured[offset + 3]

            if refRed == capRed, refGreen == capGreen, refBlue == capBlue, refAlpha == capAlpha {
                continue
            }

            let withinPixelTolerance: Bool = if perPixelTolerance == 0 {
                false
            } else {
                CGFloat(abs(Int(refRed) - Int(capRed))) / 256.0 <= perPixelTolerance &&
                    CGFloat(abs(Int(refGreen) - Int(capGreen))) / 256.0 <= perPixelTolerance &&
                    CGFloat(abs(Int(refBlue) - Int(capBlue))) / 256.0 <= perPixelTolerance &&
                    CGFloat(abs(Int(refAlpha) - Int(capAlpha))) / 256.0 <= perPixelTolerance
            }

            if !withinPixelTolerance {
                diffPixelCount += 1
            }
        }

        let percent = CGFloat(diffPixelCount) / CGFloat(pixelCount)
        return percent > overallTolerance ? .differentPixels(diffPercentage: percent) : .equal
    }
}
