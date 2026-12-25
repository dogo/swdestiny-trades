//
//  SnapshotComparable.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 12/12/23.
//  Copyright © 2023 Diogo Autilio. All rights reserved.
//

import CoreGraphics
import Foundation
import Testing
import UIKit

@MainActor
protocol Snapshotable {
    var snapshotObject: UIView? { get }
}

extension UIViewController: Snapshotable {
    var snapshotObject: UIView? {
        beginAppearanceTransition(true, animated: false)
        endAppearanceTransition()
        return view
    }
}

extension UIView: Snapshotable {
    var snapshotObject: UIView? {
        return self
    }
}

struct SnapshotDeviceContext: Sendable {
    let model: String
    let osVersion: String
    let screenSize: CGSize
    let screenScale: CGFloat

    @MainActor
    static var current: Self {
        Self(
            model: UIDevice.current.model,
            osVersion: UIDevice.current.systemVersion,
            screenSize: UIScreen.main.bounds.size,
            screenScale: UIScreen.main.scale
        )
    }
}

enum SnapshotValidator {

    private struct FailureContext {
        let message: String
        let referenceImage: UIImage
        let capturedImage: UIImage
        let snapshot: String
        let imageDiffDirectory: String
        let folderName: String
        let imageFileName: String
    }

    // swiftlint:disable function_parameter_count
    /// Validates or records a snapshot of the specified `UIView` or `CALayer` against a reference image.
    @MainActor
    static func validateSnapshot(
        _ instance: AnyObject,
        isDeviceAgnostic: Bool = false,
        usesDrawRect: Bool = false,
        snapshot: String,
        record: Bool,
        referenceDirectory: String,
        imageDiffDirectory: String,
        perPixelTolerance: CGFloat = 0.02,
        overallTolerance: CGFloat = 0,
        filename: StaticString,
        identifier: String? = nil,
        shouldIgnoreScale: Bool = false
    ) -> Bool {
        let folderName = parseFilename(filename: filename)
        let imageFileName = buildFileName(
            snapshot: snapshot,
            identifier: identifier,
            isDeviceAgnostic: isDeviceAgnostic,
            shouldIgnoreScale: shouldIgnoreScale
        )
        let referencePath = buildPath(directory: referenceDirectory, folder: folderName, fileName: imageFileName)

        guard let capturedImage = render(instance, usesDrawRect: usesDrawRect) else {
            Issue.record("Snapshot rendering failed for '\(snapshot)' (invalid or zero-sized view/layer).")
            return false
        }

        if record {
            return recordSnapshot(capturedImage, to: referencePath, snapshot: snapshot)
        }

        guard let referenceImage = UIImage(contentsOfFile: referencePath) else {
            attach(image: capturedImage, named: "Captured_\(snapshot)")
            Issue.record("Reference snapshot not found at '\(referencePath)'. Run with testMode: .record (or RECORD_ALL_SNAPSHOTS=1) to record it.")
            return false
        }

        let comparison = SnapshotImageComparator.compare(
            reference: referenceImage,
            captured: capturedImage,
            perPixelTolerance: perPixelTolerance,
            overallTolerance: overallTolerance
        )

        switch comparison {
        case .equal:
            attach(image: referenceImage, named: "Reference_\(snapshot)")
            return true

        case let .differentSizes(refSize, capSize):
            let refDims = "\(Int(refSize.width))x\(Int(refSize.height))px"
            let capDims = "\(Int(capSize.width))x\(Int(capSize.height))px"
            let message = "Snapshot '\(snapshot)' sizes differ (reference: \(refDims), captured: \(capDims))."
            handleFailure(FailureContext(
                message: message,
                referenceImage: referenceImage,
                capturedImage: capturedImage,
                snapshot: snapshot,
                imageDiffDirectory: imageDiffDirectory,
                folderName: folderName,
                imageFileName: imageFileName
            ))
            return false

        case let .differentPixels(diffPercentage):
            let percentText = diffPercentage < 0.0001
                ? "<0.01%"
                : String(format: "%.2f%%", diffPercentage * 100)
            let message = if perPixelTolerance == 0, overallTolerance == 0 {
                "Snapshot '\(snapshot)' does not match reference."
            } else {
                "Snapshot '\(snapshot)' does not match reference (exceeded tolerance at \(percentText) differing pixels)."
            }
            handleFailure(FailureContext(
                message: message,
                referenceImage: referenceImage,
                capturedImage: capturedImage,
                snapshot: snapshot,
                imageDiffDirectory: imageDiffDirectory,
                folderName: folderName,
                imageFileName: imageFileName
            ))
            return false

        case .invalidImage:
            attach(image: referenceImage, named: "Reference_\(snapshot)")
            attach(image: capturedImage, named: "Captured_\(snapshot)")
            Issue.record("Snapshot comparison failed for '\(snapshot)': unable to decode CGImage.")
            return false
        }
    }

    // swiftlint:enable function_parameter_count

    // MARK: - Recording & Failure Artifacts

    @MainActor
    private static func recordSnapshot(_ image: UIImage, to path: String, snapshot: String) -> Bool {
        attach(image: image, named: "Recorded_\(snapshot)")
        do {
            try savePNG(image, to: path)
            return true
        } catch {
            Issue.record("Failed to record snapshot '\(snapshot)' at '\(path)': \(error)")
            return false
        }
    }

