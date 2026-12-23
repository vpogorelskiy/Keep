import Foundation

/// Reads and writes categories.
public protocol CategoryRepository {
    /// Returns all categories.
    func getCategories() async throws -> [SpendingCategory]

    /// Returns top-level categories.
    func getTopLevelCategories() async throws -> [SpendingCategory]

    /// Returns subcategories for a parent.
    func getSubcategories(parentId: String) async throws -> [SpendingCategory]

    /// Returns category by ID.
    func getCategory(id: String) async throws -> SpendingCategory?

    /// Creates a new category.
    func createCategory(_ category: SpendingCategory) async throws

    /// Atomically insert multiple categories (single local store transaction, single Automerge flush).
    func createCategories(_ categories: [SpendingCategory]) async throws

    /// Restore deleted IDs, including sync tombstones, before recreating their data.
    func restoreCategories(_ categories: [SpendingCategory]) async throws

    /// Updates an existing category.
    func updateCategory(_ category: SpendingCategory) async throws

    /// Deletes a category.
    func deleteCategory(id: String) async throws

    /// Deletes several categories at once (single local store transaction, single Automerge flush).
    func deleteCategories(ids: [String]) async throws

    /// Follows every category: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func categoriesUpdates() -> AsyncStream<[SpendingCategory]>

    /// Re-reads storage and hands the result to every reader of ``categoriesUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension CategoryRepository {
    func refresh() async {}

    func deleteCategories(ids: [String]) async throws {
        for id in ids {
            try await deleteCategory(id: id)
        }
    }
}
