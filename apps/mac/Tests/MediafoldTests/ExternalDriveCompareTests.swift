import Foundation
@testable import Mediafold
import XCTest

/// Compare: one original next to the file with its name on the drive, then trash it or move it with a new name.
extension ExternalDriveTransferServiceTests {
    // MARK: Comparing

    func testCompareTellsIdenticalSameContentAndDifferentFilesApart() async throws {
        try makePair("2024/same.jpg")
        try makePair("2024/dates.jpg")
        let copy = dst.appendingPathComponent("2024/dates.jpg")
        XCTAssertNil(ExternalDriveMoverFileSystem.setDates(created: 1_600_000_000_000_000_000,
                                                           modified: 1_600_000_000_000_000_000, on: copy))
        try makePair("2024/other.jpg", copy: Data("another photo".utf8))
        let service = makeService()
        try await checked(service)

        let same = try await comparison(service, "2024/same.jpg")
        XCTAssertEqual(same.verdict, .identical)
        let dates = try await comparison(service, "2024/dates.jpg")
        guard case let .sameContent(differences) = dates.verdict else { return XCTFail("\(dates.verdict)") }
        XCTAssertEqual(differences.map(\.field), ["created", "modified"])
        XCTAssertEqual(
            ExternalDriveText.verdictDetail(dates, destinationName: "MEDIA"),
            "Only these details differ: creation date, modification date. "
                + "With a new name, the original moves to MEDIA/2024/dates (1).jpg.")
        let other = try await comparison(service, "2024/other.jpg")
        XCTAssertEqual(other.verdict, .different)
        XCTAssertTrue(trash.trashed.isEmpty, "comparing changes nothing")
    }

    /// Same size, other bytes: only the content tells them apart.
    func testCompareReadsTheContentWhenTheSizesMatch() async throws {
        try makePair("2024/a.jpg")
        let copy = dst.appendingPathComponent("2024/a.jpg")
        var bytes = try Data(contentsOf: copy)
        bytes[bytes.count - 3] ^= 0xFF
        try bytes.write(to: copy)
        let service = makeService()
        try await checked(service)
        let result = try await comparison(service, "2024/a.jpg")
        XCTAssertEqual(result.verdict, .different)
    }

    func testTheNewNameIsFreeInBothFolders() async throws {
        try makePair("2024/a.jpg", copy: Data("other".utf8))
        try makePhoto("2024/a (1).jpg", in: dst)
        try makePhoto("2024/a (2).jpg")
        let service = makeService()
        try await checked(service)
        let result = try await comparison(service, "2024/a.jpg")
        XCTAssertEqual(result.newPath, "2024/a (3).jpg")
    }

    func testCompareFailsWhenTheCopyIsGone() async throws {
        try makePair("2024/a.jpg")
        let service = makeService()
        try await checked(service)
        let unit = try XCTUnwrap(service.unit(containing: "2024/a.jpg"))
        try FileManager.default.removeItem(at: dst.appendingPathComponent("2024/a.jpg"))
        guard case let .failure(error) = await service.compare(unit) else { return XCTFail("should fail") }
        XCTAssertTrue(error.message.hasPrefix("Couldn't compare 2024/a.jpg with the drive: "), error.message)
    }

    /// Compare All goes through the listed files in order; a Live Photo's two rows are one comparison.
    func testUnitsOfTheListedFilesComeOnceAndInOrder() async throws {
        let (still, motion) = ("2024/b.HEIC", "2024/b.MOV")
        let service = makeService()
        service.review = ExternalDriveReview(entries: [], readyUnits: [], existingUnits: [
            ExternalDriveUnit(relativePaths: ["2024/a.jpg"], byteCount: 1),
            ExternalDriveUnit(relativePaths: [still, motion], byteCount: 2),
            ExternalDriveUnit(relativePaths: ["2024/c.jpg"], byteCount: 3)
        ])
        XCTAssertEqual(service.units(containing: ["2024/a.jpg", still, motion, "gone.jpg", "2024/c.jpg"]).map(\.id),
                       ["2024/a.jpg", still, "2024/c.jpg"])
    }

