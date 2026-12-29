import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import RecurringApi
import StorageApi
import Transactions
import TransactionsApi

/// The Transactions list's services: Transactions' own use cases, and `FeatureAdapters` for those of the
/// features that don't build for Android yet.
struct AndroidTransactionsListDeps: TransactionsViewModelDeps {
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()
    let getRecurringRulesUseCase: GetRecurringRulesUseCase = AndroidGetRecurringRulesUseCase()

    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var getTransactionSummaryUseCase: GetTransactionSummaryUseCase { Container.shared.getTransactionSummaryUseCase() }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase {
        Container.shared.getTransactionDateBoundsUseCase()
    }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var deleteTransactionUseCase: DeleteTransactionUseCase { Container.shared.deleteTransactionUseCase() }
    var restoreTransactionsUseCase: RestoreTransactionsUseCase? { Container.shared.restoreTransactionsUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var observeDraftsUseCase: ObserveDraftsUseCase { Container.shared.observeDraftsUseCase() }
    var confirmDraftUseCase: ConfirmDraftUseCase { Container.shared.confirmDraftUseCase() }
    var deleteDraftUseCase: DeleteDraftUseCase { Container.shared.deleteDraftUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
