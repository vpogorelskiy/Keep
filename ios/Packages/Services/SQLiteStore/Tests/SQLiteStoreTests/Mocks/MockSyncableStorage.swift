import Foundation
import StorageApi

/// No-op `SyncableStorageProtocol` for tests. Records calls so assertions can inspect side-effects.
final class MockSyncableStorage: SyncableStorageProtocol {
    private(set) var saveCallCount = 0
    private(set) var savedIds: [String] = []
    /// The entities written by `save` and `saveBatch`, in order.
    private(set) var savedEntities: [Any] = []
    private(set) var deletedIds: [String] = []
    private(set) var restoredIds: [String: [String]] = [:]
    /// The document writes of a restore (`restoreDeleted`, `save`, `saveBatch`), in order: a save to a
    /// tombstoned id would be dropped.
    private(set) var restoreCallLog: [String] = []
    private(set) var deleteBatchCallCount = 0
    var shouldThrowOnSave: Error? = nil
    var shouldThrowOnDelete: Error? = nil
    var shouldThrowOnFetchAll: Error? = nil
    var fetchAllHandler: ((Any.Type) -> [Any])?

    func save<T: Codable>(_ entity: T, id: String) async throws {
        if let error = shouldThrowOnSave { throw error }
        saveCallCount += 1
        savedIds.append(id)
        savedEntities.append(entity)
        restoreCallLog.append("save")
    }

    func saveBatch<T: Codable>(_ items: [(entity: T, id: String)]) -> AsyncThrowingStream<Int, Error> {
        AsyncThrowingStream { continuation in
            Task {
                if let error = shouldThrowOnSave {
                    continuation.finish(throwing: error)
                    return
                }
                saveCallCount += items.count
                savedIds.append(contentsOf: items.map(\.id))
                savedEntities.append(contentsOf: items.map(\.entity))
                restoreCallLog.append("saveBatch")
                continuation.yield(items.count)
                continuation.finish()
            }
        }
    }

    /// Looks the entity up among `fetchAllHandler`'s results by its `Identifiable` id.
    func fetch<T: Codable>(id: String) async throws -> T? {
        try await fetchAll(type: T.self).first { ($0 as? any Identifiable)?.id as? String == id }
    }
    func fetchAll<T: Codable>(type: T.Type) async throws -> [T] {
        if let error = shouldThrowOnFetchAll { throw error }
        guard let fetchAllHandler else { return [] }
        return fetchAllHandler(type).compactMap { $0 as? T }
    }

    func delete<T: Codable>(id: String, type: T.Type) async throws {
        if let error = shouldThrowOnDelete { throw error }
        deletedIds.append(id)
    }

    func restoreDeleted<T: Codable>(ids: [String], type: T.Type) async throws {
        restoredIds[String(describing: T.self), default: []].append(contentsOf: ids)
        restoreCallLog.append("restoreDeleted")
    }

    func deleteBatch<T: Codable>(ids: [String], type: T.Type) async throws {
        if let error = shouldThrowOnDelete { throw error }
        guard !ids.isEmpty else { return } // like the real store: nothing to delete, no save
        deleteBatchCallCount += 1
        deletedIds.append(contentsOf: ids)
    }

    /// Ids `isDeleted` reports as tombstoned, keyed by collection.
    var deletedEntities: [DocumentCollection: Set<String>] = [:]

    func isDeleted(collection: DocumentCollection, id: String) async throws -> Bool {
        deletedEntities[collection]?.contains(id) ?? false
    }

    func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        AsyncStream { continuation in
            continuation.yield(.idle)
            continuation.finish()
        }
    }

    func startWatchingForChanges() async {}
    func stopWatchingForChanges() {}
    func syncNow() async throws {}
}
