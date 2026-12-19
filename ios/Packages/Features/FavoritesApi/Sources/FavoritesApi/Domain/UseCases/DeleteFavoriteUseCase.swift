import Foundation

/// Deletes a favorite.
public protocol DeleteFavoriteUseCase {
    func execute(id: String) async throws
}
