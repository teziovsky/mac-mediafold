import AppKit
import Quartz

/// The background exports: the ring in the toolbar and its popover.
extension AppState {
    func showExportsDecision() -> CommandDecision {
        exportQueue.status == .idle ? .notice(L("No albums are being exported.")) : .perform
    }

    /// Nothing can be added while the app waits for the last item before it closes.
    func closingNotice() -> CommandDecision? {
        exportQueue.isClosing ? .notice(L("Exports are stopping, because the app is about to close.")) : nil
    }

    /// Forgets the exports that are done, and closes the popover when nothing is left in it.
    func clearExports() {
        exportQueue.clear()
        if exportQueue.status == .idle { isShowingExports = false }
    }

    /// The owner has seen how a clean run ended. One with issues stays until Clear.
    func exportsPopoverClosed() {
        guard exportQueue.status.isClean else { return }
        if exportsPopoverScreen == exportsScreen {
            exportQueue.clear()
        } else {
            // The screen changed and its toolbar took the popover along, perhaps before the result was seen.
            clearExportsLater()
        }
    }

    var exportsScreen: ExportsScreen { ExportsScreen(route: route, albumID: selectedAlbum?.id) }

    /// The open album changes only if it is the one that ended: its items have moved to the done album.
    func albumEnded(_ albumID: String) async {
        guard selectedAlbum?.id == albumID else { return }
        await selectAlbum(selectableAlbums.first { $0.id == albumID })
    }

    /// Why this folder has to wait: an album in the queue is exported to it, into it or around it. Every
    /// operation that reads or changes a whole folder asks first.
    func exportNotice(for folder: URL) -> String? {
        exportQueue.jobs.first { $0.isActive && FolderOverlap.overlaps($0.folder, folder) }.map {
            L("“\($0.album.name)” is being exported to “\($0.folder.lastPathComponent)”. Wait or cancel it (⌥⌘E).")
        }
    }

    func scanLocalMedia(_ folder: URL) {
        if let notice = exportNotice(for: folder) { return showNotice(notice) }
        localPhotosService.scan(directory: folder)
    }

    /// An album left the queue.
    func exportsChanged() {
        // Checks the folders again, and goes on waiting when another album is exported there.
        if externalDriveService.isWaitingForExports { externalDriveService.check() }
        clearExportsLater()
    }

    /// The check of a clean run stays for a while.
    private func clearExportsLater() {
        exportsClearTask?.cancel()
        guard exportQueue.status.isClean else { return }
        exportsClearTask = Task {
            try? await Task.sleep(for: exportsClearDelay)
            guard !Task.isCancelled, !isShowingExports, exportQueue.status.isClean else { return }
            exportQueue.clear()
        }
    }

    /// Whether the key window is a dialog or another window that commands should wait for. The main window's
    /// own popovers are its child windows, and Quick Look is part of browsing.
    static func blocksCommands(keyWindow: NSWindow?, mainWindow: NSWindow) -> Bool {
        guard let keyWindow, !(keyWindow is QLPreviewPanel) else { return false }
        return !sequence(first: keyWindow, next: \.parent).contains { $0 === mainWindow }
    }
}

/// What the toolbar with the ring belongs to: another one replaces it, and closes the popover.
struct ExportsScreen: Equatable {
    let route: AppRoute
    let albumID: String?
}

/// Quitting while albums are being exported.
extension AppState {
    /// `finish` runs once the item being written is complete, when the answer is `.terminateLater`.
    func terminateReply(finish: @escaping @MainActor () -> Void) -> NSApplication.TerminateReply {
        guard exportQueue.isRunning else { return .terminateNow }
        guard askToStopExports(exportQueue.currentFilename) else { return .terminateCancel }
        Task {
            await exportQueue.stopAndWait()
            finish()
        }
        return .terminateLater
    }

    /// Asks and stops the exports before a restart; false when the owner wants to go on.
    func prepareToQuit() async -> Bool {
        guard exportQueue.isRunning else { return true }
        guard askToStopExports(exportQueue.currentFilename) else { return false }
        await exportQueue.stopAndWait()
        return true
    }
}

@MainActor
enum ExportText {
    /// The ring's tooltip.
    static func tooltip(_ queue: ExportQueue) -> String {
        switch queue.status {
        case .idle: ""
        case .finished: L("Export finished")
        case .cancelled: L("Export cancelled")
        case .issues: L("Export finished with issues")
        case .running: running(queue)
        }
    }

    private static func running(_ queue: ExportQueue) -> String {
        guard let job = queue.jobs.first(where: { $0.state != .waiting && $0.isActive })
            ?? queue.jobs.first(where: \.isActive) else { return "" }
        if job.state == .stopping { return L("Stopping after the current item") }
        guard let progress = job.progress else { return L("Exporting \(job.album.name)") }
        return L("""
            Exporting \(job.album.name), \(AppText.number(progress.current)) of \(AppText.number(progress.total))
            """)
    }

    /// The second line of an album in the popover.
    static func detail(_ job: ExportJob) -> String {
        switch job.state {
        case .waiting: return L("Waiting, \(job.album.mediaCount) items")
        case .stopping: return L("Stopping after the current item")
        case let .failed(reason): return reason
        case .exporting: return exporting(job)
        case .cancelled:
            let progress = job.progress
            return L("""
                Cancelled, \(AppText.number(progress?.movedCount ?? 0)) of \
                \(AppText.number(progress?.total ?? job.album.mediaCount)) exported
                """)
        case .finished:
            guard let progress = job.progress, progress.total > 0 else { return L("Nothing to export") }
            let exported = L("\(AppText.number(progress.movedCount)) of \(AppText.number(progress.total)) exported")
            return job.failures.isEmpty ? exported : "\(exported), \(L("\(job.failures.count) issues"))"
        }
    }

    private static func exporting(_ job: ExportJob) -> String {
        guard let progress = job.progress else { return L("Reading the album") }
        let count = L("\(AppText.number(progress.current)) of \(AppText.number(progress.total))")
        let remaining = job.startedAt.flatMap {
            OrganizeETA.remaining(
                processed: progress.current, total: progress.total, elapsed: Date().timeIntervalSince($0)
            )
        }
        return remaining.map { "\(count), \(OrganizeETA.text(forRemaining: $0))" } ?? count
    }
}
