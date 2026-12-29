@testable import Mediafold
import XCTest

/// Organize with and without a linked folder, and changing the link.
@MainActor
final class AlbumLinkCommandTests: XCTestCase {
    private let album = PhotoAlbum.test("Rozne", count: 3)
    private var root: URL!
    private var fake: FakeAlbumExport!
    private var state: AppState!
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var lastUsedFolder: (path: Any?, bookmark: Any?)
    /// Where each folder panel started, and what the next one answers.
    private var panels: [URL?] = []
    private var answer: (folder: URL, remember: Bool)?

    override func setUp() async throws {
        try await super.setUp()
        root = try makeTemporaryFolder()
        suiteName = "AlbumLinkCommandTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        lastUsedFolder = (
            UserDefaults.standard.object(forKey: "exportDirectoryPath"),
            UserDefaults.standard.object(forKey: "exportDirectoryBookmark")
        )
        UserDefaults.standard.removeObject(forKey: "exportDirectoryPath")
        UserDefaults.standard.removeObject(forKey: "exportDirectoryBookmark")
        fake = FakeAlbumExport()
        state = AppState.test(export: fake, defaults: defaults)
        state.photosService.setStateForTesting(authorization: .authorized, albums: [album])
        state.selectedAlbum = album
        state.chooseExportFolder = { [weak self] start in
            self?.panels.append(start)
            return self?.answer
        }
        state.chooseLinkFolder = { [weak self] start in
            self?.panels.append(start)
            return self?.answer?.folder
        }
    }

    override func tearDown() async throws {
        UserDefaults.standard.set(lastUsedFolder.path, forKey: "exportDirectoryPath")
        UserDefaults.standard.set(lastUsedFolder.bookmark, forKey: "exportDirectoryBookmark")
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Organize

    func testLinkedAlbumStartsWithoutAPanel() async throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        state.run(.organize)
        XCTAssertEqual(state.exportQueue.jobs.map(\.folder.path), [folder.path])
        XCTAssertTrue(panels.isEmpty)
        XCTAssertNil(state.notice)
    }

    func testUnlinkedAlbumIsLinkedByDefault() throws {
        let folder = try makeFolder("Rozne")
        answer = (folder, true)
        state.run(.organize)
        XCTAssertEqual(state.exportQueue.jobs.map(\.folder.path), [folder.path])
        XCTAssertEqual(state.albumLinks.folders[album.id]?.path, folder.path)
        XCTAssertEqual(AppSettings.resolveExportDirectory()?.path, folder.path)
    }

    func testOneTimeExportStoresNoLink() throws {
        answer = (try makeFolder("Rozne"), false)
        state.run(.organize)
        XCTAssertEqual(state.exportQueue.jobs.count, 1)
        XCTAssertTrue(state.albumLinks.linkedAlbumIDs.isEmpty)
    }

    func testClosingThePanelDoesNothing() {
        state.run(.organize)
        XCTAssertEqual(panels.count, 1)
        XCTAssertTrue(state.exportQueue.jobs.isEmpty)
        XCTAssertTrue(state.albumLinks.linkedAlbumIDs.isEmpty)
    }

    func testThePanelStartsAtTheMainFolderElseTheLastUsedOne() throws {
        let last = try makeFolder("Last"), main = try makeFolder("Main")
        state.run(.organize)
        state.setExportDirectory(last)
        state.run(.organize)
        state.albumLinks.setMainFolder(main)
        state.run(.organize)
        XCTAssertEqual(panels.map { $0?.path }, [nil, last.path, main.path])
    }

    /// The folder went away after the app last looked for it.
    func testUnavailableFolderIsExplained() throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        try FileManager.default.removeItem(at: folder)
        state.run(.organize)
        XCTAssertTrue(state.notice?.message.contains("isn't available") == true, state.notice?.message ?? "none")
        XCTAssertTrue(state.notice?.message.contains("Change Folder") == true)
        XCTAssertTrue(state.exportQueue.jobs.isEmpty)
        XCTAssertTrue(panels.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertEqual(state.albumLinks.folders[album.id], .unavailable(path: folder.path))
    }

    /// Its drive was connected again.
    func testAFolderThatCameBackIsUsed() throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        try FileManager.default.removeItem(at: folder)
        state.albumLinks.refresh()
        _ = try makeFolder("Rozne")
        state.run(.organize)
        XCTAssertEqual(state.exportQueue.jobs.map(\.folder.path), [folder.path])
    }

    // MARK: Changing the link

    func testChangeFolder() throws {
        let old = try makeFolder("Old"), new = try makeFolder("New")
        link(old)
        answer = (new, true)
        state.changeFolder(for: album)
        XCTAssertEqual(panels.map { $0?.path }, [old.path])
        XCTAssertEqual(state.albumLinks.folders[album.id]?.path, new.path)
        state.unlink(album)
        XCTAssertNil(state.albumLinks.folders[album.id])
    }

    func testFolderCannotChangeWhileQueued() throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        state.run(.organize)
        answer = (try makeFolder("New"), true)
        for change in [state.changeFolder(for:), state.unlink] {
            state.notice = nil
            change(album)
            XCTAssertTrue(state.notice?.message.contains("Cancel its export first") == true)
            XCTAssertEqual(state.albumLinks.folders[album.id]?.path, folder.path)
        }
        XCTAssertTrue(panels.isEmpty)
    }

    // MARK: Reveal

    func testRevealUsesTheAlbumsFolder() throws {
        assertNotice(state.decision(for: .reveal), contains: "no export folder yet")
        let last = try makeFolder("Last"), main = try makeFolder("Main"), linked = try makeFolder("Rozne")

        state.setExportDirectory(last)
        XCTAssertEqual(state.photosRevealFolder?.path, last.path)
        XCTAssertEqual(state.decision(for: .reveal), .perform)

        state.albumLinks.setMainFolder(main)
        XCTAssertEqual(state.photosRevealFolder?.path, last.path, "an album without a folder")
        state.selectedAlbum = nil
        XCTAssertEqual(state.photosRevealFolder?.path, main.path)

        link(linked)
        state.selectedAlbum = album
        XCTAssertEqual(state.photosRevealFolder?.path, linked.path)
        try FileManager.default.removeItem(at: linked)
        state.albumLinks.refresh()
        assertNotice(state.decision(for: .reveal), contains: "isn't available")
    }

    // MARK: Helpers

    private func link(_ folder: URL) {
        state.albumLinks.link(albumID: album.id, albumName: album.name, to: folder)
    }

    private func makeFolder(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
