import SwiftUI

/// An original and the file with its name on the drive, side by side. The owner looks at both, then trashes
/// the original, moves it with a new name, or closes the sheet and changes nothing.
struct ExternalDriveCompareSheet: View {
    @Environment(\.dismiss) private var dismiss
    var service: ExternalDriveTransferService
    let unit: ExternalDriveUnit
    @State private var phase = Phase.comparing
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
        SheetFrame(title: L("Compare \((unit.id as NSString).lastPathComponent)"), width: 780) {
            HStack(alignment: .top, spacing: 14) {
                ComparedFile(title: L("Original"), url: service.sourceURL?.appendingPathComponent(unit.id))
                ComparedFile(title: L("On \(name)"), url: driveFile)
            }
            status
        } buttons: {
            buttons
        }
        .task {
            switch await service.compare(unit) {
            case let .success(comparison): phase = .compared(comparison)
            case let .failure(failure): phase = .failed(failure.message)
            }
        }
        .confirmation($confirmation)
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

    @ViewBuilder
    private var buttons: some View {
        switch phase {
        case .comparing, .failed:
            closeButton(L("Close")) { dismiss() }
        case let .compared(comparison):
            closeButton(L("Cancel")) { dismiss() }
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

    /// Return and Esc both leave the files alone.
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
            case .done: dismiss()
            case .cancelled: phase = .compared(comparison)
            case let .failed(message): phase = .failed(message)
            }
        }
    }
}

/// One side: where the file is, how it looks and what it says about itself.
private struct ComparedFile: View {
    private static let height: CGFloat = 300

    @Environment(\.displayScale) private var displayScale
    let title: String
    let url: URL?
    @State private var image: NSImage?
    @State private var details: ComparedFileDetails?
    @State private var isLoading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            picture
                .frame(maxWidth: .infinity)
                .frame(height: Self.height)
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
        .task(id: url) { await load() }
    }

    @ViewBuilder
    private var picture: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel(title)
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
        image = await ComparedFilePreview.image(
            of: url, size: CGSize(width: 340, height: Self.height), scale: displayScale)
        isLoading = false
        self.details = await details
    }
}
