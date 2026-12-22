import CombineCompat
import Foundation

/// Use case that provides a stream of currencies from the store, emitting whenever the store updates.
public protocol ObserveCurrenciesUseCase {
    /// Returns a publisher that emits the current currencies and any future updates.
    func execute() -> AnyPublisher<[Currency], Never>
}
