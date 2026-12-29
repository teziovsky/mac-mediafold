import SwiftUI

/// The files the Compare sheet goes through, and how large it can be on this screen.
struct ExternalDriveCompareQueue: Identifiable {
    let id = UUID()
    let units: [ExternalDriveUnit]
    var size = CompareSheetSize.minimum
}

/// Compares one file, or several one after another: each decision (or Skip) opens the next one.
struct ExternalDriveCompareSheet: View {
    @Environment(\.dismiss) private var dismiss
    var service: ExternalDriveTransferService
    let queue: ExternalDriveCompareQueue
    @State private var index = 0

    var body: some View {
        ComparePage(service: service, unit: queue.units[index], size: queue.size, index: index,
                    count: queue.units.count) {
            if index + 1 < queue.units.count { index += 1 } else { dismiss() }
        }
        .id(index)
    }
}

/// An original and the file with its name on the drive, side by side. The owner looks at both, then trashes
/// the original, moves it with a new name, or goes on and changes nothing.
private struct ComparePage: View {
    /// Two pages look alike, so a double click on a button must not also press it on the next page.
    private static let shortestComparing = Duration.milliseconds(600)

    @Environment(\.dismiss) private var dismiss
    var service: ExternalDriveTransferService
    let unit: ExternalDriveUnit
    let size: CompareSheetSize
    let index: Int
    let count: Int
    let next: () -> Void
    @State private var phase = Phase.comparing
    @State private var zoom = PictureZoom()
    @State private var confirmation: Confirmation?

    private enum Phase: Equatable {
        case comparing
        case compared(ExternalDriveComparison)
        case working(ExternalDriveComparison, ExternalDriveCompareAction)
        /// Nothing more to decide here: why it could not be compared, moved or trashed.
        case failed(String)
    }

    private var name: String { service.destinationName }

    var body: some View {
        SheetFrame(title: title, width: size.width) {
            HStack(alignment: .top, spacing: 14) {
                ComparedFile(
                    title: L("Original"), url: service.sourceURL?.appendingPathComponent(unit.id),
                    height: size.pictureHeight, zoom: zoom)
                ComparedFile(title: L("On \(name)"), url: driveFile, height: size.pictureHeight, zoom: zoom)
            }
            HStack(alignment: .top, spacing: 14) {
                status
                zoomButtons
            }
        } buttons: {
            buttons
        }
        .task {
            async let pause: Void? = try? Task.sleep(for: index == 0 ? .zero : Self.shortestComparing)
            let result = await service.compare(unit)
            _ = await pause
            switch result {
            case let .success(comparison): phase = .compared(comparison)
            case let .failure(failure): phase = .failed(failure.message)
            }
        }
        .confirmation($confirmation)
    }

    private var title: String {
        let file = (unit.id as NSString).lastPathComponent
        return count == 1 ? L("Compare \(file)") : L("Compare \(file), \(index + 1) of \(count)")
    }

    private var driveFile: URL? {
        guard case let .resolved(root) = service.destination else { return nil }
        return root.appendingPathComponent(unit.id)
    }

    // MARK: Status

