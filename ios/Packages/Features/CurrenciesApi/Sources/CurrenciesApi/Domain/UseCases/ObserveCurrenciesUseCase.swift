import Foundation

/// Streams the store's currencies with the custom rates applied (ADR 0074).
public protocol ObserveCurrenciesUseCase {
    /// Returns the current currencies first (an empty list until the store has loaded), then every change.
    func execute() -> AsyncStream<[Currency]>
}
