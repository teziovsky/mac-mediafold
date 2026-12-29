@testable import Mediafold
import XCTest

@MainActor
final class LanguageOverrideTests: XCTestCase {
    private var suiteName = ""
    private var defaults = UserDefaults.standard

    override func setUp() {
        super.setUp()
        suiteName = "LanguageOverrideTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testSystemRemovesOverride() {
        LanguageOverride.apply(.polish, defaults: defaults)
        LanguageOverride.apply(.system, defaults: defaults)
        // `stringArray` would fall back to the global domain, so look at the suite itself.
        XCTAssertNil(defaults.persistentDomain(forName: suiteName)?["AppleLanguages"])
        XCTAssertEqual(LanguageOverride.current(defaults: defaults), .system)
    }

    func testPolishSetsAppleLanguages() {
        LanguageOverride.apply(.polish, defaults: defaults)
        XCTAssertEqual(defaults.persistentDomain(forName: suiteName)?["AppleLanguages"] as? [String], ["pl"])
    }

    func testEnglishSetsAppleLanguages() {
        LanguageOverride.apply(.english, defaults: defaults)
        XCTAssertEqual(defaults.persistentDomain(forName: suiteName)?["AppleLanguages"] as? [String], ["en"])
    }

    func testCurrentReadsBack() {
        XCTAssertEqual(LanguageOverride.current(defaults: defaults), .system)
        for language in AppLanguage.allCases {
            LanguageOverride.apply(language, defaults: defaults)
            XCTAssertEqual(LanguageOverride.current(defaults: defaults), language)
        }
    }

    func testChoosingLaunchLanguageNeedsNoRestart() {
        let model = LanguageSettingsModel(
            defaults: defaults, launchLanguage: .system, hooks: Self.hooks(defaults: defaults)
        )
        XCTAssertFalse(model.restartNeeded)
        model.setLanguage(.polish)
        XCTAssertTrue(model.restartNeeded)
        model.setLanguage(.system)
        XCTAssertFalse(model.restartNeeded)
        XCTAssertEqual(LanguageOverride.current(defaults: defaults), .system)
    }

    func testRestartNeededSurvivesANewModel() {
        let launch = LanguageOverride.current(defaults: defaults)
        let hooks = Self.hooks(defaults: defaults)
        let first = LanguageSettingsModel(defaults: defaults, launchLanguage: launch, hooks: hooks)
        first.setLanguage(.polish)
        let second = LanguageSettingsModel(defaults: defaults, launchLanguage: launch, hooks: hooks)
        XCTAssertEqual(second.language, .polish)
        XCTAssertTrue(second.restartNeeded)
    }

    func testRestartRelaunchesThenTerminates() async {
        var events: [String] = []
        let model = LanguageSettingsModel(defaults: defaults, launchLanguage: .system, hooks: .init(
            apply: { _ in }, launchRelauncher: { events.append("relaunch"); return true },
            terminate: { events.append("terminate") }
        ))
        await model.restart { events.append("prepare"); return true }
        XCTAssertEqual(events, ["prepare", "relaunch", "terminate"])
    }

    /// The relauncher waits only a few seconds for the app to close, so exports end before it starts.
    func testRestartWaitsForExports() async {
        var events: [String] = []
        let model = LanguageSettingsModel(defaults: defaults, launchLanguage: .system, hooks: .init(
            apply: { _ in }, launchRelauncher: { events.append("relaunch"); return true },
            terminate: { events.append("terminate") }
        ))
        await model.restart { false }
        XCTAssertEqual(events, [])

        await model.restart {
            try? await Task.sleep(for: .milliseconds(20))
            events.append("exports ended")
            return true
        }
        XCTAssertEqual(events, ["exports ended", "relaunch", "terminate"])
    }

