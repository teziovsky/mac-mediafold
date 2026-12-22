import Foundation

/// Where interface strings come from. The Xcode app reads the main bundle in the language macOS picked for it.
/// The Swift package (`swift test`) reads one localization of its resource bundle, English unless a test asks for
/// Polish, so tests give the same text whatever the Mac's language.
enum AppStrings {
    #if SWIFT_PACKAGE
    // Assumes tests set this serially (XCTest runs them one at a time).
    nonisolated(unsafe) static var language = "en"

    static var bundle: Bundle {
        Bundle.module.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .module
    }
    #else
    static let language = Bundle.main.preferredLocalizations.first ?? "en"

    static var bundle: Bundle { .main }
    #endif

    /// Formats numbers and dates the way the interface language writes them.
    static var locale: Locale { Locale(identifier: language == "pl" ? "pl_PL" : "en_GB") }
}

/// An interface string for a `String` parameter, in the interface language.
func L(_ resource: LocalizedStringResource) -> String { // swiftlint:disable:this identifier_name
    String(localized: LocalizedStringResource(
        resource.defaultValue,
        table: resource.table,
        locale: AppStrings.locale,
        bundle: .atURL(AppStrings.bundle.bundleURL)
    ))
}

/// An interface string under its own key, for English text that needs a different translation in another place
/// ("Move" the step and "Move" the button).
func L( // swiftlint:disable:this identifier_name
    _ key: StaticString, defaultValue: String.LocalizationValue
) -> String {
    String(localized: LocalizedStringResource(
        key,
        defaultValue: defaultValue,
        locale: AppStrings.locale,
        bundle: .atURL(AppStrings.bundle.bundleURL)
    ))
}
