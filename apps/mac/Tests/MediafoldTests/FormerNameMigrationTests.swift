import Foundation
@testable import Mediafold
import XCTest

/// Settings saved under the app's former name are copied once, so an update keeps them.
final class FormerNameMigrationTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "FormerNameMigrationTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testCopiesEverySettingWhenNothingIsSavedYet() {
        let bookmark = Data([1, 2, 3])
        let former: [String: Any] = [
            "excludedAlbumSuffix": "_zgrane", "keepOriginals": false, "sourceBookmark": bookmark
        ]

        FormerNameMigration.copySettings(from: former, to: defaults)

        XCTAssertEqual(defaults.string(forKey: "excludedAlbumSuffix"), "_zgrane")
        XCTAssertEqual(defaults.object(forKey: "keepOriginals") as? Bool, false)
        XCTAssertEqual(defaults.data(forKey: "sourceBookmark"), bookmark)
    }

    func testKeepsSettingsAlreadySavedUnderTheNewName() {
        defaults.set("_done", forKey: "excludedAlbumSuffix")

        FormerNameMigration.copySettings(from: ["excludedAlbumSuffix": "_zgrane"], to: defaults)

        XCTAssertEqual(defaults.string(forKey: "excludedAlbumSuffix"), "_done")
    }

    func testCopiesOnlyOnce() {
        FormerNameMigration.copySettings(from: ["a": 1], to: defaults)
        defaults.removeObject(forKey: "a")

        FormerNameMigration.copySettings(from: ["a": 1, "b": 2], to: defaults)

        XCTAssertNil(defaults.object(forKey: "a"), "A setting removed after the copy stays removed")
        XCTAssertNil(defaults.object(forKey: "b"))
    }

    func testWithoutTheFormerAppThereIsNothingToCopyAndItIsNotTriedAgain() {
        FormerNameMigration.copySettings(from: nil, to: defaults)
        FormerNameMigration.copySettings(from: ["a": 1], to: defaults)

        XCTAssertNil(defaults.object(forKey: "a"))
    }
}
