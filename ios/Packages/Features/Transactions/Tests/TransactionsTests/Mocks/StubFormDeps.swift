import AccountsApi
import Analytics
import AppReview
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FavoritesApi
import Foundation
import HelpApi
import RecurringApi
import TagsApi
import TransactionsApi
import WalletPaymentsApi
@testable import Transactions

/// Everything the Add Transaction sheet's view models need, with two accounts and two categories.
///
/// The mocks are shared by the copies of the struct; a test replaces a service by setting its use case.
struct StubFormDeps: AddTransactionSheetViewModelDeps {
    // MARK: - Public Variables

    let accounts = MockObserveAccountsUseCase()
    let categories = MockObserveCategoriesUseCase()
    let currencies = MockGetCurrenciesUseCase()
    let saveFavorite = MockSaveFavoriteFromTransactionUseCase()
    let recordTagUsage = MockRecordTagUsageUseCase()
    let getTransactions: MockGetTransactionsUseCase
    let createTransaction: MockCreateTransactionUseCase
    let updateTransaction: MockUpdateTransactionUseCase
    let saveGroup: MockSaveGroupTransactionUseCase
    let saveWithRepeat: MockSaveTransactionWithRepeatUseCase
    let runner: FakeRecurringOccurrencesRunner
    let drafts: MockDraftStore
    let learnMerchantCategory = FakeLearnMerchantCategoryUseCase()
    let walletCards = FakeWalletCardStore()
    var userDefaults = MockUserDefaultsStorage()
    let featureTipEventReporter: MockFeatureTipEventReporter

    var observeAccountsUseCase: ObserveAccountsUseCase
    var observeCategoriesUseCase: ObserveCategoriesUseCase
    var observeFavoritesUseCase: ObserveFavoritesUseCase = MockObserveFavoritesUseCase()
    var saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase
    var getRecentTagsUseCase: GetRecentTagsUseCase
    var recordTagUsageUseCase: RecordTagUsageUseCase
    var getTagsUseCase: GetTagsUseCase = MockGetTagsUseCase()
    var getCurrenciesUseCase: GetCurrenciesUseCase
    var getTransactionsUseCase: GetTransactionsUseCase
    var createTransactionUseCase: CreateTransactionUseCase
    var updateTransactionUseCase: UpdateTransactionUseCase
    var saveGroupTransactionUseCase: SaveGroupTransactionUseCase
    var offersRepeat = true
    var saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase { saveWithRepeat }
    var recurringOccurrences: any RecurringOccurrencesRunning { runner }
    var getDraftsUseCase: GetDraftsUseCase { MockGetDraftsUseCase(store: drafts) }
    var confirmDraftUseCase: ConfirmDraftUseCase { MockConfirmDraftUseCase(store: drafts) }
    var deleteDraftUseCase: DeleteDraftUseCase { MockDeleteDraftUseCase(store: drafts) }
    var learnMerchantCategoryUseCase: LearnMerchantCategoryUseCase { learnMerchantCategory }
    var walletCardStore: any WalletCardStoring { walletCards }
    var userDefaultsStorage: UserDefaultsStorageProtocol { userDefaults }
    var featureTipEvents: any FeatureTipEventReporting { featureTipEventReporter }
    let appDateFormatter: AppDateFormatter
    let appReviewService: AppReviewService
    var analytics: any AnalyticsService = RecurringAnalyticsRecorder()

    static let cash = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD", icon: "banknote", color: "#FF0000")
    static let card = Account(id: "card", name: "Card", type: .cash, currencyCode: "EUR", icon: "creditcard", color: "#00FF00")

    // MARK: - Constructors

    @MainActor
    init(recentTags: [String] = []) {
        getTransactions = MockGetTransactionsUseCase()
        createTransaction = MockCreateTransactionUseCase()
        updateTransaction = MockUpdateTransactionUseCase()
        saveGroup = MockSaveGroupTransactionUseCase()
        saveWithRepeat = MockSaveTransactionWithRepeatUseCase()
        runner = FakeRecurringOccurrencesRunner()
        drafts = MockDraftStore()
        featureTipEventReporter = MockFeatureTipEventReporter()
        observeAccountsUseCase = accounts
        observeCategoriesUseCase = categories
        saveFavoriteFromTransactionUseCase = saveFavorite
        getRecentTagsUseCase = MockGetRecentTagsUseCase(recentTags)
        recordTagUsageUseCase = recordTagUsage
        getCurrenciesUseCase = currencies
        getTransactionsUseCase = getTransactions
        createTransactionUseCase = createTransaction
        updateTransactionUseCase = updateTransaction
        saveGroupTransactionUseCase = saveGroup
        appDateFormatter = AppDateFormatter(storage: userDefaults, locale: Locale(identifier: "en_US"))
        appReviewService = AppReviewService(userDefaultsStorage: userDefaults)
        accounts.send([Self.cash, Self.card])
        categories.send([
            SpendingCategory(id: "food", name: "Food", icon: "cart"),
            SpendingCategory(id: "salary", name: "Salary", icon: "briefcase", type: .income)
        ])
    }
}
