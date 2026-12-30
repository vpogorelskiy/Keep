import CoreDomain
import Foundation

/// Creates a new favorite.
public protocol CreateFavoriteUseCase {
    func execute(favorite: Favorite) async throws
}
