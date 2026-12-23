import CoreDomain
import Foundation

/// Streams the favorites: the current list first, then every change (ADR 0074).
public protocol ObserveFavoritesUseCase {
    func execute() -> AsyncStream<[Favorite]>
}
