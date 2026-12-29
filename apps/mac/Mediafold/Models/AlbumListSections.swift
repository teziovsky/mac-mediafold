import Foundation

/// The folders that have an unlinked album's name.
enum FolderSuggestion: Equatable, Sendable {
    case none
    case one(URL)
    case several([URL])

    init(_ folders: [URL]) {
        switch folders.count {
        case 0: self = .none
        case 1: self = .one(folders[0])
        default: self = .several(folders)
        }
    }
}

/// The album list of Export iCloud Photos: albums with a folder, then those without one.
struct AlbumListSections {
    struct Row: Identifiable {
        let album: PhotoAlbum
        /// The linked folder; nil when the album has none.
        let folder: FolderAvailability?
        let suggestion: FolderSuggestion
        /// The export that is waiting or running now.
        let job: ExportJob?

        var id: String { album.id }
    }

    let linked: [Row]
    let unlinked: [Row]

    /// The albums that Organize Linked Albums adds to the queue.
    var ready: [PhotoAlbum] {
        linked.filter { $0.folder?.url != nil && $0.job == nil }.map(\.album)
    }

    /// The albums whose folder is certain enough to link without asking.
    var singleMatches: [(PhotoAlbum, URL)] {
        unlinked.compactMap { row in
            guard case let .one(folder) = row.suggestion, row.job == nil else { return nil }
            return (row.album, folder)
        }
    }

    static func make(
        albums: [PhotoAlbum], folders: [String: FolderAvailability],
        suggestions: [String: FolderSuggestion], jobs: [ExportJob]
    ) -> AlbumListSections {
        let active = Dictionary(jobs.filter(\.isActive).map { ($0.album.id, $0) }) { first, _ in first }
        let rows = albums.map {
            Row(album: $0, folder: folders[$0.id], suggestion: suggestions[$0.id] ?? .none, job: active[$0.id])
        }
        return AlbumListSections(
            linked: rows.filter { $0.folder != nil }, unlinked: rows.filter { $0.folder == nil }
        )
    }

    /// How a suggested folder is shown: from the main folder's name down, else the whole path.
    static func path(of folder: URL, below mainFolder: URL?) -> String {
        guard let mainFolder, (folder.path + "/").hasPrefix(mainFolder.path + "/") else {
            return AppText.path(folder.path)
        }
        return mainFolder.lastPathComponent + folder.path.dropFirst(mainFolder.path.count)
    }
}
