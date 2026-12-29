import AppKit
import Foundation
import Quartz

/// The app's keyboard commands. Each shortcut has a single owner (a menu item, or the
/// window's Esc handler) that is always enabled; when a command cannot run, its decision
/// explains why in a banner instead of the key doing nothing.
enum AppCommand: Equatable {
    case home
    case back
    case escape
    case openFolder
    case refresh
    case reveal
    case toggleSidebar
    case toggleThumbnails
    case organize
    case quickLook
    case largerThumbnails
    case smallerThumbnails
    case selectAlbum(Int)
    case nextAlbum
    case previousAlbum
    /// A sidebar row: Home or a workflow.
    case openWorkflow(AppRoute)
    /// A step row under the open workflow, by index.
    case openStep(Int)
    case checkForUpdates
    /// Opens or closes the popover with the background exports.
    case showExports

    /// Name used in "only available in …" banners.
    fileprivate var title: String {
        switch self {
        case .toggleThumbnails: return L("Thumbnail display")
        case .organize: return L("Organize Album")
        case .quickLook: return L("Quick Look")
        case .largerThumbnails, .smallerThumbnails: return L("Thumbnail size")
        case .selectAlbum, .nextAlbum, .previousAlbum: return L("Album switching")
        default: return L("This command")
        }
    }

    fileprivate var isPhotosOnly: Bool {
        switch self {
        case .toggleThumbnails, .organize, .quickLook, .largerThumbnails, .smallerThumbnails,
             .selectAlbum, .nextAlbum, .previousAlbum:
            return true
        default:
            return false
        }
    }
}

enum CommandDecision: Equatable {
    case perform
    case notice(String)
}

struct AppNotice: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

// MARK: - Decisions

extension AppState {
    func decision(for command: AppCommand) -> CommandDecision {
        // Sparkle opens its own window and changes nothing in the app, so it works from any
        // window, Settings included.
        if command == .checkForUpdates {
            return updates.isSupported
                ? .perform : .notice(L("This copy was built from source, so it does not update itself."))
        }
        if isPresentingModalUI() {
            // A progress sheet is up because work is running: name the work, not the sheet.
            return .notice(busyReason() ?? L("Close the open dialog or switch back to the main window first."))
        }
        if command.isPhotosOnly {
            guard route == .photos else {
                return .notice(L("\(command.title) is only available in Export iCloud Photos."))
            }
            return photosDecision(for: command)
        }
        switch command {
        case .showExports:
            return showExportsDecision()
        case .home, .openWorkflow, .openStep, .back, .escape:
            return navigationDecision(for: command)
        case .openFolder:
            return openFolderDecision()
        case .refresh:
            return refreshDecision()
        case .reveal:
            return revealDecision()
        default:
            return .perform
        }
    }

    private func navigationDecision(for command: AppCommand) -> CommandDecision {
        switch command {
        case .openWorkflow(let route):
            return openWorkflowDecision(route)
        case .openStep(let index):
            return openStepDecision(index)
        case .back, .escape:
            return backDecision()
        default:
            return route == .home ? .perform : busyReason().map(CommandDecision.notice) ?? .perform
        }
    }

    /// What is running in the current mode, phrased for a banner; nil when idle.
    func busyReason() -> String? {
        switch route {
        case .home:
            return nil
        case .photos:
            return organizeExporter.busyReason
        case .localPhotos:
            guard let activity = localPhotosService.activityTitle else { return nil }
            return L("\(activity) is in progress. Use Cancel, or wait until it finishes.")
        case .externalDrive:
            guard let activity = externalDriveService.activityTitle else { return nil }
            return L("\(activity) is in progress. Use Cancel, or wait until it finishes.")
        }
    }

    private func backDecision() -> CommandDecision {
        if let busy = busyReason() { return .notice(busy) }
        switch route {
        case .home:
            return .notice(L("You are already on the home screen."))
        case .photos:
            return .perform
        case .localPhotos:
            if localPhotosService.workflowStep.previous != nil || localPhotosService.directory == nil {
                return .perform
            }
            return .notice(L("This is the first step. Press ⇧⌘H to leave. The scan results will be discarded."))
        case .externalDrive:
            return .perform
        }
    }

    private func openFolderDecision() -> CommandDecision {
        switch route {
        case .home:
            return .notice(L("Choose a workflow first."))
        case .photos:
            return .notice(
                L(
                    """
                    Export iCloud Photos works on your Photos library. You choose the export folder \
                    when you organize an album (⌘E).
                    """
                )
            )
        case .localPhotos, .externalDrive:
            return busyReason().map(CommandDecision.notice) ?? .perform
        }
    }

