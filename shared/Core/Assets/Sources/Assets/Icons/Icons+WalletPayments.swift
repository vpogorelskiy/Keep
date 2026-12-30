import Foundation

public extension Icons {
    /// Icons for Apple Pay payments.
    enum WalletPayments {
        /// Settings › Transactions › Apple Pay.
        public static let settingsRow = "glyph.wallet"
        /// A setup step that is done.
        public static let stepDone = "glyph.check-circle.fill"
        /// A setup step still to do.
        public static let stepPending = "glyph.circle-dashed"
        /// A card under Cards.
        public static let card = "glyph.credit-card"
        /// The account picker of a card.
        public static let accountPicker = "glyph.caret-up-down"
        /// Apple Pay › Merchants (row and empty state).
        public static let merchants = "glyph.shopping-cart"
        /// A merchant whose category was deleted.
        public static let noCategory = "glyph.question"
        /// A row that opens a screen or picker.
        public static let disclosure = "glyph.caret-right"
        /// A change or delete on Merchants that failed (toast).
        public static let failed = "glyph.warning"
    }
}
