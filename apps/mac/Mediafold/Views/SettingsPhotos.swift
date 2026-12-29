import SwiftUI

/// Settings → Photos: how albums are listed and exported.
struct PhotosSettings: View {
    @Environment(AppState.self) private var appState
    @State private var organizesByYear = AppSettings.organizeByYearEnabled
    @State private var excludedSuffix = AppSettings.excludedAlbumSuffix
    @State private var doneFolder = AppSettings.doneAlbumsFolderName
    @AppStorage(AppSettings.photosExportEditedVersionsKey) private var exportsEditedVersions = true
    @AppStorage(AppSettings.photosExportCompanionFilesKey) private var exportsCompanionFiles = true

    private var photos: PhotosService { appState.photosService }

    var body: some View {
        PageHeader(.photos, L("Photos"), L("How albums are listed and exported."))
        RowGroup(
            L("Export"),
            footer: L("If the export folder name already contains a year, everything goes directly into it.")
        ) {
            MainFolderRow(hint: L("Not chosen"))
            SettingsToggle(
                title: L("Organize into year folders"),
                isOn: $organizesByYear.saving { AppSettings.organizeByYearEnabled = $0 }
            )
            .help("Photos go into a folder for the year they were taken. When off, everything exports flat.")
            SettingsToggle(title: L("Export edited versions when available"), isOn: $exportsEditedVersions)
                .help("When off, the unmodified original is exported even if the photo was edited.")
            SettingsToggle(title: L("Include Live Photo videos and RAW originals"), isOn: $exportsCompanionFiles)
                .help("Saved next to the photo with the same name, e.g. IMG_0001.HEIC and IMG_0001.MOV.")
        }
        RowGroup(L("Album list"), footer: L("Albums ending with the suffix are hidden from the list.")) {
            GroupRow(L("Excluded album suffix")) {
                SettingsField(
                    label: L("Excluded album suffix"),
                    text: $excludedSuffix.saving { AppSettings.excludedAlbumSuffix = $0 }
                )
            }
            GroupRow(L("Folder for done albums")) {
                SettingsField(
                    label: L("Folder for done albums"),
                    text: $doneFolder.saving { AppSettings.doneAlbumsFolderName = $0 }
                )
            }
            .help("New done albums are created in this Photos folder. Leave it blank for the top level.")
        }
        .task(id: excludedSuffix) {
            guard photos.canAccessLibrary else { return }
            // The suffix filters the album list; reload once typing pauses, not per keystroke.
            if !photos.albums.isEmpty {
                try? await Task.sleep(for: .milliseconds(600))
            }
            guard !Task.isCancelled else { return }
            await photos.reloadAlbums()
        }
        albums
    }

    @ViewBuilder
    private var albums: some View {
        let title = L("Albums shown in \(AppRoute.photos.title)")
        if !photos.canAccessLibrary {
            RowGroup(title) {
                GroupRow(
                    L("Photos access required"), subtitle: L("Allow full access to choose which albums are shown")
                ) {
                    Button("Open System Settings", action: PhotosPrivacySettings.open)
                        .buttonStyle(.small)
                }
            }
        } else if photos.albums.isEmpty {
            RowGroup(title) {
                GroupRow(photos.isLoadingAlbums ? L("Loading albums…") : L("No albums without the suffix"))
            }
        } else {
            LazyRowGroup(title, items: photos.albums) { album in
                GroupRow(album.name, minHeight: 40) {
                    RowValue(AppText.number(album.mediaCount))
                    Toggle(album.name, isOn: Binding(
                        get: { appState.isAlbumShown(album) }, set: { appState.setAlbum(album, shown: $0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                }
            }
        }
    }
}
