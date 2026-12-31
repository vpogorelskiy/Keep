import Assets
import CoreUtilities
import CurrenciesApi
import Foundation

public final class RefreshCurrencyRatesIfNeededUseCaseImpl {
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

    public func execute() async {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastUpdated = userDefaults.currencyRatesLastUpdatedDate.map { calendar.startOfDay(for: $0) }

        let shouldRefresh: Bool
        if let last = lastUpdated {
            shouldRefresh = today > last
        } else {
            shouldRefresh = true
        }

        guard shouldRefresh else { return }

        guard let bundleCurrencies = loadFromBundle() else {
            Logger.shared.error("[CurrencyRates] The bundled currencies can't be read")
            return
        }

        let exchangeRates: ExchangeRates
        do {
            exchangeRates = try await getExchangeRatesUseCase.execute(baseCode: userDefaults.defaultCurrencyId)
        } catch {
            // Offline is usual here: the last rates stay, and the next launch tries again.
            Logger.shared.warning("[CurrencyRates] Downloading the rates failed: \(error)")
            return
        }

        let merged = bundleCurrencies.map { currency in
            Currency(
                id: currency.id,
                name: currency.name,
                symbol: currency.symbol,
                country: currency.country,
                exchangeRate: exchangeRates.rates[currency.id] ?? Constants.missingRate
            )
        }

        do {
            try currenciesStore.updateCurrencies(merged)
        } catch {
            Logger.shared.error("[CurrencyRates] Saving the rates failed: \(error)")
            return
        }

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
private extension RefreshCurrencyRatesIfNeededUseCaseImpl {
    func loadFromBundle() -> [Currency]? {
        guard let url = bundle.url(forResource: "currencies", withExtension: "json") else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([Currency].self, from: data)
    }
}
