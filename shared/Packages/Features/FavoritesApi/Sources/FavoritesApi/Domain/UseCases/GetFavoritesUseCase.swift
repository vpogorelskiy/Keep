import CoreDomain
import Foundation

/// Returns the favorites.
public protocol GetFavoritesUseCase {
    func execute() async throws -> [Favorite]
}
