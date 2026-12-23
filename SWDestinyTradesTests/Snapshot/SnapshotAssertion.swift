//
//  SnapshotAssertion.swift
//  SWDestinyTradesTests
//
//  Created by Diogo Autilio on 11/12/23.
//  Copyright © 2023 Diogo Autilio. All rights reserved.
//

import Foundation
import Testing

/// Enum to represent different snapshot test modes.
enum SnapshotTestMode {
    case record
    case validate
}

/// Captures and validates a snapshot of the specified view or layer.
/// - Parameters:
///   - instance: The view or layer to snapshot. The object must conform to the `Snapshotable` protocol.
///   - named: An optional name for the snapshot, used to identify the reference image. If `nil`, a default name is used.
///   - testMode: Use `.validate` to compare against an existing snapshot or `.record` to create a new reference image.
///   - perPixelTolerance: Per-channel R, G, B, and A tolerance percentage for pixel comparison. The default is `0.02`.
///   - overallTolerance: The percentage of pixels that can differ from the reference image and still be considered identical. The default is `0`.
///   - file: The file path of the test, used to determine the reference image and diff directories. The default is the current file path.
/// - Returns: `true` if the comparison or saving of the reference image succeeds; otherwise, `false`.
@discardableResult
@MainActor
func snapshot(
    _ instance: Snapshotable,
    named: String? = nil,
    testMode: SnapshotTestMode = .validate,
    perPixelTolerance: CGFloat = 0.02,
    overallTolerance: CGFloat = 0,
    file: StaticString = #filePath,
    line: UInt = #line,
    function: String = #function
) -> Bool {
    guard let snapshotObject = instance.snapshotObject else {
        fatalError("Failed unwrapping Snapshot Object")
    }

    let shouldRecord = testMode == .record || SnapshotPathResolver.isEnvironmentRecordingEnabled
    let sanitizedName = SnapshotPathResolver.sanitizedTestName(named, file: file, function: function)
    let result = SnapshotValidator.validateSnapshot(
        snapshotObject,
        snapshot: sanitizedName,
        record: shouldRecord,
        referenceDirectory: SnapshotPathResolver.defaultReferenceDirectory(file),
        imageDiffDirectory: SnapshotPathResolver.defaultDiffDirectory(file),
        perPixelTolerance: perPixelTolerance,
        overallTolerance: overallTolerance,
        filename: file
    )

    #expect(result, "Snapshot should match the reference image.")

    if shouldRecord {
        Issue.record("Snapshot recorded at \(file):\(line) — change testMode to .validate (or disable RECORD_ALL_SNAPSHOTS) before committing.")
    }

    return result
}

private enum SnapshotPathResolver {

    static var isEnvironmentRecordingEnabled: Bool {
        guard let value = ProcessInfo.processInfo.environment["RECORD_ALL_SNAPSHOTS"]?.lowercased() else {
            return false
        }
        return value == "1" || value == "true" || value == "yes"
    }

    static func defaultReferenceDirectory(_ sourceFileName: StaticString) -> String {
        if let environmentReference = ProcessInfo.processInfo.environment["SNAPSHOT_REFERENCE_DIR"] {
            return environmentReference
        }
        return testsRootFolder(sourceFileName) + "/ReferenceImages"
    }

    static func defaultDiffDirectory(_ sourceFileName: StaticString) -> String {
        if let environmentReference = ProcessInfo.processInfo.environment["IMAGE_DIFF_DIR"] {
            return environmentReference
        }
        return testsRootFolder(sourceFileName) + "/FailureDiffs"
    }

    static func testsRootFolder(_ sourceFileName: StaticString) -> String {
        let fileName = String(describing: sourceFileName)
        let pathComponents = fileName.components(separatedBy: "/")

        guard let testPath = pathComponents.first(where: { component in
            ["tests", "specs"].contains { component.lowercased().hasSuffix($0) }
        }), let currentIndex = pathComponents.firstIndex(of: testPath) else {
            fatalError("Could not infer the unit test root folder")
        }

        return pathComponents[0 ... currentIndex].joined(separator: "/")
    }

    static func sanitizedTestName(_ snapshotName: String?, file: StaticString, function: String) -> String {
        var filename: String
        if let snapshotName {
            filename = snapshotName
        } else {
            let fileName = NSString(string: String(describing: file))
            let testCaseName = fileName.lastPathComponent.replacingOccurrences(of: ".\(fileName.pathExtension)", with: "")
            let testMethodName = function.components(separatedBy: "(").first ?? function
            filename = "__\(testCaseName)_\(testMethodName)_"
        }
        let characterSet = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
        return filename.components(separatedBy: characterSet.inverted).joined(separator: "_")
    }
}
