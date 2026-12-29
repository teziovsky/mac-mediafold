@testable import Mediafold
import XCTest

final class FolderOverlapTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        try await super.setUp()
        root = try makeTemporaryFolder()
        for path in ["Media/Psy/Nero", "Media/Rozne", "Media2"] {
            try FileManager.default.createDirectory(at: url(path), withIntermediateDirectories: true)
        }
        try FileManager.default.createSymbolicLink(at: url("Link"), withDestinationURL: url("Media/Psy"))
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
    }

    func testOverlapping() {
        XCTAssertTrue(FolderOverlap.overlaps(url("Media"), url("Media")))
        XCTAssertTrue(FolderOverlap.overlaps(url("Media"), url("Media/Psy/Nero")))
        XCTAssertTrue(FolderOverlap.overlaps(url("Media/Psy/Nero"), url("Media")))
        XCTAssertTrue(FolderOverlap.overlaps(url("Link/Nero"), url("Media/Psy")))
        XCTAssertTrue(FolderOverlap.overlaps(url("media/PSY"), url("Media")))
    }

    func testApart() {
        XCTAssertFalse(FolderOverlap.overlaps(url("Media"), url("Media2")))
        XCTAssertFalse(FolderOverlap.overlaps(url("Media/Rozne"), url("Media/Psy")))
        XCTAssertFalse(FolderOverlap.overlaps(url("Link"), url("Media/Rozne")))
    }

    private func url(_ path: String) -> URL { root.appendingPathComponent(path, isDirectory: true) }
}
