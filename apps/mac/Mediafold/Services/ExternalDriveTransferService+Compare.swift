import Foundation

/// Comparing one original with the file on the drive, and doing what the owner decided. It works from the
/// review and from a run's summary, and leaves the screen where it is.
extension ExternalDriveTransferService {
    /// The unit a listed file belongs to: a Live Photo's two files are compared and moved together.
    func unit(containing relativePath: String) -> ExternalDriveUnit? {
        guard let review else { return nil }
        return (review.existingUnits + review.readyUnits).first { $0.relativePaths.contains(relativePath) }
    }

    /// The units of the listed files, each once and in the order of the list.
    func units(containing relativePaths: [String]) -> [ExternalDriveUnit] {
        var seen: Set<String> = []
        return relativePaths.compactMap(unit(containing:)).filter { seen.insert($0.id).inserted }
    }

    func compare(_ unit: ExternalDriveUnit) async -> Result<ExternalDriveComparison, ExternalDriveCompareFailure> {
        guard let source = sourceURL, case let .resolved(destinationRoot) = destination else {
            return .failure(.init(message: L("\(destinationName) wasn't reachable")))
        }
        let mover = mover
        let comparing = Task.detached(priority: .userInitiated) {
            Self.withAccess(to: [source, destinationRoot]) {
                mover.compare(unit, sourceRoot: source, destinationRoot: destinationRoot)
            }
        }
        // Closing the sheet stops reading a long video.
        return await withTaskCancellationHandler { await comparing.value } onCancel: { comparing.cancel() }
    }

    /// Trashes or moves the compared original, then takes it off the lists.
    func resolve(_ comparison: ExternalDriveComparison, _ action: ExternalDriveCompareAction) async
        -> ExternalDriveCompareResult {
        guard !isRunning, let source = sourceURL, case let .resolved(destinationRoot) = destination else {
            return .failed(L("The run couldn't start. Press Check Again (⌘R) and try again."))
        }
        if let refusal = refusal(of: action, for: comparison.unit, source: source, destinationRoot: destinationRoot) {
            return .failed(refusal)
        }
        let outcome = await run(action, on: comparison, source: source, destinationRoot: destinationRoot)
        for path in comparison.unit.relativePaths {
            if outcome == .moved, let newPath = comparison.newPaths[path] {
                log("\(path): moved as \(newPath)")
            } else {
                log("\(path): \(ExternalDriveText.logLine(for: outcome, destinationName: destinationName))")
            }
        }
        preflightState = preflight(destination)
        let result = result(of: outcome)
        if result == .done {
            review = review?.removing(comparison.unit)
            if summary?.results.contains(where: { $0.relativePath == comparison.unit.id }) == true {
                summary?.resolved.insert(comparison.unit.id)
            }
        }
        if resetAfterRun {
            resetAfterRun = false
            reset()
        }
        return result
    }

    /// Why nothing can start now; nil when it can.
    private func refusal(of action: ExternalDriveCompareAction, for unit: ExternalDriveUnit, source: URL,
                         destinationRoot: URL) -> String? {
        if isReservedForExport(source) || isReservedForExport(destinationRoot) {
            return L("Albums are being exported to this folder. Try again when the export finishes.")
        }
        preflightState = preflight(destination)
        switch preflightState {
        case let .ready(freeBytes):
            guard action == .moveWithNewName, unit.byteCount > freeBytes else { return nil }
            let (toMove, free) = (AppText.size(unit.byteCount), AppText.size(freeBytes))
            return L("Not enough space on \(destinationName): \(toMove) to move, \(free) free.")
        case let .notConnected(message): return message
        case .notChosen: return L("\(destinationName) wasn't reachable")
        }
    }

    /// Holds the service like a run does, so checks, moves and leaving wait until it returns.
    private func run(_ action: ExternalDriveCompareAction, on comparison: ExternalDriveComparison, source: URL,
                     destinationRoot: URL) async -> ExternalDriveUnitOutcome {
        let control = ExternalDriveRunControl()
        let operationID = UUID()
        let unit = comparison.unit
        self.operationID = operationID
        runControl = control
        runKind = action == .moveWithNewName ? .move : .trashExisting
        isTransferring = true
        progress = ExternalDriveProgress(
            unitCount: 1, bytesTotal: unit.byteCount, currentPath: unit.id, currentFileBytesTotal: unit.byteCount,
            startedAt: Date())
        sleepAssertion.acquire(reason: activityTitle ?? Self.notificationTitle)
        defer {
            sleepAssertion.release()
            isTransferring = false
            runKind = nil
            runControl = nil
            self.operationID = nil
        }
        let mover = mover
        return await Task.detached(priority: .userInitiated) {
            Self.withAccess(to: [source, destinationRoot]) {
                let device = mover.destinationDevice(destinationRoot)
                switch action {
                case .trashOriginal:
                    return mover.trashOriginal(comparison, sourceRoot: source, destinationRoot: destinationRoot,
                                               destinationDevice: device)
                case .moveWithNewName:
                    return mover.move(unit, sourceRoot: source, destinationRoot: destinationRoot,
                                      destinationDevice: device,
                                      checkedFingerprints: comparison.sourceFingerprints,
                                      newPaths: comparison.newPaths) { bytes in
                        if control.shouldReport() {
                            Task { @MainActor in
                                self.reportUnitBytes(bytes, base: 0, index: 0, operationID: operationID)
                            }
                        }
                        return !control.isCancelled
                    }
                }
            }
        }.value
    }

    private func result(of outcome: ExternalDriveUnitOutcome) -> ExternalDriveCompareResult {
        switch outcome {
        case .moved, .trashedOriginal: return .done
        case .cancelled: return .cancelled
        case .failed(ExternalDriveMover.changedMessage):
            return .failed(ExternalDriveMover.changedSinceComparisonMessage)
        // The mover never replaces a file, so a name taken since the comparison stops the move.
        case .alreadyOnDestination:
            return .failed(L("The new name was taken in the meantime. Compare the files again."))
        default:
            return .failed(ExternalDriveText.outcome(outcome, destinationName: destinationName) ?? "")
        }
    }

    private nonisolated static func withAccess<Value>(to folders: [URL], _ body: () -> Value) -> Value {
        let accessed = folders.filter { $0.startAccessingSecurityScopedResource() }
        defer { accessed.forEach { $0.stopAccessingSecurityScopedResource() } }
        return body()
    }
}
