import AppKit
import ImageIO
@testable import Mediafold
import XCTest

/// The Compare sheet's size, and the zoom its two pictures share.
@MainActor
final class ComparePictureTests: XCTestCase {
    // MARK: Size

    func testTheSheetGrowsWithTheScreenAndStaysOnIt() {
        let screen = CGRect(x: 0, y: 0, width: 1728, height: 1080)
        let centered = CompareSheetSize.fitting(window: CGRect(x: 314, y: 220, width: 1100, height: 640), in: screen)
        XCTAssertEqual(centered.width, CompareSheetSize.maxWidth)
        XCTAssertGreaterThan(centered.pictureHeight, 400)

        // In a corner less fits, because a sheet stays centered on its window.
        let corner = CompareSheetSize.fitting(window: CGRect(x: 0, y: 440, width: 1100, height: 640), in: screen)
        XCTAssertEqual(corner.width, 1100 - 2 * CompareSheetSize.margin)
        for (window, size) in [(CGRect(x: 314, y: 220, width: 1100, height: 640), centered),
                               (CGRect(x: 0, y: 440, width: 1100, height: 640), corner)] {
            let height = size.pictureHeight + CompareSheetSize.chromeHeight
            XCTAssertLessThanOrEqual(window.midX + size.width / 2, screen.maxX)
            XCTAssertGreaterThanOrEqual(window.midX - size.width / 2, screen.minX)
            XCTAssertGreaterThanOrEqual(window.maxY - height, screen.minY)
        }
    }

    func testTheSheetIsNeverSmallerThanItsMinimum() {
        let size = CompareSheetSize.fitting(
            window: CGRect(x: -800, y: -500, width: 1100, height: 640),
            in: CGRect(x: 0, y: 0, width: 1280, height: 720))
        XCTAssertEqual(size, .minimum)
    }

    // MARK: Zoom

    func testZoomingOnePictureZoomsAndScrollsTheOther() {
        let zoom = PictureZoom()
        let (left, right) = (makeView(zoom), makeView(zoom))

        left.setMagnification(4, centeredAt: CGPoint(x: 300, y: 50))

        XCTAssertEqual(right.magnification, 4, accuracy: 0.001)
        XCTAssertEqual(right.contentView.bounds, left.contentView.bounds)
        XCTAssertEqual(zoom.magnification, 4, accuracy: 0.001)

        right.contentView.scroll(to: CGPoint(x: 10, y: 20))
        XCTAssertEqual(left.contentView.bounds.origin, CGPoint(x: 10, y: 20))
    }

    func testTheButtonsStayWithinTheRangeAndFitGoesBack() {
        let zoom = PictureZoom()
        let (left, right) = (makeView(zoom), makeView(zoom))
        XCTAssertFalse(zoom.canZoomOut)

        for _ in 0..<10 { zoom.zoomIn() }
        XCTAssertEqual(zoom.magnification, PictureZoom.range.upperBound, accuracy: 0.001)
        XCTAssertFalse(zoom.canZoomIn)
        XCTAssertTrue(zoom.canZoomOut)

        zoom.fit()
        for view in [left, right] {
            XCTAssertEqual(view.magnification, 1, accuracy: 0.001)
            XCTAssertEqual(view.contentView.bounds, CGRect(x: 0, y: 0, width: 400, height: 300))
        }
        XCTAssertFalse(zoom.canZoomOut)
    }

    func testDoubleClickZoomsInAndThenBack() {
        let zoom = PictureZoom()
        let (left, right) = (makeView(zoom), makeView(zoom))
        left.toggleZoom(at: CGPoint(x: 200, y: 150))
        XCTAssertEqual(right.magnification, PictureZoom.doubleClick, accuracy: 0.001)
        right.toggleZoom(at: CGPoint(x: 200, y: 150))
        XCTAssertEqual(left.magnification, 1, accuracy: 0.001)
    }

    /// Zoomed in, the preview made for the sheet would be a blur.
    func testTheZoomedPictureHasTheFilesOwnPixels() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 3000, height: 2000, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil))
        // Turned by 90°, as an iPhone stores a portrait picture.
        CGImageDestinationAddImage(
            destination, try XCTUnwrap(context.makeImage()), [kCGImagePropertyOrientation: 6] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        let image = await ComparedFilePreview.fullSize(of: url)
        XCTAssertEqual(image?.size, CGSize(width: 2000, height: 3000))
    }

    private func makeView(_ zoom: PictureZoom) -> PictureScrollView {
        let view = PictureScrollView(zoom: zoom)
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 300)
        view.layoutSubtreeIfNeeded()
        return view
    }
}
