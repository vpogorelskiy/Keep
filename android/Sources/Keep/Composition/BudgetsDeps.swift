import Accounts
import AccountsApi
import Analytics
import Budgets
import BudgetsApi
import Categories
import CategoriesApi
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Transactions
import TransactionsApi

/// The Budgets screens' services: the real use cases, and `FeatureAdapters` for those of the features that don't
/// build for Android yet.
@MainActor
private struct AndroidBudgetsDeps: BudgetsViewsFactoryImplDeps {
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase = AndroidObserveCurrenciesUseCase()
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()

    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { Container.shared.getTopLevelCategoriesUseCase() }
    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { Container.shared.observeBudgetPlanUseCase() }
    var getBudgetPlanUseCase: GetBudgetPlanUseCase { Container.shared.getBudgetPlanUseCase() }
    var saveBudgetPlanUseCase: SaveBudgetPlanUseCase { Container.shared.saveBudgetPlanUseCase() }
    var deleteBudgetPlanUseCase: DeleteBudgetPlanUseCase { Container.shared.deleteBudgetPlanUseCase() }
    var getBudgetMonthSummaryUseCase: GetBudgetMonthSummaryUseCase { Container.shared.getBudgetMonthSummaryUseCase() }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}

private struct AndroidBudgetMonthSummaryDeps: GetBudgetMonthSummaryUseCaseImplDeps {
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()

    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { Container.shared.getCategoryTotalsUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}

extension Container {
    var budgetsViewsFactory: Factory<BudgetsViewsFactory> {
        self { MainActor.assumeIsolated { BudgetsViewsFactoryImpl(deps: AndroidBudgetsDeps()) } }.shared
    }

    var getBudgetMonthSummaryUseCase: Factory<GetBudgetMonthSummaryUseCase> {
        self { GetBudgetMonthSummaryUseCaseImpl(deps: AndroidBudgetMonthSummaryDeps()) }.shared
    }
}
