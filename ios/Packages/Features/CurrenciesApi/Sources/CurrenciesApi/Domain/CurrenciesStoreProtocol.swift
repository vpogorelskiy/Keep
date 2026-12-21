#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import Foundation

/// A shared in-memory store of currencies that notifies of updates.
public protocol CurrenciesStoreProtocol: AnyObject {
    /// Returns the current list of currencies, loading from caches or bundle if needed.
    func getCurrencies() async throws -> [Currency]

    /// Updates the stored currencies (persists to caches and notifies subscribers).
    func updateCurrencies(_ currencies: [Currency]) throws

    /// Publisher that emits the current currencies whenever they are updated.
    var currenciesPublisher: AnyPublisher<[Currency], Never> { get }
}
