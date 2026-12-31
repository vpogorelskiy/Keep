import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreDomain
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Recurring
import RecurringApi
import StorageApi
import Transactions
import TransactionsApi

/// The services of the Transactions tab's list.
struct AndroidTransactionsListDeps: TransactionsViewModelDeps {
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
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
