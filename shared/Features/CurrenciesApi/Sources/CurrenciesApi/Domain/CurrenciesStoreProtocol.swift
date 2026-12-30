import Foundation

/// A shared in-memory store of currencies that notifies of updates.
public protocol CurrenciesStoreProtocol: AnyObject {
    /// Returns the current list of currencies, loading from caches or bundle if needed.
    func getCurrencies() async throws -> [Currency]

    /// Updates the stored currencies (persists to caches and sends them to the readers of `currenciesUpdates()`).
    func updateCurrencies(_ currencies: [Currency]) throws

    /// Streams the currencies: the current ones first (empty until loaded), then every update.
    func currenciesUpdates() -> AsyncStream<[Currency]>
}
