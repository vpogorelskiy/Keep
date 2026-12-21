import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
import GRDB

/// Favorites are personal, so they are kept only in the local store and never written to the shared
/// document.
public final class FavoriteRepositorySQLiteImpl: FavoriteRepository {
    // MARK: - Public Variables

    public var favoritesPublisher: AnyPublisher<[Favorite], Never> {
        favorites.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        analytics: any AnalyticsService
    ) {
        self.store = store
        self.analytics = analytics
        favorites = ObservedQuery(
            store: store,
            initial: [],
            tables: [FavoriteRecord.databaseTableName],
            fetch: Self.fetchFavorites
        )
    }

    // MARK: - Public Methods

    public func createFavorite(_ favorite: Favorite) async throws {
        try await store.writer.write { db in try FavoriteRecord.from(favorite).upsert(db) }
        await favorites.reload()
        analytics.track(.entityCreated(.favorite))
    }

    public func getFavorite(id: String) async throws -> Favorite? {
        try await store.writer.read { db in try FavoriteRecord.fetchOne(db, key: id)?.toDomain() }
    }

    public func getFavorites() async throws -> [Favorite] {
        try await store.writer.read(Self.fetchFavorites)
    }

    public func updateFavorite(_ favorite: Favorite) async throws {
        var updated = favorite
        updated.updatedAt = Date()
        try await upsert([updated])
        await favorites.reload()
        analytics.track(.entityUpdated(.favorite))
    }

    public func updateFavorites(_ newFavorites: [Favorite]) async throws {
        guard !newFavorites.isEmpty else { return }
        let now = Date()
        let updated = newFavorites.map { favorite in
            var favorite = favorite
            favorite.updatedAt = now
            return favorite
        }
        try await upsert(updated)
        await favorites.reload()
    }

    public func deleteFavorite(id: String) async throws {
        _ = try await store.writer.write { db in try FavoriteRecord.deleteOne(db, key: id) }
        await favorites.reload()
        analytics.track(.entityDeleted(.favorite))
    }

    public func deleteAllFavorites() async throws {
        _ = try await store.writer.write { db in try FavoriteRecord.deleteAll(db) }
        await favorites.reload()
    }

    public func refresh() async {
        await favorites.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let analytics: any AnalyticsService
    private let favorites: ObservedQuery<[Favorite]>
}

// MARK: - Private Methods

private extension FavoriteRepositorySQLiteImpl {
    /// By `order`; favorites with the same order stay in the order they were added.
    @Sendable
    static func fetchFavorites(_ db: Database) throws -> [Favorite] {
        try FavoriteRecord
            .order(FavoriteRecord.Columns.sortOrder, Column.rowID)
            .fetchAll(db)
            .map { $0.toDomain() }
    }

    /// All rows in one transaction: either every favorite is written or none.
    func upsert(_ values: [Favorite]) async throws {
        try await store.writer.write { db in
            for value in values {
                try FavoriteRecord.from(value).upsert(db)
            }
        }
    }
}
