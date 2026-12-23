import Foundation

/// The Space's merchant → category mappings (`MerchantCategory`), stored locally and in the synced
/// document.
public protocol MerchantCategoryRepository {
    /// Every mapping, sorted by merchant (case- and diacritic-insensitive), whether or not its
    /// category still exists.
    func getMerchantCategories() async throws -> [MerchantCategory]

    /// The mapping of `merchant` (looked up by `MerchantKey.id(for:)`), or nil when there is none or
    /// the merchant is empty.
    func getMerchantCategory(merchant: String) async throws -> MerchantCategory?

    /// Inserts the mapping or replaces the one with its id, in the store, then in the document. A
    /// mapping deleted before (tombstoned in the document) is restored first, so it can be learned again.
    func saveMerchantCategory(_ mapping: MerchantCategory) async throws

    /// Deletes the mapping from the store and the document. Nothing happens when it doesn't exist.
    func deleteMerchantCategory(id: String) async throws

    /// Follows every mapping, as `getMerchantCategories` returns them, then the new list after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func merchantCategoriesUpdates() -> AsyncStream<[MerchantCategory]>

    /// Re-reads storage and hands the result to every reader of ``merchantCategoriesUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension MerchantCategoryRepository {
    func refresh() async {}
}
