@testable import Mediafold
import XCTest

/// The album's toolbar Back button goes through the Back command, like ⌘[ and Esc.
@MainActor
final class AlbumBackButtonTests: XCTestCase {
    func testLeavesTheAlbumInOneClick() async throws {
        let state = makeState()
        state.selectedAlbum = album
        state.selectedMediaID = "photo-1"

        state.closeAlbumFromToolbar()
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertNil(state.selectedAlbum, "One click on the album's Back button leaves the album")
        XCTAssertEqual(state.route, .photos)
    }

    func testLeavesTheAlbumWhileExporting() async {
        let state = makeState()
        state.exportQueue.add(album, to: URL(fileURLWithPath: "/tmp/export"))
        state.selectedAlbum = album

        state.closeAlbumFromToolbar()
        await eventually("the album closes") { state.selectedAlbum == nil }

        XCTAssertNil(state.notice)
        XCTAssertTrue(state.exportQueue.isRunning)
        fake.finish(album.name)
        await eventually("the export ends") { !state.exportQueue.isRunning }
    }

    private let fake = FakeAlbumExport()
    private let album = PhotoAlbum(
        id: "a", name: "a", mediaCount: 1, photoCount: 1, videoCount: 0, collectionIdentifier: "a"
    )

    private func makeState() -> AppState {
        let fake = fake
        let state = AppState(exportQueue: ExportQueue(
            export: { await fake.export($0, to: $1, progress: $2) }, folderExists: { _ in true },
            notify: { _, _ in }, requestNotificationPermission: {}, isAppActive: { true }
        ))
        state.playsAlertSound = false
        state.isPresentingModalUI = { false }
        state.route = .photos
        return state
    }
}
