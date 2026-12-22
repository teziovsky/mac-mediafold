import Foundation

/// The app used to be called Teziovsky Utilities, with the bundle ID `com.teziovsky.utilities`.
/// macOS keeps settings per bundle ID, so the first launch under the new name copies them over.
/// The former app keeps its own copy and still works.
enum FormerNameMigration {
    static let formerBundleIdentifier = "com.teziovsky.utilities"
    static let doneKey = "formerNameSettingsCopied"

    /// The former app's built-in names, which its users' Photos albums and folders already use.
    /// New installs default to English names instead.
    static let formerDefaultNames: [String: String] = [
        "excludedAlbumSuffix": "_zgrane",
        AppSettings.doneAlbumsFolderNameKey: "_zgrane",
        AppSettings.videoFolderNameKey: "_Filmy"
    ]

    /// Copies the former app's settings into this app's; see `copySettings(from:to:)`.
    static func run() {
        copySettings(from: UserDefaults.standard.persistentDomain(forName: formerBundleIdentifier), to: .standard)
    }

    /// Copies every setting not saved under the new name yet, and keeps the former default
    /// names where the user never changed them. It runs once: afterwards it does nothing, so a
    /// setting the user later resets stays reset.
    static func copySettings(from former: [String: Any]?, to defaults: UserDefaults) {
        guard !defaults.bool(forKey: doneKey) else { return }
        if let former {
            let settings = former.merging(formerDefaultNames) { saved, _ in saved }
            for (key, value) in settings where defaults.object(forKey: key) == nil {
                defaults.set(value, forKey: key)
            }
        }
        defaults.set(true, forKey: doneKey)
    }
}
