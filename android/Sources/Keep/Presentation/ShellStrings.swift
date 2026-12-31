import Foundation

/// The shell's own strings: copies of AppUI's, which doesn't build for Android.
enum ShellStrings {
    static let home = String(localized: "shell.tab.home", defaultValue: "Home", bundle: .module)

    static let editFavorite = String(
        localized: "shell.edit_favorite",
        defaultValue: "Edit Favorite",
        bundle: .module
    )

    static let voiceTransaction = String(
        localized: "shell.voice_transaction",
        defaultValue: "Voice Transaction",
        bundle: .module
    )

    static func spaceUpToDate(_ space: String) -> String {
        String(
            format: String(localized: "shell.space_up_to_date", defaultValue: "“%@” is up to date", bundle: .module),
            space
        )
    }
}
