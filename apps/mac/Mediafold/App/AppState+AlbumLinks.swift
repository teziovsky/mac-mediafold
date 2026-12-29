import Foundation

/// Albums and the folders they are exported to.
extension AppState {
    /// Exports the album in the background: into its linked folder, or into one chosen now.
    func organize(_ album: PhotoAlbum) {
        if case let .notice(message) = organizeDecision(for: album) { return showNotice(message) }
        switch albumLinks.resolveFolder(forAlbum: album.id) {
        case let .available(folder):
            exportQueue.add(album, to: folder)
        case .unavailable:
            showNotice(unavailableNotice(for: album))
        case nil:
            guard let choice = chooseExportFolder(panelStart(for: album)) else { return }
            setExportDirectory(choice.folder)
            if choice.remember {
                albumLinks.link(albumID: album.id, albumName: album.name, to: choice.folder)
            }
            exportQueue.add(album, to: choice.folder)
        }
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
        albumLinks.folders[album.id]?.url ?? albumLinks.mainFolder?.url ?? AppSettings.resolveExportDirectory()
    }
}
