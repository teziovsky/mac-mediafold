import Foundation
@testable import Mediafold
import XCTest

final class AppDateTextTests: XCTestCase {
    override func tearDown() {
        AppStrings.language = "en"
        super.tearDown()
    }

    func testDateFollowsLanguage() throws {
        let date = try XCTUnwrap(Self.date(2019, 7, 14, 18, 5))
        XCTAssertEqual(AppDateText.dateTime(date), "14 Jul 2019, 18:05")
        AppStrings.language = "pl"
        XCTAssertEqual(AppDateText.dateTime(date), "14 lip 2019, 18:05")
        XCTAssertEqual(AppDateText.day(date), "14 lip 2019")
    }

    func testNumberFollowsLanguage() {
        XCTAssertEqual(AppText.number(12345), "12,345")
        AppStrings.language = "pl"
        XCTAssertEqual(AppText.number(12345), "12\u{00A0}345")
    }

    func testSizeFollowsLanguage() {
        XCTAssertEqual(AppText.size(1_200_000), "1.2 MB")
        XCTAssertEqual(AppText.size(nil), "Unknown size")
        AppStrings.language = "pl"
        XCTAssertEqual(AppText.size(1_200_000), "1,2 MB")
        XCTAssertEqual(AppText.size(nil), "Nieznany rozmiar")
    }

    func testUsesOneEnglishFormatWhateverTheMacsRegion() throws {
        let date = try XCTUnwrap(Self.date(2019, 7, 14, 18, 5))
        XCTAssertEqual(AppDateText.dateTime(date), "14 Jul 2019, 18:05")
        XCTAssertEqual(AppDateText.day(date), "14 Jul 2019")
    }

    func testShowsSecondsOnlyWhenTheMinutesWouldLookTheSame() throws {
        let date = try XCTUnwrap(Self.date(2019, 7, 14, 18, 5))
        XCTAssertEqual(AppDateText.change(from: date.addingTimeInterval(120), to: date).old, "14 Jul 2019, 18:07")
        let close = AppDateText.change(from: date.addingTimeInterval(9), to: date)
        XCTAssertEqual(close.old, "14 Jul 2019, 18:05:09")
        XCTAssertEqual(close.new, "14 Jul 2019, 18:05:00")
    }

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date? {
        Calendar(identifier: .gregorian).date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )
    }
}

final class LocalMediaTextTests: XCTestCase {
    func testConvertSubtitle() {
        XCTAssertEqual(
            LocalMediaText.convertSubtitle(count: 42, summary: nil),
            "42 HEIC images or videos in old formats need conversion. Nothing is converted until you confirm."
        )
        XCTAssertEqual(
            LocalMediaText.convertSubtitle(count: 1, summary: nil),
            "1 HEIC image or video in an old format needs conversion. Nothing is converted until you confirm."
        )
        XCTAssertEqual(LocalMediaText.convertSubtitle(count: 0, summary: nil), "No media needs conversion.")
        XCTAssertEqual(
            LocalMediaText.convertSubtitle(
                count: 0, summary: LocalMediaConversionSummary(converted: 40, failed: 2, total: 42)
            ),
            "40 converted, 2 failed."
        )
    }

    func testConversionRowSaysWhatHappensToTheOriginal() {
        XCTAssertEqual(
            LocalMediaText.conversionDetail(destination: "2019/IMG_2041.jpg", keepsOriginal: false, renamed: false),
            "Becomes IMG_2041.jpg. Original goes to the Trash after its copy is checked"
        )
        XCTAssertEqual(
            LocalMediaText.conversionDetail(destination: "IMG_2041-1.jpg", keepsOriginal: true, renamed: true),
            "Becomes IMG_2041-1.jpg, renamed because the name is taken. Original is kept"
        )
    }

