import Accounts
import AccountsApi
import Analytics
import Budgets
import BudgetsApi
import Categories
import CategoriesApi
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Transactions
import TransactionsApi

// TODO(KEEP-097): Read the Space's default currency instead.
/// Budgets reads other features' use cases and the effective default currency.
///
/// That is the default currency chosen in Settings (`defaultCurrencyId`).
@MainActor
private struct ContainerBudgetsViewsFactoryDeps: BudgetsViewsFactoryImplDeps {
    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { Container.shared.observeBudgetPlanUseCase() }
    var getBudgetPlanUseCase: GetBudgetPlanUseCase { Container.shared.getBudgetPlanUseCase() }
    var saveBudgetPlanUseCase: SaveBudgetPlanUseCase { Container.shared.saveBudgetPlanUseCase() }
    var deleteBudgetPlanUseCase: DeleteBudgetPlanUseCase { Container.shared.deleteBudgetPlanUseCase() }
    var getBudgetMonthSummaryUseCase: GetBudgetMonthSummaryUseCase { Container.shared.getBudgetMonthSummaryUseCase() }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { Container.shared.observeCurrenciesUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { Container.shared.getTopLevelCategoriesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}

private struct ContainerBudgetMonthSummaryDeps: GetBudgetMonthSummaryUseCaseImplDeps {
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { Container.shared.getCategoryTotalsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}

extension Container {
    /// Registered here (not in Container+Budgets) because the factory and the month summary need
    /// Categories, Currencies, Accounts and Transactions use cases.
    var budgetsViewsFactory: Factory<BudgetsViewsFactory> {
        self { MainActor.assumeIsolated { BudgetsViewsFactoryImpl(deps: ContainerBudgetsViewsFactoryDeps()) } }.shared
    }

    var getBudgetMonthSummaryUseCase: Factory<GetBudgetMonthSummaryUseCase> {
        self { GetBudgetMonthSummaryUseCaseImpl(deps: ContainerBudgetMonthSummaryDeps()) }.shared
    }
}
