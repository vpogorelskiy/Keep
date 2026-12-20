import AccountsApi
import CategoriesApi
import CoreDomain
import CurrenciesApi
import FactoryKit
import FavoritesApi
import HelpApi
import RecurringApi
import TagsApi
import WalletPaymentsApi
@testable import Transactions

/// Everything the Add Transaction sheet's view models need, with two accounts and two categories.
struct StubFormDeps: AddTransactionSheetViewModelDeps {
    // MARK: - Public Variables

    let accounts = MockObserveAccountsUseCase()
    let categories = MockObserveCategoriesUseCase()
    let recordTagUsage = MockRecordTagUsageUseCase()
    let featureTipEventReporter: MockFeatureTipEventReporter

    var observeAccountsUseCase: ObserveAccountsUseCase { accounts }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { categories }
    var recordTagUsageUseCase: RecordTagUsageUseCase { recordTagUsage }
    let observeFavoritesUseCase: ObserveFavoritesUseCase = MockObserveFavoritesUseCase()
    var saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase = MockSaveFavoriteFromTransactionUseCase()
    let getRecentTagsUseCase: GetRecentTagsUseCase
    var getTagsUseCase: GetTagsUseCase = MockGetTagsUseCase()
    var getCurrenciesUseCase: GetCurrenciesUseCase = MockGetCurrenciesUseCase()
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase
    let recurringOccurrences: any RecurringOccurrencesRunning
    let walletCardStore: any WalletCardStoring = FakeWalletCardStore()
    var featureTipEvents: any FeatureTipEventReporting { featureTipEventReporter }

    static let cash = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD", icon: "banknote", color: "#FF0000")
    static let card = Account(id: "card", name: "Card", type: .cash, currencyCode: "EUR", icon: "creditcard", color: "#00FF00")

    // MARK: - Constructors

    @MainActor
    init(recentTags: [String] = []) {
        getRecentTagsUseCase = MockGetRecentTagsUseCase(recentTags)
        saveTransactionWithRepeatUseCase = MockSaveTransactionWithRepeatUseCase()
        recurringOccurrences = FakeRecurringOccurrencesRunner()
        featureTipEventReporter = MockFeatureTipEventReporter()
        accounts.send([Self.cash, Self.card])
        categories.send([
            SpendingCategory(id: "food", name: "Food", icon: "cart"),
            SpendingCategory(id: "salary", name: "Salary", icon: "briefcase", type: .income)
        ])
    }

    // MARK: - Public Methods

    /// Registers the Container keys the view models inject; `Container.shared.reset()` undoes it.
    @MainActor
    static func registerContainer(getTransactions: MockGetTransactionsUseCase? = nil) -> MockDraftStore {
        StorageKeyStubs.register()
        let drafts = MockDraftStore()
        let getTransactions = getTransactions ?? MockGetTransactionsUseCase()
        Container.shared.getTransactionsUseCase.register { getTransactions }
        Container.shared.getDraftsUseCase.register { MockGetDraftsUseCase(store: drafts) }
        let userDefaults = MockUserDefaultsStorage()
        Container.shared.userDefaultsStorage.register { userDefaults }
        return drafts
    }
}