    // MARK: Trashing the original

    func testTrashingTheOriginalKeepsTheCopyAndClearsTheRow() async throws {
        try makePair("2024/a.jpg")
        try makePair("2024/b.jpg", copy: Data("other".utf8))
        let service = makeService()
        try await checked(service)

        for path in ["2024/a.jpg", "2024/b.jpg"] {
            let result = await service.resolve(try await comparison(service, path), .trashOriginal)
            XCTAssertEqual(result, .done, path)
            XCTAssertFalse(exists(src.appendingPathComponent(path)), path)
            XCTAssertTrue(exists(dst.appendingPathComponent(path)), path)
        }
        XCTAssertEqual(trash.trashed.map(\.lastPathComponent), ["a.jpg", "b.jpg"])
        XCTAssertEqual(service.review?.entries, [])
        XCTAssertEqual(service.review?.existingUnits, [])
        XCTAssertFalse(service.isRunning)
        XCTAssertEqual(service.step, .review)
        XCTAssertTrue(notifications.calls.isEmpty, "the owner is looking at the window")
        XCTAssertEqual(log.lines.last, "2024/b.jpg: original moved to the Trash")
    }

    func testNothingHappensWhenAFileChangedSinceTheComparison() async throws {
        for (index, folder) in [src!, dst!].enumerated() {
            for action in [ExternalDriveCompareAction.trashOriginal, .moveWithNewName] {
                // A move leaves the drive's file alone, so only the original has to be unchanged.
                if index == 1, action == .moveWithNewName { continue }
                let path = "2024/\(index)-\(action).jpg"
                try makePair(path, copy: Data("other".utf8))
                let service = makeService()
                try await checked(service)
                let compared = try await comparison(service, path)
                try Data("edited".utf8).write(to: folder.appendingPathComponent(path))

                let result = await service.resolve(compared, action)

                XCTAssertEqual(result, .failed("Changed since the comparison. Compare the files again."), path)
                XCTAssertTrue(exists(src.appendingPathComponent(path)), path)
                XCTAssertNotNil(service.unit(containing: path), "the row stays")
            }
        }
        XCTAssertTrue(trash.trashed.isEmpty)
    }

    // MARK: Moving with a new name

    func testMovingWithANewNameKeepsBothFiles() async throws {
        let other = Data("another photo".utf8)
        try makePair("Psy/Mia/2024/a.jpg", copy: other)
        let original = try Data(contentsOf: src.appendingPathComponent("Psy/Mia/2024/a.jpg"))
        let service = makeService()
        try await checked(service)

        let result = await service.resolve(try await comparison(service, "Psy/Mia/2024/a.jpg"), .moveWithNewName)

        XCTAssertEqual(result, .done)
        XCTAssertEqual(try Data(contentsOf: dst.appendingPathComponent("Psy/Mia/2024/a.jpg")), other)
        XCTAssertEqual(try Data(contentsOf: dst.appendingPathComponent("Psy/Mia/2024/a (1).jpg")), original)
        XCTAssertEqual(trash.trashed.map(\.lastPathComponent), ["a.jpg"])
        XCTAssertEqual(service.review?.entries, [])
        XCTAssertEqual(log.lines.last, "Psy/Mia/2024/a.jpg: moved as Psy/Mia/2024/a (1).jpg")
    }

