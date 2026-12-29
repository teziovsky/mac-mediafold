import Foundation
@testable import Mediafold
import XCTest

/// Stands in for the Photos export: every album waits until the test finishes it.
@MainActor
final class FakeAlbumExport {
    private(set) var started: [String] = []
    private(set) var folders: [URL] = []
    private var waiting: [String: CheckedContinuation<AlbumExportResult?, Never>] = [:]
    private var report: [String: @MainActor (OrganizeProgress) -> Void] = [:]

    func export(
        _ album: PhotoAlbum, to folder: URL, progress: @escaping @MainActor (OrganizeProgress) -> Void
    ) async -> AlbumExportResult {
        started.append(album.name)
        folders.append(folder)
        report[album.name] = progress
        let result = await withCheckedContinuation { waiting[album.name] = $0 }
        return result ?? AlbumExportResult(progress: .test(
            Task.isCancelled ? 0 : album.mediaCount, of: album.mediaCount, isComplete: true,
            wasCancelled: Task.isCancelled
        ))
    }

    func progress(_ name: String, _ current: Int, of total: Int, filename: String = "") {
        report[name]?(.test(current, of: total, filename: filename))
    }

    /// Ends the export; without a result the album is done, or cancelled if the queue asked for that.
    func finish(_ name: String, _ result: AlbumExportResult? = nil) {
        waiting.removeValue(forKey: name)?.resume(returning: result)
    }
}

extension OrganizeProgress {
    static func test(
        _ current: Int, of total: Int, filename: String = "", failed: Int = 0, isComplete: Bool = false,
        wasCancelled: Bool = false
    ) -> OrganizeProgress {
        OrganizeProgress(
            current: current, total: total, filename: filename, failedCount: failed, skippedCount: 0,
            movedCount: current - failed, isComplete: isComplete, wasCancelled: wasCancelled
        )
    }
}

extension PhotoAlbum {
    static func test(_ name: String, count: Int = 1) -> PhotoAlbum {
        PhotoAlbum(
            id: "id-\(name)", name: name, mediaCount: count, photoCount: count, videoCount: 0,
            collectionIdentifier: "id-\(name)"
        )
    }
}

/// Waits for something the queue does on its own.
@MainActor
func eventually(
    _ what: String, timeout: TimeInterval = 3, file: StaticString = #filePath, line: UInt = #line,
    _ condition: () -> Bool
) async {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        guard Date() < deadline else { return XCTFail("Timed out: \(what)", file: file, line: line) }
        try? await Task.sleep(for: .milliseconds(5))
    }
}

extension AppState {
    /// The app in Export iCloud Photos, with a fake export and its own link store.
    static func test(
        export fake: FakeAlbumExport, defaults: UserDefaults,
        drive: ExternalDriveTransferService = ExternalDriveTransferService()
    ) -> AppState {
        let state = AppState(
            albumLinks: AlbumLinkStore(defaults: defaults),
            exportQueue: ExportQueue(
                export: { await fake.export($0, to: $1, progress: $2) }, folderExists: { _ in true },
                notify: { _, _ in }, requestNotificationPermission: {}, isAppActive: { true }
            ),
            externalDriveService: drive
        )
        state.playsAlertSound = false
        state.isPresentingModalUI = { false }
        state.route = .photos
        return state
    }
}

@MainActor
func assertNotice(
    _ decision: CommandDecision, contains fragment: String, file: StaticString = #filePath, line: UInt = #line
) {
    guard case let .notice(message) = decision else {
        return XCTFail("Expected a notice, got \(decision)", file: file, line: line)
    }
    XCTAssertTrue(message.contains(fragment), message, file: file, line: line)
}

/// A new folder under its real path, /private/var instead of /var, which is what bookmarks resolve to.
func makeTemporaryFolder() throws -> URL {
    let temporary = try XCTUnwrap(
        FileManager.default.temporaryDirectory.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
    )
    let url = URL(fileURLWithPath: temporary, isDirectory: true)
        .appendingPathComponent("Mediafold-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}
