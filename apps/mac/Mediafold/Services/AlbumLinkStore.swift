import Foundation

/// One album's folder. The name is kept to recognize an album that was deleted and made again.
struct AlbumLink: Codable, Equatable, Sendable {
    let albumID: String
    var albumName: String
    var folder: SavedFolder
}

/// Which folder each Photos album is exported to, and the main folder those folders are in.
@MainActor
@Observable
final class AlbumLinkStore {
    private static let linksKey = "albumLinks"
    private static let mainFolderKey = "mainExportFolder"

    /// The linked folders by album ID, as last resolved by `refresh()`: resolving touches the disk, so views
    /// read this instead.
    private(set) var folders: [String: FolderAvailability] = [:]
    private(set) var mainFolder: FolderAvailability?

    @ObservationIgnored private let defaults: UserDefaults
    private var links: [String: AlbumLink] = [:]
    @ObservationIgnored private var savedMainFolder: SavedFolder?
    @ObservationIgnored private var refreshing: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored: [AlbumLink] = Self.read(Self.linksKey, from: defaults) ?? []
        links = Dictionary(stored.map { ($0.albumID, $0) }) { _, last in last }
        savedMainFolder = Self.read(Self.mainFolderKey, from: defaults)
        // Where they last were, until the first `refresh()`. Exporting looks for the folder again anyway.
        folders = links.mapValues { .available(URL(fileURLWithPath: $0.folder.path, isDirectory: true)) }
        mainFolder = savedMainFolder.map { .available(URL(fileURLWithPath: $0.path, isDirectory: true)) }
    }

    var linkedAlbumIDs: Set<String> { Set(links.keys) }

    func link(albumID: String, albumName: String, to folder: URL) {
        links[albumID] = AlbumLink(albumID: albumID, albumName: albumName, folder: SavedFolder(folder))
        folders[albumID] = .available(folder)
        saveLinks()
    }

    func unlink(albumID: String) {
        links[albumID] = nil
        folders[albumID] = nil
        saveLinks()
    }

    func setMainFolder(_ url: URL) {
        savedMainFolder = SavedFolder(url)
        mainFolder = .available(url)
        write(savedMainFolder, to: Self.mainFolderKey)
    }

    /// Looks for every folder again: they may have been moved, or their drive connected or removed. A sleeping
    /// disk can take seconds to answer, so this happens off the main thread, one refresh after another.
    func refresh() async {
        let previous = refreshing
        let task = Task {
            await previous?.value
            await resolveFolders()
        }
        refreshing = task
        await task.value
    }

    private func resolveFolders() async {
        let (links, savedMainFolder) = (links, savedMainFolder)
        let (found, main) = await Task.detached(priority: .userInitiated) {
            (links.mapValues { Self.resolve($0.folder) }, savedMainFolder.map(Self.resolve))
        }.value
        for (id, result) in found { apply(result, toAlbum: id, insteadOf: links[id]) }
        // Another folder chosen meanwhile stays.
        guard let main, self.savedMainFolder == savedMainFolder else { return }
        mainFolder = main.availability
        guard main.folder != savedMainFolder else { return }
        self.savedMainFolder = main.folder
        write(main.folder, to: Self.mainFolderKey)
    }

    /// The album's folder, looked for right now; nil when it has none.
    func resolveFolder(forAlbum albumID: String) async -> FolderAvailability? {
        guard let link = links[albumID] else { return nil }
        let result = await Task.detached(priority: .userInitiated) { Self.resolve(link.folder) }.value
        apply(result, toAlbum: albumID, insteadOf: link)
        return folders[albumID]
    }

    /// Unless the album was linked again or unlinked while the disk was answering.
    private func apply(_ result: Resolved, toAlbum albumID: String, insteadOf link: AlbumLink?) {
        guard let link, links[albumID]?.folder == link.folder else { return }
        folders[albumID] = result.availability
        guard result.folder != link.folder else { return }
        links[albumID]?.folder = result.folder
        saveLinks()
    }

    private struct Resolved: Sendable {
        let folder: SavedFolder
        let availability: FolderAvailability
    }

    private nonisolated static func resolve(_ folder: SavedFolder) -> Resolved {
        var folder = folder
        let availability = folder.resolve()
        return Resolved(folder: folder, availability: availability)
    }

    /// Keeps the saved names current when albums are renamed in Photos.
    func updateNames(_ albums: [PhotoAlbum]) {
        let before = links
        for album in albums where links[album.id] != nil {
            links[album.id]?.albumName = album.name
        }
        if links != before { saveLinks() }
    }

    /// The link of an album that no longer exists but had this name.
    func orphanedLink(albumNamed name: String, existingIDs: Set<String>) -> AlbumLink? {
        let key = AlbumFolderIndex.key(name)
        return links.values
            .filter { !existingIDs.contains($0.albumID) && AlbumFolderIndex.key($0.albumName) == key }
            .min { $0.albumID < $1.albumID }
    }

    private func saveLinks() {
        write(links.values.sorted { $0.albumID < $1.albumID }, to: Self.linksKey)
    }

    private func write(_ value: some Encodable, to key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func read<Value: Decodable>(_ key: String, from defaults: UserDefaults) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}
