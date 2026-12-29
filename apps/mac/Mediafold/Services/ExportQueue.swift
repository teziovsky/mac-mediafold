import AppKit
import Foundation

typealias AlbumExport = @MainActor (
    PhotoAlbum, URL, @escaping @MainActor (OrganizeProgress) -> Void
) async -> AlbumExportResult

/// Exports albums in the background, one at a time, in the order they were added.
@MainActor
@Observable
final class ExportQueue {
    enum Status: Equatable {
        case idle
        /// The part of the run's items already done.
        case running(Double)
        case finished
        /// The owner stopped it, and nothing went wrong.
        case cancelled
        case issues

        /// Nothing is left to read, so it may go away by itself.
        var isClean: Bool { self == .finished || self == .cancelled }
    }

    /// Runs with this many items keep the Mac awake.
    static let sleepThreshold = 50

    private(set) var jobs: [ExportJob] = []
    /// The app is about to close and waits for the item being written, so nothing may be added.
    private(set) var isClosing = false
    /// The album is done or stopped; called before the next one starts.
    @ObservationIgnored var onAlbumEnded: (@MainActor (String) async -> Void)?
    /// An album stopped being active, so its folder is free again.
    @ObservationIgnored var onChange: (@MainActor () -> Void)?

    @ObservationIgnored private let export: AlbumExport
    @ObservationIgnored private let folderExists: @MainActor (URL) async -> Bool
    @ObservationIgnored private let notify: @MainActor (String, String) -> Void
    @ObservationIgnored private let requestNotificationPermission: @MainActor () -> Void
    @ObservationIgnored private let isAppActive: @MainActor () -> Bool

    private var run = 0
    /// Cancel All was the last word on this run.
    private var wasStopped = false
    /// Takes one album after another, so two exports never overlap; nil when there is nothing to do.
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var currentExport: Task<AlbumExportResult, Never>?
    @ObservationIgnored private let sleepAssertion = SleepAssertion()

    init(
        export: @escaping AlbumExport,
        folderExists: @escaping @MainActor (URL) async -> Bool = SavedFolder.folderExists,
        notify: @escaping @MainActor (String, String) -> Void = AppNotifier.post,
        requestNotificationPermission: @escaping @MainActor () -> Void = AppNotifier.requestAuthorization,
        isAppActive: @escaping @MainActor () -> Bool = { NSApplication.shared.isActive }
    ) {
        self.export = export
        self.folderExists = folderExists
        self.notify = notify
        self.requestNotificationPermission = requestNotificationPermission
        self.isAppActive = isAppActive
    }

    var isRunning: Bool { jobs.contains(where: \.isActive) }

    var status: Status {
        if jobs.isEmpty { return .idle }
        let current = jobs.filter { $0.run == run }
        guard isRunning else {
            if jobs.contains(where: \.hasIssues) { return .issues }
            return wasStopped || current.allSatisfy { $0.state == .cancelled } ? .cancelled : .finished
        }
        let total = current.reduce(0) { $0 + $1.itemCount }
        guard total > 0 else { return .running(0) }
        return .running(Double(current.reduce(0) { $0 + ($1.progress?.current ?? 0) }) / Double(total))
    }

    /// The file being written now.
    var currentFilename: String? {
        let progress = jobs.first { $0.state == .exporting || $0.state == .stopping }?.progress
        return progress.flatMap { $0.filename.isEmpty ? nil : $0.filename }
    }

    func activeJob(forAlbum id: String) -> ExportJob? {
        jobs.first { $0.album.id == id && $0.isActive }
    }

