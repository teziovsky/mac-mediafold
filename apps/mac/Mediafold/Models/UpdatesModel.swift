import Foundation
import Observation

/// What the app menu and Settings › General show about new versions. Sparkle does the work
/// (`SparkleUpdates`); this keeps the state the views read.
@MainActor
@Observable
final class UpdatesModel {
    struct Hooks {
        var setChecksAutomatically: (Bool) -> Void
        /// Also opens the window of an update that was already found.
        var check: () -> Void
    }

    enum Choice {
        case install, later, skip
    }

    /// nil in a copy built from source: only `scripts/release.sh` names a feed.
    @ObservationIgnored private let hooks: Hooks?
    /// The new version waiting to be installed.
    private(set) var availableVersion: String?
    private(set) var checksAutomatically = false
    private(set) var lastCheck: Date?

    init(hooks: Hooks?) {
        self.hooks = hooks
    }

    var isSupported: Bool { hooks != nil }

    /// Whether the build's Info.plist says where updates come from and what signs them.
    nonisolated static func hasFeed(_ info: [String: Any]) -> Bool {
        let feed = info["SUFeedURL"] as? String ?? ""
        let key = info["SUPublicEDKey"] as? String ?? ""
        return !feed.isEmpty && !key.isEmpty
    }

    func checkNow() {
        hooks?.check()
    }

    func setChecksAutomatically(_ isOn: Bool) {
        guard let hooks else { return }
        checksAutomatically = isOn
        hooks.setChecksAutomatically(isOn)
    }

    // MARK: From the updater

    func refresh(checksAutomatically: Bool, lastCheck: Date?) {
        self.checksAutomatically = checksAutomatically
        self.lastCheck = lastCheck
    }

    func found(_ version: String) {
        availableVersion = version
    }

    func upToDate() {
        availableVersion = nil
    }

    /// Installing keeps the offer: a successful one restarts the app, a failed one can be tried again.
    func chose(_ choice: Choice) {
        if choice == .skip { availableVersion = nil }
    }
}
