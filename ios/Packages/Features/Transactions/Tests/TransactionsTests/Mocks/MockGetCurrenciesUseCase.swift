import CurrenciesApi
import Foundation

final class MockGetCurrenciesUseCase: GetCurrenciesUseCase, @unchecked Sendable {
    var currencies: [Currency] = []
    var error: Error?

    func execute() async throws -> [Currency] {
        if let error = error { throw error }
        return currencies
    }
}