    /// The pair stays a pair: both files get the same number, even when only one of the names is taken.
    func testALivePhotoIsRenamedAsAPair() throws {
        let paths = ["2024/a.HEIC", "2024/a.MOV"]
        for path in paths {
            try write("original \(path)", to: src, path)
            try write("other \(path)", to: dst, path)
        }
        try write("taken", to: dst, "2024/a (1).MOV")
        let mover = ExternalDriveMover(trash: trash.trash)
        let compared = try mover.compare(
            ExternalDriveUnit(relativePaths: paths, byteCount: 0), sourceRoot: src, destinationRoot: dst).get()
        XCTAssertEqual(compared.newPaths, ["2024/a.HEIC": "2024/a (2).HEIC", "2024/a.MOV": "2024/a (2).MOV"])

        XCTAssertEqual(mover.move(compared.unit, sourceRoot: src, destinationRoot: dst,
                                  checkedFingerprints: compared.sourceFingerprints,
                                  newPaths: compared.newPaths, progress: { _ in true }), .moved)
        XCTAssertEqual(try String(contentsOf: dst.appendingPathComponent("2024/a (2).MOV"), encoding: .utf8),
                       "original 2024/a.MOV")
        XCTAssertEqual(trash.trashed.count, 2)
    }

    /// One differing file makes the whole pair different.
    func testAPairIsIdenticalOnlyWhenBothFilesAre() throws {
        let paths = ["2024/a.HEIC", "2024/a.MOV"]
        try write("still", to: src, paths[0])
        try FileManager.default.createDirectory(
            at: dst.appendingPathComponent("2024"), withIntermediateDirectories: true)
        try CopyfileCopier().copy(from: src.appendingPathComponent(paths[0]),
                                  to: dst.appendingPathComponent(paths[0])) { _ in true }
        try write("motion", to: src, paths[1])
        try write("other motion", to: dst, paths[1])
        let compared = try ExternalDriveMover(trash: trash.trash).compare(
            ExternalDriveUnit(relativePaths: paths, byteCount: 0), sourceRoot: src, destinationRoot: dst).get()
        XCTAssertEqual(compared.verdict, .different)
    }

    func testANameTakenInTheMeantimeIsNeverOverwritten() async throws {
        try makePair("2024/a.jpg", copy: Data("other".utf8))
        let service = makeService()
        try await checked(service)
        let compared = try await comparison(service, "2024/a.jpg")
        try write("newcomer", to: dst, "2024/a (1).jpg")

        let result = await service.resolve(compared, .moveWithNewName)

        XCTAssertEqual(result, .failed("The new name was taken in the meantime. Compare the files again."))
        XCTAssertEqual(try String(contentsOf: dst.appendingPathComponent("2024/a (1).jpg"), encoding: .utf8),
                       "newcomer")
        XCTAssertTrue(exists(src.appendingPathComponent("2024/a.jpg")))
        XCTAssertTrue(trash.trashed.isEmpty)
    }

