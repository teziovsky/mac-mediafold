import AppKit

/// Asks before quitting while albums are being exported, whatever quits the app: ⌘Q, an update or a restart.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var appState: AppState?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        appState?.terminateReply { sender.reply(toApplicationShouldTerminate: true) } ?? .terminateNow
    }
}

enum StopExportsAlert {
    private static let escape: UInt16 = 53

    /// True for Stop and Quit. Return and Esc both cancel.
    @MainActor
    static func run(finishing filename: String?) -> Bool {
        let alert = NSAlert()
        alert.messageText = L("Albums are still being exported")
        let first = filename.map { L("“\($0)” is finished first.") } ?? L("The current item is finished first.")
        let rest = L("""
            A long video that is still in iCloud can take several minutes. \
            Items not exported yet stay in their albums.
            """)
        alert.informativeText = "\(first) \(rest)"
        let cancel = alert.addButton(withTitle: L("Cancel"))
        alert.addButton(withTitle: L("Stop and Quit")).hasDestructiveAction = true
        // A button has one key, and AppKit gives Esc only to a button named "Cancel" in English.
        let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == escape else { return event }
            cancel.performClick(nil)
            return nil
        }
        defer { monitor.map(NSEvent.removeMonitor) }
        return alert.runModal() == .alertSecondButtonReturn
    }
}
