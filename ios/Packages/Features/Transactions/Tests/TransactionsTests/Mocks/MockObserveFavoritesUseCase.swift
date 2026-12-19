import Combine
import CoreDomain
import FavoritesApi
import Foundation

final class MockObserveFavoritesUseCase: ObserveFavoritesUseCase, @unchecked Sendable {
    let subject = CurrentValueSubject<[Favorite], Never>([])

    func execute() -> AnyPublisher<[Favorite], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ favorites: [Favorite]) {
        subject.send(favorites)
    }
}
