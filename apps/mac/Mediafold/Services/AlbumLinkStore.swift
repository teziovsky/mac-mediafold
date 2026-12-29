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

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored: [AlbumLink] = Self.read(Self.linksKey, from: defaults) ?? []
        links = Dictionary(stored.map { ($0.albumID, $0) }) { _, last in last }
        savedMainFolder = Self.read(Self.mainFolderKey, from: defaults)
        refresh()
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

    /// Looks for every folder again: they may have been moved, or their drive connected or removed.
    func refresh() {
        let before = links
        for id in links.keys {
            folders[id] = links[id]?.folder.resolve()
        }
        if links != before { saveLinks() }

        let mainFolderBefore = savedMainFolder
        mainFolder = savedMainFolder?.resolve()
        if savedMainFolder != mainFolderBefore { write(savedMainFolder, to: Self.mainFolderKey) }
    }

    /// The album's folder, looked for right now; nil when it has none.
    func resolveFolder(forAlbum albumID: String) -> FolderAvailability? {
        let before = links[albumID]
        folders[albumID] = links[albumID]?.folder.resolve()
        if links[albumID] != before { saveLinks() }
        return folders[albumID]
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
