import Accounts
import AccountsApi
import Categories
import CategoriesApi
import CoreUI
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Monetization
import Overview
import OverviewApi
import SwiftUI
import Transactions
import TransactionsApi

private struct ContainerOverviewViewsFactoryDeps: OverviewViewsFactoryImplDeps {
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { Container.shared.getCategoryTotalsUseCase() }
    var getAccountBalancesUseCase: GetAccountBalancesUseCase { Container.shared.getAccountBalancesUseCase() }
    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { Container.shared.getTopLevelCategoriesUseCase() }
    var getSubcategoriesUseCase: GetSubcategoriesUseCase { Container.shared.getSubcategoriesUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase { Container.shared.getTransactionDateBoundsUseCase() }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { Container.shared.observeCurrenciesUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }

    /// The one-time support card (Monetization, which Overview can't import).
    @MainActor
    func makeTopCard() -> AnyView {
        AnyView(SupportCard(viewModel: Container.shared.supportCardViewModel()))
    }
}

extension Container {
    var overviewViewsFactory: Factory<OverviewViewsFactory> {
        self { OverviewViewsFactoryImpl(deps: ContainerOverviewViewsFactoryDeps()) }.shared
    }
}