    @ViewBuilder
    private var status: some View {
        VStack(alignment: .leading, spacing: 5) {
            switch phase {
            case .comparing:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Comparing the files…")
                }
            case let .compared(comparison):
                StatusLabel(ExternalDriveText.verdict(comparison), glyph: glyph(comparison), color: color(comparison))
                    .fontWeight(.semibold)
                detail(ExternalDriveText.verdictDetail(comparison, destinationName: name))
            case let .working(comparison, action):
                Text(action == .moveWithNewName
                    ? L("Moving to \(name)/\(comparison.newPath)") : L("Moving the original to the Trash"))
                    .lineLimit(1)
                    .truncationMode(.middle)
                ProgressView(value: fraction)
                    .progressViewStyle(.bar)
                    .accessibilityLabel("Run progress")
            case let .failed(message):
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    GlyphIcon(glyph: .warning, size: 15, lineWidth: 2.3)
                    Text(message).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Palette.orange)
            }
        }
        // The same height in every phase, so the buttons stay under the pointer.
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .topLeading)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .lineSpacing(2)
            .foregroundStyle(Palette.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func glyph(_ comparison: ExternalDriveComparison) -> Glyph {
        comparison.verdict == .different ? .warning : .checkmark
    }

    private func color(_ comparison: ExternalDriveComparison) -> Color {
        comparison.verdict == .different ? Palette.orange : Palette.green
    }

    private var fraction: Double {
        Double(service.progress.bytesDone) / Double(max(service.progress.bytesTotal, 1))
    }

    // MARK: Buttons

    private var zoomButtons: some View {
        HStack(spacing: 6) {
            Button("Fit", action: zoom.fit)
                .disabled(!zoom.canZoomOut)
                .help("Show the whole pictures")
            Button(action: zoom.zoomOut) { Image(systemName: "minus.magnifyingglass") }
                .disabled(!zoom.canZoomOut)
                .help("Zoom out")
                .accessibilityLabel("Zoom out")
            Button(action: zoom.zoomIn) { Image(systemName: "plus.magnifyingglass") }
                .disabled(!zoom.canZoomIn)
                .help("Zoom in. You can also pinch or double-click a picture.")
                .accessibilityLabel("Zoom in")
        }
        .buttonStyle(.small)
        .fixedSize()
    }

    @ViewBuilder
    private var buttons: some View {
        switch phase {
        case .comparing, .failed:
            leaveButtons(L("Close"))
        case let .compared(comparison):
            leaveButtons(L("Cancel"))
            switch comparison.verdict {
            case .identical:
                trashButton(comparison).prominentGlass(isDestructive: true)
            case .sameContent:
                newNameButton(comparison).plainGlass()
                trashButton(comparison).prominentGlass(isDestructive: true)
            case .different:
                trashButton(comparison).plainGlass()
                newNameButton(comparison).prominentGlass()
            }
        case .working:
            closeButton(L("Cancel")) { service.cancel() }
        }
    }

    /// Neither key touches the files: Esc closes the sheet, Return closes it too or goes on to the next file.
    @ViewBuilder
    private func leaveButtons(_ title: String) -> some View {
        if count == 1 {
            closeButton(title) { dismiss() }
        } else {
            Button("Close", role: .cancel) { dismiss() }
                .plainGlass()
                .keyboardShortcut(.cancelAction)
            Button("Skip", action: next)
                .plainGlass()
                .keyboardShortcut(.defaultAction)
                .help("Leave this file as it is and go on (↩)")
        }
    }

    private func closeButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, role: .cancel, action: action)
            .plainGlass()
            .keyboardShortcut(.defaultAction)
            .escapeKey(action)
    }

    private func newNameButton(_ comparison: ExternalDriveComparison) -> some View {
        Button("Move with New Name") { resolve(comparison, .moveWithNewName) }
            .help(L("Move the original to \(name)/\(comparison.newPath)"))
    }

    private func trashButton(_ comparison: ExternalDriveComparison) -> some View {
        let isDifferent = comparison.verdict == .different
        return Button(isDifferent ? L("Move Original to Trash…") : L("Move Original to Trash")) {
            guard isDifferent else { return resolve(comparison, .trashOriginal) }
            confirmation = Confirmation(
                title: L("Move a different file to the Trash?"),
                message: L("""
                The file on \(name) is not a copy of “\((unit.id as NSString).lastPathComponent)”. \
                When you empty the Trash, the original is gone.
                """),
                action: L("Move to Trash"), isDestructive: true
            ) { resolve(comparison, .trashOriginal) }
        }
        .help(L("Move the original to the Trash. The file on \(name) stays."))
    }

    private func resolve(_ comparison: ExternalDriveComparison, _ action: ExternalDriveCompareAction) {
        phase = .working(comparison, action)
        Task {
            switch await service.resolve(comparison, action) {
            case .done: next()
            case .cancelled: phase = .compared(comparison)
            case let .failed(message): phase = .failed(message)
            }
        }
    }
}

/// One side: where the file is, how it looks and what it says about itself.
private struct ComparedFile: View {
    @Environment(\.displayScale) private var displayScale
    let title: String
    let url: URL?
    let height: CGFloat
    let zoom: PictureZoom
    @State private var image: NSImage?
    @State private var details: ComparedFileDetails?
    @State private var isLoading = true
    @State private var isSharp = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            picture
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(Palette.window)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.semibold)
                    // Two lines from the start, so the sheet keeps its height when they load.
                    Text(details.map(ExternalDriveText.comparedSize) ?? " ")
                    Text(details?.date.map(AppDateText.dateTime) ?? " ")
                }
                .foregroundStyle(Palette.text)
                .monospacedDigit()
                .lineLimit(1)
                Spacer(minLength: 0)
                if let url {
                    Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        .buttonStyle(.small)
                        .help("Reveal in Finder")
                        .accessibilityLabel("Reveal \(title) in Finder")
                }
            }
        }
        .padding(12)
        .background(Palette.group)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .task { await load() }
        .task(id: zoom.canZoomOut) { await sharpen() }
    }

    @ViewBuilder
    private var picture: some View {
        if let image {
            ComparePicture(image: image, label: title, zoom: zoom)
                .help("Pinch or double-click to zoom. Both pictures move together.")
        } else if isLoading {
            ProgressView().controlSize(.small)
        } else {
            VStack(spacing: 8) {
                GlyphIcon(glyph: .document, size: 30, lineWidth: 1.4)
                Text("No preview")
            }
            .foregroundStyle(Palette.secondary)
        }
    }

    private func load() async {
        guard let url else { return isLoading = false }
        async let details = ComparedFileDetails.read(url)
        let preview = await ComparedFilePreview.image(
            of: url, size: CGSize(width: height * 1.5, height: height), scale: displayScale)
        if !isSharp { image = preview }
        isLoading = false
        self.details = await details
    }

    /// The preview is as large as the view; the file's own pixels are read once they can be seen.
    private func sharpen() async {
        guard zoom.canZoomOut, !isSharp, let url,
              let full = await ComparedFilePreview.fullSize(of: url) else { return }
        isSharp = true
        image = full
    }
}
