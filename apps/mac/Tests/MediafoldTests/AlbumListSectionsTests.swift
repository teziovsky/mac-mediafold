@testable import Mediafold
import XCTest

/// Which group each album is in on the album list, and what its row offers.
final class AlbumListSectionsTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/media/Psy", isDirectory: true)

    func testSections() {
        let names = ["Auta", "Imprezy", "Nero", "Psy", "Rozne", "Wakacje", "Zrzuty"]
        let albums = names.map { PhotoAlbum.test($0) }
        var waiting = ExportJob(album: albums[6], folder: folder, run: 1)
        waiting.state = .waiting
        var finished = ExportJob(album: albums[3], folder: folder, run: 1)
        finished.state = .finished

        let sections = AlbumListSections.make(
            albums: albums,
            folders: [
                "id-Psy": .available(folder), "id-Rozne": .unavailable(path: "/gone"), "id-Zrzuty": .available(folder)
            ],
            suggestions: ["id-Auta": .one(folder), "id-Imprezy": .several([folder, folder])],
            jobs: [waiting, finished]
        )

        XCTAssertEqual(sections.linked.map(\.album.name), ["Psy", "Rozne", "Zrzuty"])
        XCTAssertEqual(sections.unlinked.map(\.album.name), ["Auta", "Imprezy", "Nero", "Wakacje"])
        XCTAssertEqual(sections.ready.map(\.name), ["Psy"])
        XCTAssertEqual(sections.singleMatches.map(\.0.name), ["Auta"])
        XCTAssertEqual(sections.unlinked[1].suggestion, .several([folder, folder]))
        XCTAssertEqual(sections.unlinked[2].suggestion, FolderSuggestion.none)
        XCTAssertNil(sections.linked[0].job, "a finished export is over")
        XCTAssertEqual(sections.linked[2].job?.state, .waiting)
    }

    /// Its folder can't change now, so it is not offered.
    func testAnAlbumBeingExportedIsNoMatch() {
        let album = PhotoAlbum.test("Auta")
        let sections = AlbumListSections.make(
            albums: [album], folders: [:], suggestions: [album.id: .one(folder)],
            jobs: [ExportJob(album: album, folder: folder, run: 1)]
        )
        XCTAssertTrue(sections.singleMatches.isEmpty)
    }

    func testPathsStartAtTheMainFolder() {
        let main = URL(fileURLWithPath: "/media/Homelab", isDirectory: true)
        func path(_ path: String) -> String {
            AlbumListSections.path(of: URL(fileURLWithPath: path, isDirectory: true), below: main)
        }
        XCTAssertEqual(path("/media/Homelab/Psy/Nero"), "Homelab/Psy/Nero")
        XCTAssertEqual(path("/media/Homelab2/Nero"), "/media/Homelab2/Nero")
        XCTAssertEqual(path("/media/Homelab"), "Homelab")
        XCTAssertEqual(AlbumListSections.path(of: main, below: nil), "/media/Homelab")
    }
}
