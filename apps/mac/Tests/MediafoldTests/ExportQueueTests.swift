import Foundation
@testable import Mediafold
import XCTest

@MainActor
final class ExportQueueTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/tmp/export")
    private var fake: FakeAlbumExport!
    private var notifications: [String] = []
    private var isAppActive = true
    private var missingFolders: Set<URL> = []

    override func setUp() async throws {
        try await super.setUp()
        fake = FakeAlbumExport()
        notifications = []
        isAppActive = true
        missingFolders = []
    }

    func testExportsOneAlbumAtATimeInOrder() async {
        let queue = makeQueue()
        for name in ["A", "B", "C"] { XCTAssertTrue(queue.add(.test(name), to: folder)) }
        await eventually("A starts") { self.fake.started == ["A"] }
        XCTAssertEqual(queue.jobs.map(\.state), [.exporting, .waiting, .waiting])

        fake.finish("A")
        await eventually("B starts") { self.fake.started == ["A", "B"] }
        XCTAssertEqual(queue.jobs.map(\.state), [.finished, .exporting, .waiting])

        fake.finish("B")
        await eventually("C starts") { self.fake.started == ["A", "B", "C"] }
        fake.finish("C")
        await eventually("the queue ends") { queue.status == .finished }
        XCTAssertFalse(queue.isRunning)
    }

    func testRefusesAnAlbumThatIsAlreadyQueued() async {
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        XCTAssertFalse(queue.add(.test("A"), to: folder), "exporting")
        XCTAssertFalse(queue.add(.test("B"), to: folder), "waiting")
        queue.cancel(queue.jobs[0].id)
        XCTAssertFalse(queue.add(.test("A"), to: folder), "stopping")

        fake.finish("A")
        await eventually("A ends") { queue.activeJob(forAlbum: "id-A") == nil }
        XCTAssertTrue(queue.add(.test("A"), to: folder))
        await finishAll(queue)
    }

    func testCancellingAWaitingAlbumRemovesIt() async {
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        queue.cancel(queue.jobs[1].id)
        XCTAssertEqual(queue.jobs.map(\.album.name), ["A"])
        fake.finish("A")
        await eventually("the queue ends") { !queue.isRunning }
        XCTAssertEqual(fake.started, ["A"])
    }

    func testCancellingTheRunningAlbumGoesOnWithTheNext() async {
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        queue.cancel(queue.jobs[0].id)
        XCTAssertEqual(queue.jobs.map(\.state), [.stopping, .waiting])

        fake.finish("A")
        await eventually("B starts") { self.fake.started == ["A", "B"] }
        XCTAssertEqual(queue.jobs.map(\.state), [.cancelled, .exporting])
        await finishAll(queue)
    }

    func testCancelAll() async {
        let queue = makeQueue()
        for name in ["A", "B", "C"] { queue.add(.test(name), to: folder) }
        await eventually("A starts") { self.fake.started == ["A"] }
        queue.cancelAll()
        XCTAssertEqual(queue.jobs.map(\.state), [.stopping])
        fake.finish("A")
        await eventually("the queue ends") { !queue.isRunning }
        XCTAssertEqual(queue.jobs.map(\.state), [.cancelled])
        XCTAssertEqual(fake.started, ["A"])
    }

    func testAFailedAlbumDoesNotStopTheQueue() async {
        let queue = makeQueue()
        let gone = URL(fileURLWithPath: "/tmp/gone")
        missingFolders = [gone]
        queue.add(.test("Deleted"), to: folder)
        queue.add(.test("No folder"), to: gone)
        queue.add(.test("Good"), to: folder)
        await eventually("the first starts") { self.fake.started == ["Deleted"] }

        fake.finish("Deleted", AlbumExportResult(progress: .test(0, of: 1), error: "Album not found"))
        await eventually("the last starts") { self.fake.started == ["Deleted", "Good"] }
        XCTAssertEqual(queue.jobs[0].state, .failed("Album not found"))
        guard case let .failed(reason) = queue.jobs[1].state else { return XCTFail("\(queue.jobs[1].state)") }
        XCTAssertTrue(reason.contains("“gone” is not available"), reason)

        fake.finish("Good")
        await eventually("the queue ends") { queue.status == .issues }
        XCTAssertEqual(queue.jobs[2].state, .finished)
    }

    func testProgressCountsEveryAlbum() async {
        let queue = makeQueue()
        queue.add(.test("A", count: 48), to: folder)
        queue.add(.test("B", count: 52), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        fake.progress("A", 24, of: 48)
        XCTAssertEqual(queue.status, .running(0.24))

        // A stops at 26 of 48, so 26 + 52 items are left to count.
        fake.finish("A", AlbumExportResult(progress: .test(26, of: 48, isComplete: true, wasCancelled: true)))
        await eventually("B starts") { self.fake.started == ["A", "B"] }
        XCTAssertEqual(queue.status, .running(26.0 / 78.0))
        await finishAll(queue)
    }

    func testANewRunStartsItsOwnProgress() async {
        let queue = makeQueue()
        queue.add(.test("Clean", count: 3), to: folder)
        queue.add(.test("Issues", count: 5), to: folder)
        await eventually("the first starts") { self.fake.started.count == 1 }
        fake.finish("Clean")
        await eventually("the second starts") { self.fake.started.count == 2 }
        fake.finish("Issues", AlbumExportResult(
            progress: .test(5, of: 5, failed: 1, isComplete: true),
            failures: [OrganizeFailure(filename: "a.jpg", message: "Not downloaded from iCloud")]
        ))
        await eventually("the run ends") { queue.status == .issues }

        queue.add(.test("New", count: 4), to: folder)
        XCTAssertEqual(queue.status, .running(0))
        XCTAssertEqual(queue.jobs.map(\.album.name), ["Issues", "New"])
        await finishAll(queue)
        XCTAssertEqual(queue.status, .issues, "Issues stay until they are cleared")
        queue.clear()
        XCTAssertEqual(queue.status, .idle)
    }

    func testNotifiesOnceAndOnlyInTheBackground() async {
        isAppActive = false
        var queue = makeQueue()
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await finishAll(queue)
        XCTAssertEqual(notifications, ["2 albums exported."])

        queue = makeQueue()
        queue.add(.test("A"), to: folder)
        await eventually("A starts") { queue.jobs.first?.state == .exporting }
        queue.cancelAll()
        await finishAll(queue)
        XCTAssertEqual(notifications.count, 1, "The owner stopped it")

        isAppActive = true
        queue = makeQueue()
        queue.add(.test("A"), to: folder)
        await finishAll(queue)
        XCTAssertEqual(notifications.count, 1, "The owner is looking at it")
    }

    func testStopAndWaitReturnsAfterTheCurrentItem() async {
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        var stopped = false
        let stop = Task {
            await queue.stopAndWait()
            stopped = true
        }
        await eventually("A is stopping") { queue.jobs.map(\.state) == [.stopping] }
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertFalse(stopped)
        fake.finish("A")
        await stop.value
        XCTAssertEqual(fake.started, ["A"])
        XCTAssertFalse(queue.isRunning)
    }

    func testTellsWhichAlbumEndedBeforeTheNextStarts() async {
        let queue = makeQueue()
        var log: [String] = []
        queue.onAlbumEnded = { log.append("\($0) ended, started \(self.fake.started.count)") }
        queue.onChange = { log.append("change") }
        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await finishAll(queue)
        await eventually("both ended") { log.count == 4 }
        XCTAssertEqual(log, ["change", "id-A ended, started 1", "change", "id-B ended, started 2"])
    }

    func testACancelledRunIsNotFinished() async {
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        queue.cancel(queue.jobs[0].id)
        await finishAll(queue)
        XCTAssertEqual(queue.status, .cancelled)

        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts again") { self.fake.started.count == 2 }
        fake.finish("A")
        await eventually("B starts") { self.fake.started.count == 3 }
        queue.cancelAll()
        await finishAll(queue)
        XCTAssertEqual(queue.status, .cancelled, "Cancel All, although A is done")

        queue.add(.test("A"), to: folder)
        queue.add(.test("B"), to: folder)
        await eventually("A starts a third time") { self.fake.started.count == 4 }
        queue.cancel(queue.jobs[0].id)
        await finishAll(queue)
        XCTAssertEqual(queue.status, .finished, "B was exported")
    }

    /// Something was added after all, so the run is wanted again.
    func testAddingAfterCancelAll() async {
        isAppActive = false
        let queue = makeQueue()
        queue.add(.test("A"), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        queue.cancelAll()
        queue.add(.test("B"), to: folder)
        await finishAll(queue)
        await eventually("the notification") { !self.notifications.isEmpty }
        XCTAssertEqual(queue.status, .finished)
        XCTAssertEqual(notifications, ["1 album exported."])
    }

    /// The last album has ended, but the album list is still reloading.
    func testAnAlbumAddedJustAfterTheLastOneJoinsTheRun() async {
        isAppActive = false
        let queue = makeQueue()
        queue.onAlbumEnded = { [weak queue] id in
            guard id == "id-A", let queue else { return }
            XCTAssertFalse(queue.isRunning)
            queue.add(.test("B"), to: self.folder)
        }
        queue.add(.test("A"), to: folder)
        await finishAll(queue)
        await eventually("the notification") { !self.notifications.isEmpty }
        XCTAssertEqual(queue.jobs.map(\.album.name), ["A", "B"])
        XCTAssertEqual(notifications, ["2 albums exported."])
    }

    /// Photos were added while the album waited.
    func testAnAlbumThatGrewKeepsTheMacAwake() async {
        let queue = makeQueue()
        queue.add(.test("A", count: 2), to: folder)
        await eventually("A starts") { self.fake.started == ["A"] }
        XCTAssertFalse(queue.keepsAwake)
        fake.progress("A", 0, of: 50)
        XCTAssertTrue(queue.keepsAwake)
        await finishAll(queue)
        await eventually("the Mac may sleep") { !queue.keepsAwake }
    }

    func testCancellingWhileTheFolderIsLookedFor() async {
        fake = FakeAlbumExport()
        let fake = fake!
        var isLooking = false, mayAnswer = false
        let queue = ExportQueue(
            export: { await fake.export($0, to: $1, progress: $2) },
            folderExists: { _ in
                isLooking = true
                while !mayAnswer { try? await Task.sleep(for: .milliseconds(2)) }
                return true
            },
            notify: { _, _ in }, requestNotificationPermission: {}, isAppActive: { true }
        )
        queue.add(.test("A"), to: folder)
        await eventually("the disk is asked") { isLooking }
        queue.cancel(queue.jobs[0].id)
        mayAnswer = true
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(fake.started.isEmpty)
        XCTAssertEqual(queue.status, .idle)
    }

    private func makeQueue() -> ExportQueue {
        fake = FakeAlbumExport()
        let fake = fake!
        return ExportQueue(
            export: { await fake.export($0, to: $1, progress: $2) },
            folderExists: { !self.missingFolders.contains($0) },
            notify: { _, body in self.notifications.append(body) },
            requestNotificationPermission: {},
            isAppActive: { self.isAppActive }
        )
    }

    private func finishAll(_ queue: ExportQueue) async {
        await eventually("every album ends") {
            for job in queue.jobs where job.state == .exporting || job.state == .stopping {
                self.fake.finish(job.album.name)
            }
            return !queue.isRunning
        }
    }
}
