import Combine
import Foundation
import CurrenciesApi

final class MockCurrenciesStore: CurrenciesStoreProtocol {
    var storedCurrencies: [Currency] = [] {
        didSet { subject.send(storedCurrencies) }
    }

    var getCurrenciesError: Error?
    var updateCurrenciesError: Error?

    var currenciesPublisher: AnyPublisher<[Currency], Never> {
        subject.eraseToAnyPublisher()
    }

    private let subject: CurrentValueSubject<[Currency], Never>

    init(initialCurrencies: [Currency] = []) {
        storedCurrencies = initialCurrencies
        subject = CurrentValueSubject<[Currency], Never>(initialCurrencies)
    }

    func getCurrencies() async throws -> [Currency] {
        if let error = getCurrenciesError { throw error }
        return storedCurrencies
    }

    func updateCurrencies(_ currencies: [Currency]) throws {
        if let error = updateCurrenciesError { throw error }
        storedCurrencies = currencies
    }
}
