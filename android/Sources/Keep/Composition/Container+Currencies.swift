import Accounts
import AccountsApi
import Currencies
import CurrenciesApi
import FactoryKit

// Currencies wiring of Android's composition root (ADR 0084); iOS has Integration's `Container+Currencies`.
extension Container {
    var currenciesViewsFactory: Factory<CurrenciesViewsFactory> {
        self { CurrenciesViewsFactoryImpl(deps: AndroidCurrenciesViewsFactoryDeps()) }.shared
    }

    /// Started from `AndroidLaunchTasks.run()`.
    var pinAccountCurrenciesUseCase: Factory<PinAccountCurrenciesUseCase> {
        self { MainActor.assumeIsolated { PinAccountCurrenciesUseCaseImpl(deps: AndroidPinAccountCurrenciesDeps()) } }
            .singleton
    }
}

// MARK: - Deps

private struct AndroidCurrenciesViewsFactoryDeps: CurrenciesViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
}

@MainActor
private struct AndroidPinAccountCurrenciesDeps: PinAccountCurrenciesUseCaseImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { Container.shared.currencyPreferencesStore() }
}
