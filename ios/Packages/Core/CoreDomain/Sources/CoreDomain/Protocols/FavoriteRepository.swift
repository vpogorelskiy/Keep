import Foundation

/// Reads and writes favorites.
///
/// Favorites are personal: they live only in the local store and are not synced through the
/// shared document.
public protocol FavoriteRepository {
    /// Returns all favorites.
    func getFavorites() async throws -> [Favorite]

    /// Returns favorite by ID.
    func getFavorite(id: String) async throws -> Favorite?

    /// Creates a new favorite.
    func createFavorite(_ favorite: Favorite) async throws

    /// Updates an existing favorite.
    func updateFavorite(_ favorite: Favorite) async throws

    /// Updates several favorites at once (single local store transaction).
    func updateFavorites(_ favorites: [Favorite]) async throws

    /// Deletes a favorite.
    func deleteFavorite(id: String) async throws

    /// Deletes every favorite.
    func deleteAllFavorites() async throws

    /// Follows every favorite: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func favoritesUpdates() -> AsyncStream<[Favorite]>

    /// Re-reads storage and hands the result to every reader of ``favoritesUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension FavoriteRepository {
    func refresh() async {}

    func updateFavorites(_ favorites: [Favorite]) async throws {
        for favorite in favorites {
            try await updateFavorite(favorite)
        }
    }
}