    func testCancellingTheMoveLeavesEverythingAsItWas() async throws {
        try makePair("2024/a.jpg", copy: Data("other".utf8))
        let gate = TransferGate()
        let service = makeService(copier: MoverHookCopier { _ in gate.arriveAndWait() })
        try await checked(service)
        let compared = try await comparison(service, "2024/a.jpg")

        let moving = Task { await service.resolve(compared, .moveWithNewName) }
        while !gate.hasArrived { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertTrue(service.isRunning)
        XCTAssertEqual(service.activityTitle, "Moving files to MEDIA")
        XCTAssertEqual(service.step, .review, "the list stays behind the sheet")
        service.cancel()
        gate.open()

        let result = await moving.value
        XCTAssertEqual(result, .cancelled)
        XCTAssertTrue(exists(src.appendingPathComponent("2024/a.jpg")))
        XCTAssertFalse(exists(dst.appendingPathComponent("2024/a (1).jpg")))
        XCTAssertNotNil(service.unit(containing: "2024/a.jpg"))
    }

    func testResolvingIsRefusedWithoutTheDriveSpaceOrWhileExporting() async throws {
        try makePair("2024/a.jpg", copy: Data("other".utf8))
        let service = makeService(freeBytes: 1), src = src!
        try await checked(service)
        let compared = try await comparison(service, "2024/a.jpg")

        guard case let .failed(space) = await service.resolve(compared, .moveWithNewName) else {
            return XCTFail("no space")
        }
        XCTAssertTrue(space.hasPrefix("Not enough space on MEDIA: "), space)

        service.isReservedForExport = { $0 == src }
        let exporting = await service.resolve(compared, .trashOriginal)
        XCTAssertEqual(
            exporting, .failed("Albums are being exported to this folder. Try again when the export finishes."))
        service.isReservedForExport = { _ in false }

        connection.isConnected = false
        let gone = await service.resolve(compared, .trashOriginal)
        XCTAssertEqual(gone, .failed("gone"))
        XCTAssertTrue(exists(src.appendingPathComponent("2024/a.jpg")))
    }

    // MARK: After a run

    /// "Trash Originals" leaves the different files; comparing them clears "Needs attention" one by one.
    func testComparingAfterARunClearsWhatNeededAttention() async throws {
        try makePair("2024/a.jpg")
        try makePair("2024/b.jpg", copy: Data("other".utf8))
        let service = makeService()
        try await checked(service)
        service.trashExistingOriginals()
        try await waitUntilIdle(service)
        let summary = try XCTUnwrap(service.summary)
        XCTAssertEqual(ExternalDriveText.attentionItems(summary, destinationName: "MEDIA").map(\.canCompare), [true])

        let result = await service.resolve(try await comparison(service, "2024/b.jpg"), .moveWithNewName)

        XCTAssertEqual(result, .done)
        let after = try XCTUnwrap(service.summary)
        XCTAssertEqual(service.step, .summary)
        XCTAssertEqual(after.needAttentionCount, 0)
        XCTAssertEqual(ExternalDriveText.attentionItems(after, destinationName: "MEDIA"), [])
        XCTAssertEqual(ExternalDriveText.headline(after, destinationName: "MEDIA"),
                       "Moved 1 of 2 originals to the Trash")
        XCTAssertEqual(ExternalDriveText.summarySubtitle(after),
                       "You compared the rest, so nothing needs attention.")
    }

    // MARK: What the sheet shows

    func testDetailsOfAPhotoAndAVideo() async throws {
        try makePhoto("2024/a.jpg")
        let photo = await ComparedFileDetails.read(src.appendingPathComponent("2024/a.jpg"))
        XCTAssertEqual(photo.width, 2)
        XCTAssertEqual(photo.height, 2)
        XCTAssertNil(photo.duration)
        XCTAssertEqual(photo.date.map(AppDateText.day), "1 Jun 2024")
        XCTAssertNotNil(photo.byteCount)

        let movie = src.appendingPathComponent("2024/v.mov")
        try await TestVideoFactory.makeVideo(at: movie, seconds: 2)
        let video = await ComparedFileDetails.read(movie)
        XCTAssertEqual(video.width, 64)
        XCTAssertEqual(video.height, 64)
        XCTAssertEqual(try XCTUnwrap(video.duration), 2, accuracy: 0.2)
    }

    func testComparedSizeNamesPixelsLengthAndBytes() {
        let photo = ComparedFileDetails(width: 4032, height: 3024, byteCount: 1_800_000)
        XCTAssertEqual(ExternalDriveText.comparedSize(photo), "4032 × 3024, 1.8 MB")
        let video = ComparedFileDetails(width: 1920, height: 1080, duration: 72.4, byteCount: 24_000_000)
        XCTAssertEqual(ExternalDriveText.comparedSize(video), "1920 × 1080, 1:12, 24 MB")
        XCTAssertEqual(ExternalDriveText.comparedSize(ComparedFileDetails()), "Unknown size")
    }

    // MARK: Fixtures

    /// The same photo in both folders, or `copy` on the drive instead.
    private func makePair(_ path: String, copy: Data? = nil) throws {
        try makePhoto(path)
        try makePhoto(path, in: dst)
        if let copy { try copy.write(to: dst.appendingPathComponent(path)) }
    }

    private func write(_ text: String, to root: URL, _ path: String) throws {
        let url = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func comparison(_ service: ExternalDriveTransferService, _ path: String) async throws
        -> ExternalDriveComparison {
        let unit = try XCTUnwrap(service.unit(containing: path))
        return try await service.compare(unit).get()
    }
}
