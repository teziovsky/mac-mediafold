import Foundation

/// The words the Organize Local Media screens show. Pure, so the copy is tested.
enum LocalMediaText {
    /// How many dates one run repairs; nil repairs every file in the list.
    static let chunkSizes: [Int?] = [nil, 25, 100, 250, 500]

    static func chunkTitle(_ size: Int?) -> String {
        size.map { L("\($0) files") } ?? L("All files")
    }

    static func convertSubtitle(count: Int, summary: LocalMediaConversionSummary?) -> String {
        guard count > 0 else {
            guard let summary else { return L("No media needs conversion.") }
            let text = L("\(summary.converted) converted, \(summary.failed) failed.")
            return summary.wasCancelled ? text + " " + L("The run was cancelled.") : text
        }
        return L("\(count) HEIC images or legacy videos need conversion.")
            + " " + L("Nothing is converted until you confirm.")
    }

    static func conversionDetail(destination: String, keepsOriginal: Bool, renamed: Bool) -> String {
        let name = (destination as NSString).lastPathComponent
        let becomes = renamed
            ? L("Becomes \(name), renamed because the name is taken")
            : L("Becomes \(name)")
        let original = keepsOriginal ? L("Original is kept") : L("Original goes to the Trash after verification")
        return becomes + ". " + original
    }

    static func replacementDetail(_ pair: LocalMediaReplaceablePair) -> String {
        let copy = pair.copyURL.lastPathComponent
        return pair.finalName == copy
            ? L("Copy \(copy) will take its place")
            : L("Copy \(copy) will take its place as \(pair.finalName)")
    }

    static func replacementSummary(_ summary: LocalMediaReplacementSummary) -> String {
        var parts = [L("\(summary.replaced) replaced")]
        if summary.keptCopyName > 0 { parts.append(L("\(summary.keptCopyName) kept the copy's name")) }
        parts.append(L("\(summary.failed) failed"))
        if summary.cancelled > 0 { parts.append(L("\(summary.cancelled) cancelled")) }
        return parts.joined(separator: ", ")
    }

    static func repairSubtitle(scanned: Int, wrong: Int, repaired: Int, remaining: Int) -> String {
        let files = L("\(scanned) files scanned")
        guard wrong > 0 else { return files + ". " + L("No incorrect dates found.") }
        guard repaired > 0 else {
            return files + ", " + L("\(wrong) have a wrong date") + ". " + L("Nothing changes until you confirm.")
        }
        let done = files + ", " + L("\(repaired) of \(wrong) dates repaired")
        return remaining > 0 ? done + ", " + L("\(remaining) remaining") + "." : done + "."
    }

    static func source(_ source: FileDateSource) -> String {
        source == .containerCreation ? L("video container") : source.label
    }

    static func organizeSubtitle(moves: Int, scanned: Int, alreadyOrganized: Int, videoFolderName: String) -> String {
        guard moves > 0 else { return L("All \(scanned) scanned files are already organized.") }
        // swiftlint:disable:next line_length
        return L("\(moves) moves planned from \(scanned) files, \(alreadyOrganized) already organized. Videos go under YYYY/\(videoFolderName).")
    }

    static func organizationDetail(
        destination: String, date: Date, source: FileDateSource, renamed: Bool
    ) -> String {
        renamed
            ? L("Moves to \(destination), renamed because the name is taken")
            : L("Moves to \(destination), \(AppDateText.day(date)) from \(self.source(source))")
    }

    static func summaryHeader(_ summary: LocalMediaOrganizationSummary?) -> (title: String, subtitle: String) {
        guard let summary else {
            return (L("Nothing to organize"), L("Every scanned file is already in its year folder."))
        }
        let title = L("\(summary.moved) files organized")
        if summary.wasCancelled {
            return (title, L("Cancelled. Files already moved stay in their year folders."))
        }
        guard summary.failed > 0 else { return (title, L("Every file is in its year folder.")) }
        return (title, L("\(summary.failed) files could not be moved. They stayed where they were."))
    }
}
