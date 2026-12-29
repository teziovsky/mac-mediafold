import SwiftUI

/// Every album and the folder it is exported to: what Export iCloud Photos opens with.
struct AlbumListView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let sections = appState.albumSections
        ScreenColumn {
            StepHeader(AppRoute.photos.title, AlbumListText.subtitle(sections))
            if appState.albumLinks.mainFolder?.url == nil {
                RowGroup { MainFolderRow(hint: L("Holds the folders of your albums. Folders are matched by name.")) }
            }
            if !sections.linked.isEmpty {
                LazyRowGroup(L("Linked to a folder"), items: sections.linked) { LinkedAlbumRow(row: $0) }
            }
            if !sections.unlinked.isEmpty {
                LazyRowGroup(L("No folder yet"), items: sections.unlinked) { row in
                    UnlinkedAlbumRow(row: row)
                } trailer: {
                    EmptyView()
                } accessory: {
                    let count = sections.singleMatches.count
                    if count > 1 {
                        Button(L("Link All Matches (\(AppText.number(count)))"), action: appState.linkAllMatches)
                            .buttonStyle(.small)
                            .help("Link every album that has exactly one folder with its name")
                    }
                }
            }
        }
        .task(id: appState.albumLinks.mainFolder) { await appState.refreshSuggestions() }
        .onChange(of: appState.selectableAlbums.map(\.id)) { Task { await appState.refreshExistingAlbums() } }
    }
}

enum AlbumListText {
    static func subtitle(_ sections: AlbumListSections) -> String {
        let ready = sections.ready
        if !ready.isEmpty {
            let items = ready.reduce(0) { $0 + $1.mediaCount }
            return "\(L("\(ready.count) linked albums are ready")): \(L("\(items) items"))."
        }
        if sections.linked.isEmpty { return L("Link an album to a folder, and organizing it takes one click.") }
        return sections.linked.contains { $0.job != nil }
            ? L("Linked albums are being exported.")
            : L("The folders of linked albums are not available.")
    }
}

/// The main folder with its Choose button, in the album list and in Settings.
struct MainFolderRow: View {
    @Environment(AppState.self) private var appState
    let hint: String

    var body: some View {
        let folder = appState.albumLinks.mainFolder
        GroupRow(L("Main folder"), subtitle: folder.map { AppText.path($0.path) } ?? hint, minHeight: 50) {
            if let folder, folder.url == nil {
                StatusLabel(L("Folder not available"), glyph: .warning, color: Palette.orange)
            }
            Button("Choose…") { appState.chooseMainFolder() }
                .buttonStyle(.small)
                .accessibilityLabel("Choose the main folder")
        }
    }
}

private struct LinkedAlbumRow: View {
    @Environment(AppState.self) private var appState
    let row: AlbumListSections.Row

    var body: some View {
        AlbumListRow(album: row.album, subtitle: "→ \(AppText.path(row.folder?.path ?? ""))") {
            if let job = row.job {
                ExportStatus(job: job)
            } else if row.folder?.url == nil {
                StatusLabel(L("Folder not available"), glyph: .warning, color: Palette.orange)
                Button("Choose Folder…") { appState.changeFolder(for: row.album) }
                    .accessibilityLabel("Choose a folder for \(row.album.name)")
            } else {
                RowValue(AppText.number(row.album.mediaCount))
                Button(L("Export album", defaultValue: "Export")) { appState.organize(row.album) }
                    .accessibilityLabel("Organize \(row.album.name)")
            }
        }
        .contextMenu { AlbumFolderActions(album: row.album) }
    }
}

private struct UnlinkedAlbumRow: View {
    @Environment(AppState.self) private var appState
    let row: AlbumListSections.Row

    var body: some View {
        AlbumListRow(album: row.album, subtitle: subtitle) {
            if let job = row.job {
                ExportStatus(job: job)
            } else {
                switch row.suggestion {
                case .none:
                    chooseButton("Choose Folder…")
                case let .one(folder):
                    Button("Link") { appState.link(row.album, to: folder) }
                        .accessibilityLabel("Link \(row.album.name)")
                    chooseButton("Other…")
                case let .several(folders):
                    folderMenu(folders)
                }
            }
        }
    }

    private var subtitle: String {
        switch row.suggestion {
        case .none: L("Not linked")
        case let .one(folder): L("A folder with this name exists: \(path(folder))")
        case let .several(folders): L("\(folders.count) folders have this name")
        }
    }

    private func chooseButton(_ title: LocalizedStringKey) -> some View {
        Button(title) { appState.changeFolder(for: row.album) }
            .accessibilityLabel("Choose a folder for \(row.album.name)")
    }

    private func folderMenu(_ folders: [URL]) -> some View {
        Menu {
            ForEach(folders, id: \.self) { folder in
                Button(path(folder)) { appState.link(row.album, to: folder) }
            }
            Divider()
            Button("Other…") { appState.changeFolder(for: row.album) }
        } label: {
            HStack(spacing: 5) {
                Text("Choose Folder")
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
        }
        .menuStyle(.button)
        .accessibilityLabel("Choose a folder for \(row.album.name)")
    }

    private func path(_ folder: URL) -> String {
        AlbumListSections.path(of: folder, below: appState.albumLinks.mainFolder?.url)
    }
}

/// An album that opens with a click, and its buttons beside it.
private struct AlbumListRow<Trailing: View>: View {
    @Environment(AppState.self) private var appState
    let album: PhotoAlbum
    let subtitle: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            Button {
                Task { await appState.selectAlbum(album) }
            } label: {
                GroupRow(album.name, subtitle: subtitle, minHeight: 50, leading: RowIcon(.photo))
            }
            .buttonStyle(RowButtonStyle())
            .help("Open this album")
            HStack(spacing: 8) { trailing }
                .buttonStyle(.small)
                .fixedSize()
                .padding(.trailing, 14)
        }
    }
}

/// How far the export of a listed album is.
private struct ExportStatus: View {
    let job: ExportJob

    var body: some View {
        RowValue(job.state == .waiting ? L("Waiting") : ExportText.detail(job))
        if job.state == .waiting {
            RowIcon(.clock, color: Palette.secondary)
        } else {
            ProgressRing(fraction: job.progress?.fraction ?? 0)
        }
    }
}
