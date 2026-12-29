import AppKit
import SwiftUI

/// Organize Local Media: choose a folder, then one screen per step. Every change is previewed and
/// confirmed first; while work runs the step's screen gives way to its progress.
struct LocalMediaScreen: View {
    @Environment(AppState.self) private var appState
    var service: LocalPhotosService
    @State private var filter = ""
    @State private var confirmation: Confirmation?

    var body: some View {
        content
            .toolbar {
                BackToolbarItem()
                ToolbarSpacer(.flexible)
                ExportsToolbarItem()
                if service.isRunning {
                    cancelButton
                } else if service.directory != nil {
                    if service.lastScanCompleted {
                        stepButtons
                    } else {
                        PrimaryToolbarItem(L("Rescan"), help: L("Scan the folder again")) { appState.run(.refresh) }
                    }
                }
            }
            .confirmation($confirmation)
            .onChange(of: service.workflowStep) { filter = "" }
            .onChange(of: service.directory) { filter = "" }
    }

    @ViewBuilder
    private var content: some View {
        if let directory = service.directory {
            ScreenColumn(step: [service.workflowStep.rawValue, service.isRunning ? 1 : 0]) {
                if service.isRunning {
                    LocalMediaProgress(service: service, directory: directory)
                } else if !service.lastScanCompleted {
                    StepHeader(L("The scan did not finish"), L("Nothing changed. Scan again to see the previews."))
                    RowGroup { FolderRow(path: directory.path) { appState.run(.openFolder) } }
                } else {
                    step(directory)
                }
                if !service.isRunning {
                    LocalMediaIssues(failures: service.failures, directory: directory)
                }
            }
        } else {
            EmptyScreen(
                .folder, title: L("Choose a media folder"),
                message: L("It is scanned with all its subfolders. Every change is previewed before anything moves.")
            ) {
                Button("Choose & Scan…") { appState.run(.openFolder) }
                    .prominentGlass()
                    .keyboardShortcut(.defaultAction)
                    .help("Choose a media folder and scan it (↩ or ⌘O)")
            }
        }
    }

    @ViewBuilder
    private func step(_ directory: URL) -> some View {
        switch service.workflowStep {
        case .convert:
            LocalMediaConvertStep(service: service, directory: directory, filter: filter) {
                appState.run(.openFolder)
            } replace: {
                confirmReplacement()
            }
        case .repair:
            LocalMediaRepairStep(service: service, filter: filter)
        case .organize:
            LocalMediaOrganizeStep(service: service, filter: filter)
        case .complete:
            LocalMediaSummaryStep(service: service)
        }
    }

    // MARK: Toolbar

    private var cancelButton: some ToolbarContent {
        // The run ends after the current file; until then the button says so.
        let isCancelling = service.cancellationMessage != nil
        return SecondaryToolbarItem(
            isCancelling ? L("Cancelling…") : L("Cancel"), help: L("Stop after the current file"),
            isDisabled: isCancelling
        ) { service.cancel() }
    }

    @ToolbarContentBuilder
    private var stepButtons: some ToolbarContent {
        switch service.workflowStep {
        case .convert:
            if service.conversionItems.isEmpty {
                continueButton(to: .repair)
            } else {
                FilterToolbarItem(text: $filter)
                SecondaryToolbarItem(L("Skip"), help: L("Continue without converting")) {
                    service.workflowStep = .repair
                }
                let count = service.includedConversionItems.count
                PrimaryToolbarItem(
                    L("Convert \(count) Files…"), help: L("Convert the files in this preview"),
                    isDisabled: count == 0, action: confirmConversion
                )
            }
        case .repair:
            if service.currentChunk.isEmpty {
                if !service.items.isEmpty { FilterToolbarItem(text: $filter) }
                continueButton(to: .organize)
            } else {
                FilterToolbarItem(text: $filter)
                SecondaryToolbarItem(L("Skip"), help: L("Continue without fixing dates")) {
                    service.workflowStep = .organize
                }
                PrimaryToolbarItem(
                    L("Fix \(service.currentChunk.count) Dates…"),
                    help: L("Fix the dates in this preview"), action: confirmRepair
                )
            }
        case .organize:
            if service.organizationItems.isEmpty {
                continueButton(to: .complete)
            } else {
                FilterToolbarItem(text: $filter)
                let count = service.includedOrganizationItems.count
                PrimaryToolbarItem(
                    L("Organize \(count) Files…"),
                    help: L("Move every file as shown in this preview"), isDisabled: count == 0,
                    action: confirmOrganization
                )
            }
        case .complete:
            SecondaryToolbarItem(L("Rescan"), help: L("Scan the folder again (⌘R)")) { appState.run(.refresh) }
            PrimaryToolbarItem(L("Done"), help: L("Back to the home screen")) { appState.run(.home) }
        }
    }

