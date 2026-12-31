import Foundation
import CurrenciesApi

final class MockGetExchangeRatesUseCase: GetExchangeRatesUseCase {
    var result: ExchangeRates?
    var error: Error?

    func execute(baseCode: String) async throws -> ExchangeRates {
        if let error = error { throw error }
        guard let result = result else {
            throw NSError(domain: "MockGetExchangeRatesUseCase", code: -1, userInfo: [NSLocalizedDescriptionKey: "No result set"])
        }
        return result
    }
}
