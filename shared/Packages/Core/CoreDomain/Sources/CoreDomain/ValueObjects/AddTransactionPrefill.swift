import Foundation

/// The values that open the Add Transaction sheet pre-filled.
///
/// The source is voice input, a favorite or a copy. `Field` names the fields it set.
public struct AddTransactionPrefill: Hashable {
    /// A form field a prefill can set.
    public enum Field: Hashable, Sendable {
        case type
        case amount
        case account
        case toAccount
        case category
        case tags
        case note
        case date
    }

    /// Where the prefill came from.
    public enum Source: Hashable, Sendable {
        case standard
        /// Spoken: `filled` lists the fields voice recognised, which the form marks for review.
        case voice(filled: Set<Field>)
    }

    public var fromAccountId: String?
    public var toAccountId: String?
    public var categoryId: String?
    public var type: TransactionType?
    public var notes: String?
    public var fromAmount: Amount?
    public var toAmount: Amount?
    public var date: Date?
    public var tags: [String]
    public var source: Source

    public init(
        fromAccountId: String? = nil,
        toAccountId: String? = nil,
        categoryId: String? = nil,
        type: TransactionType? = nil,
        notes: String? = nil,
        fromAmount: Amount? = nil,
        toAmount: Amount? = nil,
        date: Date? = nil,
        tags: [String] = [],
        source: Source = .standard
    ) {
        self.fromAccountId = fromAccountId
        self.toAccountId = toAccountId
        self.categoryId = categoryId
        self.type = type
        self.notes = notes
        self.fromAmount = fromAmount
        self.toAmount = toAmount
        self.date = date
        self.tags = tags
        self.source = source
    }
}


extension AddTransactionPrefill {
    /// The prefill for a new transaction started from a favorite. It carries no description and doesn't
    /// select the favorite: a transaction never takes the favorite's name, and saving it leaves the
    /// favorite unchanged (ADR 0066).
    public init(favorite: Favorite) {
        self.init(
            fromAccountId: favorite.accountId,
            toAccountId: favorite.toAccountId,
            categoryId: favorite.categoryId,
            type: favorite.type,
            fromAmount: favorite.amount,
            tags: favorite.tags
        )
    }
}