    private func continueButton(to step: LocalPhotosWorkflowStep) -> some ToolbarContent {
        PrimaryToolbarItem(L("Continue"), help: L("Continue to \(step.title)")) { service.workflowStep = step }
    }

    // MARK: Confirmations

    private func confirmConversion() {
        let items = service.includedConversionItems
        let keepsOriginals = items.allSatisfy(\.keepOriginal)
        confirmation = Confirmation(
            title: L("Convert \(items.count) files?"),
            message: L("Files convert exactly as shown in the preview.") + " " + (keepsOriginals
                ? L("Every original is kept.")
                : L("Each original goes to the Trash only after its converted copy fully decodes and is complete.")),
            action: L("Convert"), perform: service.convertAll
        )
    }

    private func confirmReplacement() {
        let count = service.includedReplaceablePairs.count
        confirmation = Confirmation(
            title: L("Replace \(count) originals?"),
            message: L("""
                The originals go to the Trash. Each copy is checked again first, \
                and copies take the original’s name.
                """),
            action: L("Replace"), isDestructive: true, perform: service.replaceOriginals
        )
    }

    private func confirmRepair() {
        confirmation = Confirmation(
            title: L("Fix \(service.currentChunk.count) dates?"),
            message: L("""
                Finder dates and the dates stored in each file change exactly as shown in the preview. \
                This can’t be undone.
                """),
            action: L("Fix Dates"), perform: service.repairCurrentChunk
        )
    }

    private func confirmOrganization() {
        confirmation = Confirmation(
            title: L("Organize \(service.includedOrganizationItems.count) files?"),
            message: L("Every file moves exactly as shown in the preview."),
            action: L("Organize"), perform: service.organizeAll
        )
    }
}

/// What a running scan, conversion, repair, move or replacement shows.
struct LocalMediaProgress: View {
    var service: LocalPhotosService
    let directory: URL

    var body: some View {
        StepHeader(title, Self.subtitle(
            isScanning: service.isScanning, isConverting: service.isConverting,
            isRepairing: service.isRepairing, isReplacing: service.isReplacing
        ))
        RowGroup { FolderRow(path: directory.path) }
        ProgressGroup(
            title: L("\(progress.processed) of \(progress.total) files"),
            fraction: progress.fraction, detail: progress.currentPath
        )
    }

    private var progress: FileDateRepairProgress {
        if service.isConverting { return service.conversionProgress }
        if service.isOrganizing { return service.organizationProgress }
        if service.isReplacing { return service.replacementProgress }
        return service.progress
    }

    private var title: String {
        service.isScanning ? L("Scanning media") : service.activityTitle ?? ""
    }

    static func subtitle(isScanning: Bool, isConverting: Bool, isRepairing: Bool, isReplacing: Bool) -> String {
        if isScanning { return L("Nothing changes during the scan.") }
        if isConverting { return L("You can cancel at any time. Files already converted are kept.") }
        if isRepairing { return L("You can cancel at any time. Files already fixed keep their new dates.") }
        if isReplacing { return L("You can cancel at any time. Files already replaced stay replaced.") }
        return L("You can cancel at any time. Files already moved stay in their year folders.")
    }
}

/// Files the last scan or run could not handle.
struct LocalMediaIssues: View {
    private static let limit = 50

    static func moreText(hidden: Int) -> String { L("And \(AppText.number(hidden)) more") }

    let failures: [FileDateRepairFailure]
    let directory: URL

    var body: some View {
        if !failures.isEmpty {
            RowGroup(L("\(failures.count) issues")) {
                ForEach(failures.prefix(Self.limit)) { failure in
                    IssueRow(path: failure.relativePath, message: failure.message) {
                        ExternalDriveReveal.file(failure.relativePath, source: directory)
                    }
                }
                if failures.count > Self.limit {
                    GroupRow(Self.moreText(hidden: failures.count - Self.limit))
                }
            }
        }
    }
}
