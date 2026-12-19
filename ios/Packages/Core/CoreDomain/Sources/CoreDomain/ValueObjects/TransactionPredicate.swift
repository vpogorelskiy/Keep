import Foundation

/// A filter on transactions. Predicates passed together combine with AND; values inside one
/// predicate (a set of categories or types) combine with OR. The store evaluates every case in SQL;
/// `matches(_:)` is the in-memory reference used by mocks and parity tests.
public enum TransactionPredicate: Sendable, Equatable {
    case transactionId(String)
    case dateInRange(from: Date, to: Date)
    case accountId(String)
    case categoryId(String)
    case categoryIdIn(Set<String>)
    case transactionType(TransactionType)
    case transactionTypes(Set<TransactionType>)
    case isDraft(Bool)
    /// The parts of one split: transactions whose `groupId` equals the given id.
    case groupId(String)
    /// Matches transactions that contain the given tag string.
    case tagContains(String)
    /// Keyword search: matches when the folded query is part of the transaction's search text
    /// (`TransactionSearchText`: description, notes, tags, amounts). The store also matches the
    /// names of its accounts and category, which `matches(_:)` can't see. An empty query matches all.
    case text(String)
    /// The transaction's amount (`Transaction.amount`, always positive) within the bounds, both
    /// inclusive; a nil bound is open.
    case amountRange(min: Amount?, max: Amount?)

    // MARK: - Public Methods

    /// Returns whether `transaction` satisfies the predicate.
    public func matches(_ transaction: Transaction) -> Bool {
        switch self {
        case .transactionId(let id):
            return transaction.id == id

        case .dateInRange(let from, let to):
            return transaction.date >= from && transaction.date <= to

        case .accountId(let id):
            return transaction.fromAccountId == id || transaction.toAccountId == id

        case .categoryId(let id):
            return transaction.categoryId == id

        case .categoryIdIn(let ids):
            guard let categoryId = transaction.categoryId else { return false }
            return ids.contains(categoryId)

        case .transactionType(let type):
            return transaction.type == type

        case .transactionTypes(let types):
            return types.contains(transaction.type)

        case .isDraft(let value):
            return transaction.isDraft == value

        case .groupId(let id):
            return transaction.groupId == id

        case .tagContains(let tag):
            return transaction.tags.contains(tag)

        case .text(let query):
            let term = TransactionSearchText.term(query)
            return term.isEmpty || TransactionSearchText.make(for: transaction).contains(term)

        case let .amountRange(min, max):
            let amount = transaction.amount
            return (min.map { amount >= $0 } ?? true) && (max.map { amount <= $0 } ?? true)
        }
    }
}
