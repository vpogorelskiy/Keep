import Foundation

/// Represents a financial transaction (expense, income, or transfer).
public struct Transaction: Identifiable, Codable, Hashable {
    // MARK: - Public Variables

    public let id: String
    public var type: TransactionType
    /// Amount leaving the `fromAccountId` (always stored as a positive magnitude).
    /// - Expense: required (> 0)
    /// - Income: must be 0
    /// - Transfer: required (> 0)
    public var fromAmount: Amount
    /// Amount arriving to the `toAccountId` (always stored as a positive magnitude).
    /// - Expense: must be 0
    /// - Income: required (> 0)
    /// - Transfer: required (> 0), may differ from `fromAmount` when currencies differ
    public var toAmount: Amount
    /// Account id money leaves (empty string when unused; see invariants above).
    public var fromAccountId: String
    /// Account id money arrives (empty string when unused; see invariants above).
    public var toAccountId: String
    public var categoryId: String?
    public var description: String?
    public var notes: String?
    public var date: Date
    public var tags: [String]
    public var isDraft: Bool
    public var createdBy: String?
    /// The split this transaction is a part of; nil for a standalone transaction. Every part of a split
    /// shares it, and no record exists for the split itself: the split is its parts (ADR 0067).
    public var groupId: String?
    public let createdAt: Date
    public var updatedAt: Date

    // MARK: - Constructors

    public init(
        id: String = UUID().uuidString,
        type: TransactionType,
        fromAmount: Amount,
        toAmount: Amount = .zero,
        fromAccountId: String,
        toAccountId: String = "",
        categoryId: String? = nil,
        description: String? = nil,
        notes: String? = nil,
        date: Date = Date(),
        tags: [String] = [],
        isDraft: Bool = false,
        createdBy: String? = nil,
        groupId: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.fromAmount = fromAmount
        self.toAmount = toAmount
        self.fromAccountId = fromAccountId
        self.toAccountId = toAccountId
        self.categoryId = categoryId
        self.description = description
        self.notes = notes
        self.date = date
        self.tags = tags
        self.isDraft = isDraft
        self.createdBy = createdBy
        self.groupId = groupId
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Returns a new empty expense on the account, dated now.
    public static func new(accountId: String) -> Transaction {
        .init(
            id: UUID().uuidString,
            type: .expense,
            fromAmount: .zero,
            toAmount: .zero,
            fromAccountId: accountId,
            toAccountId: "",
            categoryId: nil,
            description: nil,
            notes: nil,
            date: Date(),
            tags: [],
            isDraft: false,
            createdAt: Date(),
            updatedAt: Date())
    }

    // MARK: - Public Methods

    /// Checks if this is an expense.
    public var isExpense: Bool {
        type == .expense
    }

    /// Checks if this is income.
    public var isIncome: Bool {
        type == .income
    }

    /// Checks if this is a transfer.
    public var isTransfer: Bool {
        type == .transfer
    }

    /// What the transaction is about, as a positive amount: what an income brings in, what an
    /// expense or a transfer takes out of its account.
    public var amount: Amount {
        type == .income ? toAmount : fromAmount
    }
}

// MARK: - Copies

public extension Transaction {
    /// The same transaction under another id (a recurring occurrence id, or a fresh one when that id
    /// was deleted before).
    func withId(_ id: String) -> Transaction {
        Transaction(
            id: id,
            type: type,
            fromAmount: fromAmount,
            toAmount: toAmount,
            fromAccountId: fromAccountId,
            toAccountId: toAccountId,
            categoryId: categoryId,
            description: description,
            notes: notes,
            date: date,
            tags: tags,
            isDraft: isDraft,
            createdBy: createdBy,
            groupId: groupId,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}
