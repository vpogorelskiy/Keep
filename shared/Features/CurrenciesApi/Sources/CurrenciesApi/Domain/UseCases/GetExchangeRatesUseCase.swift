import Foundation

/// Returns the exchange rates against `baseCode`.
public protocol GetExchangeRatesUseCase: Sendable {
    func execute(baseCode: String) async throws -> ExchangeRates
}
