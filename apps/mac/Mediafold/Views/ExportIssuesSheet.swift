import AppKit
import SwiftUI

/// What could not be exported from one album, and why.
struct ExportIssuesSheet: View {
    private static let limit = 50

    @Environment(\.dismiss) private var dismiss
    let job: ExportJob

    var body: some View {
        SheetFrame(title: Self.resultTitle(progress: job.progress)) {
            Text(message)
                .lineSpacing(2)
                .foregroundStyle(Palette.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView { issues }
                .scrollBounceBehavior(.basedOnSize)
                .fixedSize(horizontal: false, vertical: job.failures.count <= 5)
                .frame(maxHeight: 290)
        } buttons: {
            if job.progress?.movedCount ?? 0 > 0 {
                Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([job.folder]) }
                    .plainGlass()
            }
            Button("Done") { dismiss() }
                .prominentGlass()
                .keyboardShortcut(.defaultAction)
                .escapeKey { dismiss() }
        }
    }

    static func resultTitle(progress: OrganizeProgress?) -> String {
        guard let progress else { return L("Nothing organized") }
        return L("Organized \(AppText.number(progress.movedCount)) of \(AppText.number(progress.total))")
    }

    private var message: String {
        job.state == .cancelled
            ? L("Cancelled. Some items may already be exported or moved.")
            : L("Exported files stay on disk even when a move failed. Run Organize again for the remaining items.")
    }

    private var issues: some View {
        RowGroup(L("\(job.failures.count) issues")) {
            ForEach(job.failures.prefix(Self.limit)) { failure in
                IssueRow(path: failure.filename, message: failure.message)
            }
            if job.failures.count > Self.limit {
                GroupRow(L("And \(AppText.number(job.failures.count - Self.limit)) more"))
            }
        }
    }
}
