import Foundation

/// One unit whose names are already taken on the drive: compare it, then do what the owner decided.
extension ExternalDriveMover {
    static var changedSinceComparisonMessage: String {
        L("Changed since the comparison. Compare the files again.")
    }

    /// Reads both sides without changing anything. Contents are read only when the sizes match.
    func compare(_ unit: ExternalDriveUnit, sourceRoot: URL, destinationRoot: URL)
        -> Result<ExternalDriveComparison, ExternalDriveCompareFailure> {
        var sources: [String: FileMetadataFingerprint] = [:]
        var destinations: [String: FileMetadataFingerprint] = [:]
        var differences: [MetadataDifference] = []
        var isDifferent = false
        for path in unit.relativePaths {
            let source = sourceRoot.appendingPathComponent(path)
            let destination = destinationRoot.appendingPathComponent(path)
            do {
                if try ExternalDriveMoverFileSystem.isSameFile(source, destination) {
                    return .failure(.init(message: L("\(path) on the drive is the original itself, not a copy.")))
                }
                guard let resolution = FileMetadataFingerprint.timeResolution(
                    forVolumeOf: destination.deletingLastPathComponent()) else {
                    return .failure(.init(message: L("Couldn't read the drive's file system")))
                }
                var before = try FileMetadataFingerprint.read(source, includeContent: false)
                var after = try FileMetadataFingerprint.read(destination, includeContent: false)
                if before.size == after.size, !isDifferent {
                    before = try .read(source, includeContent: true)
                    after = try .read(destination, includeContent: true)
                }
                (sources[path], destinations[path]) = (before, after)
                isDifferent = isDifferent || before.size != after.size || before.contentDigest != after.contentDigest
                differences += FileMetadataFingerprint.differences(
                    source: before, destination: after, resolution: resolution)
            } catch {
                return .failure(.init(
                    message: L("Couldn't compare \(path) with the drive: \(error.localizedDescription)")))
            }
        }
        guard let newPaths = Self.freePaths(for: unit, sourceRoot: sourceRoot, destinationRoot: destinationRoot) else {
            return .failure(.init(message: L("Couldn't find a free name on the drive.")))
        }
        let verdict: ExternalDriveComparison.Verdict =
            isDifferent ? .different : differences.isEmpty ? .identical : .sameContent(differences)
        return .success(ExternalDriveComparison(
            unit: unit, verdict: verdict, sourceFingerprints: sources, destinationFingerprints: destinations,
            newPaths: newPaths))
    }

    /// Trashes the originals the owner compared, whatever the verdict, if both sides are still what they saw.
    func trashOriginal(_ comparison: ExternalDriveComparison, sourceRoot: URL, destinationRoot: URL,
                       destinationDevice: dev_t?) -> ExternalDriveUnitOutcome {
        guard isPinnedVolume(destinationRoot, destinationDevice) else { return .destinationUnavailable }
        let sides = [(sourceRoot, comparison.sourceFingerprints), (destinationRoot, comparison.destinationFingerprints)]
        for (root, fingerprints) in sides {
            for path in comparison.unit.relativePaths {
                guard let compared = fingerprints[path],
                      let current = try? FileMetadataFingerprint.read(
                        root.appendingPathComponent(path), includeContent: false),
                      Self.sameAsChecked(current, compared) else {
                    return .failed(Self.changedSinceComparisonMessage)
                }
            }
        }
        var failure: String?
        for path in comparison.unit.relativePaths {
            do {
                try trash(sourceRoot.appendingPathComponent(path))
            } catch {
                log("\(path): couldn't move the original to the Trash: \(error.localizedDescription)")
                failure = failure ?? error.localizedDescription
            }
        }
        if let failure { return .failed(L("The original couldn't be moved to the Trash: \(failure)")) }
        return .trashedOriginal
    }

    /// The first number that gives every file of the unit a name free in both folders, e.g. "a (1).jpg":
    /// a name used in the source folder would be in the way of that file's own move.
    private static func freePaths(for unit: ExternalDriveUnit, sourceRoot: URL, destinationRoot: URL)
        -> [String: String]? {
        for number in 1...9_999 {
            let paths = unit.relativePaths.map { numbered($0, number) }
            let isFree = paths.allSatisfy { path in
                [sourceRoot, destinationRoot].allSatisfy {
                    ExternalDriveMoverFileSystem.entryExists($0.appendingPathComponent(path)) == .success(false)
                }
            }
            if isFree { return Dictionary(uniqueKeysWithValues: zip(unit.relativePaths, paths)) }
        }
        return nil
    }

    private static func numbered(_ path: String, _ number: Int) -> String {
        let fileExtension = (path as NSString).pathExtension
        let base = (path as NSString).deletingPathExtension
        return fileExtension.isEmpty ? "\(base) (\(number))" : "\(base) (\(number)).\(fileExtension)"
    }
}
