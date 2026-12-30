import CoreDomain
import Foundation
import GRDB

/// A row of the `transaction` table. Tags are stored twice: as the ordered JSON list the domain
/// value round-trips through, and as `transaction_tag` rows that filters and counts query.
struct TransactionRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "transaction"
    static let tagTableName = "transaction_tag"

    var id: String
    var type: String
    var fromAmount: Int64
    var toAmount: Int64
    var fromAccountId: String
    var toAccountId: String
    var categoryId: String?
    var description: String?
    var notes: String?
    var date: Int64
    var tags: [String]
    var isDraft: Bool
    var createdBy: String?
    var groupId: String?
    var createdAt: Int64
    var updatedAt: Int64
    var searchText: String

    enum Columns {
        static let id = Column("id")
        static let type = Column("type")
        static let fromAmount = Column("fromAmount")
        static let toAmount = Column("toAmount")
        static let fromAccountId = Column("fromAccountId")
        static let toAccountId = Column("toAccountId")
        static let categoryId = Column("categoryId")
        static let description = Column("description")
        static let notes = Column("notes")
        static let date = Column("date")
        static let tags = Column("tags")
        static let isDraft = Column("isDraft")
        static let createdBy = Column("createdBy")
        static let groupId = Column("groupId")
        static let createdAt = Column("createdAt")
        static let updatedAt = Column("updatedAt")
        static let searchText = Column("searchText")
    }

    // MARK: - Public Methods

    static func from(_ domain: Transaction) -> TransactionRecord {
        TransactionRecord(
            id: domain.id,
            type: domain.type.rawValue,
            fromAmount: domain.fromAmount.rawValue,
            toAmount: domain.toAmount.rawValue,
            fromAccountId: domain.fromAccountId,
            toAccountId: domain.toAccountId,
            categoryId: domain.categoryId,
            description: domain.description,
            notes: domain.notes,
            date: StoredValue.milliseconds(domain.date),
            tags: domain.tags,
            isDraft: domain.isDraft,
            createdBy: domain.createdBy,
            groupId: domain.groupId,
            createdAt: StoredValue.milliseconds(domain.createdAt),
            updatedAt: StoredValue.milliseconds(domain.updatedAt),
            searchText: TransactionSearchText.make(for: domain)
        )
    }

    func toDomain() -> Transaction {
        Transaction(
            id: id,
            type: TransactionType(rawValue: type) ?? .expense,
            fromAmount: Amount(rawValue: fromAmount),
            toAmount: Amount(rawValue: toAmount),
            fromAccountId: fromAccountId,
            toAccountId: toAccountId,
            categoryId: categoryId,
            description: description,
            notes: notes,
            date: StoredValue.date(milliseconds: date),
            tags: tags,
            isDraft: isDraft,
            createdBy: createdBy,
            groupId: groupId,
            createdAt: StoredValue.date(milliseconds: createdAt),
            updatedAt: StoredValue.date(milliseconds: updatedAt)
        )
    }

    /// Inserts or updates the transaction (its FTS row follows through triggers) and replaces its
    /// tag rows. The row keeps its rowid on update, so the FTS index stays consistent.
    static func write(_ transaction: Transaction, in db: Database) throws {
        try from(transaction).upsert(db)
        try db.cachedStatement(sql: "DELETE FROM transaction_tag WHERE transactionId = ?")
            .execute(arguments: [transaction.id])
        let insertTag = try db.cachedStatement(sql: "INSERT OR IGNORE INTO transaction_tag (transactionId, tag) VALUES (?, ?)")
        for tag in transaction.tags {
            try insertTag.execute(arguments: [transaction.id, tag])
        }
    }
}

// MARK: - FetchableRecord

extension TransactionRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        type = row[Columns.type]
        fromAmount = row[Columns.fromAmount]
        toAmount = row[Columns.toAmount]
        fromAccountId = row[Columns.fromAccountId]
        toAccountId = row[Columns.toAccountId]
        categoryId = row[Columns.categoryId]
        description = row[Columns.description]
        notes = row[Columns.notes]
        date = row[Columns.date]
        tags = StoredValue.list(json: row[Columns.tags])
        isDraft = row[Columns.isDraft]
        createdBy = row[Columns.createdBy]
        groupId = row[Columns.groupId]
        createdAt = row[Columns.createdAt]
        updatedAt = row[Columns.updatedAt]
        searchText = row[Columns.searchText]
    }
}

// MARK: - PersistableRecord

extension TransactionRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.type] = type
        container[Columns.fromAmount] = fromAmount
        container[Columns.toAmount] = toAmount
        container[Columns.fromAccountId] = fromAccountId
        container[Columns.toAccountId] = toAccountId
        container[Columns.categoryId] = categoryId
        container[Columns.description] = description
        container[Columns.notes] = notes
        container[Columns.date] = date
        container[Columns.tags] = StoredValue.json(tags)
        container[Columns.isDraft] = isDraft
        container[Columns.createdBy] = createdBy
        container[Columns.groupId] = groupId
        container[Columns.createdAt] = createdAt
        container[Columns.updatedAt] = updatedAt
        container[Columns.searchText] = searchText
    }
}
