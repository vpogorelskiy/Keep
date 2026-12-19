import CurrenciesApi
import Foundation

public enum CurrenciesDataError: Error, LocalizedError, Equatable {
    case resourceNotFound
    case decodeFailed
    case currencyNotFound

    public var errorDescription: String? {
        switch self {
        case .resourceNotFound:
            return "Currencies resource not found"
        case .decodeFailed:
            return "Failed to decode currencies"
        case .currencyNotFound:
            return "Currency not found"
        }
    }
}

public protocol GetCurrenciesUseCaseImplDeps: Sendable {
    var currenciesStore: CurrenciesStoreProtocol { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
}

/// Currencies with the device's custom rates applied: what every conversion should use.
public final class GetCurrenciesUseCaseImpl: GetCurrenciesUseCase, @unchecked Sendable {
    public typealias Deps = GetCurrenciesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute() async throws -> [Currency] {
        let currencies = try await deps.currenciesStore.getCurrencies()
        return deps.currencyPreferencesStore.applyingCustomRates(to: currencies)
    }

    // MARK: - Private Variables

    private let deps: Deps
}
