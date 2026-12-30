#if DEBUG
import CurrenciesApi
import Foundation

public final class MockGetCurrenciesUseCase: GetCurrenciesUseCase, @unchecked Sendable {
    public var currencies: [Currency]
    public var error: Error?

    public init(currencies: [Currency] = [], error: Error? = nil) {
        self.currencies = currencies
        self.error = error
    }

    public func execute() async throws -> [Currency] {
        if let error { throw error }
        return currencies
    }
}
#endif
