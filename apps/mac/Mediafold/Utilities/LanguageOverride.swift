import AppKit
import Foundation
import Observation

/// The interface language the user chose in Settings. `system` follows macOS.
enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case english
    case polish
}

/// Overrides the app's interface language through `AppleLanguages`; it takes effect on the next launch.
/// The choice is also stored under its own key, because reading `AppleLanguages` back would fall through to the
/// global domain, where every Mac has a value.
enum LanguageOverride {
    static let choiceKey = "appLanguage"
    private static let appleLanguagesKey = "AppleLanguages"

    static func apply(_ language: AppLanguage, defaults: UserDefaults = .standard) {
        switch language {
        case .system:
            defaults.removeObject(forKey: appleLanguagesKey)
            defaults.removeObject(forKey: choiceKey)
        case .english:
            defaults.set(["en"], forKey: appleLanguagesKey)
            defaults.set(language.rawValue, forKey: choiceKey)
        case .polish:
            defaults.set(["pl"], forKey: appleLanguagesKey)
            defaults.set(language.rawValue, forKey: choiceKey)
        }
    }

    static func current(defaults: UserDefaults = .standard) -> AppLanguage {
        defaults.string(forKey: choiceKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    /// The system's own language list (ignoring this app's override).
    static var systemLanguages: [String] {
        let global = CFPreferencesCopyValue(
            appleLanguagesKey as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost)
        return global as? [String] ?? []
    }

    /// The localization the app shows for a choice: "en" or "pl".
    static func resolvedLocalization(_ language: AppLanguage, preferredLanguages: [String]) -> String {
        switch language {
        case .english: "en"
        case .polish: "pl"
        case .system:
            Bundle.preferredLocalizations(from: ["en", "pl"], forPreferences: preferredLanguages).first ?? "en"
        }
    }

    /// The name for the "System (…)" choice: the language System resolves to, which may differ from the Mac's own.
    static var systemLanguageName: String? {
        systemLanguageName(preferredLanguages: systemLanguages, displayLocale: AppStrings.locale)
    }

    static func systemLanguageName(preferredLanguages: [String], displayLocale: Locale) -> String? {
        guard !preferredLanguages.isEmpty,
              let name = displayLocale.localizedString(
                  forLanguageCode: resolvedLocalization(.system, preferredLanguages: preferredLanguages))
        else { return nil }
        return name.prefix(1).uppercased(with: displayLocale) + name.dropFirst()
    }

    /// Starts a shell script that waits for this process to exit and then opens the app again.
    @MainActor
    static func launchRelauncher() -> Bool {
        let script = """
            i=0
            while kill -0 "$1" 2>/dev/null && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
            exec /usr/bin/open "$2"
            """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [
            "-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath
        ]
        return (try? process.run()) != nil
    }
}

/// The Language choice of Settings → General. Choosing applies at once; the new language shows after a restart.
@MainActor
@Observable
final class LanguageSettingsModel {
    struct Hooks {
        var apply: @MainActor (AppLanguage) -> Void
        var launchRelauncher: @MainActor () -> Bool
        var terminate: @MainActor () -> Void

        static var live: Hooks {
            Hooks(
                apply: { LanguageOverride.apply($0) },
                launchRelauncher: { LanguageOverride.launchRelauncher() },
                terminate: { NSApp.terminate(nil) }
            )
        }
    }

    private(set) var language: AppLanguage
    private let launchLanguage: AppLanguage
    private let systemLanguages: [String]
    private let hooks: Hooks

    /// The language the running process started in. Read once at launch (`MediafoldApp`), before any choice is
    /// applied, so a model made later still knows what is on screen.
    static let launchLanguage = LanguageOverride.current()

    init(
        defaults: UserDefaults = .standard, launchLanguage: AppLanguage = LanguageSettingsModel.launchLanguage,
        systemLanguages: [String] = LanguageOverride.systemLanguages, hooks: Hooks = .live
    ) {
        self.language = LanguageOverride.current(defaults: defaults)
        self.launchLanguage = launchLanguage
        self.systemLanguages = systemLanguages
        self.hooks = hooks
    }

    /// True only when the restart would show another language than the one on screen.
    var restartNeeded: Bool {
        LanguageOverride.resolvedLocalization(language, preferredLanguages: systemLanguages)
            != LanguageOverride.resolvedLocalization(launchLanguage, preferredLanguages: systemLanguages)
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        language = newLanguage
        hooks.apply(newLanguage)
    }

    /// `prepare` finishes running work first, since the relauncher only waits a few seconds; false calls the
    /// restart off. Terminates only when the new instance was started, so the app is never left closed.
    func restart(prepare: @MainActor () async -> Bool) async {
        guard await prepare() else { return }
        guard hooks.launchRelauncher() else { return }
        hooks.terminate()
    }
}
