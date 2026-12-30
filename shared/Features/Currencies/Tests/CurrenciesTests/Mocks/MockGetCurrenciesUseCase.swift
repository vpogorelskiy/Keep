import Foundation
import CurrenciesApi

final class MockGetCurrenciesUseCase: GetCurrenciesUseCase {
    var currencies: [Currency] = []
    var error: Error?

    func execute() async throws -> [Currency] {
        if let error = error { throw error }
        return currencies
    }
}
