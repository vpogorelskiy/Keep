import Foundation

/// The shell's own strings: copies of AppUI's, which doesn't build for Android.
enum ShellStrings {
    static let home = String(localized: "shell.tab.home", defaultValue: "Home", bundle: .module)
}
