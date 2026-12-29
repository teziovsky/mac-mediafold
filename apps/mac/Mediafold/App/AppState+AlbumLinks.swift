import Foundation

/// Albums and the folders they are exported to.
extension AppState {
    /// Exports the album in the background: into its linked folder, or into one chosen now.
    func organize(_ album: PhotoAlbum) {
        if case let .notice(message) = organizeDecision(for: album) { return showNotice(message) }
        guard albumLinks.folders[album.id] != nil else { return organizeIntoChosenFolder(album) }
        Task {
            switch await albumLinks.resolveFolder(forAlbum: album.id) {
            case let .available(folder): exportQueue.add(album, to: folder)
            case .unavailable: showNotice(unavailableNotice(for: album))
            // Unlinked while the disk was answering.
            case nil: break
            }
        }
    }

    private func organizeIntoChosenFolder(_ album: PhotoAlbum) {
        guard let choice = chooseExportFolder(panelStart(for: album)) else { return }
        setExportDirectory(choice.folder)
        if choice.remember { link(album, to: choice.folder) }
        exportQueue.add(album, to: choice.folder)
    }

    /// An export keeps the folder it was added with, so the link can't change under it.
    func linkChangeDecision(for album: PhotoAlbum) -> CommandDecision {
        guard exportQueue.activeJob(forAlbum: album.id) != nil else { return .perform }
        return .notice(L("“\(album.name)” is being exported or waiting. Cancel its export first (⌥⌘E)."))
    }

    /// Links the album to a folder chosen now, in place of the one it has.
    func changeFolder(for album: PhotoAlbum) {
        if case let .notice(message) = linkChangeDecision(for: album) { return showNotice(message) }
        guard let folder = chooseLinkFolder(panelStart(for: album)) else { return }
        link(album, to: folder)
    }

    /// Also forgets the link of an album that had this name before it was deleted in Photos.
    func link(_ album: PhotoAlbum, to folder: URL) {
        if let old = orphanedLink(for: album) { albumLinks.unlink(albumID: old.albumID) }
        albumLinks.link(albumID: album.id, albumName: album.name, to: folder)
    }

    func unlink(_ album: PhotoAlbum) {
        if case let .notice(message) = linkChangeDecision(for: album) { return showNotice(message) }
        albumLinks.unlink(albumID: album.id)
    }

    /// What ⇧⌘R shows: the open album's folder, or the main folder on the album list; else the last used one.
    var photosRevealFolder: FolderAvailability? {
        let folder = if let album = selectedAlbum {
            albumLinks.folders[album.id]
        } else {
            albumLinks.mainFolder
        }
        return folder ?? AppSettings.resolveExportDirectory().map(FolderAvailability.available)
    }

    func photosRevealDecision() -> CommandDecision {
        switch photosRevealFolder {
        case .available:
            .perform
        case let .unavailable(path):
            .notice(L("The folder \(AppText.path(path)) isn't available. Connect its drive, or choose another folder."))
        case nil:
            .notice(L("There is no export folder yet. You choose it when you organize an album (⌘E)."))
        }
    }

    private func unavailableNotice(for album: PhotoAlbum) -> String {
        L("The folder of “\(album.name)” isn't available. Connect its drive, or use Change Folder… to pick another.")
    }

    private func panelStart(for album: PhotoAlbum) -> URL? {
        albumLinks.folders[album.id]?.url ?? suggestedFolder(for: album)
            ?? albumLinks.mainFolder?.url ?? AppSettings.resolveExportDirectory()
    }
}

/// The album list: suggested folders, and organizing every linked album at once.
extension AppState {
    var albumSections: AlbumListSections {
        let albums = selectableAlbums
        let unlinked = albums.filter { albumLinks.folders[$0.id] == nil }
        return .make(
            albums: albums, folders: albumLinks.folders,
            suggestions: Dictionary(uniqueKeysWithValues: unlinked.map { ($0.id, suggestion(for: $0)) }),
            jobs: exportQueue.jobs
        )
    }

    /// The one folder that has the album's name; nil when there is none, or more than one.
    func suggestedFolder(for album: PhotoAlbum) -> URL? {
        guard case let .one(folder) = suggestion(for: album) else { return nil }
        return folder
    }

    private func suggestion(for album: PhotoAlbum) -> FolderSuggestion {
        if let old = orphanedLink(for: album), let folder = albumLinks.folders[old.albumID]?.url {
            return .one(folder)
        }
        return FolderSuggestion(folderIndex?.matches(albumNamed: album.name) ?? [])
    }

    private func orphanedLink(for album: PhotoAlbum) -> AlbumLink? {
        existingLinkedAlbumIDs.flatMap { albumLinks.orphanedLink(albumNamed: album.name, existingIDs: $0) }
    }

    /// Searches the main folder again. A search that a newer one has replaced stops and is dropped.
    func refreshSuggestions() async {
        suggestionsGeneration += 1
        let generation = suggestionsGeneration
        folderSearch?.cancel()
        await albumLinks.refresh()
        guard generation == suggestionsGeneration else { return }
        let mainFolder = albumLinks.mainFolder?.url
        let videoFolderName = AppSettings.videoFolderName
        let search = Task.detached(priority: .userInitiated) {
            mainFolder.map { folder in
                let access = ExportDirectoryAccess(folder)
                defer { access.end() }
                return AlbumFolderIndex.build(root: folder, videoFolderName: videoFolderName)
            }
        }
        folderSearch = search
        await refreshExistingAlbums()
        let index = await search.value
        guard generation == suggestionsGeneration else { return }
        folderIndex = index
    }

    /// Finds which linked albums are still in Photos, for `orphanedLink(for:)`.
    func refreshExistingAlbums() async {
        let linkedIDs = albumLinks.linkedAlbumIDs
        let findExisting = existingAlbumIDs
        let existing = await Task.detached(priority: .userInitiated) { findExisting(linkedIDs) }.value
        // Albums linked during the search are not in the answer, but they do exist.
        existingLinkedAlbumIDs = existing.union(albumLinks.linkedAlbumIDs.subtracting(linkedIDs))
    }

    /// Links every album that has exactly one folder with its name.
    func linkAllMatches() {
        for (album, folder) in albumSections.singleMatches { link(album, to: folder) }
    }

    /// The album list searches the new folder by itself. Returns whether one was chosen.
    @discardableResult
    func chooseMainFolder() -> Bool {
        let source = AppSettings.resolveExternalDriveFolder(.source).path
            ?? ExternalDriveFolderRole.source.suggestedPath
        let start = albumLinks.mainFolder?.url ?? URL(fileURLWithPath: source, isDirectory: true)
        guard let folder = askForMainFolder(start) else { return false }
        albumLinks.setMainFolder(folder)
        return true
    }

    func organizeLinkedDecision() -> CommandDecision {
        if let closing = closingNotice() { return closing }
        if !photosService.canAccessLibrary { return .notice(L("Allow access to Photos first.")) }
        if PhotosService.destinationAlbumTitle(forSourceAlbumNamed: "") == nil {
            return .notice(L("Set an album suffix in Settings → Photos first."))
        }
        return albumSections.ready.isEmpty ? .notice(L("No linked albums are ready to organize.")) : .perform
    }

    /// Exports every linked album, one after another. One whose folder is gone stays behind, marked in the list.
    func organizeLinkedAlbums() {
        Task {
            await albumLinks.refresh()
            let ready = albumSections.ready
            for album in ready {
                if let folder = albumLinks.folders[album.id]?.url { exportQueue.add(album, to: folder) }
            }
            if ready.isEmpty { showNotice(L("No linked albums are ready to organize.")) }
        }
    }
}
