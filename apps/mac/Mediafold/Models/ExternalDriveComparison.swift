import Foundation

/// An original next to the file with its name on the drive (a Live Photo's two files together).
struct ExternalDriveComparison: Sendable, Equatable {
    enum Verdict: Sendable, Equatable {
        case identical
        /// The same bytes, but these details of the files differ: dates, tags or flags.
        case sameContent([MetadataDifference])
        case different
    }

    let unit: ExternalDriveUnit
    let verdict: Verdict
    /// Both sides as compared. A file that changed since then is not touched.
    let sourceFingerprints: [String: FileMetadataFingerprint]
    let destinationFingerprints: [String: FileMetadataFingerprint]
    /// Where each file goes when it moves with a new name, by its current path.
    let newPaths: [String: String]

    var newPath: String { newPaths[unit.id] ?? unit.id }
}

struct ExternalDriveCompareFailure: Error, Equatable {
    let message: String
}

/// What the owner decided after looking at both files.
enum ExternalDriveCompareAction: Sendable, Equatable {
    /// The drive's file stays, the original goes to the Trash.
    case trashOriginal
    /// Both stay on the drive, the original's copy under a free name.
    case moveWithNewName
}

enum ExternalDriveCompareResult: Equatable {
    case done
    case cancelled
    case failed(String)
}
