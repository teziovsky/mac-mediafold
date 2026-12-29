import Foundation
@testable import Mediafold
import XCTest

@MainActor
final class AlbumLinkStoreTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() async throws {
        try await super.setUp()
        // Bookmarks resolve to the real path, /private/var instead of /var.
        let temporary = try XCTUnwrap(
            FileManager.default.temporaryDirectory.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
        )
        root = URL(fileURLWithPath: temporary, isDirectory: true)
            .appendingPathComponent("AlbumLinkStore-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        suiteName = "AlbumLinkStoreTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: root)
    }

    func testLinkSurvivesANewStore() throws {
        let folder = try makeFolder("Psy/Nero")
        AlbumLinkStore(defaults: defaults).link(albumID: "1", albumName: "Nero", to: folder)

        let store = AlbumLinkStore(defaults: defaults)
        store.refresh()

        XCTAssertEqual(store.linkedAlbumIDs, ["1"])
        XCTAssertEqual(path(store, "1"), folder.path)
    }

    func testTwoAlbumsMayShareAFolder() throws {
        let folder = try makeFolder("Rozne")
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Rozne", to: folder)
        store.link(albumID: "2", albumName: "Inne", to: folder)
        XCTAssertEqual(path(store, "1"), folder.path)
        XCTAssertEqual(path(store, "2"), folder.path)
    }

    func testUnlinkForgetsOnlyThatAlbum() throws {
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Rozne", to: try makeFolder("Rozne"))
        store.link(albumID: "2", albumName: "Nero", to: try makeFolder("Nero"))
        store.unlink(albumID: "1")
        XCTAssertNil(store.folders["1"])
        XCTAssertEqual(AlbumLinkStore(defaults: defaults).linkedAlbumIDs, ["2"])
    }

    func testFollowsAMovedFolder() throws {
        let folder = try makeFolder("Nero")
        let moved = root.appendingPathComponent("Psy-Nero", isDirectory: true)
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Nero", to: folder)
        try FileManager.default.moveItem(at: folder, to: moved)

        store.refresh()
        XCTAssertEqual(path(store, "1"), moved.path)

        // The new path is saved: it is what is left once the folder is gone.
        try FileManager.default.removeItem(at: moved)
        let next = AlbumLinkStore(defaults: defaults)
        next.refresh()
        XCTAssertEqual(next.folders["1"], .unavailable(path: moved.path))
    }

    func testMissingFolderIsUnavailableAndNotRecreated() throws {
        let folder = try makeFolder("Nero")
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Nero", to: folder)
        try FileManager.default.removeItem(at: folder)

        store.refresh()

        XCTAssertEqual(store.folders["1"], .unavailable(path: folder.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    }

    func testFolderInTheTrashIsUnavailable() throws {
        let folder = try makeFolder("Nero")
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Nero", to: folder)
        try trash(folder)

        store.refresh()

        XCTAssertEqual(store.folders["1"], .unavailable(path: folder.path))
    }

    func testPrefersTheOldPathOverTheTrash() throws {
        let folder = try makeFolder("Nero")
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "1", albumName: "Nero", to: folder)
        try trash(folder)
        _ = try makeFolder("Nero")

        store.refresh()

        XCTAssertEqual(path(store, "1"), folder.path)
    }

    func testOrphanedLinkIsFoundByName() throws {
        let store = AlbumLinkStore(defaults: defaults)
        store.link(albumID: "old-id", albumName: "Nero", to: try makeFolder("Nero"))
        XCTAssertEqual(store.orphanedLink(albumNamed: "nero", existingIDs: [])?.albumID, "old-id")
        XCTAssertNil(store.orphanedLink(albumNamed: "Nero", existingIDs: ["old-id"]))
        XCTAssertNil(store.orphanedLink(albumNamed: "Mia", existingIDs: []))

        store.updateNames([PhotoAlbum(
            id: "old-id", name: "Nerek", mediaCount: 1, photoCount: 1, videoCount: 0, collectionIdentifier: "old-id"
        )])
        XCTAssertNil(store.orphanedLink(albumNamed: "Nero", existingIDs: []))
        XCTAssertEqual(
            AlbumLinkStore(defaults: defaults).orphanedLink(albumNamed: "Nerek", existingIDs: [])?.albumID, "old-id"
        )
    }

    func testMainFolderIsRemembered() throws {
        let folder = try makeFolder("_To_Homelab_Media")
        let store = AlbumLinkStore(defaults: defaults)
        XCTAssertNil(store.mainFolder)
        store.setMainFolder(folder)

        let next = AlbumLinkStore(defaults: defaults)
        next.refresh()
        XCTAssertEqual(next.mainFolder?.url?.path, folder.path)
    }

    private func makeFolder(_ path: String) throws -> URL {
        let url = root.appendingPathComponent(path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func trash(_ folder: URL) throws {
        let trash = try makeFolder(".Trash")
        try FileManager.default.moveItem(at: folder, to: trash.appendingPathComponent(folder.lastPathComponent))
    }

    private func path(_ store: AlbumLinkStore, _ id: String) -> String? {
        store.folders[id]?.url?.path
    }
}
