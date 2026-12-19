import Foundation

/// Returns every currency the app offers.
public protocol GetCurrenciesUseCase: Sendable {
    func execute() async throws -> [Currency]
}