    private func refreshDecision() -> CommandDecision {
        if let busy = busyReason() { return .notice(busy) }
        switch route {
        case .home:
            return .notice(L("Choose a workflow first."))
        case .photos:
            if !photosService.canAccessLibrary { return .notice(L("Allow access to Photos first.")) }
            if photosService.isLoadingAlbums { return .notice(L("Albums are already loading.")) }
            return .perform
        case .localPhotos:
            return localPhotosService.directory == nil ? .notice(L("Choose a media folder first (⌘O).")) : .perform
        case .externalDrive:
            return externalDriveSourceNotice() ?? .perform
        }
    }

    private func revealDecision() -> CommandDecision {
        switch route {
        case .home:
            return .notice(L("Choose a workflow first."))
        case .photos:
            return AppSettings.resolveExportDirectory() == nil
                ? .notice(L("There is no export folder yet. You choose it when you organize an album (⌘E)."))
                : .perform
        case .localPhotos:
            return localPhotosService.directory == nil ? .notice(L("Choose a media folder first (⌘O).")) : .perform
        case .externalDrive:
            return externalDriveSourceNotice() ?? .perform
        }
    }

    private func photosDecision(for command: AppCommand) -> CommandDecision {
        switch command {
        case .organize:
            return organizeDecision()
        case .quickLook:
            return selectedMediaID == nil ? .notice(L("Select a photo first.")) : .perform
        case .toggleThumbnails, .largerThumbnails, .smallerThumbnails:
            return thumbnailDecision(for: command)
        default:
            return albumSwitchDecision(for: command)
        }
    }

    private func thumbnailDecision(for command: AppCommand) -> CommandDecision {
        guard selectedAlbum != nil else { return .notice(L("Select an album first.")) }
        switch command {
        case .largerThumbnails:
            return canDecreaseMediaGridColumnCount ? .perform : .notice(L("Thumbnails are already at their largest."))
        case .smallerThumbnails:
            return canIncreaseMediaGridColumnCount ? .perform : .notice(L("Thumbnails are already at their smallest."))
        default:
            return .perform
        }
    }

    private func albumSwitchDecision(for command: AppCommand) -> CommandDecision {
        switch command {
        case .selectAlbum(let index):
            return selectableAlbums.indices.contains(index)
                ? .perform
                : .notice(L("There is no album \(index + 1) in the list."))
        case .nextAlbum:
            guard !selectableAlbums.isEmpty else { return .notice(L("There are no albums to show.")) }
            return canSelectNextAlbum ? .perform : .notice(L("This is the last album."))
        case .previousAlbum:
            guard !selectableAlbums.isEmpty else { return .notice(L("There are no albums to show.")) }
            return canSelectPreviousAlbum ? .perform : .notice(L("This is the first album."))
        default:
            return .perform
        }
    }

    private func organizeDecision() -> CommandDecision {
        if let busy = busyReason() { return .notice(busy) }
        guard let album = selectedAlbum else { return .notice(L("Select an album first.")) }
        if !photosService.canAccessLibrary { return .notice(L("Allow access to Photos first.")) }
        if isAlbumOmittedFromOrganize(album) {
            return .notice(L("This album is hidden. Switch it on in Settings → Photos."))
        }
        if PhotosService.destinationAlbumTitle(forSourceAlbumNamed: album.name) == nil {
            return .notice(L("Set an album suffix in Settings → Photos first."))
        }
        if mediaItems.isEmpty {
            return .notice(isLoadingMedia ? L("The album is still loading.") : L("This album has no photos or videos."))
        }
        return .perform
    }
}

// MARK: - Running

extension AppState {
    func run(_ command: AppCommand) {
        // Esc in a text field (e.g. the Local Media filter) first leaves the field, like in
        // Finder; only the next Esc navigates.
        if command == .escape, endTextEditingInMainWindow() {
            return
        }
        if command == .escape, isShowingExports {
            isShowingExports = false
            return
        }
        switch decision(for: command) {
        case .notice(let message):
            showNotice(message)
        case .perform:
            perform(command)
        }
    }

