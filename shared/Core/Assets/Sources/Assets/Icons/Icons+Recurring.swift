import Foundation

public extension Icons {
    /// Recurring transactions: the Repeat sheet, Settings › Manage › Recurring and the
    /// rule form. The ↻ on the transaction form and the drafts row are `Icons.Transactions.repeat`.
    enum Recurring {
        /// The Recurring list's empty state, and a rule of an unknown type (written by a newer app).
        public static let `repeat` = "glyph.arrows-clockwise"
        /// A rule's type icon.
        public static let expense = "glyph.shopping-cart.fill"
        public static let income = "glyph.currency-circle-dollar.fill"
        /// Failure toasts (save, delete, reminder, a rule that couldn't be opened).
        public static let failure = "glyph.warning"
        /// Trailing accessory of a menu row in the Repeat sheet (Repeat, End repeat, Create as).
        public static let menuChevron = "glyph.caret-up-down"
    }
}
