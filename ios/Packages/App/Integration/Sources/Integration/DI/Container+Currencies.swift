import Accounts
import AccountsApi
import Currencies
import CurrenciesApi
import FactoryKit

private struct ContainerCurrenciesViewsFactoryDeps: CurrenciesViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
}

@MainActor
private struct ContainerPinAccountCurrenciesDeps: PinAccountCurrenciesUseCaseImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { Container.shared.currencyPreferencesStore() }
}

extension Container {
    /// Registered here: Currencies screens show accounts (details' Accounts section, pin reasons).
    var currenciesViewsFactory: Factory<CurrenciesViewsFactory> {
        self { CurrenciesViewsFactoryImpl(deps: ContainerCurrenciesViewsFactoryDeps()) }
            .shared
    }

    /// Registered here: it observes accounts. Started from `AppLaunchTasks.run()`.
    var pinAccountCurrenciesUseCase: Factory<PinAccountCurrenciesUseCase> {
        self { MainActor.assumeIsolated { PinAccountCurrenciesUseCaseImpl(deps: ContainerPinAccountCurrenciesDeps()) } }
            .singleton
    }
}
