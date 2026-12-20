import Assets
import CoreUtilities
import CurrenciesApi
import FactoryKit

/// Supplies the Currencies use cases' Deps from this module's container.
private struct ContainerCurrenciesDeps:
    GetCurrenciesUseCaseImplDeps,
    ObserveCurrenciesUseCaseImplDeps,
    SetDefaultCurrencyUseCaseImplDeps,
    SetupDefaultCurrencyIfNeededUseCaseImplDeps {
    var currenciesStore: CurrenciesStoreProtocol { Container.shared.currenciesStore() }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { Container.shared.currencyPreferencesStore() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var refreshCurrencyRatesUseCase: RefreshCurrencyRatesUseCase { Container.shared.refreshCurrencyRatesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
}

public extension Container {
    // MARK: - Store & Use Cases

    var currenciesStore: Factory<CurrenciesStoreProtocol> {
        self { CurrenciesStore(fileManager: .default, bundle: AssetsBundle.bundle) }
            .singleton
    }

    var currencyPreferencesStore: Factory<CurrencyPreferencesStoreProtocol> {
        self { CurrencyPreferencesStore(userDefaults: self.userDefaultsStorage()) }
            .singleton
    }

    var getCurrenciesUseCase: Factory<GetCurrenciesUseCase> {
        self { GetCurrenciesUseCaseImpl(deps: ContainerCurrenciesDeps()) }
            .shared
    }

    var observeCurrenciesUseCase: Factory<ObserveCurrenciesUseCase> {
        self { ObserveCurrenciesUseCaseImpl(deps: ContainerCurrenciesDeps()) }
            .shared
    }

    var setDefaultCurrencyUseCase: Factory<SetDefaultCurrencyUseCase> {
        self { SetDefaultCurrencyUseCaseImpl(deps: ContainerCurrenciesDeps()) }
            .shared
    }

    var getExchangeRatesUseCase: Factory<GetExchangeRatesUseCase> {
        self { GetExchangeRatesUseCaseImpl(session: .shared) }
            .shared
    }

    var refreshCurrencyRatesIfNeededUseCase: Factory<RefreshCurrencyRatesIfNeededUseCaseImpl> {
        self {
            RefreshCurrencyRatesIfNeededUseCaseImpl(
                userDefaults: self.userDefaultsStorage(),
                getExchangeRatesUseCase: self.getExchangeRatesUseCase(),
                currenciesStore: self.currenciesStore(),
                bundle: AssetsBundle.bundle
            )
        }
        .shared
    }

    var refreshCurrencyRatesUseCase: Factory<RefreshCurrencyRatesUseCase> {
        self {
            RefreshCurrencyRatesUseCaseImpl(
                userDefaults: self.userDefaultsStorage(),
                getExchangeRatesUseCase: self.getExchangeRatesUseCase(),
                currenciesStore: self.currenciesStore(),
                bundle: AssetsBundle.bundle
            )
        }
        .shared
    }

    var setupDefaultCurrencyIfNeededUseCase: Factory<SetupDefaultCurrencyIfNeededUseCase> {
        self { SetupDefaultCurrencyIfNeededUseCaseImpl(deps: ContainerCurrenciesDeps()) }
            .shared
    }
}
