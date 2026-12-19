import Combine
import CoreDomain
import Foundation

class MockFavoriteRepository: FavoriteRepository {
    // MARK: - Public Variables

    var favorites: [Favorite] = []
    var createdFavorites: [Favorite] = []
    var updatedFavorites: [Favorite] = []
    var deletedIds: [String] = []
    var shouldThrowError = false

    var favoritesPublisher: AnyPublisher<[Favorite], Never> {
        favoritesSubject.eraseToAnyPublisher()
    }

    let favoritesSubject = CurrentValueSubject<[Favorite], Never>([])

    // MARK: - FavoriteRepositoryProtocol Methods

    func getFavorites() async throws -> [Favorite] {
        if shouldThrowError { throw TestError.generic }
        return favorites.sorted { $0.order < $1.order }
    }

    func getFavorite(id: String) async throws -> Favorite? {
        if shouldThrowError { throw TestError.generic }
        return favorites.first { $0.id == id }
    }

    func createFavorite(_ favorite: Favorite) async throws {
        if shouldThrowError { throw TestError.generic }
        createdFavorites.append(favorite)
        favorites.append(favorite)
        favoritesSubject.send(favorites)
    }

    func updateFavorite(_ favorite: Favorite) async throws {
        if shouldThrowError { throw TestError.generic }
        updatedFavorites.append(favorite)
        if let index = favorites.firstIndex(where: { $0.id == favorite.id }) {
            favorites[index] = favorite
        }
        favoritesSubject.send(favorites)
    }

    func deleteFavorite(id: String) async throws {
        if shouldThrowError { throw TestError.generic }
        deletedIds.append(id)
        favorites.removeAll { $0.id == id }
        favoritesSubject.send(favorites)
    }

    func deleteAllFavorites() async throws {
        if shouldThrowError { throw TestError.generic }
        favorites.removeAll()
        favoritesSubject.send(favorites)
    }
}

enum TestError: Error {
    case generic
}
