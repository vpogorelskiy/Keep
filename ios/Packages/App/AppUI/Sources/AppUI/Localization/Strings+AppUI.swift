import Foundation
import Assets

extension Strings {
    /// Localized strings for AppUI feature.
    public enum AppUI {
        public static let documentRecoveryProblemTitle = String(
            localized: "appui.document_recovery.problem_title",
            defaultValue: "Can't open your shared space",
            bundle: .module
        )

        public static let documentRecoveryProblemBody = String(
            localized: "appui.document_recovery.problem_body",
            defaultValue: "The file may be unavailable, moved or deleted. Your data on this device is safe. {appName} tries again when you come back to the app.",
            bundle: .module
        ).resolvingAppName()

        public static let documentRecoveryProblemFootnote = String(
            localized: "appui.document_recovery.problem_footnote",
            defaultValue: "A new file or local storage has only what's on this device. Changes it never received aren't included.",
            bundle: .module
        )

        public static let documentRecoverySavedTitle = String(
            localized: "appui.document_recovery.saved_title",
            defaultValue: "New space file saved",
            bundle: .module
        )

        public static let documentRecoverySavedBody = String(
            localized: "appui.document_recovery.saved_body",
            defaultValue: "Other people must open this new file to keep sharing with you. Changes this device never received aren't included.",
            bundle: .module
        )

        public static let documentRecoveryUseLocal = String(
            localized: "appui.document_recovery.use_local",
            defaultValue: "Use Local Storage",
            bundle: .module
        )

        public static let documentRecoverySaveNew = String(
            localized: "appui.document_recovery.save_new",
            defaultValue: "Save to New iCloud File",
            bundle: .module
        )

        public static let documentRecoveryOpenAnother = String(
            localized: "appui.document_recovery.open_another",
            defaultValue: "Open Another File",
            bundle: .module
        )

        public static let documentRecoveryShareFile = String(
            localized: "appui.document_recovery.share_file",
            defaultValue: "Share File",
            bundle: .module
        )

        public static let documentRecoveryTrying = String(
            localized: "appui.document_recovery.trying",
            defaultValue: "Trying…",
            bundle: .module
        )

        public static let documentRecoveryStillCantOpen = String(
            localized: "appui.document_recovery.still_cant_open",
            defaultValue: "Still can't open the file",
            bundle: .module
        )

        public static let documentRecoveryActionFailed = String(
            localized: "appui.document_recovery.action_failed",
            defaultValue: "That didn't work. Nothing was changed.",
            bundle: .module
        )

        public static let colorPickerTitle = String(
            localized: "appui.color_picker.title",
            defaultValue: "Colors",
            bundle: .module
        )

        /// The Home tab's title.
        public static let homeTitle = String(
            localized: "appui.home.title",
            defaultValue: "Home",
            bundle: .module
        )

        /// VoiceOver action name on the middle tab bar "+": holding it starts voice input.
        public static let voiceInputQuickAction = String(
            localized: "appui.quick_action.voice_input",
            defaultValue: "Voice Transaction",
            bundle: .module
        )

        public static let openFileWarningTitle = String(
            localized: "appui.open_file_warning_title",
            defaultValue: "Replace Local Data?",
            bundle: .module
        )

        public static let openFileWarningMessage = String(
            localized: "appui.open_file_warning_message",
            defaultValue: "The data in the application will be replaced with the data in the shared file.",
            bundle: .module
        )

        public static let addTransaction = String(
            localized: "appui.add_transaction",
            defaultValue: "Add Transaction",
            bundle: .module
        )

        public static let editFavorite = String(
            localized: "appui.edit_favorite",
            defaultValue: "Edit Favorite",
            bundle: .module
        )

        public static func incomingFileUpToDate(_ space: String) -> String {
            String(
                format: String(localized: "appui.incoming_file.up_to_date", defaultValue: "“%@” is up to date", bundle: .module),
                space
            )
        }

        public static let newFileName = String(
            localized: "appui.new_file_name",
            defaultValue: "File name",
            bundle: .module
        )

        public static let newFileNamePrompt = String(
            localized: "appui.new_file_name_prompt",
            defaultValue: "Enter file name (without extension)",
            bundle: .module
        )
    }
}
