import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Foundation
import RecurringApi
import StorageApi
import Transactions
import TransactionsApi

/// Registers the in-memory stand-ins the Transactions list resolves.
@MainActor
enum DemoServices {
    // MARK: - Public Variables

    static let transactions = DemoTransactionRepository(
        transactions: DemoData.transactions,
        accounts: DemoData.accounts
    )
    static let drafts = DemoDraftRepository(drafts: DemoData.drafts)

    // MARK: - Public Methods

    static func register() {
        let transactions = transactions
        let drafts = drafts
        Container.shared.userDefaultsStorage.register { DemoUserDefaultsStorage() }
        Container.shared.transactionRepository.register { transactions }
        Container.shared.draftRepository.register { drafts }
        // The real ones also write recurring rules and the synced document, which the demo has neither of.
        Container.shared.confirmDraftUseCase.register { DemoConfirmDraftUseCase(transactions: transactions, drafts: drafts) }
        Container.shared.deleteDraftUseCase.register { DemoDeleteDraftUseCase(drafts: drafts) }
    }

    static func makeListViewModel() -> TransactionsViewModel {
        let components = Calendar.current.dateComponents([.month, .year], from: Date())
        return TransactionsViewModel(
            deps: DemoTransactionsViewModelDeps(),
            initialSelectedPeriod: .month(components.month ?? 1, year: components.year ?? 2026)
        )
    }
}

/// The list's services: the demo's own, and Transactions' use cases over the repositories `DemoServices` registers.
struct DemoTransactionsViewModelDeps: TransactionsViewModelDeps {
    let getAccountsUseCase: GetAccountsUseCase = DemoGetAccountsUseCase()
    let getCategoriesUseCase: GetCategoriesUseCase = DemoGetCategoriesUseCase()
    let getCurrenciesUseCase: GetCurrenciesUseCase = DemoGetCurrenciesUseCase()
    let getRecurringRulesUseCase: GetRecurringRulesUseCase = DemoGetRecurringRulesUseCase()

    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var getTransactionSummaryUseCase: GetTransactionSummaryUseCase { Container.shared.getTransactionSummaryUseCase() }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase {
        Container.shared.getTransactionDateBoundsUseCase()
    }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { Container.shared.observeTransactionsUseCase() }
    var deleteTransactionUseCase: DeleteTransactionUseCase { Container.shared.deleteTransactionUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var observeDraftsUseCase: ObserveDraftsUseCase { Container.shared.observeDraftsUseCase() }
    var confirmDraftUseCase: ConfirmDraftUseCase { Container.shared.confirmDraftUseCase() }
    var deleteDraftUseCase: DeleteDraftUseCase { Container.shared.deleteDraftUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

/// Preferences kept in memory, so the demo always starts with euros as the default currency.
final class DemoUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    // MARK: - Public Methods

    func value<T>(forKey key: String) -> T? {
        values[key] as? T
    }

    func set<T>(_ value: T?, forKey key: String) {
        values[key] = value
    }

    func remove(forKey key: String) {
        values[key] = nil
    }

    // MARK: - Private Variables

    private var values: [String: Any] = ["defaultCurrencyId": "EUR"]
}

struct DemoGetCategoriesUseCase: GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] {
        DemoData.categories
    }
}

struct DemoGetAccountsUseCase: GetAccountsUseCase {
    func execute() async throws -> [Account] {
        DemoData.accounts
    }
}

struct DemoGetCurrenciesUseCase: GetCurrenciesUseCase {
    func execute() async throws -> [Currency] {
        DemoData.currencies
    }
}

struct DemoGetRecurringRulesUseCase: GetRecurringRulesUseCase {
    func execute() async throws -> RecurringRuleList {
        .empty
    }

    func execute(id: String) async throws -> RecurringRule? {
        nil
    }
}

struct DemoConfirmDraftUseCase: ConfirmDraftUseCase {
    let transactions: DemoTransactionRepository
    let drafts: DemoDraftRepository

    func recordConfirmation(
        ofDraftId draftId: String,
        savedAs transactionId: String
    ) async {}

    func execute(transaction: CoreDomain.Transaction) async throws {
        try await transactions.createTransaction(transaction)
        try await drafts.deleteDraft(id: transaction.id)
    }

    func transactionId(confirmingDraftId draftId: String) async throws -> String {
        draftId
    }
}

struct DemoDeleteDraftUseCase: DeleteDraftUseCase {
    let drafts: DemoDraftRepository

    func execute(id: String) async throws {
        try await drafts.deleteDraft(id: id)
    }

    func execute(confirmedDraftId id: String) async throws {
        try await drafts.deleteDraft(id: id)
    }
}
