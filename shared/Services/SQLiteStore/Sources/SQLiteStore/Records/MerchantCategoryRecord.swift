import CoreDomain
import Foundation
import GRDB

/// A row of the `merchant_category` table: one learned merchant → category mapping.
struct MerchantCategoryRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "merchant_category"

    var id: String
    var merchant: String
    var categoryId: String

    enum Columns {
        static let id = Column("id")
        static let merchant = Column("merchant")
        static let categoryId = Column("categoryId")
    }

    // MARK: - Public Methods

    static func from(_ domain: MerchantCategory) -> MerchantCategoryRecord {
        MerchantCategoryRecord(
            id: domain.id,
            merchant: domain.merchant,
            categoryId: domain.categoryId
        )
    }

    func toDomain() -> MerchantCategory {
        MerchantCategory(id: id, merchant: merchant, categoryId: categoryId)
    }

    /// Every mapping, sorted by merchant as people read it (`localizedStandardCompare`: case and
    /// diacritics don't split the order, numbers sort by value), then by id.
    @Sendable
    static func fetchMappings(_ db: Database) throws -> [MerchantCategory] {
        try MerchantCategoryRecord.fetchAll(db)
            .map { $0.toDomain() }
            .sorted { lhs, rhs in
                switch lhs.merchant.localizedStandardCompare(rhs.merchant) {
                case .orderedAscending: true
                case .orderedDescending: false
                case .orderedSame: lhs.id < rhs.id
                }
            }
    }
}

// MARK: - FetchableRecord

extension MerchantCategoryRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        merchant = row[Columns.merchant]
        categoryId = row[Columns.categoryId]
    }
}

// MARK: - PersistableRecord

extension MerchantCategoryRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.merchant] = merchant
        container[Columns.categoryId] = categoryId
    }
}
