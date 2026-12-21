import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// Merchant → category mappings from the local store.
///
/// Writes go to the store, then to the document, through `SyncWriteGate`.
///
/// Analytics: `entityCreated` when a save adds a mapping the store didn't have, `entityUpdated` when it
/// replaces one, `entityDeleted` for a delete.
public final class MerchantCategoryRepositorySQLiteImpl: MerchantCategoryRepository {
    // MARK: - Public Variables

    public var merchantCategoriesPublisher: AnyPublisher<[MerchantCategory], Never> {
        mappings.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        analytics: any AnalyticsService,
        writeGate: SyncWriteGate = SyncWriteGate()
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.analytics = analytics
        self.writeGate = writeGate
        mappings = ObservedQuery(
            store: store,
            initial: [],
            tables: [MerchantCategoryRecord.databaseTableName],
            fetch: MerchantCategoryRecord.fetchMappings
        )
    }

    // MARK: - Public Methods

    public func getMerchantCategories() async throws -> [MerchantCategory] {
        try await store.writer.read(MerchantCategoryRecord.fetchMappings)
    }

    public func getMerchantCategory(merchant: String) async throws -> MerchantCategory? {
        guard let id = MerchantKey.id(for: merchant) else { return nil }
        return try await store.writer.read { db in
            try MerchantCategoryRecord.fetchOne(db, key: id)?.toDomain()
        }
    }

    public func saveMerchantCategory(_ mapping: MerchantCategory) async throws {
        try await writeGate.write {
            let existed = try await store.writer.write { db -> Bool in
                let existed = try MerchantCategoryRecord.exists(db, key: mapping.id)
                try MerchantCategoryRecord.from(mapping).upsert(db)
                return existed
            }
            await mappings.reload()
            // Tombstone first: the document drops writes to a deleted id, and a merchant learned again
            // after its mapping was deleted keeps its deterministic id. An id never deleted is ignored.
            try await automergeStorage.restoreDeleted(ids: [mapping.id], type: MerchantCategory.self)
            try await automergeStorage.save(mapping, id: mapping.id)
            Logger.shared.info("[MerchantCategory] Saved mapping \(mapping.id) → category \(mapping.categoryId)")
            analytics.track(existed ? .entityUpdated(.merchantCategory) : .entityCreated(.merchantCategory))
        }
    }

    public func deleteMerchantCategory(id: String) async throws {
        try await writeGate.write {
            let deleted = try await store.writer.write { db in
                try MerchantCategoryRecord.deleteOne(db, key: id)
            }
            guard deleted else {
                Logger.shared.info("[MerchantCategory] No mapping \(id) to delete")
                return
            }
            await mappings.reload()
            try await automergeStorage.deleteBatch(ids: [id], type: MerchantCategory.self)
            Logger.shared.info("[MerchantCategory] Deleted mapping \(id)")
            analytics.track(.entityDeleted(.merchantCategory))
        }
    }

    public func refresh() async {
        await mappings.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let mappings: ObservedQuery<[MerchantCategory]>
}
