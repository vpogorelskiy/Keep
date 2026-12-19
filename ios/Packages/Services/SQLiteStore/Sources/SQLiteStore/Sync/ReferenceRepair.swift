import CoreDomain
import Foundation

/// Repairs references to entities that no longer exist when projecting the shared document into
/// the local store.
///
/// Merges can leave references dangling: one device deletes a category or account while another
/// device, offline, adds data that uses it. The document has no referential
/// integrity, so the repair happens here, on read. It never writes to the document, so every device
/// computes the same result from the same data.
///
/// The per-entity rules are shared by full hydration and by incremental updates
/// (`LocalStoreChangeApplier`), so both produce the same store state.
enum ReferenceRepair {
    /// - A subcategory whose parent is missing becomes a top-level category.
    static func repairedCategories(_ categories: [SpendingCategory]) -> [SpendingCategory] {
        let ids = Set(categories.map(\.id))
        return categories.map { repairedCategory($0, categoryIds: ids) }
    }

    /// - A transaction whose account is missing is dropped: deleting an account deletes its
    ///   transactions, so this keeps a concurrent delete winning over a concurrent add.
    /// - A missing category becomes nil.
    ///
    /// Split parts need no repair: a split is its parts (ADR 0067), so a part whose siblings were
    /// deleted is simply a smaller split.
    static func repairedTransactions(
        _ transactions: [Transaction],
        accountIds: Set<String>,
        categoryIds: Set<String>
    ) -> [Transaction] {
        transactions
            .filter { hasAccounts($0, accountIds: accountIds) }
            .map { clearingMissingReferences($0, categoryIds: categoryIds) }
    }

    /// A subcategory whose parent is not in `categoryIds` becomes top-level.
    static func repairedCategory(_ category: SpendingCategory, categoryIds: Set<String>) -> SpendingCategory {
        guard let parentId = category.parentCategoryId, !categoryIds.contains(parentId) else { return category }
        var category = category
        category.parentCategoryId = nil
        return category
    }

    /// True when every account the transaction uses exists.
    static func hasAccounts(_ transaction: Transaction, accountIds: Set<String>) -> Bool {
        [transaction.fromAccountId, transaction.toAccountId].allSatisfy { $0.isEmpty || accountIds.contains($0) }
    }

    /// Clears a category id that points to a missing category.
    static func clearingMissingReferences(
        _ transaction: Transaction,
        categoryIds: Set<String>
    ) -> Transaction {
        var transaction = transaction
        if let categoryId = transaction.categoryId, !categoryIds.contains(categoryId) {
            transaction.categoryId = nil
        }
        return transaction
    }
}
