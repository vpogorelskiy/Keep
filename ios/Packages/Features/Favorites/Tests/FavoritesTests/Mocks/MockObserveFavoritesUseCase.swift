import CoreDomain
import FavoritesApi
import TestSupport

/// Starts with an empty list, as the repositories do.
final class MockObserveFavoritesUseCase: ObserveFavoritesUseCase, @unchecked Sendable {
    let stream = AsyncStreamStub<[Favorite]>([])

    func execute() -> AsyncStream<[Favorite]> {
        stream.makeStream()
    }

    func send(_ values: [Favorite]) {
        stream.send(values)
    }
}
