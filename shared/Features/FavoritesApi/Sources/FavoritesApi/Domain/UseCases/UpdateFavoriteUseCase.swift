import CoreDomain
import Foundation

/// Updates an existing favorite.
public protocol UpdateFavoriteUseCase {
    func execute(favorite: Favorite) async throws
}
