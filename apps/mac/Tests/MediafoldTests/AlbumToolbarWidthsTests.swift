import XCTest
@testable import Mediafold

final class AlbumToolbarWidthsTests: XCTestCase {
    /// Beside the sidebar of the smallest window; the buttons and gaps take 390 points of it.
    func testNamesLeaveRoomForTheButtonsInTheSmallestWindow() {
        let widths = AlbumToolbarWidths(contentWidth: 652, hasFolder: true)
        XCTAssertLessThanOrEqual(widths.title + widths.folder, 652 - 390)
        XCTAssertGreaterThan(widths.title, 100)
        XCTAssertGreaterThan(widths.folder, 100)
    }

    func testTitleTakesTheWholeRoomWithoutAFolder() {
        XCTAssertEqual(AlbumToolbarWidths(contentWidth: 652, hasFolder: false).title, 262)
    }

    func testNamesGrowWithTheWindow() {
        let widths = AlbumToolbarWidths(contentWidth: 1200, hasFolder: true)
        XCTAssertGreaterThan(widths.title, 400)
        XCTAssertEqual(widths.folder, 176, "the folder's name is in its menu too")
    }

    func testUnknownWidthCountsAsTheSmallestWindow() {
        XCTAssertEqual(AlbumToolbarWidths(contentWidth: 0, hasFolder: false).title, 262)
    }
}
