import AppKit
@testable import Mediafold
import XCTest

/// The export queue seen through the app's commands.
@MainActor
final class ExportCommandTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/tmp/export/Rozne")
    private var fake: FakeAlbumExport!
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() async throws {
        try await super.setUp()
        fake = FakeAlbumExport()
        suiteName = "ExportCommandTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    // MARK: Show Exports

    func testShowExportsExplainsWhenThereAreNone() {
        let state = makeState()
        for route in [AppRoute.home, .photos, .localPhotos, .externalDrive] {
            state.route = route
            assertNotice(state.decision(for: .showExports), contains: "No albums are being exported")
        }
    }

    func testShowExportsTogglesThePopover() async {
        let state = makeState()
        await startExport(state, "Rozne")
        state.run(.showExports)
        XCTAssertTrue(state.isShowingExports)
        state.run(.showExports)
        XCTAssertFalse(state.isShowingExports)
    }

    func testEscapeClosesThePopoverFirst() async {
        let state = makeState()
        state.selectedAlbum = .test("Psy")
        await startExport(state, "Rozne")
        state.run(.showExports)

        state.run(.escape)

        XCTAssertFalse(state.isShowingExports)
        XCTAssertEqual(state.selectedAlbum?.name, "Psy")
        XCTAssertEqual(state.route, .photos)
    }

    func testClosingThePopoverClearsACleanRun() async {
        let state = makeState()
        await startExport(state, "Rozne")
        state.isShowingExports = true
        state.isShowingExports = false
        XCTAssertEqual(state.exportQueue.jobs.count, 1, "still exporting")

        state.isShowingExports = true
        fake.finish("Rozne")
        await eventually("the export ends") { state.exportQueue.status == .finished }
        state.isShowingExports = false
        XCTAssertEqual(state.exportQueue.status, .idle)
    }

    func testIssuesStayUntilCleared() async {
        let state = makeState(clearDelay: .milliseconds(10))
        await startExport(state, "Rozne")
        fake.finish("Rozne", AlbumExportResult(progress: .test(0, of: 1), error: "No access"))
        await eventually("the export ends") { state.exportQueue.status == .issues }
        state.isShowingExports = true
        state.isShowingExports = false
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(state.exportQueue.status, .issues)

        state.isShowingExports = true
        state.clearExports()
        XCTAssertEqual(state.exportQueue.status, .idle)
        XCTAssertFalse(state.isShowingExports)
    }

    func testACleanRunClearsItselfUnlessThePopoverIsOpen() async {
        let state = makeState(clearDelay: .milliseconds(30))
        await startExport(state, "Rozne")
        fake.finish("Rozne")
        await eventually("the ring goes away") { state.exportQueue.status == .idle }

        await startExport(state, "Psy")
        state.isShowingExports = true
        fake.finish("Psy")
        await eventually("the export ends") { state.exportQueue.status == .finished }
        try? await Task.sleep(for: .milliseconds(90))
        XCTAssertEqual(state.exportQueue.status, .finished)
    }

    func testACancelledRunSaysSoAndClearsItself() async {
        let state = makeState(clearDelay: .milliseconds(200))
        await startExport(state, "Rozne")
        state.exportQueue.cancelAll()
        fake.finish("Rozne")
        await eventually("the export ends") { !state.exportQueue.isRunning }
        XCTAssertEqual(ExportText.tooltip(state.exportQueue), "Export cancelled")
        await eventually("the ring goes away") { state.exportQueue.status == .idle }
    }

    func testAPopoverDoesNotBlockCommands() {
        let main = NSWindow(), popover = NSWindow(), settings = NSWindow()
        main.addChildWindow(popover, ordered: .above)
        defer { main.removeChildWindow(popover) }
        XCTAssertFalse(AppState.blocksCommands(keyWindow: main, mainWindow: main))
        XCTAssertFalse(AppState.blocksCommands(keyWindow: popover, mainWindow: main))
        XCTAssertFalse(AppState.blocksCommands(keyWindow: nil, mainWindow: main))
        XCTAssertTrue(AppState.blocksCommands(keyWindow: settings, mainWindow: main))
    }

    // MARK: Working while albums export

    func testNavigationWorksWhileExporting() async {
        let state = makeState()
        state.photosService.setStateForTesting(authorization: .authorized, albums: [.test("Rozne"), .test("Psy")])
        await startExport(state, "Rozne")
        XCTAssertNil(state.busyReason())
        let commands: [AppCommand] = [
            .home, .back, .refresh, .openWorkflow(.localPhotos), .selectAlbum(0), .nextAlbum
        ]
        for command in commands {
            XCTAssertEqual(state.decision(for: command), .perform, "\(command)")
        }
    }

    func testOrganizeExplainsAnAlbumAlreadyInTheQueue() async {
        let state = makeState()
        state.photosService.setStateForTesting(authorization: .authorized, albums: [.test("Rozne")])
        state.selectedAlbum = .test("Rozne")
        XCTAssertEqual(state.decision(for: .organize), .perform)
        await startExport(state, "Rozne")
        assertNotice(state.decision(for: .organize), contains: "already being exported")
    }

    /// The export reads the album itself, so ⌘E works right after an album is picked.
    func testOrganizeDoesNotWaitForTheGrid() {
        let state = makeState()
        state.photosService.setStateForTesting(authorization: .authorized, albums: [.test("Rozne")])
        state.selectedAlbum = .test("Rozne")
        state.isLoadingMedia = true
        XCTAssertEqual(state.decision(for: .organize), .perform)
    }

    func testFinishingLeavesAnotherOpenAlbumAlone() async {
        let state = makeState()
        await startExport(state, "Rozne")
        state.selectedAlbum = .test("Psy")
        state.mediaItems = [MediaItem(id: "1", filename: "a.jpg", isVideo: false, creationDate: nil)]
        state.selectedMediaID = "1"

        fake.finish("Rozne")
        await eventually("the export ends") { !state.exportQueue.isRunning }
        try? await Task.sleep(for: .milliseconds(30))

        XCTAssertEqual(state.selectedAlbum?.name, "Psy")
        XCTAssertEqual(state.selectedMediaID, "1")
        XCTAssertEqual(state.mediaItems.count, 1)
    }

    func testFinishingTheOpenAlbumReturnsToTheList() async {
        let state = makeState()
        state.selectedAlbum = .test("Rozne")
        await startExport(state, "Rozne")
        fake.finish("Rozne")
        await eventually("the emptied album closes") { state.selectedAlbum == nil }
        XCTAssertEqual(state.route, .photos)
    }

    // MARK: Text

    func testTooltip() async {
        let state = makeState()
        await startExport(state, "Rozne", count: 48)
        fake.progress("Rozne", 31, of: 48)
        XCTAssertEqual(ExportText.tooltip(state.exportQueue), "Exporting Rozne, 31 of 48")
        fake.finish("Rozne")
        await eventually("the export ends") { !state.exportQueue.isRunning }
        XCTAssertEqual(ExportText.tooltip(state.exportQueue), "Export finished")

        await startExport(state, "Psy")
        fake.finish("Psy", AlbumExportResult(progress: .test(0, of: 1), error: "No access"))
        await eventually("the export ends") { !state.exportQueue.isRunning }
        XCTAssertEqual(ExportText.tooltip(state.exportQueue), "Export finished with issues")
    }

    func testDetail() {
        XCTAssertEqual(detail(.waiting, count: 38), "Waiting, 38 items")
        XCTAssertEqual(detail(.exporting, count: 38, .test(31, of: 48)), "31 of 48")
        XCTAssertEqual(detail(.stopping, count: 38, .test(31, of: 48)), "Stopping after the current item")
        XCTAssertEqual(detail(.finished, count: 23, .test(23, of: 23)), "23 of 23 exported")
        XCTAssertEqual(detail(.finished, count: 1, .test(0, of: 0)), "Nothing to export")
        XCTAssertEqual(detail(.cancelled, count: 48, .test(12, of: 48)), "Cancelled, 12 of 48 exported")
        XCTAssertEqual(
            detail(.finished, count: 412, .test(412, of: 412, failed: 3), issues: 3), "409 of 412 exported, 3 issues"
        )
        XCTAssertEqual(detail(.failed("The drive is gone."), count: 3), "The drive is gone.")
    }

    // MARK: Helpers

    private func detail(
        _ state: ExportJob.State, count: Int, _ progress: OrganizeProgress? = nil, issues: Int = 0
    ) -> String {
        var job = ExportJob(album: .test("Rozne", count: count), folder: folder, run: 1)
        job.state = state
        job.progress = progress
        job.failures = (0..<issues).map { OrganizeFailure(filename: "\($0).jpg", message: "Not downloaded") }
        return ExportText.detail(job)
    }

    /// An emptied album gives way to the album list, and its toolbar takes the popover with it.
    func testCheckStaysWhenTheScreenChangesUnderThePopover() async {
        let state = makeState(clearDelay: .milliseconds(200))
        state.selectedAlbum = .test("Rozne")
        await startExport(state, "Rozne")
        state.isShowingExports = true

        fake.finish("Rozne")
        await eventually("Rozne ends") { state.exportQueue.status == .finished }
        state.selectedAlbum = nil
        state.isShowingExports = false

        XCTAssertEqual(state.exportQueue.status, .finished)
        await eventually("the check goes away") { state.exportQueue.status == .idle }
    }

    private func startExport(_ state: AppState, _ name: String, count: Int = 1) async {
        state.exportQueue.add(.test(name, count: count), to: folder)
        await eventually("\(name) starts") { self.fake.started.last == name }
    }

    private func makeState(clearDelay: Duration = .seconds(10)) -> AppState {
        let state = AppState.test(export: fake, defaults: defaults)
        state.exportsClearDelay = clearDelay
        return state
    }
}
