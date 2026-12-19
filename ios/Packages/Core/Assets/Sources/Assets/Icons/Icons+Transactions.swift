import Foundation

extension Icons {
    /// Icons for Transactions feature.
    public enum Transactions {
        // MARK: - Empty State
        public static let emptyState = "list.bullet.rectangle"
        public static let search = "magnifyingglass"

        // Summary card: income and expense lines
        public static let summaryIncome = "arrow.down.left"
        public static let summaryExpenses = "arrow.up.right"

        // MARK: - Swipe Actions
        public static let swipeFavorite = "heart"
        public static let swipeCopy = "doc.on.doc"
        public static let swipeDelete = "trash"
        public static let swipeConfirm = "checkmark.circle.fill"

        /// Custom symbol in the Assets bundle (not an SF Symbol): load it with
        /// `Image(customSymbol: Icons.Transactions.split)`. Also the icon of a saved split transaction
        /// in the list (`CatalogOrSystemIcon` draws custom symbols).
        public static let split = "custom.arrow.split"

        // MARK: - Types
        public enum TransactionType {
            public static let expense = "cart.fill"
            public static let income = "dollarsign.circle.fill"
            public static let transfer = "arrow.left.arrow.right"
        }

        // MARK: - Add Transaction
        public static let favorite = "star"
        public static let favoriteFill = "star.fill"
        /// Favorite picker: empty state and "Remove name".
        public static let favoritePickerEmpty = "star"
        public static let favoriteRemoveName = "xmark.circle"
        public static let tagAdd = "plus"
        public static let tagCheck = "checkmark"
        public static let backspace = "delete.backward"
        public static let note = "note.text"
        public static let calendar = "calendar"
        public static let deleteClear = "xmark"
        /// Leading chip of the tags row; opens the tag picker.
        public static let tagPicker = "tag"

        // MARK: - Split Transaction
        /// "Assign remaining" row: the unassigned part of the receipt total.
        public static let assignRemaining = "circle.dashed"
        /// "Over by …" warning row when the rows add up to more than the total.
        public static let overTotal = "exclamationmark.triangle"
        /// Toast after the Add Transaction sheet closes because the transaction couldn't be loaded.
        public static let loadFailed = "exclamationmark.triangle"

        // MARK: - Confirm and Search
        public static let checkmark = "checkmark"

        // Recurring transactions; the Recurring screens' own are `Icons.Recurring`
        /// The ↻ next to the date on Add, Edit and Copy transaction, and the glyph before a recurring
        /// draft's subtitle.
        public static let `repeat` = "arrow.triangle.2.circlepath"
        /// The glyph before a Siri draft's subtitle, and its icon while it has no category yet.
        public static let siriDraft = "mic.fill"
        /// The same for an Apple Pay draft, which a Shortcuts automation sends.
        public static let applePayDraft = "square.2.layers.3d.fill"
    }
}
