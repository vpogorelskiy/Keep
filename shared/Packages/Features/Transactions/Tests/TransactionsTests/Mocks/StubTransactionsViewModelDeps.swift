import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import RecurringApi
import TransactionsApi
@testable import Transactions

/// Everything the Transactions list's view model needs. Without other values it lists nothing.
@MainActor
struct StubTransactionsViewModelDeps: @preconcurrency TransactionsViewModelDeps {
    // MARK: - Public Variables

    let getTransactions: MockGetTransactionsUseCase
    let deleteTransaction = MockDeleteTransactionUseCase()
    /// Set it to offer Undo after a delete.
    var restoreTransactions: MockRestoreTransactionsUseCase?
    let dateBounds = MockGetTransactionDateBoundsUseCase()
    let summary: MockGetTransactionSummaryUseCase
    let accounts: MockGetAccountsUseCase
    let categories = MockGetCategoriesUseCase()
    let currencies = MockGetCurrenciesUseCase()
    let rules = MockGetRecurringRulesUseCase()
    let observedTransactions = MockObserveTransactionsUseCaseWrapper()
    let drafts = MockDraftStore()
    let recorder = RecurringAnalyticsRecorder()
    let userDefaultsStorage: UserDefaultsStorageProtocol
    let appDateFormatter: AppDateFormatter
    let appCalendar: AppCalendar

    var getTransactionsUseCase: GetTransactionsUseCase { getTransactions }
    var getTransactionSummaryUseCase: GetTransactionSummaryUseCase { summary }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase { dateBounds }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { MockObserveTransactionsUseCase(wrapper: observedTransactions) }
    var deleteTransactionUseCase: DeleteTransactionUseCase { deleteTransaction }
    var restoreTransactionsUseCase: RestoreTransactionsUseCase? { restoreTransactions }
    var getDraftsUseCase: GetDraftsUseCase { MockGetDraftsUseCase(store: drafts) }
    var observeDraftsUseCase: ObserveDraftsUseCase { MockObserveDraftsUseCase(store: drafts) }
    var confirmDraftUseCase: ConfirmDraftUseCase { MockConfirmDraftUseCase(store: drafts) }
    var deleteDraftUseCase: DeleteDraftUseCase { MockDeleteDraftUseCase(store: drafts) }
    var getAccountsUseCase: GetAccountsUseCase { accounts }
    var getCategoriesUseCase: GetCategoriesUseCase { categories }
    var getCurrenciesUseCase: GetCurrenciesUseCase { currencies }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { rules }
    var analytics: any AnalyticsService { recorder }

    // MARK: - Constructors

    init() {
        getTransactions = MockGetTransactionsUseCase()
        accounts = MockGetAccountsUseCase()
        summary = MockGetTransactionSummaryUseCase(transactions: getTransactions, accounts: accounts)
        var storage = MockUserDefaultsStorage()
        storage.defaultCurrencyId = "USD"
        userDefaultsStorage = storage
        appDateFormatter = AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        appCalendar = AppCalendar(storage: storage)
    }
}
