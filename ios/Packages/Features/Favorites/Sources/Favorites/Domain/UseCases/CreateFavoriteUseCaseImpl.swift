import Assets
import CoreDomain
import FavoritesApi
import Foundation

public struct CreateFavoriteUseCaseImpl: CreateFavoriteUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(favorite: Favorite) async throws {
        guard !favorite.accountId.isEmpty else {
            throw FavoriteError.invalidAccount
        }

        // Transfers have no category; every other type needs one.
        if favorite.type != .transfer, favorite.categoryId?.isEmpty ?? true {
            throw FavoriteError.invalidCategory
        }

        try await repository.createFavorite(favorite)
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}

public enum FavoriteError: LocalizedError {
    case invalidAccount
    case invalidCategory

    public var errorDescription: String? {
        switch self {
        case .invalidAccount:
            return Strings.Favorites.errorAccountRequired
        case .invalidCategory:
            return Strings.Favorites.errorCategoryRequired
        }
    }
}
