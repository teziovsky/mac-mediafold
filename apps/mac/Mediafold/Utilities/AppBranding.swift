import Foundation

/// Single source of truth for user-facing branding strings.
///
/// To rename the app, update the canonical name in these spots (this file derives
/// the runtime name from Info.plist, so most UI updates automatically):
///   - `Mediafold/Info.plist` (`CFBundleDisplayName` / `CFBundleName`)
///   - `scripts/install-to-applications.sh` (`DEST_APP_NAME`)
///   - `README.md` and `package.json`
enum AppBranding {
    /// Hardcoded fallback used only when Info.plist is unavailable (e.g. SPM CLI builds).
    static let fallbackAppName = "Mediafold"

    /// Canonical app name, read from Info.plist so the displayed name has one source.
    static let appName: String =
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? fallbackAppName

    static var photosModeTitle: String { L("Export iCloud Photos") }
    static var photosModeSubtitle: String { L("Review iCloud Photos albums and export them to a folder") }

    static var localPhotosModeTitle: String { L("Organize Local Media") }
    static var localPhotosModeSubtitle: String { L("Convert legacy media, repair dates, organize into year folders") }

    static var externalDriveModeTitle: String { L("Move to External Drive") }
    static var externalDriveModeSubtitle: String { L("Check organized media, then move it with verified metadata") }
}
