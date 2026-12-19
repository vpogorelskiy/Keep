import Foundation
import Assets

extension Strings {
    /// Localized strings for Favorites feature.
    public enum Favorites {
        // Screen titles
        public static let title = String(
            localized: "favorites.title",
            defaultValue: "Favorites",
            bundle: .module
        )

        public static let add = String(
            localized: "favorites.add",
            defaultValue: "Add Favorite",
            bundle: .module
        )

        // Home tab
        /// Trailing button in the Home Favorites header; pushes the full Favorites screen.
        public static let allFavorites = String(
            localized: "favorites.all_favorites",
            defaultValue: "All favorites",
            bundle: .module
        )

        /// The only item of the Home Favorites section when there are no favorites.
        public static let addFirstFavorite = String(
            localized: "favorites.add_first_favorite",
            defaultValue: "Add your first favorite",
            bundle: .module
        )

        /// Section of the “…” menu above Grid / List.
        public static let viewAs = String(
            localized: "favorites.view_as",
            defaultValue: "View as",
            bundle: .module
        )

        /// VoiceOver label of the “…” toolbar button.
        public static let moreOptions = String(
            localized: "favorites.more_options",
            defaultValue: "Favorites options",
            bundle: .module
        )

        /// Add / Edit Favorite: placeholder of the Name field.
        public static let namePlaceholder = String(
            localized: "favorites.name_placeholder",
            defaultValue: "Name",
            bundle: .module
        )

        /// Add / Edit Favorite: hint under “Any amount”.
        public static let amountHint = String(
            localized: "favorites.amount_hint",
            defaultValue: "Type an amount to fix it, or leave it empty",
            bundle: .module
        )

        /// Add / Edit Favorite: switches a fixed amount back to “Any amount”.
        public static let clearAmount = String(
            localized: "favorites.clear_amount",
            defaultValue: "Clear amount",
            bundle: .module
        )

        /// Add Favorite: primary button.
        public static let saveNew = String(
            localized: "favorites.save_new",
            defaultValue: "Save favorite",
            bundle: .module
        )

        /// Edit Favorite: primary button.
        public static let saveChanges = String(
            localized: "favorites.save_changes",
            defaultValue: "Save changes",
            bundle: .module
        )

        /// Edit Favorite: trash button label and the confirmation's destructive button.
        public static let deleteAction = String(
            localized: "favorites.delete_action",
            defaultValue: "Delete Favorite",
            bundle: .module
        )

        /// Edit Favorite: delete confirmation title.
        public static let deleteTitle = String(
            localized: "favorites.delete_title",
            defaultValue: "Delete this favorite?",
            bundle: .module
        )

        /// Edit Favorite: delete confirmation message.
        public static let deleteMessage = String(
            localized: "favorites.delete_message",
            defaultValue: "Transactions you already saved stay as they are.",
            bundle: .module
        )

        /// VoiceOver action on a grid tile in edit mode.
        public static let moveEarlier = String(
            localized: "favorites.move_earlier",
            defaultValue: "Move earlier",
            bundle: .module
        )

        /// VoiceOver action on a grid tile in edit mode.
        public static let moveLater = String(
            localized: "favorites.move_later",
            defaultValue: "Move later",
            bundle: .module
        )

        public static let addFavorite = String(
            localized: "favorites.add_favorite",
            defaultValue: "Add Favorite",
            bundle: .module
        )

        // Form fields
        public static let formDescription = String(
            localized: "favorites.form.description",
            defaultValue: "Description",
            bundle: .module
        )

        public static let formAmount = String(
            localized: "favorites.form.amount",
            defaultValue: "Amount",
            bundle: .module
        )

        public static let formType = String(
            localized: "favorites.form.type",
            defaultValue: "Type",
            bundle: .module
        )

        public static let formAccount = String(
            localized: "favorites.form.account",
            defaultValue: "Account",
            bundle: .module
        )

        public static let formSave = String(
            localized: "favorites.form.save",
            defaultValue: "Save",
            bundle: .module
        )

        // Validation errors
        public static let errorAccountRequired = String(
            localized: "favorites.error.account_required",
            defaultValue: "Account is required",
            bundle: .module
        )

        public static let errorCategoryRequired = String(
            localized: "favorites.error.category_required",
            defaultValue: "Category is required",
            bundle: .module
        )

        public static let errorFavoriteNotFound = String(
            localized: "favorites.error.favorite_not_found",
            defaultValue: "Favorite not found",
            bundle: .module
        )

        // Segment control
        public static let segmentGrid = String(
            localized: "favorites.segment.grid",
            defaultValue: "Grid",
            bundle: .module
        )

        public static let segmentList = String(
            localized: "favorites.segment.list",
            defaultValue: "List",
            bundle: .module
        )
    }
}
