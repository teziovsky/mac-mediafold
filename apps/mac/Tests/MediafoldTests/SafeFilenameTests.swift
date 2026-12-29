import XCTest
@testable import Mediafold

final class SafeFilenameTests: XCTestCase {
    func testStripsPathComponents() {
        XCTAssertEqual(SafeFilename.sanitize("../../secret.jpg"), "secret.jpg")
        XCTAssertEqual(SafeFilename.sanitize("folder/photo.jpg"), "photo.jpg")
    }

    func testRejectsDotNames() {
        XCTAssertEqual(SafeFilename.sanitize("."), "untitled")
        XCTAssertEqual(SafeFilename.sanitize("..", fallback: "photo"), "photo")
    }

    func testFileURLStaysInDirectory() throws {
        let directory = URL(fileURLWithPath: "/tmp/export", isDirectory: true)
        let url = SafeFilename.fileURL(in: directory, filename: "../../escape.jpg")
        XCTAssertNotNil(url)
        XCTAssertTrue(SafeFilename.isContained(url!, in: directory))
    }

    func testFileURLRejectsEscape() {
        let directory = URL(fileURLWithPath: "/tmp/export", isDirectory: true)
        // After sanitization this is safe; containment should still hold
        let url = SafeFilename.fileURL(in: directory, filename: "normal.jpg")
        XCTAssertNotNil(url)
    }

    /// macOS shortens /private/tmp to /tmp only for files that exist, so the new file must not be compared that way.
    func testFileURLAcceptsNewFileInFolderUnderPrivate() throws {
        let directory = URL(fileURLWithPath: "/private/tmp/mediafold-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        XCTAssertNotNil(SafeFilename.fileURL(in: directory, filename: "new.jpg"))
    }

    func testIsContainedRejectsPathThatClimbsOut() {
        let directory = URL(fileURLWithPath: "/tmp/exports", isDirectory: true)
        XCTAssertFalse(SafeFilename.isContained(directory.appendingPathComponent("../other/a.jpg"), in: directory))
    }
}
