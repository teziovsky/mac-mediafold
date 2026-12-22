import Foundation
@testable import Mediafold
import XCTest

/// Folder and album names default to English; installs from the former app keep their Polish ones.
final class FolderNameSettingsTests: XCTestCase {
    private let keys = ["excludedAlbumSuffix", AppSettings.doneAlbumsFolderNameKey, AppSettings.videoFolderNameKey]
    private var saved: [String: Any] = [:]

    override func setUp() {
        for key in keys {
            saved[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    override func tearDown() {
        for key in keys {
            UserDefaults.standard.set(saved[key], forKey: key)
        }
    }

    func testDefaultsAreEnglish() {
        XCTAssertEqual(AppSettings.excludedAlbumSuffix, "_exported")
        XCTAssertEqual(AppSettings.doneAlbumsFolderName, "_exported")
        XCTAssertEqual(AppSettings.videoFolderName, "Videos")
    }

    func testVideoFolderNameIsSaved() {
        AppSettings.videoFolderName = "Clips"
        XCTAssertEqual(AppSettings.videoFolderName, "Clips")
    }

    func testVideoFolderNameIsTrimmed() {
        XCTAssertEqual(AppSettings.videoFolderName(fromSetting: "  _Filmy "), "_Filmy")
    }

    func testUnusableVideoFolderNamesFallBackToTheDefault() {
        for name in ["", "   ", "a/b", "a:b", ".", "..", ".hidden", "2024"] {
            XCTAssertEqual(AppSettings.videoFolderName(fromSetting: name), "Videos", name)
        }
    }

    func testFormerAppInstallsKeepThePolishNames() {
        let defaults = UserDefaults(suiteName: "FolderNameSettingsTests-\(UUID().uuidString)")!

        FormerNameMigration.copySettings(from: ["keepOriginals": true], to: defaults)

        XCTAssertEqual(defaults.string(forKey: "excludedAlbumSuffix"), "_zgrane")
        XCTAssertEqual(defaults.string(forKey: AppSettings.doneAlbumsFolderNameKey), "_zgrane")
        XCTAssertEqual(defaults.string(forKey: AppSettings.videoFolderNameKey), "_Filmy")
    }

    func testNamesChosenInTheFormerAppWin() {
        let defaults = UserDefaults(suiteName: "FolderNameSettingsTests-\(UUID().uuidString)")!

        FormerNameMigration.copySettings(from: ["excludedAlbumSuffix": "_done"], to: defaults)

        XCTAssertEqual(defaults.string(forKey: "excludedAlbumSuffix"), "_done")
    }

    func testNewInstallsGetNoPolishNames() {
        let defaults = UserDefaults(suiteName: "FolderNameSettingsTests-\(UUID().uuidString)")!

        FormerNameMigration.copySettings(from: nil, to: defaults)

        XCTAssertNil(defaults.object(forKey: "excludedAlbumSuffix"))
        XCTAssertNil(defaults.object(forKey: AppSettings.videoFolderNameKey))
    }

    func testPlannerUsesTheVideoFolderName() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let video = root.appendingPathComponent("Trips/video.mov")
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2024, month: 7, day: 1))!

        let item = try XCTUnwrap(LocalMediaOrganizationPlanner.makeCandidate(
            fileURL: video, relativePath: "Trips/video.mov", rootDirectory: root,
            evidence: [FileDateEvidence(source: .filesystemCreation, date: date)],
            isVideo: true, videoFolderName: "_Filmy"
        ))

        XCTAssertEqual(item.destinationRelativePath, "Trips/2024/_Filmy/video.mov")
        XCTAssertEqual(item.videoFolderName, "_Filmy")
    }

    func testOrganizeSubtitleNamesTheVideoFolder() {
        XCTAssertEqual(
            LocalMediaText.organizeSubtitle(moves: 2, scanned: 3, alreadyOrganized: 1, videoFolderName: "Clips"),
            "2 moves planned from 3 files, 1 already organized. Videos go under YYYY/Clips."
        )
    }
}
