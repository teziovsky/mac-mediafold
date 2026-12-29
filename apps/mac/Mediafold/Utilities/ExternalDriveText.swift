import Foundation

/// A file that needs attention after a run, with why.
struct ExternalDriveAttentionItem: Identifiable, Equatable {
    var id: String { relativePath }
    let relativePath: String
    let message: String
    /// A file with this name is on the drive, so the two can be compared.
    var canCompare = false
}

/// The words the Move to External Drive screens show. Pure, so the copy is tested; sizes and
/// durations come in already formatted.
enum ExternalDriveText {
    /// What the review's primary button does.
    enum MoveAction: Equatable {
        case checkAgain
        case notice(String)
        case confirm(fileCount: Int)
    }

    /// Why a unit needs attention after a run; nil for the run's successes.
    static func outcome(_ outcome: ExternalDriveUnitOutcome, destinationName: String) -> String? {
        switch outcome {
        case .moved, .trashedOriginal: return nil
        case .alreadyOnDestination: return L("Already on \(destinationName), left in place")
        case .cancelled: return L("Cancelled, nothing changed")
        case let .failed(message), let .verifiedButNotTrashed(message): return message
        case let .differentFileOnDestination(message):
            return L("A different file with this name is on \(destinationName): \(message)")
        case .destinationUnavailable: return L("\(destinationName) wasn't reachable")
        }
    }

    /// Every unit that didn't succeed, in run order, then the ones never attempted.
    static func attentionItems(_ summary: ExternalDriveRunSummary, destinationName: String)
        -> [ExternalDriveAttentionItem] {
        let failures = summary.results.compactMap { result -> ExternalDriveAttentionItem? in
            guard !summary.resolved.contains(result.relativePath),
                  let message = outcome(result.outcome, destinationName: destinationName) else { return nil }
            let canCompare = switch result.outcome {
            case .alreadyOnDestination, .differentFileOnDestination: true
            default: false
            }
            return ExternalDriveAttentionItem(
                relativePath: result.relativePath, message: message, canCompare: canCompare)
        }
        let skipped = summary.notAttempted.map {
            ExternalDriveAttentionItem(relativePath: $0, message: L("Not attempted"))
        }
        return failures + skipped
    }

    /// "846 of 931 files are ready. 41.2 GB to move, 1.32 TB free on MEDIA."
    static func reviewSubtitle(
        _ review: ExternalDriveReview, toMove: String, free: String?, destinationName: String
    ) -> String {
        let (ready, total) = (review.entries(in: .ready).count, review.entries.count)
        guard total > 0 else { return L("There are no files in the source folder.") }
        guard ready > 0 else { return L("Nothing is ready to move.") }
        let count = L("\(ready) of \(total) files are ready.")
        let space = free.map { ", " + L("\($0) free on \(destinationName)") } ?? ""
        return count + " " + L("\(toMove) to move") + space + "."
    }

    static func headline(_ summary: ExternalDriveRunSummary, destinationName: String) -> String {
        let (done, total) = (summary.succeededUnits, summary.totalUnits)
        switch summary.kind {
        case .move: return L("Moved \(done) of \(total) to \(destinationName)")
        case .trashExisting: return L("Moved \(done) of \(total) originals to the Trash")
        }
    }

    /// What the summary says under its headline.
    static func summarySubtitle(_ summary: ExternalDriveRunSummary) -> String {
        if let reason = summary.stoppedReason { return reason }
        let attention = summary.needAttentionCount
        if summary.wasCancelled {
            return L("Cancelled. Files already moved stay moved, the rest stayed where they were.")
        }
        if attention == 1 { return L("One file needs attention. Its original stays where it was.") }
        if attention > 1 {
            return L("\(attention) files need attention. Their originals stay where they were.")
        }
        if !summary.resolved.isEmpty { return L("You compared the rest, so nothing needs attention.") }
        return summary.kind == .move
            ? L("Every copy was checked and every original is in the Trash.")
            : L("Every original had an identical copy on the drive.")
    }

    /// The one notification a run posts when it ends.
    static func notificationBody(_ summary: ExternalDriveRunSummary, destinationName: String) -> String {
        let (done, total) = (summary.succeededUnits, summary.totalUnits)
        var body = switch summary.kind {
        case .move: L("Moved \(done) of \(total) to \(destinationName)")
        case .trashExisting: L("Moved \(done) of \(total) originals already on \(destinationName) to the Trash")
        }
        if summary.needAttentionCount > 0 { body = L("\(body), \(summary.needAttentionCount) need attention") }
        if summary.wasCancelled {
            body += " (" + L("cancelled") + ")"
        } else if summary.stoppedReason != nil {
            body += " (" + L("stopped") + ")"
        }
        return body
    }

