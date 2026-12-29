import SwiftUI

/// Settings → General: updates and the interface language.
struct GeneralSettings: View {
    @Environment(AppState.self) private var appState
    @State private var language = LanguageSettingsModel()

    var body: some View {
        PageHeader(.home, L("General"), L("Updates and language."))
        let updates = appState.updates
        if updates.isSupported {
            RowGroup(L("Updates"), footer: L("Once a day. Nothing about you or your Mac is sent.")) {
                SettingsToggle(
                    title: L("Check for updates automatically"),
                    isOn: Binding(get: { updates.checksAutomatically }, set: updates.setChecksAutomatically)
                )
                GroupRow(Self.status(of: updates)) {
                    Button(updates.availableVersion == nil ? L("Check Now") : L("Update…")) {
                        appState.run(.checkForUpdates)
                    }
                    .buttonStyle(.small)
                }
            }
        } else {
            RowGroup(L("Updates")) {
                GroupRow(L("This copy was built from source, so it does not update itself.")) {
                    EmptyView()
                }
            }
        }
        languageGroup
    }

    private var languageGroup: some View {
        RowGroup(L("Language")) {
            GroupRow(L("Interface language")) {
                Picker(
                    L("Interface language"),
                    selection: Binding(get: { language.language }, set: language.setLanguage)
                ) {
                    Group {
                        if let name = LanguageOverride.systemLanguageName {
                            Text(L("System (\(name))"))
                        } else {
                            Text("System")
                        }
                    }
                    .tag(AppLanguage.system)
                    Text(verbatim: "English").tag(AppLanguage.english)
                    Text(verbatim: "Polski").tag(AppLanguage.polish)
                }
                .labelsHidden()
                .fixedSize()
            }
            if language.restartNeeded {
                GroupRow(L("The language change applies after restart.")) {
                    let busy = appState.busyReason()
                    Button("Restart Now") {
                        Task { await language.restart(prepare: appState.prepareToQuit) }
                    }
                    .buttonStyle(.small)
                    .disabled(busy != nil)
                    .help(busy ?? "")
                }
            }
        }
    }

    static func status(of updates: UpdatesModel) -> String {
        if let version = updates.availableVersion {
            return L("Version \(version) is available")
        }
        guard let date = updates.lastCheck else { return L("Not checked yet") }
        let when = date.formatted(.relative(presentation: .named).locale(AppStrings.locale))
        return L("Last checked \(when)")
    }
}
