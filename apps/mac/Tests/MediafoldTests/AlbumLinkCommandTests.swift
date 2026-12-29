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
        state.askForMainFolder = { [weak self] _ in self?.answer?.folder }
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
        await eventually("the album is added") { !self.state.exportQueue.jobs.isEmpty }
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
    func testUnavailableFolderIsExplained() async throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        try FileManager.default.removeItem(at: folder)
        state.run(.organize)
        await eventually("the banner") { self.state.notice != nil }
        XCTAssertTrue(state.notice?.message.contains("isn't available") == true, state.notice?.message ?? "none")
        XCTAssertTrue(state.notice?.message.contains("Change Folder") == true)
        XCTAssertTrue(state.exportQueue.jobs.isEmpty)
        XCTAssertTrue(panels.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
        XCTAssertEqual(state.albumLinks.folders[album.id], .unavailable(path: folder.path))
    }

    /// Its drive was connected again.
    func testAFolderThatCameBackIsUsed() async throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        try FileManager.default.removeItem(at: folder)
        await state.albumLinks.refresh()
        _ = try makeFolder("Rozne")
        state.run(.organize)
        await eventually("the album is added") { !self.state.exportQueue.jobs.isEmpty }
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

    func testFolderCannotChangeWhileQueued() async throws {
        let folder = try makeFolder("Rozne")
        link(folder)
        state.run(.organize)
        await eventually("the album is added") { !self.state.exportQueue.jobs.isEmpty }
        answer = (try makeFolder("New"), true)
        for change in [state.changeFolder(for:), state.unlink] {
            state.notice = nil
            change(album)
            XCTAssertTrue(state.notice?.message.contains("Cancel its export first") == true)
            XCTAssertEqual(state.albumLinks.folders[album.id]?.path, folder.path)
        }
        XCTAssertTrue(panels.isEmpty)
    }

    // MARK: Suggestions

    func testSuggestionsComeFromTheMainFolder() async throws {
        let albums = ["Nero", "Rozne", "Wakacje"].map { PhotoAlbum.test($0) }
        try showList(of: albums)
        let nero = try makeFolder("Main/Psy/Nero")
        _ = try makeFolder("Main/Rozne")
        _ = try makeFolder("Main/Imprezy/rozne")
        await state.refreshSuggestions()
        XCTAssertEqual(state.albumSections.singleMatches.map(\.1.path), [nero.path])
        XCTAssertEqual(state.suggestedFolder(for: albums[0])?.path, nero.path)
        XCTAssertNil(state.suggestedFolder(for: albums[1]))
        XCTAssertNil(state.suggestedFolder(for: albums[2]))

        state.organize(albums[0])
        XCTAssertEqual(panels.map { $0?.path }, [nero.path], "the panel starts at the match")
    }

    /// The album was deleted in Photos and made again, so it has a new identifier.
    func testAPreviousLinkComesFirst() async throws {
        let nero = PhotoAlbum.test("Nero")
        try showList(of: [nero])
        _ = try makeFolder("Main/Nero")
        let old = try makeFolder("Elsewhere/Nero")
        state.albumLinks.link(albumID: "old-id", albumName: "Nero", to: old)
        state.existingAlbumIDs = { $0.subtracting(["old-id"]) }
        await state.refreshSuggestions()
        XCTAssertEqual(state.suggestedFolder(for: nero)?.path, old.path)

        state.link(nero, to: old)
        XCTAssertEqual(state.albumLinks.linkedAlbumIDs, [nero.id])
    }

    /// After each exported album the list changes; walking the whole tree again would be wasted work.
    func testTheAlbumListChangingDoesNotSearchTheFoldersAgain() async throws {
        let nero = PhotoAlbum.test("Nero"), mia = PhotoAlbum.test("Mia")
        try showList(of: [nero, mia])
        let old = try makeFolder("Elsewhere/Nero")
        state.albumLinks.link(albumID: "old-id", albumName: "Nero", to: old)
        await state.refreshSuggestions()
        XCTAssertNil(state.suggestedFolder(for: nero))

        _ = try makeFolder("Main/Mia")
        state.existingAlbumIDs = { $0.subtracting(["old-id"]) }
        await state.refreshExistingAlbums()

        XCTAssertEqual(state.suggestedFolder(for: nero)?.path, old.path)
        XCTAssertNil(state.suggestedFolder(for: mia), "found by the next search")
        await state.refreshSuggestions()
        XCTAssertNotNil(state.suggestedFolder(for: mia))
    }

    func testAnEmptiedAlbumKeepsItsLink() async throws {
        let nero = PhotoAlbum.test("Nero")
        try showList(of: [nero])
        state.albumLinks.link(albumID: "empty-id", albumName: "Nero", to: try makeFolder("Elsewhere/Nero"))
        await state.refreshSuggestions()
        XCTAssertNil(state.suggestedFolder(for: nero))
        state.link(nero, to: try makeFolder("New"))
        XCTAssertEqual(state.albumLinks.linkedAlbumIDs, ["empty-id", nero.id])
    }

    func testLinkAllMatchesLeavesAmbiguousAlbumsAlone() async throws {
        let albums = ["Mia", "Nero", "Rozne"].map { PhotoAlbum.test($0) }
        try showList(of: albums)
        for path in ["Main/Psy/Nero", "Main/Psy/Mia", "Main/Rozne", "Main/Imprezy/Rozne"] { _ = try makeFolder(path) }
        await state.refreshSuggestions()
        state.linkAllMatches()
        XCTAssertEqual(state.albumLinks.linkedAlbumIDs, ["id-Mia", "id-Nero"])
        XCTAssertEqual(state.albumSections.unlinked.map(\.album.name), ["Rozne"])
    }

    func testChooseMainFolder() throws {
        let main = try makeFolder("Main")
        XCTAssertFalse(state.chooseMainFolder())
        XCTAssertNil(state.albumLinks.mainFolder)
        answer = (main, true)
        XCTAssertTrue(state.chooseMainFolder())
        XCTAssertEqual(state.albumLinks.mainFolder?.path, main.path)
    }

    // MARK: Organize Linked Albums

    func testOrganizeLinkedAddsEveryReadyAlbum() async throws {
        let albums = ["Mia", "Nero", "Psy", "Rozne"].map { PhotoAlbum.test($0) }
        try showList(of: albums)
        for album in [albums[3], albums[2], albums[0]] {
            state.albumLinks.link(albumID: album.id, albumName: album.name, to: try makeFolder(album.name))
        }
        try FileManager.default.removeItem(at: root.appendingPathComponent("Psy"))
        XCTAssertEqual(state.decision(for: .organizeLinked), .perform)

        state.run(.organizeLinked)
        await eventually("the albums are added") { !self.state.exportQueue.jobs.isEmpty }

        XCTAssertEqual(state.exportQueue.jobs.map(\.album.name), ["Mia", "Rozne"])
        XCTAssertTrue(panels.isEmpty)
        assertNotice(state.decision(for: .organizeLinked), contains: "No linked albums are ready")
    }

    func testOrganizeLinkedExplainsItself() throws {
        try showList(of: [.test("Mia")])
        assertNotice(state.decision(for: .organizeLinked), contains: "No linked albums are ready")
        state.albumLinks.link(albumID: "id-Mia", albumName: "Mia", to: try makeFolder("Mia"))
        state.route = .localPhotos
        assertNotice(state.decision(for: .organizeLinked), contains: "Export iCloud Photos")
        state.route = .photos
        let suffix = AppSettings.excludedAlbumSuffix
        defer { AppSettings.excludedAlbumSuffix = suffix }
        AppSettings.excludedAlbumSuffix = " "
        assertNotice(state.decision(for: .organizeLinked), contains: "Set an album suffix")
    }

    func testOrganizeWithoutAnAlbumPointsToReturn() throws {
        try showList(of: [.test("Mia")])
        assertNotice(state.decision(for: .organize), contains: "Select an album first")
        state.albumLinks.link(albumID: "id-Mia", albumName: "Mia", to: try makeFolder("Mia"))
        assertNotice(state.decision(for: .organize), contains: "Select an album")
        assertNotice(state.decision(for: .organize), contains: "↩")
    }

    // MARK: Reveal

    func testRevealUsesTheAlbumsFolder() async throws {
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
        await state.albumLinks.refresh()
        assertNotice(state.decision(for: .reveal), contains: "isn't available")
    }

    // MARK: Helpers

    private func link(_ folder: URL) {
        state.albumLinks.link(albumID: album.id, albumName: album.name, to: folder)
    }

    /// The album list, with a main folder.
    private func showList(of albums: [PhotoAlbum]) throws {
        state.selectedAlbum = nil
        state.photosService.setStateForTesting(authorization: .authorized, albums: albums)
        state.albumLinks.setMainFolder(try makeFolder("Main"))
        state.existingAlbumIDs = { $0 }
    }

    private func makeFolder(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
