import Foundation

/// How the export of one album ended.
struct AlbumExportResult: Sendable {
    let progress: OrganizeProgress
    var failures: [OrganizeFailure] = []
    var destinationAlbumTitle: String?
    /// Why the album as a whole could not be exported.
    var error: String?
}

/// One album in the export queue.
struct ExportJob: Identifiable {
    enum State: Equatable {
        case waiting
        case exporting
        /// Cancelled, but the item being written has to finish first.
        case stopping
        case finished
        case cancelled
        case failed(String)
    }

    let id = UUID()
    let album: PhotoAlbum
    let folder: URL
    /// Albums added while others were still exporting share a run, and one progress ring.
    let run: Int
    var state: State = .waiting
    var progress: OrganizeProgress?
    var failures: [OrganizeFailure] = []
    var destinationAlbumTitle: String?
    var startedAt: Date?

    var isActive: Bool {
        switch state {
        case .waiting, .exporting, .stopping: true
        case .finished, .cancelled, .failed: false
        }
    }

    var hasIssues: Bool {
        if case .failed = state { return true }
        return !failures.isEmpty
    }

    static func folderUnavailable(_ folder: URL) -> String {
        L("The folder “\(folder.lastPathComponent)” is not available. Connect the drive or choose another folder.")
    }

    /// Items to count in the ring: what the album has, or what it got to when it ended early.
    var itemCount: Int {
        isActive ? progress?.total ?? album.mediaCount : progress?.current ?? 0
    }
}
