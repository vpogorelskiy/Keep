import CoreUtilities
import CurrenciesApi
import Foundation

final class MockCurrenciesStore: CurrenciesStoreProtocol, @unchecked Sendable {
    var storedCurrencies: [Currency] = [] {
        didSet { broadcast.send(storedCurrencies) }
    }

    var getCurrenciesError: Error?
    private(set) var getCurrenciesCallCount = 0
    var updateCurrenciesError: Error?

    private let broadcast: ValueBroadcast<[Currency]>

    init(initialCurrencies: [Currency] = []) {
        storedCurrencies = initialCurrencies
        broadcast = ValueBroadcast(initialCurrencies)
    }

    func currenciesUpdates() -> AsyncStream<[Currency]> {
        broadcast.updates()
    }

    func getCurrencies() async throws -> [Currency] {
        getCurrenciesCallCount += 1
        if let error = getCurrenciesError { throw error }
        return storedCurrencies
    }

    func updateCurrencies(_ currencies: [Currency]) throws {
        if let error = updateCurrenciesError { throw error }
        storedCurrencies = currencies
    }
}
