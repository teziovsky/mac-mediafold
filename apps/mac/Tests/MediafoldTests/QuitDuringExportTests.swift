import AppKit
@testable import Mediafold
import XCTest

@MainActor
final class QuitDuringExportTests: XCTestCase {
    private var fake: FakeAlbumExport!
    private var state: AppState!
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var questions = 0
    private var askedAbout: String?
    private var answer = false
    private var hasFinished = false

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "QuitDuringExportTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        fake = FakeAlbumExport()
        state = AppState.test(export: fake, defaults: defaults)
        state.askToStopExports = { [weak self] filename in
            self?.questions += 1
            self?.askedAbout = filename
            return self?.answer ?? false
        }
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testQuitsAtOnceWhenIdle() async {
        XCTAssertEqual(quit(), .terminateNow)
        let isReady = await state.prepareToQuit()
        XCTAssertTrue(isReady)
        XCTAssertEqual(questions, 0)
    }

    func testCancelKeepsExporting() async {
        await startExports()
        XCTAssertEqual(quit(), .terminateCancel)
        let isReady = await state.prepareToQuit()
        XCTAssertFalse(isReady)
        XCTAssertEqual(questions, 2)
        XCTAssertEqual(state.exportQueue.jobs.map(\.state), [.exporting, .waiting])
    }

    func testStopAndQuitWaitsForTheCurrentItem() async {
        await startExports()
        answer = true
        XCTAssertEqual(quit(), .terminateLater)
        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertFalse(hasFinished, "the item is still being written")

        fake.finish("Rozne")
        await eventually("the app may quit") { self.hasFinished }
        XCTAssertEqual(fake.started, ["Rozne"])
        XCTAssertFalse(state.exportQueue.isRunning)
        XCTAssertEqual(quit(), .terminateNow)
    }

    func testRestartIsPreparedTheSameWay() async {
        await startExports()
        answer = true
        let preparation = Task { await state.prepareToQuit() }
        await eventually("the export is stopping") { self.state.exportQueue.jobs.first?.state == .stopping }
        fake.finish("Rozne")
        let isReady = await preparation.value
        XCTAssertTrue(isReady)
        XCTAssertEqual(quit(), .terminateNow, "asked only once")
        XCTAssertEqual(questions, 1)
    }

    /// The item may be a long video that is still downloading, so the question says what the app waits for.
    func testTheQuestionNamesTheCurrentItem() async {
        await startExports()
        fake.progress("Rozne", 0, of: 1, filename: "IMG_1234.MOV")
        _ = quit()
        XCTAssertEqual(askedAbout, "IMG_1234.MOV")
    }

    func testNothingIsAddedWhileTheAppCloses() async {
        let nero = PhotoAlbum.test("Nero")
        state.photosService.setStateForTesting(authorization: .authorized, albums: [nero])
        await startExports()
        answer = true
        XCTAssertEqual(quit(), .terminateLater)
        await eventually("the export is stopping") { self.state.exportQueue.jobs.first?.state == .stopping }

        XCTAssertFalse(state.exportQueue.add(nero, to: URL(fileURLWithPath: "/tmp/export/Nero")))
        assertNotice(state.organizeDecision(for: nero), contains: "about to close")
        assertNotice(state.organizeLinkedDecision(), contains: "about to close")

        fake.finish("Rozne")
        await eventually("the app may quit") { self.hasFinished }
        XCTAssertEqual(fake.started, ["Rozne"])
        XCTAssertEqual(state.organizeDecision(for: nero), .perform, "a restart that failed leaves the app usable")
    }

    private func quit() -> NSApplication.TerminateReply {
        state.terminateReply { self.hasFinished = true }
    }

    private func startExports() async {
        for name in ["Rozne", "Psy"] {
            state.exportQueue.add(.test(name), to: URL(fileURLWithPath: "/tmp/export/\(name)"))
        }
        await eventually("the first album starts") { self.fake.started == ["Rozne"] }
    }
}
