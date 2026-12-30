import Foundation

/// Use case that refreshes currency rates immediately, ignoring the last-update interval.
public protocol RefreshCurrencyRatesUseCase: Sendable {
    /// Fetches latest exchange rates, merges with bundle currencies, and updates the store.
    /// - Throws: When bundle load, API fetch, or store update fails.
    func execute() async throws
}
