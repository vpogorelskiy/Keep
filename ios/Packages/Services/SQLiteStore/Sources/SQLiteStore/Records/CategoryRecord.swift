import CoreDomain
import Foundation
import GRDB

/// A row of the `category` table.
struct CategoryRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "category"

    var id: String
    var name: String
    var parentCategoryId: String?
    var icon: String?
    var type: String

    enum Columns {
        static let id = Column("id")
        static let name = Column("name")
        static let parentCategoryId = Column("parentCategoryId")
        static let icon = Column("icon")
        static let type = Column("type")
    }

    // MARK: - Public Methods

    static func from(_ domain: SpendingCategory) -> CategoryRecord {
        CategoryRecord(
            id: domain.id,
            name: domain.name,
            parentCategoryId: domain.parentCategoryId,
            icon: domain.icon,
            type: domain.type.rawValue
        )
    }

    func toDomain() -> SpendingCategory {
        SpendingCategory(
            id: id,
            name: name,
            parentCategoryId: parentCategoryId,
            icon: icon,
            type: CategoryType(rawValue: type) ?? .expense
        )
    }
}

// MARK: - FetchableRecord

extension CategoryRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        name = row[Columns.name]
        parentCategoryId = row[Columns.parentCategoryId]
        icon = row[Columns.icon]
        type = row[Columns.type]
    }
}

// MARK: - PersistableRecord

extension CategoryRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.name] = name
        container[Columns.parentCategoryId] = parentCategoryId
        container[Columns.icon] = icon
        container[Columns.type] = type
    }
}