    static func movingTitle(_ progress: ExternalDriveProgress) -> String {
        L("File \(min(progress.unitIndex + 1, progress.unitCount)) of \(progress.unitCount)")
    }

    /// "about 14 min left"
    static func remaining(_ interval: TimeInterval) -> String {
        OrganizeETA.text(forRemaining: interval)
    }

    /// The outcome as written in the log, after the file's path.
    static func logLine(for outcome: ExternalDriveUnitOutcome, destinationName: String) -> String {
        switch outcome {
        case .moved: return "moved"
        case .alreadyOnDestination: return "already on \(destinationName), not copied"
        case .cancelled: return "cancelled"
        case let .failed(message): return "failed: \(message)"
        case let .verifiedButNotTrashed(message): return "copied and verified, original not trashed: \(message)"
        case .trashedOriginal: return "original moved to the Trash"
        case let .differentFileOnDestination(message): return "different file on \(destinationName): \(message)"
        case .destinationUnavailable: return "\(destinationName) unavailable"
        }
    }

    /// Nothing ready → check again; too big for the drive → a banner; otherwise confirm the move.
    static func moveAction(
        _ review: ExternalDriveReview, preflight: ExternalDrivePreflight, destinationName: String,
        formatBytes: (Int64) -> String
    ) -> MoveAction {
        let fileCount = review.entries(in: .ready).count
        guard fileCount > 0, !review.readyUnits.isEmpty else { return .checkAgain }
        if case let .ready(freeBytes) = preflight, review.readyByteCount > freeBytes {
            let (toMove, free) = (formatBytes(review.readyByteCount), formatBytes(freeBytes))
            return .notice(L("Not enough space on \(destinationName): \(toMove) to move, \(free) free."))
        }
        return .confirm(fileCount: fileCount)
    }

    /// The move confirmation's text, with one example of where a file lands, e.g.
    /// "2024/IMG_0001.jpg → MEDIA/2024/IMG_0001.jpg".
    static func moveConfirmationMessage(_ review: ExternalDriveReview?, destinationName: String) -> String {
        let message = L("Originals go to the Trash after each file is verified.")
        guard let path = review?.readyUnits.first?.relativePaths.first else { return message }
        return "\(message)\n\(path) → \(destinationName)/\(path)"
    }

    // MARK: Comparing one file

    static func verdict(_ comparison: ExternalDriveComparison) -> String {
        switch comparison.verdict {
        case .identical: L("The files are identical")
        case .sameContent: L("The content is the same")
        case .different: L("These are two different files")
        }
    }

    /// What to do about it. Where the file goes with a new name is said before the button is pressed.
    static func verdictDetail(_ comparison: ExternalDriveComparison, destinationName: String) -> String {
        let newPath = "\(destinationName)/\(comparison.newPath)"
        switch comparison.verdict {
        case .identical:
            return L("The original can go to the Trash. The copy on \(destinationName) stays.")
        case let .sameContent(differences):
            // Each once: a Live Photo's two files usually differ in the same way.
            let fields = differences.map(\.localizedField).reduce(into: [String]()) { fields, field in
                if !fields.contains(field) { fields.append(field) }
            }
            return L("Only these details differ: \(fields.joined(separator: ", ")).") + " "
                + L("With a new name, the original moves to \(newPath).")
        case .different:
            return L("Only the names match, so look at both.") + " "
                + L("With a new name, the original moves to \(newPath).")
        }
    }

    /// "4032 × 3024, 1.8 MB", with the length for a video: "1920 × 1080, 0:12, 24 MB".
    static func comparedSize(_ details: ComparedFileDetails) -> String {
        var parts: [String] = []
        if let width = details.width, let height = details.height { parts.append("\(width) × \(height)") }
        if let duration = details.duration {
            parts.append(Duration.seconds(duration).formatted(.time(pattern: duration >= 3600
                ? .hourMinuteSecond : .minuteSecond)))
        }
        parts.append(AppText.size(details.byteCount))
        return parts.joined(separator: ", ")
    }

    static func byteCount(_ bytes: Int64) -> String { AppText.size(bytes) }
}
