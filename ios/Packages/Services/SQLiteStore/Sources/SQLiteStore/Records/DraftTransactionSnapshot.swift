import CoreDomain
import Foundation

/// How a draft's transaction is stored in `DraftRecord.transactionData`. Every field but the id decodes
/// with a default, so a later change to `Transaction` (a field added or removed) can't make stored
/// drafts unreadable (ADR 0037). Keys match `Transaction`'s property names.
struct DraftTransactionSnapshot: Codable {
    // MARK: - Public Variables

    let id: String
    let type: TransactionType?
    let fromAmount: Amount?
    let toAmount: Amount?
    let fromAccountId: String?
    let toAccountId: String?
    let categoryId: String?
    let description: String?
    let notes: String?
    let date: Date?
    let tags: [String]?
    let createdBy: String?
    let createdAt: Date?
    let updatedAt: Date?

    // MARK: - Constructors

    /// The snapshot of `transaction`, its tags normalized (`TagName`).
    init(_ transaction: Transaction) {
        id = transaction.id
        type = transaction.type
        fromAmount = transaction.fromAmount
        toAmount = transaction.toAmount
        fromAccountId = transaction.fromAccountId
        toAccountId = transaction.toAccountId
        categoryId = transaction.categoryId
        description = transaction.description
        notes = transaction.notes
        date = transaction.date
        tags = TagName.normalized(transaction.tags)
        createdBy = transaction.createdBy
        createdAt = transaction.createdAt
        updatedAt = transaction.updatedAt
    }

    // MARK: - Public Methods

    /// The draft's transaction; missing fields get neutral values (`fallbackDate` for dates).
    func transaction(fallbackDate: Date) -> Transaction {
        Transaction(
            id: id,
            type: type ?? .expense,
            fromAmount: fromAmount ?? .zero,
            toAmount: toAmount ?? .zero,
            fromAccountId: fromAccountId ?? "",
            toAccountId: toAccountId ?? "",
            categoryId: categoryId,
            description: description,
            notes: notes,
            date: date ?? fallbackDate,
            tags: tags ?? [],
            isDraft: true,
            createdBy: createdBy,
            createdAt: createdAt ?? fallbackDate,
            updatedAt: updatedAt ?? fallbackDate
        )
    }
}
