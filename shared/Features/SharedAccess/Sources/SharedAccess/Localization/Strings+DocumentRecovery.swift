import Assets
import Foundation

public extension Strings {
    /// The blocking recovery screen (Penpot page "Space Recovery").
    enum DocumentRecovery {
        public static let problemTitle = String(
            localized: "sharedaccess.recovery.problem_title",
            defaultValue: "Can't open your shared space",
            bundle: .module
        )

        public static let problemBody = String(
            localized: "sharedaccess.recovery.problem_body",
            defaultValue: "The file may be unavailable, moved or deleted. Your data on this device is safe. {appName} tries again when you come back to the app.",
            bundle: .module
        ).resolvingAppName()

        public static let problemFootnote = String(
            localized: "sharedaccess.recovery.problem_footnote",
            defaultValue: "A new file or local storage has only what's on this device. Changes it never received aren't included.",
            bundle: .module
        )

        public static let savedTitle = String(
            localized: "sharedaccess.recovery.saved_title",
            defaultValue: "New space file saved",
            bundle: .module
        )

        public static let savedBody = String(
            localized: "sharedaccess.recovery.saved_body",
            defaultValue: "Other people must open this new file to keep sharing with you. Changes this device never received aren't included.",
            bundle: .module
        )

        public static let useLocal = String(
            localized: "sharedaccess.recovery.use_local",
            defaultValue: "Use Local Storage",
            bundle: .module
        )

        public static let saveNew = String(
            localized: "sharedaccess.recovery.save_new",
            defaultValue: "Save to New iCloud File",
            bundle: .module
        )

        /// ``saveNew`` where the space lives in a file the user picked, not in iCloud Drive.
        public static let saveNewPickedFile = String(
            localized: "sharedaccess.recovery.picked_file.save_new",
            defaultValue: "Save to New File",
            bundle: .module
        )

        public static let openAnother = String(
            localized: "sharedaccess.recovery.open_another",
            defaultValue: "Open Another File",
            bundle: .module
        )

        public static let shareFile = String(
            localized: "sharedaccess.recovery.share_file",
            defaultValue: "Share File",
            bundle: .module
        )

        public static let trying = String(
            localized: "sharedaccess.recovery.trying",
            defaultValue: "Trying…",
            bundle: .module
        )

        public static let stillCantOpen = String(
            localized: "sharedaccess.recovery.still_cant_open",
            defaultValue: "Still can't open the file",
            bundle: .module
        )

        public static let actionFailed = String(
            localized: "sharedaccess.recovery.action_failed",
            defaultValue: "That didn't work. Nothing was changed.",
            bundle: .module
        )

        public static let replaceDataTitle = String(
            localized: "sharedaccess.recovery.replace_data_title",
            defaultValue: "Replace Local Data?",
            bundle: .module
        )

        public static let replaceDataMessage = String(
            localized: "sharedaccess.recovery.replace_data_message",
            defaultValue: "The data in the application will be replaced with the data in the shared file.",
            bundle: .module
        )
    }
}
