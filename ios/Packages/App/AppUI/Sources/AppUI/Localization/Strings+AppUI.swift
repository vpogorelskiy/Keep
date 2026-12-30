import Foundation
import Assets

extension Strings {
    /// Localized strings for AppUI feature.
    public enum AppUI {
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
    }
}
