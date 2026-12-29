import AppKit
import SwiftUI

/// The ring that shows the background exports, on every screen while there are any.
struct ExportsToolbarItem: ToolbarContent {
    @Environment(AppState.self) private var appState

    var body: some ToolbarContent {
        if appState.exportQueue.status != .idle {
            ToolbarSpacer(.fixed)
            ToolbarItem(placement: .primaryAction) { ExportsButton() }
        }
    }
}

private struct ExportsButton: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        Button {
            appState.run(.showExports)
        } label: {
            icon.frame(width: 20, height: 20)
        }
        .help(Text(verbatim: "\(ExportText.tooltip(appState.exportQueue)) (⌥⌘E)"))
        .accessibilityLabel("Exports")
        .accessibilityValue(ExportText.tooltip(appState.exportQueue))
        .popover(isPresented: $appState.isShowingExports, arrowEdge: .bottom) {
            ExportsPopover()
                .environment(appState)
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch appState.exportQueue.status {
        case .idle: EmptyView()
        case let .running(fraction): ProgressRing(fraction: fraction)
        case .finished: GlyphIcon(glyph: .checkmark, lineWidth: 2.6).foregroundStyle(Palette.green)
        case .cancelled: GlyphIcon(glyph: .checkmark, lineWidth: 2.6).foregroundStyle(Palette.secondary)
        case .issues: GlyphIcon(glyph: .warning, lineWidth: 2.2).foregroundStyle(Palette.orange)
        }
    }
}

/// The albums being exported, waiting and done.
private struct ExportsPopover: View {
    private static let visibleRows = 6

    @Environment(AppState.self) private var appState

    private var queue: ExportQueue { appState.exportQueue }

    var body: some View {
        VStack(spacing: 0) {
            Text(queue.isRunning ? "Exporting albums" : "Exported albums")
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .accessibilityAddTraits(.isHeader)
            if queue.jobs.count > Self.visibleRows {
                ScrollView { rows }
                    .frame(height: 360)
            } else {
                rows
            }
            if queue.isRunning || queue.status == .issues {
                Divider()
                HStack {
                    Spacer()
                    if queue.isRunning {
                        Button("Cancel All", action: queue.cancelAll)
                    } else {
                        Button("Clear", action: appState.clearExports)
                    }
                }
                .buttonStyle(.small)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Palette.text)
        .frame(width: 310)
        // Glass alone takes the color of the photos below it, and the text can be hard to read.
        .presentationBackground(Palette.sheet.opacity(0.85))
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(queue.jobs) { job in
                Divider()
                ExportRow(job: job)
            }
        }
    }
}

private struct ExportRow: View {
    @Environment(AppState.self) private var appState
    let job: ExportJob

    var body: some View {
        HStack(spacing: 10) {
            icon.frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(job.album.name)
                    .lineLimit(1)
                Text(ExportText.detail(job))
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.secondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: "→ \(AppText.path(job.folder.path))")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                    .help(job.folder.path)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            buttons
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    @ViewBuilder
    private var icon: some View {
        switch job.state {
        case .waiting: GlyphIcon(glyph: .clock).foregroundStyle(Palette.secondary)
        case .exporting, .stopping: ProgressRing(fraction: job.progress?.fraction ?? 0)
        case .finished where !job.hasIssues:
            GlyphIcon(glyph: .checkmark, lineWidth: 2.4).foregroundStyle(Palette.green)
        case .cancelled where !job.hasIssues: GlyphIcon(glyph: .checkmark).foregroundStyle(Palette.secondary)
        case .finished, .cancelled, .failed: GlyphIcon(glyph: .warning).foregroundStyle(Palette.orange)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch job.state {
        case .waiting, .exporting:
            Button {
                appState.exportQueue.cancel(job.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Cancel this export. Items already exported stay exported.")
            .accessibilityLabel("Cancel the export of \(job.album.name)")
        case .stopping:
            EmptyView()
        case .finished, .cancelled, .failed:
            if !job.failures.isEmpty {
                Button("Show Issues…") {
                    appState.isShowingExports = false
                    appState.exportIssues = job
                }
                .buttonStyle(.small)
            } else if job.progress?.movedCount ?? 0 > 0 {
                Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([job.folder]) }
                    .buttonStyle(.small)
                    .help("Reveal in Finder")
            }
        }
    }
}
