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

/// Categories from the local store. Writes go to the store, then to the document, through
/// `SyncWriteGate`.
public final class CategoryRepositorySQLiteImpl: CategoryRepository {
    // MARK: - Public Variables

    public var categoriesPublisher: AnyPublisher<[SpendingCategory], Never> {
        categories.publisher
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
        categories = ObservedQuery(
            store: store,
            initial: [],
            tables: [CategoryRecord.databaseTableName],
            fetch: Self.fetchCategories
        )
    }

    // MARK: - Public Methods

    /// Also publishes the result.
    public func getCategories() async throws -> [SpendingCategory] {
        let results = try await store.writer.read(Self.fetchCategories)
        await categories.reload()
        return results
    }

    public func getTopLevelCategories() async throws -> [SpendingCategory] {
        try await getCategories().filter { $0.isTopLevel }
    }

    public func getSubcategories(parentId: String) async throws -> [SpendingCategory] {
        try await getCategories().filter { $0.parentCategoryId == parentId }
    }

    public func getCategory(id: String) async throws -> SpendingCategory? {
        try await store.writer.read { db in try CategoryRecord.fetchOne(db, key: id)?.toDomain() }
    }

    public func createCategory(_ category: SpendingCategory) async throws {
        try await writeGate.write {
            try await store.writer.write { db in try CategoryRecord.from(category).upsert(db) }
            await categories.reload()
            try await automergeStorage.save(category, id: category.id)
            Logger.shared.info("Created category: \(category.name)")
            analytics.track(.entityCreated(.category))
        }
    }

    public func createCategories(_ newCategories: [SpendingCategory]) async throws {
        try await writeGate.write {
            guard !newCategories.isEmpty else { return }
            try await upsert(newCategories)
            await categories.reload()
            for try await _ in automergeStorage.saveBatch(newCategories.map { ($0, $0.id) }) {}
            Logger.shared.info("Batch created \(newCategories.count) categories")
        }
    }

    public func restoreCategories(_ restored: [SpendingCategory]) async throws {
        guard !restored.isEmpty else { return }
        try await writeGate.write {
            try await upsert(restored)
            await categories.reload()
            // Tombstones first: the store drops writes to a tombstoned id.
            try await automergeStorage.restoreDeleted(ids: restored.map(\.id), type: SpendingCategory.self)
            for try await _ in automergeStorage.saveBatch(restored.map { ($0, $0.id) }) {}
            Logger.shared.info("Restored \(restored.count) categories")
        }
    }

    public func updateCategory(_ category: SpendingCategory) async throws {
        try await writeGate.write {
            try await store.writer.write { db in try CategoryRecord.from(category).upsert(db) }
            await categories.reload()
            try await automergeStorage.save(category, id: category.id)
            Logger.shared.info("Updated category: \(category.name)")
            analytics.track(.entityUpdated(.category))
        }
    }

    public func deleteCategory(id: String) async throws {
        try await writeGate.write {
            try await delete(ids: [id])
            await categories.reload()
            try await automergeStorage.delete(id: id, type: SpendingCategory.self)
            Logger.shared.info("Deleted category: \(id)")
            analytics.track(.entityDeleted(.category))
        }
    }

    public func deleteCategories(ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        try await writeGate.write {
            try await delete(ids: ids)
            await categories.reload()
            try await automergeStorage.deleteBatch(ids: ids, type: SpendingCategory.self)
            Logger.shared.info("Deleted \(ids.count) categories")
            for _ in ids {
                analytics.track(.entityDeleted(.category))
            }
        }
    }

    public func refresh() async {
        await categories.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let categories: ObservedQuery<[SpendingCategory]>
}

// MARK: - Private Methods

private extension CategoryRepositorySQLiteImpl {
    /// In the order they were added.
    @Sendable
    static func fetchCategories(_ db: Database) throws -> [SpendingCategory] {
        try CategoryRecord.order(sql: "rowid").fetchAll(db).map { $0.toDomain() }
    }

    /// All rows in one transaction: either every category is written or none.
    func upsert(_ values: [SpendingCategory]) async throws {
        try await store.writer.write { db in
            for value in values {
                try CategoryRecord.from(value).upsert(db)
            }
        }
    }

    func delete(ids: [String]) async throws {
        _ = try await store.writer.write { db in try CategoryRecord.deleteAll(db, keys: ids) }
    }
}
