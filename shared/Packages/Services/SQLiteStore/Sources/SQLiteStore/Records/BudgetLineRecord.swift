import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// A row of the `budget_line` table: one line of the budget plan.
struct BudgetLineRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "budget_line"

    var id: String
    /// `BudgetLine.Kind.rawValue`.
    var kind: String
    var categoryId: String?
    /// `Amount.rawValue`.
    var amount: Int64
    var currencyCode: String

    enum Columns {
        static let id = Column("id")
        static let kind = Column("kind")
        static let categoryId = Column("categoryId")
        static let amount = Column("amount")
        static let currencyCode = Column("currencyCode")
    }

    // MARK: - Public Methods

    static func from(_ domain: BudgetLine) -> BudgetLineRecord {
        BudgetLineRecord(
            id: domain.id,
            kind: domain.kind.rawValue,
            categoryId: domain.categoryId,
            amount: domain.amount.rawValue,
            currencyCode: domain.currencyCode
        )
    }

    /// Nil for a kind this app doesn't know. Only decoded lines are stored, so that means the row
    /// was written by something else; it is skipped like an unknown kind in the document.
    func toDomain() -> BudgetLine? {
        guard let kind = BudgetLine.Kind(rawValue: kind) else { return nil }
        return BudgetLine(
            id: id,
            kind: kind,
            categoryId: categoryId,
            amount: Amount(rawValue: amount),
            currencyCode: currencyCode
        )
    }

    /// Every line in the store, ordered by id. Rows with an unknown kind are skipped and logged.
    @Sendable
    static func fetchLines(_ db: Database) throws -> [BudgetLine] {
        try BudgetLineRecord.order(Columns.id).fetchAll(db).compactMap { record in
            guard let line = record.toDomain() else {
                Logger.shared.error("[BudgetLineRecord] skipping line \(record.id) with unknown kind '\(record.kind)'")
                return nil
            }
            return line
        }
    }
}

// MARK: - FetchableRecord

extension BudgetLineRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        kind = row[Columns.kind]
        categoryId = row[Columns.categoryId]
        amount = row[Columns.amount]
        currencyCode = row[Columns.currencyCode]
    }
}

// MARK: - PersistableRecord

extension BudgetLineRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.kind] = kind
        container[Columns.categoryId] = categoryId
        container[Columns.amount] = amount
        container[Columns.currencyCode] = currencyCode
    }
}
