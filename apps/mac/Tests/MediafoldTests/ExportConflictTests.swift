@testable import Mediafold
import XCTest

/// Other workflows keep away from folders that albums are being exported to.
@MainActor
final class ExportConflictTests: XCTestCase {
    private var root: URL!
    private var fake: FakeAlbumExport!
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() async throws {
        try await super.setUp()
        root = try makeTemporaryFolder()
        for path in ["Media/Psy/Nero", "Media/Rozne", "Other", "Drive"] {
            try FileManager.default.createDirectory(at: url(path), withIntermediateDirectories: true)
        }
        fake = FakeAlbumExport()
        suiteName = "ExportConflictTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Organize Local Media

    func testScanningAnExportFolderIsRefused() async {
        let state = makeState(source: "Media")
        await startExport(state, "Nero", to: "Media/Psy/Nero")
        state.route = .localPhotos

        state.scanLocalMedia(url("Media"))
        XCTAssertNil(state.localPhotosService.directory)
        XCTAssertTrue(state.notice?.message.contains("Nero") == true, state.notice?.message ?? "none")

        state.scanLocalMedia(url("Other"))
        XCTAssertEqual(state.localPhotosService.directory, url("Other"))
        state.localPhotosService.reset()
    }

    func testRefreshDoesNotScanAnExportFolder() async {
        let state = makeState(source: "Media")
        state.route = .localPhotos
        state.scanLocalMedia(url("Media"))
        await eventually("the scan ends") { !state.localPhotosService.isScanning }
        await startExport(state, "Nero", to: "Media/Psy/Nero")

        state.run(.refresh)

        XCTAssertFalse(state.localPhotosService.isScanning)
        XCTAssertTrue(state.notice?.message.contains("Nero") == true, state.notice?.message ?? "none")
        state.localPhotosService.reset()
    }

    func testTheDriveSourceStaysInItsWorkflow() async {
        let state = makeState(source: "Media")
        await startExport(state, "Nero", to: "Media/Psy/Nero")
        state.route = .photos
        state.enterExternalDriveMode()
        state.openSourceInLocalMedia()
        XCTAssertEqual(state.route, .externalDrive)
        XCTAssertNil(state.localPhotosService.directory)
        XCTAssertNotNil(state.notice)
    }

    // MARK: Move to External Drive

    func testDriveCheckWaitsForExports() async {
        for folder in ["Media/Psy/Nero", "Drive"] {
            let state = makeState(source: "Media")
            await startExport(state, "Nero", to: folder)
            state.enterExternalDriveMode()
            XCTAssertTrue(state.externalDriveService.isWaitingForExports, folder)
            XCTAssertFalse(state.externalDriveService.isChecking, folder)
            XCTAssertNil(state.busyReason())
            assertNotice(state.decision(for: .refresh), contains: "when the export finishes")
            fake.finish("Nero")
        }
    }

    func testDriveCheckIgnoresOtherFolders() async {
        let state = makeState(source: "Media")
        await startExport(state, "Nero", to: "Other")
        state.enterExternalDriveMode()
        XCTAssertFalse(state.externalDriveService.isWaitingForExports)
        XCTAssertTrue(state.externalDriveService.isChecking)
        state.externalDriveService.reset()
    }

    func testDriveCheckStartsWhenExportsEnd() async {
        let state = makeState(source: "Media")
        await startExport(state, "Nero", to: "Media/Psy/Nero")
        state.exportQueue.add(.test("Rozne"), to: url("Media/Rozne"))
        state.enterExternalDriveMode()

        fake.finish("Nero")
        await eventually("the next album starts") { self.fake.started.last == "Rozne" }
        XCTAssertTrue(state.externalDriveService.isWaitingForExports, "one more album goes there")

        fake.finish("Rozne")
        await eventually("the check runs") { state.externalDriveService.review != nil }
        XCTAssertFalse(state.externalDriveService.isWaitingForExports)
    }

    func testLeavingForgetsTheWaitingCheck() async {
        let state = makeState(source: "Media")
        await startExport(state, "Nero", to: "Media/Psy/Nero")
        state.enterExternalDriveMode()
        state.run(.home)
        XCTAssertFalse(state.externalDriveService.isWaitingForExports)
        fake.finish("Nero")
        await eventually("the export ends") { !state.exportQueue.isRunning }
        XCTAssertFalse(state.externalDriveService.isChecking)
        XCTAssertNil(state.externalDriveService.review)
    }

    // MARK: Helpers

    private func url(_ path: String) -> URL { root.appendingPathComponent(path, isDirectory: true) }

    private func startExport(_ state: AppState, _ name: String, to folder: String) async {
        let count = fake.started.count
        state.exportQueue.add(.test(name), to: url(folder))
        await eventually("\(name) starts") { self.fake.started.count > count }
    }

    private func makeState(source: String) -> AppState {
        let source = url(source), drive = url("Drive")
        return AppState.test(export: fake, defaults: defaults, drive: ExternalDriveTransferService(
            preflight: { _ in .ready(freeBytes: .max) },
            folders: { $0 == .source ? .resolved(source) : .resolved(drive) },
            notify: { _, _ in }, requestNotificationPermission: {}, log: { _ in }
        ))
    }
}
