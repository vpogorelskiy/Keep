import Foundation

/// What keyword search (`TransactionPredicate.text`) looks in: description, notes, tags and amounts,
/// folded for case and diacritics so "cafe" finds "Café". A query is folded the same way (`term(_:)`)
/// and matches as one substring. The store keeps this text in a column; category and account names
/// aren't part of it (they're matched through their own tables, so a rename doesn't re-index).
public enum TransactionSearchText {
    // MARK: - Public Methods

    /// Returns the folded text the store keeps for `transaction`'s keyword search.
    public static func make(for transaction: Transaction) -> String {
        var parts = [transaction.description, transaction.notes].compactMap { $0 }
        parts.append(contentsOf: transaction.tags)
        parts.append(transaction.fromAmount.plainString())
        if transaction.toAmount != .zero, transaction.toAmount != transaction.fromAmount {
            parts.append(transaction.toAmount.plainString())
        }
        return fold(parts.filter { !$0.isEmpty }.joined(separator: Constants.separator))
    }

    /// The query as it's matched: trimmed and folded. Empty means "no keyword filter".
    public static func term(_ query: String) -> String {
        fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Lowercased, without diacritics, independent of the device's locale.
    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " "
    }
}
