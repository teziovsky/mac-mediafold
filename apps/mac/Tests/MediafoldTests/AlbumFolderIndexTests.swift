import Foundation
@testable import Mediafold
import XCTest

final class AlbumFolderIndexTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AlbumFolderIndex-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    func testMatchesAtEveryDepth() throws {
        try makeFolders("Rozne2", "Psy/Nero", "Imprezy/Wesela/Ania")
        XCTAssertEqual(matches("Rozne2"), ["Rozne2"])
        XCTAssertEqual(matches("Nero"), ["Psy/Nero"])
        XCTAssertEqual(matches("Ania"), ["Imprezy/Wesela/Ania"])
    }

    func testIgnoresCaseDiacriticsAndSeparators() throws {
        try makeFolders("Samochody/Honda_Civic_VIII", "Działka", "Samochody/CX_30", "Psy/Nero 2")
        XCTAssertEqual(matches("Honda Civic VIII"), ["Samochody/Honda_Civic_VIII"])
        XCTAssertEqual(matches("dzialka"), ["Działka"])
        XCTAssertEqual(matches("CX-30"), ["Samochody/CX_30"])
        XCTAssertEqual(matches("Nero"), [])
    }

    /// A newer search has replaced it.
    func testACancelledSearchStops() async throws {
        try makeFolders("Rozne")
        let root = root!
        let search = Task.detached {
            while !Task.isCancelled { await Task.yield() }
            return AlbumFolderIndex.build(root: root, videoFolderName: "Videos").matches(albumNamed: "Rozne")
        }
        search.cancel()
        let matches = await search.value
        XCTAssertEqual(matches, [])
    }

    /// Folders copied from other disks can keep "ę" as "e" and a combining mark.
    func testMatchesDecomposedNames() throws {
        try makeFolders("Święta".decomposedStringWithCanonicalMapping)
        XCTAssertEqual(matches("Święta".precomposedStringWithCanonicalMapping).count, 1)
        XCTAssertEqual(matches("Święta".decomposedStringWithCanonicalMapping).count, 1)
        XCTAssertEqual(matches("Swieta").count, 1)
    }

    func testReturnsEveryMatch() throws {
        try makeFolders("Rozne", "Imprezy/Rozne")
        XCTAssertEqual(matches("Rozne"), ["Imprezy/Rozne", "Rozne"])
    }

    func testSkipsFoldersThatAreNotTargets() throws {
        try makeFolders(".ukryty", "Psy/2026/Lato", "Psy/_Filmy/Klipy", "Test.app/Srodek")
        let outside = FileManager.default.temporaryDirectory
            .appendingPathComponent("AlbumFolderIndexOutside-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: outside) }
        try FileManager.default.createDirectory(
            at: outside.appendingPathComponent("Daleko"), withIntermediateDirectories: true
        )
        try FileManager.default.createSymbolicLink(
            at: root.appendingPathComponent("Skrot"), withDestinationURL: outside
        )
        for name in [".ukryty", "2026", "Lato", "_Filmy", "Klipy", "Srodek", "Daleko", "Skrot"] {
            XCTAssertEqual(matches(name), [], name)
        }
        XCTAssertEqual(matches("Psy"), ["Psy"])
    }

    func testBlankNameMatchesNothing() throws {
        try makeFolders("Rozne", "_")
        XCTAssertEqual(matches(" "), [])
        XCTAssertEqual(matches("_"), [])
    }

    private func makeFolders(_ paths: String...) throws {
        for path in paths {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(path, isDirectory: true), withIntermediateDirectories: true
            )
        }
    }

    private func matches(_ name: String) -> [String] {
        let base = root.resolvingSymlinksInPath().path + "/"
        return AlbumFolderIndex.build(root: root, videoFolderName: "_Filmy").matches(albumNamed: name)
            .map { $0.resolvingSymlinksInPath().path.replacingOccurrences(of: base, with: "") }
    }
}
