import Foundation

public extension Icons {
    /// Icons for Apple Pay payments.
    enum WalletPayments {
        /// Settings › Transactions › Apple Pay.
        public static let settingsRow = "wallet.pass"
        /// A setup step that is done.
        public static let stepDone = "checkmark.circle.fill"
        /// A setup step still to do.
        public static let stepPending = "circle.dotted"
        /// A card under Cards.
        public static let card = "creditcard"
        /// The account picker of a card.
        public static let accountPicker = "chevron.up.chevron.down"
        /// Apple Pay › Merchants (row and empty state).
        public static let merchants = "cart"
        /// A merchant whose category was deleted.
        public static let noCategory = "questionmark.circle"
        /// A row that opens a screen or picker.
        public static let disclosure = "chevron.right"
        /// A change or delete on Merchants that failed (toast).
        public static let failed = "exclamationmark.triangle"
    }
}
