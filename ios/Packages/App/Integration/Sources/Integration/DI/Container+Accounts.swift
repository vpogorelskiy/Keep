import Accounts
import AccountsApi
import Analytics
import Currencies
import CurrenciesApi
import FactoryKit

private struct ContainerAccountsViewsFactoryDeps: AccountsViewsFactoryImplDeps {
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { Container.shared.observeCurrenciesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

extension Container {
    /// Registered here, not in Accounts: the accounts list converts balances to the default
    /// currency with exchange rates from the Currencies feature (net worth, group subtotals).
    var accountsViewsFactory: Factory<AccountsViewsFactory> {
        self { AccountsViewsFactoryImpl(deps: ContainerAccountsViewsFactoryDeps()) }.shared
    }
}
