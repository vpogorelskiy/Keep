import Foundation

/// Stores entities in the synced document, by collection type and id.
public protocol SyncableStorageProtocol {
    /// Saves `entity` under `id`.
    func save<T: Codable>(_ entity: T, id: String) async throws

    /// Saves several entities of one type, then writes the document to disk once.
    func saveBatch<T: Codable>(_ items: [(entity: T, id: String)]) -> AsyncThrowingStream<Int, Error>

    /// Returns the entity with `id`, or `nil` when there is none.
    func fetch<T: Codable>(id: String) async throws -> T?

    /// Returns every entity of `type`.
    func fetchAll<T: Codable>(type: T.Type) async throws -> [T]

    /// Deletes the entity with `id`.
    func delete<T: Codable>(id: String, type: T.Type) async throws

    /// Deletes several entities of one type, then writes the document to disk once.
    func deleteBatch<T: Codable>(ids: [String], type: T.Type) async throws

    /// Lets entities deleted earlier be saved again.
    ///
    /// A delete otherwise wins over later writes to the same id. Ids that were never deleted are ignored.
    func restoreDeleted<T: Codable>(ids: [String], type: T.Type) async throws

    /// Whether the entity was deleted, so writes to it are dropped.
    ///
    /// Read-only: it never opens the document. It is `false` while no document is open, since there is
    /// nothing to ask. Callers that must not act on a deleted id re-check once the document opens.
    func isDeleted(collection: DocumentCollection, id: String) async throws -> Bool

    /// Streams the current sync status, then every change, until the reading task is cancelled.
    ///
    /// A reader that is busy gets only the newest status it hasn't read.
    func syncStatusUpdates() -> AsyncStream<SyncStatus>

    /// Syncs the document now.
    func syncNow() async throws
}
