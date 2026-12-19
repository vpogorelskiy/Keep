import Combine
import CoreDomain
import Foundation

/// Publishes the favorites, again whenever they change.
public protocol ObserveFavoritesUseCase {
    func execute() -> AnyPublisher<[Favorite], Never>
}
