import Combine
import CoreDomain
import FavoritesApi
import Foundation

class MockObserveFavoritesUseCase: ObserveFavoritesUseCase {
    let subject = CurrentValueSubject<[Favorite], Never>([])

    func execute() -> AnyPublisher<[Favorite], Never> {
        subject.eraseToAnyPublisher()
    }
}
