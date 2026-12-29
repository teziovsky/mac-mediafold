import AppKit

/// The panels that ask which folder an album goes to.
@MainActor
enum AlbumFolderPanel {
    static func chooseForExport(startingAt folder: URL?) -> (folder: URL, remember: Bool)? {
        let panel = makePanel(startingAt: folder)
        panel.prompt = L("Export Here")
        panel.message = L("Choose the folder where photos and videos from this album will be exported.")
        let remember = NSButton(
            checkboxWithTitle: L("Always use this folder for this album"), target: nil, action: nil
        )
        remember.state = .on
        let accessory = NSStackView(views: [remember])
        accessory.edgeInsets = NSEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        panel.accessoryView = accessory
        // Otherwise the checkbox hides behind Show Options.
        panel.isAccessoryViewDisclosed = true
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return (url, remember.state == .on)
    }

    static func chooseLink(startingAt folder: URL?) -> URL? {
        let panel = makePanel(startingAt: folder)
        panel.prompt = L("Choose")
        panel.message = L("Choose the folder this album is always exported to.")
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseMainFolder(startingAt folder: URL?) -> URL? {
        let panel = makePanel(startingAt: folder)
        panel.prompt = L("Choose")
        panel.message = L("Choose the folder that holds the folders of your albums.")
        return panel.runModal() == .OK ? panel.url : nil
    }

    private static func makePanel(startingAt folder: URL?) -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        return panel
    }
}
