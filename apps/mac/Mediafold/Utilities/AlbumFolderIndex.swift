import Foundation

/// The folders below the main export folder, found by album name.
struct AlbumFolderIndex: Sendable {
    private let foldersByKey: [String: [URL]]

    /// Reads the whole folder tree, so call it off the main thread. Year folders and the video folder
    /// hold organized files and are never an album's folder, nor is anything inside them. Cancelling the task
    /// stops it with what it has found.
    static func build(root: URL, videoFolderName: String) -> AlbumFolderIndex {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return AlbumFolderIndex(foldersByKey: [:]) }

        let videoFolder = key(videoFolderName)
        var folders: [String: [URL]] = [:]
        for case let url as URL in enumerator {
            if Task.isCancelled { break }
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isDirectory == true,
                  values.isSymbolicLink != true else { continue }
            let name = url.lastPathComponent
            let key = key(name)
            guard values.isPackage != true, key != videoFolder,
                  !LocalMediaOrganizationPlanner.isYearDirectory(name) else {
                enumerator.skipDescendants()
                continue
            }
            if !key.isEmpty { folders[key, default: []].append(url) }
        }
        return AlbumFolderIndex(foldersByKey: folders.mapValues { $0.sorted { $0.path < $1.path } })
    }

    func matches(albumNamed name: String) -> [URL] {
        foldersByKey[Self.key(name)] ?? []
    }

    /// What names are compared by: case, diacritics and the choice between spaces, `_` and `-` don't count.
    static func key(_ name: String) -> String {
        LocalMediaListFilter.fold(name.precomposedStringWithCanonicalMapping)
            .split { $0.isWhitespace || $0 == "_" || $0 == "-" }
            .joined(separator: " ")
    }
}