    func testRestartDoesNotTerminateWhenRelaunchFails() async {
        var events: [String] = []
        let model = LanguageSettingsModel(defaults: defaults, launchLanguage: .system, hooks: .init(
            apply: { _ in }, launchRelauncher: { events.append("relaunch"); return false },
            terminate: { events.append("terminate") }
        ))
        await model.restart { true }
        XCTAssertEqual(events, ["relaunch"])
    }

    func testSystemLanguageName() {
        XCTAssertEqual(
            LanguageOverride.systemLanguageName(preferredLanguages: ["pl-PL"], displayLocale: Locale(identifier: "pl")),
            "Polski"
        )
        XCTAssertEqual(
            LanguageOverride.systemLanguageName(preferredLanguages: ["pl-PL"], displayLocale: Locale(identifier: "en")),
            "Polish"
        )
        XCTAssertNil(
            LanguageOverride.systemLanguageName(preferredLanguages: [], displayLocale: Locale(identifier: "en"))
        )
    }

    func testRestartNotNeededWhenTheShownLanguageStaysTheSame() {
        let polishMac = LanguageSettingsModel(
            defaults: defaults, launchLanguage: .system, systemLanguages: ["pl-PL", "en"],
            hooks: Self.hooks(defaults: defaults)
        )
        polishMac.setLanguage(.polish)
        XCTAssertFalse(polishMac.restartNeeded)
        polishMac.setLanguage(.english)
        XCTAssertTrue(polishMac.restartNeeded)

        let britishMac = LanguageSettingsModel(
            defaults: defaults, launchLanguage: .system, systemLanguages: ["en-GB"],
            hooks: Self.hooks(defaults: defaults)
        )
        britishMac.setLanguage(.english)
        XCTAssertFalse(britishMac.restartNeeded)
        britishMac.setLanguage(.polish)
        XCTAssertTrue(britishMac.restartNeeded)
    }

    func testResolvedLocalization() {
        XCTAssertEqual(LanguageOverride.resolvedLocalization(.english, preferredLanguages: ["pl"]), "en")
        XCTAssertEqual(LanguageOverride.resolvedLocalization(.polish, preferredLanguages: ["en"]), "pl")
        XCTAssertEqual(LanguageOverride.resolvedLocalization(.system, preferredLanguages: ["de-DE", "pl"]), "pl")
        XCTAssertEqual(LanguageOverride.resolvedLocalization(.system, preferredLanguages: ["de-DE"]), "en")
        XCTAssertEqual(LanguageOverride.resolvedLocalization(.system, preferredLanguages: []), "en")
    }

    func testSystemChoiceNamesTheLanguageItResolvesTo() {
        let english = Locale(identifier: "en")
        XCTAssertEqual(
            LanguageOverride.systemLanguageName(preferredLanguages: ["de-DE", "pl"], displayLocale: english), "Polish"
        )
        XCTAssertEqual(
            LanguageOverride.systemLanguageName(preferredLanguages: ["de-DE"], displayLocale: english), "English"
        )
    }

    func testPolishLanguageRows() {
        AppStrings.language = "pl"
        defer { AppStrings.language = "en" }
        XCTAssertEqual(L("Interface language"), "Język interfejsu")
        XCTAssertEqual(L("System (\("Angielski"))"), "Systemowy (Angielski)")
    }

    private static func hooks(defaults: UserDefaults) -> LanguageSettingsModel.Hooks {
        .init(
            apply: { LanguageOverride.apply($0, defaults: defaults) },
            launchRelauncher: { false }, terminate: {}
        )
    }

    func testOrganizeTitlesInPolish() {
        AppStrings.language = "pl"
        defer { AppStrings.language = "en" }
        let progress = OrganizeProgress(
            current: 12, total: 1234, filename: "", failedCount: 0, skippedCount: 0, movedCount: 1200,
            isComplete: true, wasCancelled: false
        )
        XCTAssertEqual(ExportIssuesSheet.resultTitle(progress: progress), "Wyeksportowano 1200 z 1234")
        XCTAssertEqual(ExportIssuesSheet.resultTitle(progress: nil), "Nic nie wyeksportowano")
    }
}
