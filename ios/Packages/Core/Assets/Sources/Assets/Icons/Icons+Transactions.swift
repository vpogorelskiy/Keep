import Foundation

extension Icons {
    /// Icons for Transactions feature.
    public enum Transactions {
        // MARK: - Empty State
        public static let emptyState = "glyph.list-bullets"
        public static let search = "glyph.magnifying-glass"

        // Summary card: income and expense lines
        public static let summaryIncome = "glyph.arrow-down-left"
        public static let summaryExpenses = "glyph.arrow-up-right"

        // MARK: - Swipe Actions
        public static let swipeFavorite = "glyph.heart"
        public static let swipeCopy = "glyph.copy"
        public static let swipeDelete = "glyph.trash"
        public static let swipeConfirm = "glyph.check-circle.fill"

        /// Custom symbol in the Assets bundle (not an SF Symbol): load it with
        /// `Image(customSymbol: Icons.Transactions.split)`. Also the icon of a saved split transaction
        /// in the list (`CatalogOrSystemIcon` draws custom symbols).
        public static let split = "custom.arrow.split"

        // MARK: - Types
        public enum TransactionType {
            public static let expense = "glyph.shopping-cart.fill"
            public static let income = "glyph.currency-circle-dollar.fill"
            public static let transfer = "glyph.arrows-left-right"
        }

        // MARK: - Add Transaction
        public static let favorite = "glyph.star"
        public static let favoriteFill = "glyph.star.fill"
        /// Favorite picker: empty state and "Remove name".
        public static let favoritePickerEmpty = "glyph.star"
        public static let favoriteRemoveName = "glyph.x-circle"
        public static let tagAdd = "glyph.plus"
        public static let tagCheck = "glyph.check"
        public static let backspace = "glyph.backspace"
        public static let note = "glyph.note"
        public static let calendar = "glyph.calendar-blank"
        public static let deleteClear = "glyph.x"
        /// Leading chip of the tags row; opens the tag picker.
        public static let tagPicker = "glyph.tag"

        // MARK: - Split Transaction
        /// "Assign remaining" row: the unassigned part of the receipt total.
        public static let assignRemaining = "glyph.circle-dashed"
        /// "Over by …" warning row when the rows add up to more than the total.
        public static let overTotal = "glyph.warning"
        /// Toast after the Add Transaction sheet closes because the transaction couldn't be loaded.
        public static let loadFailed = "glyph.warning"

        // MARK: - Confirm and Search
        public static let checkmark = "glyph.check"

        // Recurring transactions; the Recurring screens' own are `Icons.Recurring`
        /// The ↻ next to the date on Add, Edit and Copy transaction, and the glyph before a recurring
        /// draft's subtitle.
        public static let `repeat` = "glyph.arrows-clockwise"
        /// The glyph before a Siri draft's subtitle, and its icon while it has no category yet.
        public static let siriDraft = "glyph.microphone.fill"
        /// The same for an Apple Pay draft, which a Shortcuts automation sends.
        public static let applePayDraft = "square.2.layers.3d.fill"
    }
}
