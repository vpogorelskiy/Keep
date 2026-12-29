import Accounts
import AccountsApi
import Categories
import CategoriesApi
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Overview
import OverviewApi
import SwiftUI
import Transactions
import TransactionsApi

/// Overview's services: the real use cases, and `FeatureAdapters` for those of the features that don't build for
/// Android yet.
private struct AndroidOverviewDeps: OverviewViewsFactoryImplDeps {
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase = AndroidObserveCurrenciesUseCase()

    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { Container.shared.getTopLevelCategoriesUseCase() }
    var getSubcategoriesUseCase: GetSubcategoriesUseCase { Container.shared.getSubcategoriesUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { Container.shared.getCategoryTotalsUseCase() }
    var getAccountBalancesUseCase: GetAccountBalancesUseCase { Container.shared.getAccountBalancesUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase {
        Container.shared.getTransactionDateBoundsUseCase()
    }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }

    /// Nothing: the support card isn't on Android yet.
    @MainActor
    func makeTopCard() -> AnyView {
        AnyView(EmptyView())
    }
}

extension Container {
    var overviewViewsFactory: Factory<OverviewViewsFactory> {
        self { OverviewViewsFactoryImpl(deps: AndroidOverviewDeps()) }.shared
    }
}
