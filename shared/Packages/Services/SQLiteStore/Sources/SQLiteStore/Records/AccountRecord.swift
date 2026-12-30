import CoreDomain
import Foundation
import GRDB

/// A row of the `account` table. The transactions balance isn't stored: it's computed from the
/// transactions when accounts are read.
struct AccountRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "account"

    var id: String
    var name: String
    var type: String
    var currencyCode: String
    var initialBalance: Int64
    var isIncludedInTotal: Bool
    var icon: String?
    var color: String?
    var createdAt: Int64
    var updatedAt: Int64

    enum Columns {
        static let id = Column("id")
        static let name = Column("name")
        static let type = Column("type")
        static let currencyCode = Column("currencyCode")
        static let initialBalance = Column("initialBalance")
        static let isIncludedInTotal = Column("isIncludedInTotal")
        static let icon = Column("icon")
        static let color = Column("color")
        static let createdAt = Column("createdAt")
        static let updatedAt = Column("updatedAt")
    }

    // MARK: - Public Methods

    static func from(_ domain: Account) -> AccountRecord {
        AccountRecord(
            id: domain.id,
            name: domain.name,
            type: domain.type.rawValue,
            currencyCode: domain.currencyCode,
            initialBalance: domain.initialBalance.rawValue,
            isIncludedInTotal: domain.isIncludedInTotal,
            icon: domain.icon,
            color: domain.color,
            createdAt: StoredValue.milliseconds(domain.createdAt),
            updatedAt: StoredValue.milliseconds(domain.updatedAt)
        )
    }

    func toDomain(transactionsBalance: Amount = .zero) -> Account {
        Account(
            id: id,
            name: name,
            type: AccountType(storedValue: type),
            currencyCode: currencyCode,
            initialBalance: Amount(rawValue: initialBalance),
            transactionsBalance: transactionsBalance,
            isIncludedInTotal: isIncludedInTotal,
            icon: icon,
            color: color,
            createdAt: StoredValue.date(milliseconds: createdAt),
            updatedAt: StoredValue.date(milliseconds: updatedAt)
        )
    }
}

// MARK: - FetchableRecord

extension AccountRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        name = row[Columns.name]
        type = row[Columns.type]
        currencyCode = row[Columns.currencyCode]
        initialBalance = row[Columns.initialBalance]
        isIncludedInTotal = row[Columns.isIncludedInTotal]
        icon = row[Columns.icon]
        color = row[Columns.color]
        createdAt = row[Columns.createdAt]
        updatedAt = row[Columns.updatedAt]
    }
}

// MARK: - PersistableRecord

extension AccountRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.name] = name
        container[Columns.type] = type
        container[Columns.currencyCode] = currencyCode
        container[Columns.initialBalance] = initialBalance
        container[Columns.isIncludedInTotal] = isIncludedInTotal
        container[Columns.icon] = icon
        container[Columns.color] = color
        container[Columns.createdAt] = createdAt
        container[Columns.updatedAt] = updatedAt
    }
}
