import Assets
import CoreUtilities
import CurrenciesApi
import Foundation

public final class RefreshCurrencyRatesUseCaseImpl: RefreshCurrencyRatesUseCase {
    // MARK: - Constructors

    public init(
        userDefaults: UserDefaultsStorageProtocol,
        getExchangeRatesUseCase: GetExchangeRatesUseCase,
        currenciesStore: CurrenciesStoreProtocol,
        bundle: Foundation.Bundle = AssetsBundle.bundle
    ) {
        self.userDefaults = userDefaults
        self.getExchangeRatesUseCase = getExchangeRatesUseCase
        self.currenciesStore = currenciesStore
        self.bundle = bundle
    }

    // MARK: - Public Methods

    public func execute() async throws {
        guard let bundleCurrencies = loadFromBundle() else {
            throw CurrenciesDataError.resourceNotFound
        }

        let baseCode = userDefaults.defaultCurrencyId
        let exchangeRates = try await getExchangeRatesUseCase.execute(baseCode: baseCode)

        let merged = bundleCurrencies.map { currency in
            Currency(
                id: currency.id,
                name: currency.name,
                symbol: currency.symbol,
                country: currency.country,
                exchangeRate: exchangeRates.rates[currency.id] ?? Constants.missingRate
            )
        }

        try currenciesStore.updateCurrencies(merged)

        let today = Calendar.current.startOfDay(for: Date())
        userDefaults.set(today, forKey: .currencyRatesLastUpdatedDate)
    }

    // MARK: - Private Variables

    private let userDefaults: UserDefaultsStorageProtocol
    private let getExchangeRatesUseCase: GetExchangeRatesUseCase
    private let currenciesStore: CurrenciesStoreProtocol
    private let bundle: Foundation.Bundle

    // MARK: - Constants

    private enum Constants {
        /// Stored when the service has no rate for a currency; `Currency.hasRate` reads it as missing.
        static let missingRate: Double = 0
    }
}

// MARK: - Private Methods
private extension RefreshCurrencyRatesUseCaseImpl {
    func loadFromBundle() -> [Currency]? {
        guard let url = bundle.url(forResource: "currencies", withExtension: "json") else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([Currency].self, from: data)
    }
}
