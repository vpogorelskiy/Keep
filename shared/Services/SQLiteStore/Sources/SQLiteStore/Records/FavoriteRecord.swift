import CoreDomain
import Foundation
import GRDB

/// A row of the local-only `favorite` table (ADR 0015).
struct FavoriteRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "favorite"

    var id: String
    var type: String
    var amount: Int64?
    var accountId: String
    var toAccountId: String?
    var categoryId: String?
    var description: String?
    var color: String?
    var tags: [String]
    var sortOrder: Int
    var createdAt: Int64
    var updatedAt: Int64

    enum Columns {
        static let id = Column("id")
        static let type = Column("type")
        static let amount = Column("amount")
        static let accountId = Column("accountId")
        static let toAccountId = Column("toAccountId")
        static let categoryId = Column("categoryId")
        static let description = Column("description")
        static let color = Column("color")
        static let tags = Column("tags")
        static let sortOrder = Column("sortOrder")
        static let createdAt = Column("createdAt")
        static let updatedAt = Column("updatedAt")
    }

    // MARK: - Public Methods

    /// The row for `domain`, its tags normalized (`TagName`).
    static func from(_ domain: Favorite) -> FavoriteRecord {
        FavoriteRecord(
            id: domain.id,
            type: domain.type.rawValue,
            amount: domain.amount?.rawValue,
            accountId: domain.accountId,
            toAccountId: domain.toAccountId,
            categoryId: domain.categoryId,
            description: domain.description,
            color: domain.color,
            tags: TagName.normalized(domain.tags),
            sortOrder: domain.order,
            createdAt: StoredValue.milliseconds(domain.createdAt),
            updatedAt: StoredValue.milliseconds(domain.updatedAt)
        )
    }

    func toDomain() -> Favorite {
        Favorite(
            id: id,
            type: TransactionType(rawValue: type) ?? .expense,
            amount: amount.map(Amount.init(rawValue:)),
            accountId: accountId,
            toAccountId: toAccountId,
            categoryId: categoryId,
            description: description,
            color: color,
            tags: tags,
            order: sortOrder,
            createdAt: StoredValue.date(milliseconds: createdAt),
            updatedAt: StoredValue.date(milliseconds: updatedAt)
        )
    }
}

// MARK: - FetchableRecord

extension FavoriteRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        type = row[Columns.type]
        amount = row[Columns.amount]
        accountId = row[Columns.accountId]
        toAccountId = row[Columns.toAccountId]
        categoryId = row[Columns.categoryId]
        description = row[Columns.description]
        color = row[Columns.color]
        tags = StoredValue.list(json: row[Columns.tags])
        sortOrder = row[Columns.sortOrder]
        createdAt = row[Columns.createdAt]
        updatedAt = row[Columns.updatedAt]
    }
}

// MARK: - PersistableRecord

extension FavoriteRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.type] = type
        container[Columns.amount] = amount
        container[Columns.accountId] = accountId
        container[Columns.toAccountId] = toAccountId
        container[Columns.categoryId] = categoryId
        container[Columns.description] = description
        container[Columns.color] = color
        container[Columns.tags] = StoredValue.json(tags)
        container[Columns.sortOrder] = sortOrder
        container[Columns.createdAt] = createdAt
        container[Columns.updatedAt] = updatedAt
    }
}
