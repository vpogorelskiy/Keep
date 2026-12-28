import Foundation

/// The shell's own strings: titles of the tabs whose screens aren't on Android yet. Each is a copy of the
/// iOS package's string and goes when that package's screen arrives.
enum ShellStrings {
    static let home = String(localized: "shell.tab.home", defaultValue: "Home", bundle: .module)
    static let budget = String(localized: "shell.tab.budget", defaultValue: "Budget", bundle: .module)
    static let overview = String(localized: "shell.tab.overview", defaultValue: "Overview", bundle: .module)
}
