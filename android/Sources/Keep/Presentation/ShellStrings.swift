import Foundation

/// The shell's own strings. Each is a copy of the string of an iOS package that isn't on Android yet, and goes when
/// that package arrives.
enum ShellStrings {
    static let home = String(localized: "shell.tab.home", defaultValue: "Home", bundle: .module)
    static let budget = String(localized: "shell.tab.budget", defaultValue: "Budget", bundle: .module)
    static let overview = String(localized: "shell.tab.overview", defaultValue: "Overview", bundle: .module)

    static func spaceUpToDate(_ space: String) -> String {
        String(
            format: String(localized: "shell.space_up_to_date", defaultValue: "“%@” is up to date", bundle: .module),
            space
        )
    }
}
