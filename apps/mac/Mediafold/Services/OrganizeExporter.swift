import Foundation
import Photos

/// Exports one album: writes each item to the folder, then moves it from the album to its "done" album.
/// The export queue calls it for one album at a time.
@MainActor
struct OrganizeExporter {
    let photosService: PhotosService

    /// Reads the album when called, so photos added while it waited in the queue are included. When the
    /// task is cancelled it stops after the item it is writing: a file write can't be interrupted.
    func export(
        _ album: PhotoAlbum, to folder: URL, progress: @escaping @MainActor (OrganizeProgress) -> Void
    ) async -> AlbumExportResult {
        guard let targetTitle = PhotosService.destinationAlbumTitle(forSourceAlbumNamed: album.name) else {
            return AlbumExportResult(progress: .none, error: L("""
                Set an album suffix in Settings → Photos first; it names the album organized items move to.
                """))
        }
        photosService.beginDeferringAlbumReloadFromLibraryChanges()
        let result: AlbumExportResult
        do {
            let contents = try await photosService.albumContents(for: album)
            let request = OrganizeRequest(sourceAlbum: album, targetAlbumTitle: targetTitle, folder: folder)
            result = await export(contents, request: request, progress: progress)
        } catch {
            result = AlbumExportResult(progress: .none, error: error.localizedDescription)
        }
        await photosService.endDeferringAlbumReloadFromLibraryChanges()
        return result
    }

    private func export(
        _ contents: AlbumContents, request: OrganizeRequest, progress: @MainActor (OrganizeProgress) -> Void
    ) async -> AlbumExportResult {
        let access = ExportDirectoryAccess(request.folder)
        defer { access.end() }

        // Captured once so a Settings change mid-run cannot mix export styles in one album.
        let options = ExportOptions(
            preferEdited: AppSettings.photosExportEditedVersions,
            includeCompanions: AppSettings.photosExportCompanionFiles,
            organizeByYear: AppSettings.organizeByYearEnabled
        )
        let total = contents.items.count
        var tally = OrganizeTally()
        var error: String?
        for item in contents.items {
            if Task.isCancelled { break }
            // The drive may be unplugged halfway; writing on would fill its empty mount point.
            guard await SavedFolder.folderExists(request.folder) else {
                error = ExportJob.folderUnavailable(request.folder)
                break
            }
            progress(tally.progress(total: total, filename: item.filename, isComplete: false))
            let outcome = await organize(
                item, asset: contents.assetsByID[item.id], request: request, options: options
            )
            tally.record(outcome, for: item)
        }
        let wasCancelled = Task.isCancelled && tally.processed < total
        return AlbumExportResult(
            progress: tally.progress(total: total, filename: "", isComplete: true, wasCancelled: wasCancelled),
            failures: tally.failures,
            destinationAlbumTitle: request.targetAlbumTitle,
            error: error
        )
    }

    private func organize(
        _ item: MediaItem,
        asset: PHAsset?,
        request: OrganizeRequest,
        options: ExportOptions
    ) async -> OrganizeItemOutcome {
        guard let asset else {
            return .failed(L("Asset not found"))
        }
        let safeName = SafeFilename.sanitize(item.filename, fallback: item.id)
        let itemDirectory = OrganizeExportDirectory.exportDirectory(
            base: request.folder,
            selectedDirectoryName: request.folder.lastPathComponent,
            creationDate: asset.creationDate ?? asset.modificationDate ?? Date(),
            organizeByYearEnabled: options.organizeByYear
        )
        if itemDirectory != request.folder {
            // Only the year folder: a chosen folder that is gone is never made again.
            try? FileManager.default.createDirectory(at: itemDirectory, withIntermediateDirectories: false)
        }

        do {
            // A previous run may have exported this asset but failed to move it: reuse that
            // file instead of writing a numbered duplicate.
            let alreadyExported = PhotoAssetExporter.existingExport(
                ofAssetIdentifier: asset.localIdentifier,
                filename: safeName,
                in: itemDirectory
            ) != nil
            if !alreadyExported {
                guard let destination = uniqueDestinationURL(
                    directory: itemDirectory,
                    filename: safeName,
                    fileManager: .default
                ) else {
                    return .failed(L("Invalid export path"))
                }
                try await exportAsset(asset, to: destination, options: options)
            }
            try await photosService.moveAsset(
                asset,
                fromSourceAlbum: request.sourceAlbum,
                toAlbumNamed: request.targetAlbumTitle
            )
            return .moved
        } catch is OrganizeSkipError {
            return .skipped(OrganizeSkipError.iCloudOnly.localizedDescription)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private func exportAsset(_ asset: PHAsset, to destination: URL, options: ExportOptions) async throws {
        do {
            try await PhotoAssetExporter.writeResources(
                for: asset,
                to: destination,
                preferEdited: options.preferEdited,
                includeCompanions: options.includeCompanions
            )
        } catch let error as PhotoAssetExportError {
            switch error {
            case .noResource:
                throw OrganizeExportError.noResource
            case .iCloudOnly:
                throw OrganizeSkipError.iCloudOnly
            }
        }
    }

    private func uniqueDestinationURL(
        directory: URL,
        filename: String,
        fileManager: FileManager
    ) -> URL? {
        guard var candidate = SafeFilename.fileURL(in: directory, filename: filename, fallback: "photo") else {
            return nil
        }

        guard fileManager.fileExists(atPath: candidate.path) else { return candidate }

        let base = candidate.deletingPathExtension().lastPathComponent
        let ext = candidate.pathExtension
        var counter = 1
        while fileManager.fileExists(atPath: candidate.path) {
            let newName = ext.isEmpty ? "\(base) (\(counter))" : "\(base) (\(counter)).\(ext)"
            guard let next = SafeFilename.fileURL(in: directory, filename: newName, fallback: "photo") else {
                return nil
            }
            candidate = next
            counter += 1
        }
        return candidate
    }
}

private struct ExportOptions {
    let preferEdited: Bool
    let includeCompanions: Bool
    let organizeByYear: Bool
}

private struct OrganizeRequest {
    let sourceAlbum: PhotoAlbum
    let targetAlbumTitle: String
    let folder: URL
}

private enum OrganizeItemOutcome {
    case moved
    case skipped(String)
    case failed(String)
}

private struct OrganizeTally {
    var processed = 0
    var moved = 0
    var skipped = 0
    var failed = 0
    var failures: [OrganizeFailure] = []

    mutating func record(_ outcome: OrganizeItemOutcome, for item: MediaItem) {
        processed += 1
        switch outcome {
        case .moved:
            moved += 1
        case .skipped(let message):
            skipped += 1
            failures.append(OrganizeFailure(filename: item.filename, message: message))
        case .failed(let message):
            failed += 1
            failures.append(OrganizeFailure(filename: item.filename, message: message))
        }
    }

    func progress(total: Int, filename: String, isComplete: Bool, wasCancelled: Bool = false) -> OrganizeProgress {
        OrganizeProgress(
            current: processed,
            total: total,
            filename: filename,
            failedCount: failed,
            skippedCount: skipped,
            movedCount: moved,
            isComplete: isComplete,
            wasCancelled: wasCancelled
        )
    }
}

private enum OrganizeExportError: LocalizedError {
    case noResource

    var errorDescription: String? {
        switch self {
        case .noResource:
            return L("No exportable resource found")
        }
    }
}

private enum OrganizeSkipError: LocalizedError {
    case iCloudOnly

    var errorDescription: String? {
        switch self {
        case .iCloudOnly:
            return L("Not downloaded from iCloud")
        }
    }
}
