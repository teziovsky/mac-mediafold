import Foundation

/// Dates as the screens show them: day, abbreviated month and year, then the time, in the interface language
/// ("14 Jul 2019, 18:05", "14 lip 2019, 18:05"), whatever the Mac's region.
enum AppDateText {
    static func dateTime(_ date: Date) -> String { dateTime(date, time: "HHmm") }

    static func day(_ date: Date) -> String { string(date, "dMMMyyyy") }

    /// Both ends of a date change; with seconds when the minutes alone would look identical.
    static func change(from old: Date, to new: Date) -> (old: String, new: String) {
        let short = (old: dateTime(old), new: dateTime(new))
        guard short.old == short.new else { return short }
        return (dateTime(old, time: "HHmmss"), dateTime(new, time: "HHmmss"))
    }

    /// Day and time joined with a comma: the locale's own date-time pattern would say "at" or "o".
    private static func dateTime(_ date: Date, time: String) -> String {
        string(date, "dMMMyyyy") + ", " + string(date, time)
    }

    private static func string(_ date: Date, _ template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = AppStrings.locale
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: AppStrings.locale)
        return formatter.string(from: date)
    }
}

/// Counts and paths as the screens show them.
enum AppText {
    /// "12,345" in English, "12 345" in Polish.
    static func number(_ value: Int) -> String {
        value.formatted(.number.locale(AppStrings.locale))
    }

    static func size(_ bytes: Int64?) -> String {
        guard let bytes else { return L("Unknown size") }
        return bytes.formatted(.byteCount(style: .file).locale(AppStrings.locale))
    }

    /// The path with the home folder as "~".
    static func path(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }
}