    /// Adds the album to the end of the queue. False when it is already there, or the app is about to close.
    @discardableResult
    func add(_ album: PhotoAlbum, to folder: URL) -> Bool {
        guard !isClosing, activeJob(forAlbum: album.id) == nil else { return false }
        wasStopped = false
        // Between two albums nothing is active for a moment, but the run goes on.
        if !isRunning, loop == nil {
            run += 1
            jobs.removeAll { !$0.hasIssues }
            requestNotificationPermission()
        }
        // A new try replaces what the album's last one left behind.
        jobs.removeAll { $0.album.id == album.id && $0.run != run }
        jobs.append(ExportJob(album: album, folder: folder, run: run))
        keepAwakeIfNeeded()
        if loop == nil {
            loop = Task { await exportWaitingAlbums() }
        }
        return true
    }

    /// Takes a waiting album out; a running one stops after the item it is writing.
    func cancel(_ id: UUID) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        switch jobs[index].state {
        case .waiting:
            jobs.remove(at: index)
            onChange?()
        case .exporting:
            jobs[index].state = .stopping
            currentExport?.cancel()
        case .stopping, .finished, .cancelled, .failed:
            break
        }
    }

    func cancelAll() {
        wasStopped = true
        // The waiting ones first: none of them may start when the running one ends.
        for job in jobs where job.state == .waiting { cancel(job.id) }
        for job in jobs where job.state == .exporting { cancel(job.id) }
    }

    /// Forgets the albums that are done.
    func clear() {
        jobs.removeAll { !$0.isActive }
    }

    /// Cancels everything and returns once the item being written is complete.
    func stopAndWait() async {
        isClosing = true
        // The app stays open when a restart fails.
        defer { isClosing = false }
        cancelAll()
        await loop?.value
    }

    // MARK: - Running

    private func exportWaitingAlbums() async {
        while let job = jobs.first(where: { $0.state == .waiting }) {
            await export(job)
        }
        loop = nil
        sleepAssertion.release()
        notifyIfInBackground()
    }

    private func export(_ job: ExportJob) async {
        let isAvailable = await folderExists(job.folder)
        // It may have been cancelled while the disk was answering.
        guard jobs.contains(where: { $0.id == job.id }) else { return }
        guard isAvailable else {
            return await end(job, .failed(ExportJob.folderUnavailable(job.folder)))
        }
        update(job.id) {
            $0.state = .exporting
            $0.startedAt = Date()
        }
        let task = Task {
            await export(job.album, job.folder) { progress in
                self.update(job.id) { $0.progress = progress }
                self.keepAwakeIfNeeded()
            }
        }
        currentExport = task
        let result = await task.value
        currentExport = nil
        update(job.id) {
            $0.progress = result.progress
            $0.failures = result.failures
            $0.destinationAlbumTitle = result.destinationAlbumTitle
        }
        if let error = result.error {
            await end(job, .failed(error))
        } else {
            await end(job, result.progress.wasCancelled ? .cancelled : .finished)
        }
    }

    private func end(_ job: ExportJob, _ state: ExportJob.State) async {
        update(job.id) { $0.state = state }
        onChange?()
        await onAlbumEnded?(job.album.id)
    }

    private func update(_ id: UUID, _ change: (inout ExportJob) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        change(&jobs[index])
    }

    var keepsAwake: Bool { sleepAssertion.isHeld }

    /// Asked again as albums are read: photos may have been added while they waited.
    private func keepAwakeIfNeeded() {
        guard !keepsAwake else { return }
        let count = jobs.filter { $0.run == run }.reduce(0) { $0 + $1.itemCount }
        guard count >= Self.sleepThreshold else { return }
        sleepAssertion.acquire(reason: "Exporting \(count) items from Photos")
    }

    private func notifyIfInBackground() {
        guard !wasStopped, !isAppActive() else { return }
        let ended = jobs.filter { $0.run == run }
        let issues = ended.filter(\.hasIssues).count
        let exported = ended.filter { $0.state == .finished && !$0.hasIssues }.count
        var sentences: [String] = []
        if exported > 0 { sentences.append(L("\(exported) albums exported.")) }
        if issues > 0 { sentences.append(L("\(issues) albums have issues.")) }
        guard !sentences.isEmpty else { return }
        notify(AppRoute.photos.title, sentences.joined(separator: " "))
    }
}
