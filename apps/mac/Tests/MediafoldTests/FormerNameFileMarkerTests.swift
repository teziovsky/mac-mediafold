import Foundation
@testable import Mediafold
import XCTest

/// Extended attributes are written under the new name, and files tagged by the app under its
/// former name are still recognised.
final class FormerNameFileMarkerTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("FileMarkers-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    func testConvertedOriginalsAreMarkedUnderTheNewName() {
        XCTAssertEqual(LocalMediaConverter.conversionMarker, "com.teziovsky.mediafold.converted-media")
    }

    func testConversionMarkerUnderTheNewNameIsRead() throws {
        let original = try file("Mia.mp4", attribute: "com.teziovsky.mediafold.converted-media", value: "Mia-c.mp4")
        XCTAssertTrue(LocalMediaConverter.hasConversionMarker(original))
        XCTAssertEqual(LocalMediaConverter.convertedTwinName(of: original), "Mia-c.mp4")
    }

    func testConversionMarkerUnderTheFormerNameIsStillRead() throws {
        let original = try file("Mia.mp4", attribute: "com.teziovsky.utilities.converted-media", value: "Mia-c.mp4")
        XCTAssertTrue(LocalMediaConverter.hasConversionMarker(original))
        XCTAssertEqual(LocalMediaConverter.convertedTwinName(of: original), "Mia-c.mp4")
    }

    func testExportedFilesAreTaggedUnderTheNewName() throws {
        let exported = try file("IMG_1.HEIC")
        PhotoAssetExporter.markExported(exported, assetIdentifier: "ASSET/L0/001")
        XCTAssertGreaterThan(getxattr(exported.path, "com.teziovsky.mediafold.photos-asset-id", nil, 0, 0, 0), 0)
        XCTAssertEqual(getxattr(exported.path, "com.teziovsky.utilities.photos-asset-id", nil, 0, 0, 0), -1)
    }

    func testExportsTaggedUnderTheFormerNameAreRecognised() throws {
        let exported = try file(
            "IMG_1.HEIC", attribute: "com.teziovsky.utilities.photos-asset-id", value: "ASSET/L0/001"
        )
        XCTAssertEqual(
            PhotoAssetExporter.existingExport(ofAssetIdentifier: "ASSET/L0/001", filename: "IMG_1.HEIC", in: root),
            exported
        )
    }

    private func file(_ name: String, attribute: String? = nil, value: String = "") throws -> URL {
        let url = root.appendingPathComponent(name)
        try Data([1, 2, 3]).write(to: url)
        if let attribute {
            let bytes = Array(value.utf8)
            XCTAssertEqual(setxattr(url.path, attribute, bytes, bytes.count, 0, 0), 0)
        }
        return url
    }
}
