import SwiftUI

/// The folder of the open album, beside its title.
struct AlbumFolderMenu: View {
    let album: PhotoAlbum
    let folder: FolderAvailability

    private var name: String { (folder.path as NSString).lastPathComponent }

    var body: some View {
        Menu {
            Section(folder.url == nil ? "Folder not available" : "Organize exports to") {
                Text(AppText.path(folder.path))
            }
            AlbumFolderActions(album: album)
        } label: {
            HStack(spacing: 6) {
                if folder.url == nil {
                    GlyphIcon(glyph: .warning, size: 15).foregroundStyle(Palette.orange)
                } else {
                    GlyphIcon(glyph: .folder, size: 15).foregroundStyle(Palette.accent)
                }
                Text(name)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .font(.system(size: 12))
            .padding(.horizontal, 4)
            // Long names would push the buttons on the right out of a small window.
            .frame(maxWidth: 150)
        }
        .help(folder.path)
        .accessibilityLabel("Folder of this album")
        .accessibilityValue(name)
    }
}

/// What can be done with a linked album's folder.
struct AlbumFolderActions: View {
    @Environment(AppState.self) private var appState
    let album: PhotoAlbum

    var body: some View {
        if let url = appState.albumLinks.folders[album.id]?.url {
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        Button("Change Folder…") { appState.changeFolder(for: album) }
        Button("Unlink") { appState.unlink(album) }
    }
}
