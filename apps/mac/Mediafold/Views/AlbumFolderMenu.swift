import SwiftUI

/// How wide the names in an album's toolbar may be. The toolbar doesn't shorten them by itself: a long one
/// would push the buttons on the right out of a small window.
struct AlbumToolbarWidths {
    static let smallestContent: CGFloat = 652
    /// The buttons on both sides, the exports' ring and the gaps.
    private static let buttons: CGFloat = 390
    private static let widestFolder: CGFloat = 176

    let title: CGFloat
    let folder: CGFloat

    init(contentWidth: CGFloat, hasFolder: Bool) {
        let free = max(contentWidth, Self.smallestContent) - Self.buttons
        folder = hasFolder ? min(free / 2, Self.widestFolder) : 0
        title = free - folder
    }
}

/// The folder of the open album, beside its title.
struct AlbumFolderMenu: View {
    /// The capsule around the label, with its arrow.
    private static let edges: CGFloat = 26

    let album: PhotoAlbum
    let folder: FolderAvailability
    let maxWidth: CGFloat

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
            .frame(maxWidth: maxWidth - Self.edges)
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
