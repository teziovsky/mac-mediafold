import AppKit
import SwiftUI

@main
struct MediafoldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var appState: AppState
    private let updater: SparkleUpdates

    init() {
        // Before AppState, which reads the settings.
        FormerNameMigration.run()
        _ = LanguageSettingsModel.launchLanguage
        let appState = AppState()
        updater = SparkleUpdates()
        appState.updates = updater.model
        _appState = State(initialValue: appState)
        delegate.appState = appState
        updater.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .task {
                    await appState.bootstrap()
                }
        }
        // The welcome window is as small as its content; the main one has no upper limit.
        .windowResizability(.contentSize)
        .defaultSize(width: 900 + SidebarView.extraWidth, height: 640)
        .commands {
            MediafoldCommands(appState: appState)
        }

        Settings {
            SettingsView()
                .environment(appState)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 900, height: 740)
    }
}

/// Every shortcut in the app lives here, in the menu bar, so it works the same way in each
/// mode. Items stay enabled: when a command can't run right now, `AppState.run` shows a
/// banner that says why instead of the key silently doing nothing.
private struct MediafoldCommands: Commands {
    var appState: AppState

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") { appState.run(.checkForUpdates) }
        }

        CommandGroup(replacing: .newItem) {
            Button(appState.openFolderTitle) { appState.run(.openFolder) }
                .keyboardShortcut("o", modifiers: .command)
            Button("Reveal in Finder") { appState.run(.reveal) }
                .keyboardShortcut("r", modifiers: [.command, .shift])
        }

        CommandGroup(replacing: .sidebar) {
            Button("Toggle Sidebar") { appState.run(.toggleSidebar) }
                .keyboardShortcut("s", modifiers: .command)
        }

        CommandGroup(after: .sidebar) {
            Button(appState.refreshTitle) { appState.run(.refresh) }
                .keyboardShortcut("r", modifiers: .command)

            Divider()

            Button("Toggle Thumbnail Display") { appState.run(.toggleThumbnails) }
                .keyboardShortcut("t", modifiers: .command)
            Button("Larger Thumbnails") { appState.run(.largerThumbnails) }
                .keyboardShortcut("+", modifiers: .command)
            Button("Smaller Thumbnails") { appState.run(.smallerThumbnails) }
                .keyboardShortcut("-", modifiers: .command)

            Divider()

            Button("Quick Look") { appState.run(.quickLook) }
                .keyboardShortcut("y", modifiers: .command)
            Button(appState.organizeTitle) { appState.run(.organize) }
                .keyboardShortcut("e", modifiers: .command)
            Button("Organize Linked Albums") { appState.run(.organizeLinked) }
            Button("Show Exports") { appState.run(.showExports) }
                .keyboardShortcut("e", modifiers: [.command, .option])
        }

        CommandMenu("Go") {
            Button("Back") { appState.run(.back) }
                .keyboardShortcut("[", modifiers: .command)
            Button("Home") { appState.run(.home) }
                .keyboardShortcut("h", modifiers: [.command, .shift])
        }

        CommandMenu("Albums") {
            ForEach(0..<9, id: \.self) { index in
                Button(albumTitle(at: index)) { appState.run(.selectAlbum(index)) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
            }

            Divider()

            // ⌘↓ / ⌘↑ are bound in the Photos window only (MainWindowKeyboardShortcuts): as
            // menu shortcuts they would take caret movement away from every text field.
            Button("Next Album") { appState.run(.nextAlbum) }
            Button("Previous Album") { appState.run(.previousAlbum) }
        }
    }

    private func albumTitle(at index: Int) -> String {
        let albums = appState.selectableAlbums
        return albums.indices.contains(index) ? albums[index].name : L("Album \(index + 1)")
    }
}