    func testRepairSubtitle() {
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 284, wrong: 214, repaired: 0, remaining: 214),
            "284 files scanned, 214 have a wrong date. Nothing changes until you confirm."
        )
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 284, wrong: 1, repaired: 0, remaining: 1),
            "284 files scanned, 1 has a wrong date. Nothing changes until you confirm."
        )
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 284, wrong: 0, repaired: 0, remaining: 0),
            "284 files scanned. No incorrect dates found."
        )
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 284, wrong: 214, repaired: 100, remaining: 114),
            "284 files scanned, 100 of 214 dates fixed, 114 remaining."
        )
        XCTAssertEqual(
            LocalMediaText.repairSubtitle(scanned: 284, wrong: 214, repaired: 212, remaining: 0),
            "284 files scanned, 212 of 214 dates fixed."
        )
    }

    func testOrganizeSubtitle() {
        XCTAssertEqual(
            LocalMediaText.organizeSubtitle(moves: 318, scanned: 884, alreadyOrganized: 551, videoFolderName: "Videos"),
            "318 moves planned from 884 files, 551 already organized. Videos go under YYYY/Videos."
        )
        XCTAssertEqual(
            LocalMediaText.organizeSubtitle(moves: 0, scanned: 884, alreadyOrganized: 884, videoFolderName: "Videos"),
            "All 884 scanned files are already organized."
        )
    }

    func testOrganizeRow() throws {
        let date = try XCTUnwrap(AppDateTextTests.date(2023, 5, 8))
        XCTAssertEqual(
            LocalMediaText.organizationDetail(
                destination: "2023/IMG_7731.jpg", date: date, source: .exifOriginal, renamed: false
            ),
            "Moves to 2023/IMG_7731.jpg, 8 May 2023 from EXIF Date Taken"
        )
        XCTAssertEqual(
            LocalMediaText.organizationDetail(
                destination: "2023/IMG_7740-1.jpg", date: date, source: .exifOriginal, renamed: true
            ),
            "Moves to 2023/IMG_7740-1.jpg, renamed because the name is taken"
        )
    }

    func testRepairButtonNamesTheChunk() {
        XCTAssertEqual(LocalMediaText.chunkTitle(nil), "All files")
        XCTAssertEqual(LocalMediaText.chunkTitle(100), "100 files")
    }

    func testSummaryHeader() {
        let clean = LocalMediaText.summaryHeader(LocalMediaOrganizationSummary(moved: 318, total: 318))
        XCTAssertEqual(clean.title, "318 files organized")
        XCTAssertEqual(clean.subtitle, "Every file is in its year folder.")
        let failed = LocalMediaText.summaryHeader(LocalMediaOrganizationSummary(moved: 1, failed: 2, total: 3))
        XCTAssertEqual(failed.title, "1 file organized")
        XCTAssertEqual(failed.subtitle, "2 files could not be moved. They stayed where they were.")
        let cancelled = LocalMediaText.summaryHeader(
            LocalMediaOrganizationSummary(moved: 5, total: 9, wasCancelled: true)
        )
        XCTAssertEqual(cancelled.subtitle, "Cancelled. Files already moved stay in their year folders.")
        XCTAssertEqual(LocalMediaText.summaryHeader(nil).title, "Nothing to organize")
    }
}

final class HomeStatusTests: XCTestCase {
    func testDriveStatus() {
        XCTAssertEqual(
            HomeStatus.drive(name: "MEDIA", preflight: .ready(freeBytes: 1)),
            .init(level: .good, text: "MEDIA connected")
        )
        XCTAssertEqual(
            HomeStatus.drive(name: "MEDIA", preflight: .notConnected("…")),
            .init(level: .warning, text: "MEDIA not connected")
        )
        XCTAssertEqual(
            HomeStatus.drive(name: "the drive", preflight: .notChosen), .init(level: .neutral, text: "Not chosen")
        )
    }

    func testPhotosStatus() {
        XCTAssertEqual(HomeStatus.photos(.authorized), .init(level: .good, text: "Allowed"))
        XCTAssertEqual(HomeStatus.photos(.notDetermined), .init(level: .neutral, text: "Not asked yet"))
        XCTAssertEqual(HomeStatus.photos(.limited), .init(level: .warning, text: "Limited access"))
        XCTAssertEqual(HomeStatus.photos(.denied), .init(level: .warning, text: "Not allowed"))
    }
}

/// The album list in Settings switches albums on ("shown"), while the stored set keeps the hidden ones.
@MainActor
final class ShownAlbumsTests: XCTestCase {
    func testShowingAnAlbumRemovesItFromTheHiddenOnes() {
        let original = AppSettings.omittedFromOrganizeAlbumIDs
        defer { AppSettings.omittedFromOrganizeAlbumIDs = original }
        let state = AppState()
        let album = PhotoAlbum(
            id: "shown-test", name: "a", mediaCount: 1, photoCount: 1, videoCount: 0, collectionIdentifier: "a"
        )
        XCTAssertTrue(state.isAlbumShown(album))
        state.setAlbum(album, shown: false)
        XCTAssertFalse(state.isAlbumShown(album))
        XCTAssertTrue(AppSettings.omittedFromOrganizeAlbumIDs.contains("shown-test"))
        state.setAlbum(album, shown: true)
        XCTAssertTrue(state.isAlbumShown(album))
    }
}