    @MainActor
    private static func handleFailure(_ context: FailureContext) {
        let diff = SnapshotImageComparator.diffImage(
            reference: context.referenceImage,
            captured: context.capturedImage
        )

        let refPath = buildPath(
            directory: context.imageDiffDirectory,
            folder: context.folderName,
            fileName: "reference_\(context.imageFileName)"
        )
        let failedPath = buildPath(
            directory: context.imageDiffDirectory,
            folder: context.folderName,
            fileName: "failed_\(context.imageFileName)"
        )
        let diffPath = buildPath(
            directory: context.imageDiffDirectory,
            folder: context.folderName,
            fileName: "diff_\(context.imageFileName)"
        )

        try? savePNG(context.referenceImage, to: refPath)
        try? savePNG(context.capturedImage, to: failedPath)
        try? savePNG(diff, to: diffPath)

        Issue.record("\(context.message) Diff saved at: \(diffPath)")
        attach(image: context.referenceImage, named: "Reference_\(context.snapshot)")
        attach(image: context.capturedImage, named: "Captured_\(context.snapshot)")
        attach(image: diff, named: "Diffed_\(context.snapshot)")
    }

    @MainActor
    private static func attach(image: UIImage, named name: String) {
        Attachment.record(image, named: name, as: .png)
    }

    // MARK: - Rendering

    @MainActor
    private static func render(_ instance: AnyObject, usesDrawRect: Bool) -> UIImage? {
        if let view = instance as? UIView {
            return usesDrawRect ? renderViewHierarchy(view) : renderLayer(view.layer, layoutView: view)
        }
        if let layer = instance as? CALayer {
            return renderLayer(layer, layoutView: nil)
        }
        return nil
    }

    @MainActor
    private static func renderLayer(_ layer: CALayer, layoutView: UIView?) -> UIImage? {
        layoutView?.layoutIfNeeded()
        layer.layoutIfNeeded()

        let bounds = layer.bounds
        guard bounds.width > 0, bounds.height > 0 else {
            return nil
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.preferredRange = .standard
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)
        return renderer.image { context in
            context.cgContext.saveGState()
            layer.render(in: context.cgContext)
            context.cgContext.restoreGState()
        }
    }

    @MainActor
    private static func renderViewHierarchy(_ view: UIView) -> UIImage? {
        var temporaryWindow: UIWindow?
        var shouldRemoveFromSuperview = false

        if !(view is UIWindow), view.window == nil {
            if let keyWindow = activeKeyWindow() {
                keyWindow.addSubview(view)
                shouldRemoveFromSuperview = true
            } else {
                let frame = view.bounds.isEmpty ? UIScreen.main.bounds : view.bounds
                let window = UIWindow(frame: frame)
                let rootVC = UIViewController()
                rootVC.view.backgroundColor = .clear
                rootVC.view.addSubview(view)
                window.rootViewController = rootVC
                window.makeKeyAndVisible()
                temporaryWindow = window
                shouldRemoveFromSuperview = true
            }
        }

        defer {
            if shouldRemoveFromSuperview {
                view.removeFromSuperview()
            }
            temporaryWindow?.isHidden = true
            temporaryWindow = nil
        }

        view.layoutIfNeeded()

        let bounds = view.bounds
        guard bounds.width > 0, bounds.height > 0 else {
            return nil
        }

        let format = UIGraphicsImageRendererFormat.default()
        format.preferredRange = .standard
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)
        return renderer.image { _ in
            view.drawHierarchy(in: bounds, afterScreenUpdates: true)
        }
    }

    @MainActor
    private static func activeKeyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }
}

// MARK: - Paths & I/O

@MainActor
extension SnapshotValidator {

    static func buildFileName(
        snapshot: String,
        identifier: String?,
        isDeviceAgnostic: Bool,
        shouldIgnoreScale: Bool,
        device: SnapshotDeviceContext = .current
    ) -> String {
        var name = snapshot
        if let identifier, !identifier.isEmpty {
            name += "_\(identifier)"
        }

        if isDeviceAgnostic {
            let width = Int(device.screenSize.width.rounded())
            let height = Int(device.screenSize.height.rounded())
            name += "_\(device.model)_\(device.osVersion)_\(width)x\(height)"
            name = normalizeFileName(name)
            name += "@\(Int(device.screenScale.rounded()))x"
        } else if !shouldIgnoreScale {
            name = normalizeFileName(name)
            name += "@\(Int(device.screenScale.rounded()))x"
        }

        return "\(name).png"
    }
}

private extension SnapshotValidator {

    static func savePNG(_ image: UIImage, to path: String) throws {
        guard let pngData = image.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }
        let directory = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        try pngData.write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    static func buildPath(directory: String, folder: String, fileName: String) -> String {
        let folderPath = (directory as NSString).appendingPathComponent(folder)
        return (folderPath as NSString).appendingPathComponent(fileName)
    }

    static func normalizeFileName(_ name: String) -> String {
        var invalidCharacters = CharacterSet.whitespaces
        invalidCharacters.formUnion(.punctuationCharacters)
        return name.components(separatedBy: invalidCharacters).joined(separator: "_")
    }

    static func parseFilename(filename: StaticString) -> String {
        let nsName = NSString(string: String(describing: filename))
        let fileExtension = ".\(nsName.pathExtension)"
        return nsName.lastPathComponent.replacingOccurrences(of: fileExtension, with: "")
    }
}