    func showNotice(_ message: String) {
        let notice = AppNotice(message: message)
        self.notice = notice
        if playsAlertSound {
            NSSound.beep()
        }
        if let mainWindow {
            NSAccessibility.post(
                element: mainWindow,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: message,
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ]
            )
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if self?.notice?.id == notice.id {
                self?.notice = nil
            }
        }
    }

    private func endTextEditingInMainWindow() -> Bool {
        guard let mainWindow, let editor = mainWindow.firstResponder as? NSText, editor.isFieldEditor else {
            return false
        }
        return mainWindow.makeFirstResponder(nil)
    }

    /// Whether a sheet, dialog, panel or another window (e.g. Settings) is in front of the
    /// main window. Quick Look's panel does not count: it is part of browsing.
    func modalUIIsPresented() -> Bool {
        guard let mainWindow else { return false }
        if NSApp.modalWindow != nil || mainWindow.attachedSheet != nil {
            return true
        }
        return Self.blocksCommands(keyWindow: NSApp.keyWindow, mainWindow: mainWindow)
    }

    private func perform(_ command: AppCommand) {
        switch command {
        case .home:
            leaveCurrentMode()
        case .back, .escape:
            goBackOneLevel()
        case .openFolder:
            openFolder()
        case .refresh:
            refreshCurrentMode()
        case .reveal:
            revealCurrentFolder()
        case .openWorkflow(let route):
            openWorkflow(route)
        case .openStep(let index):
            openStep(index)
        case .toggleSidebar, .checkForUpdates, .showExports:
            performWindowCommand(command)
        default:
            performPhotosCommand(command)
        }
    }

    private func performWindowCommand(_ command: AppCommand) {
        switch command {
        case .toggleSidebar: toggleSidebarVisibility()
        case .checkForUpdates: updates.checkNow()
        case .showExports: isShowingExports.toggle()
        default: break
        }
    }

    func leaveCurrentMode() {
        switch route {
        case .localPhotos: localPhotosService.reset()
        case .externalDrive: externalDriveService.reset()
        case .home, .photos: break
        }
        if QuickLookHelper.isPanelVisible {
            QuickLookHelper.closePreview()
        }
        goHome()
    }

    private func goBackOneLevel() {
        switch route {
        case .home:
            break
        case .photos:
            if QuickLookHelper.isPanelVisible {
                QuickLookHelper.closePreview()
            } else {
                photosEscapeBack()
            }
        case .localPhotos:
            if let previous = localPhotosService.workflowStep.previous {
                localPhotosService.workflowStep = previous
            } else {
                leaveCurrentMode()
            }
        case .externalDrive:
            if !externalDriveService.goBack() {
                leaveCurrentMode()
            }
        }
    }

    private func openFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        switch route {
        case .localPhotos:
            panel.title = L("Choose a media folder")
            panel.prompt = L("Scan")
            guard panel.runModal() == .OK, let url = panel.url else { return }
            localPhotosService.scan(directory: url)
        case .externalDrive:
            chooseExternalDriveSource(using: panel)
        case .home, .photos:
            break
        }
    }

    private func refreshCurrentMode() {
        switch route {
        case .photos:
            Task { await photosService.reloadAlbums() }
        case .localPhotos:
            if let directory = localPhotosService.directory {
                localPhotosService.scan(directory: directory)
            }
        case .externalDrive:
            externalDriveService.check()
        case .home:
            break
        }
    }

    private func revealCurrentFolder() {
        let folder: URL?
        switch route {
        case .photos: folder = AppSettings.resolveExportDirectory()
        case .localPhotos: folder = localPhotosService.directory
        case .externalDrive: folder = externalDriveService.sourceURL
        case .home: folder = nil
        }
        if let folder {
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        }
    }

    private func performPhotosCommand(_ command: AppCommand) {
        switch command {
        case .toggleThumbnails:
            toggleThumbnailDisplayMode()
        case .organize:
            promptExportDirectoryAndOrganize()
        case .quickLook:
            if QuickLookHelper.isPanelVisible {
                QuickLookHelper.closePreview()
            } else {
                Task { await previewSelectedMedia() }
            }
        case .largerThumbnails:
            decreaseMediaGridColumnCount()
        case .smallerThumbnails:
            increaseMediaGridColumnCount()
        default:
            switchAlbum(for: command)
        }
    }

    private func switchAlbum(for command: AppCommand) {
        switch command {
        case .selectAlbum(let index):
            Task { await selectAlbum(at: index) }
        case .nextAlbum:
            Task { await selectNextAlbum() }
        case .previousAlbum:
            Task { await selectPreviousAlbum() }
        default:
            break
        }
    }
}
