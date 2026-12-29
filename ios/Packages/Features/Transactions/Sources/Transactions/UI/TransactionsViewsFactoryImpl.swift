import AccountsApi
import Analytics
import AppReview
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
import FavoritesApi
import HelpApi
import RecurringApi
import SwiftUI
import TagsApi
import TransactionsApi
import WalletPaymentsApi

public protocol TransactionsViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var observeFavoritesUseCase: ObserveFavoritesUseCase { get }
    var saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var recordTagUsageUseCase: RecordTagUsageUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var tagsViewsFactory: TagsViewsFactory { get }
    var splitCategoryPicker: SplitCategoryPickerProviding { get }
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { get }
    var saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase { get }
    /// Builds the Repeat sheet; without it the form offers no Repeat.
    var recurringViewsFactory: (any RecurringViewsFactory)? { get }
    var walletCardStore: any WalletCardStoring { get }
    var featureTipEvents: any FeatureTipEventReporting { get }
}

public final class TransactionsViewsFactoryImpl: TransactionsViewsFactory {
    // MARK: - Constructors

    public init(deps: TransactionsViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - TransactionsViewsFactory

    public func buildTransactionsListView() -> AnyView {
        buildTransactionsListView(categoryIds: nil)
    }

    public func buildTransactionsListView(
        categoryIds: Set<String>?,
        initialSelectedPeriod: SelectedPeriod? = nil
    ) -> AnyView {
        AnyView(TransactionsScreen(viewModel: TransactionsViewModel(
            deps: makeListDeps(),
            selectedCategoryIds: categoryIds,
            initialSelectedPeriod: initialSelectedPeriod
        )))
    }

    public func buildTransactionsListView(
        accountId: String
    ) -> AnyView {
        AnyView(TransactionsScreen(viewModel: TransactionsViewModel(
            deps: makeListDeps(),
            selectedAccountId: accountId
        )))
    }

    @MainActor
    public func buildAddTransactionView() -> TransactionFormViewResult {
        buildTransactionForm(mode: .create())
    }

    @MainActor
    public func buildEditTransactionView(transactionId: String) -> TransactionFormViewResult {
        buildTransactionForm(mode: .edit(transactionId: transactionId))
    }

    @MainActor
    public func buildEditDraftTransactionView(transactionId: String) -> TransactionFormViewResult {
        buildTransactionForm(mode: .editDraft(draftId: transactionId))
    }

    @MainActor
    public func buildCopyTransactionView(copyFromTransactionId: String) -> TransactionFormViewResult {
        buildTransactionForm(mode: .copy(transactionId: copyFromTransactionId))
    }

    @MainActor
    public func buildAddTransactionView(prefill: AddTransactionPrefill) -> TransactionFormViewResult {
        buildTransactionForm(mode: .create(prefill: prefill))
    }

    // MARK: - Private Variables

    private let deps: TransactionsViewsFactoryImplDeps
}

// MARK: - Private Methods

private extension TransactionsViewsFactoryImpl {
    func makeListDeps() -> TransactionsViewModelDepsImpl {
        TransactionsViewModelDepsImpl(
            getAccountsUseCase: deps.getAccountsUseCase,
            getCategoriesUseCase: deps.getCategoriesUseCase,
            getCurrenciesUseCase: deps.getCurrenciesUseCase,
            getRecurringRulesUseCase: deps.getRecurringRulesUseCase
        )
    }

    @MainActor
    func buildTransactionForm(mode: AddTransactionSheetViewModel.Mode) -> TransactionFormViewResult {
        let viewModel = AddTransactionSheetViewModel(
            deps: AddTransactionSheetViewModelDepsImpl(
                observeAccountsUseCase: deps.observeAccountsUseCase,
                observeCategoriesUseCase: deps.observeCategoriesUseCase,
                observeFavoritesUseCase: deps.observeFavoritesUseCase,
                saveFavoriteFromTransactionUseCase: deps.saveFavoriteFromTransactionUseCase,
                getRecentTagsUseCase: deps.getRecentTagsUseCase,
                recordTagUsageUseCase: deps.recordTagUsageUseCase,
                getTagsUseCase: deps.getTagsUseCase,
                getCurrenciesUseCase: deps.getCurrenciesUseCase,
                offersRepeat: deps.recurringViewsFactory != nil,
                saveTransactionWithRepeatUseCase: deps.saveTransactionWithRepeatUseCase,
                recurringOccurrences: deps.recurringOccurrences,
                walletCardStore: deps.walletCardStore,
                featureTipEvents: deps.featureTipEvents
            ),
            mode: mode
        )
        return TransactionFormViewResult(
            view: AnyView(
                AddTransactionSheet(
                    viewModel: viewModel,
                    tagsViewsFactory: deps.tagsViewsFactory,
                    recurringViewsFactory: deps.recurringViewsFactory,
                    categoryPicker: deps.splitCategoryPicker
                )
            ),
            context: viewModel
        )
    }
}

// MARK: - TransactionsViewModelDeps

private struct TransactionsViewModelDepsImpl: TransactionsViewModelDeps {
    let getAccountsUseCase: GetAccountsUseCase
    let getCategoriesUseCase: GetCategoriesUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let getRecurringRulesUseCase: GetRecurringRulesUseCase

    /// iOS deletes from a full swipe and offers no Undo.
    let restoreTransactionsUseCase: RestoreTransactionsUseCase? = nil

    // Registered in this module or in Core.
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

// MARK: - AddTransactionSheetViewModelDeps

private struct AddTransactionSheetViewModelDepsImpl: AddTransactionSheetViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let observeFavoritesUseCase: ObserveFavoritesUseCase
    let saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase
    let getRecentTagsUseCase: GetRecentTagsUseCase
    let recordTagUsageUseCase: RecordTagUsageUseCase
    let getTagsUseCase: GetTagsUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let offersRepeat: Bool
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase
    let recurringOccurrences: any RecurringOccurrencesRunning
    let walletCardStore: any WalletCardStoring
    let featureTipEvents: any FeatureTipEventReporting

    // Registered in this module or in Core.
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var createTransactionUseCase: CreateTransactionUseCase { Container.shared.createTransactionUseCase() }
    var updateTransactionUseCase: UpdateTransactionUseCase { Container.shared.updateTransactionUseCase() }
    var saveGroupTransactionUseCase: SaveGroupTransactionUseCase { Container.shared.saveGroupTransactionUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var confirmDraftUseCase: ConfirmDraftUseCase { Container.shared.confirmDraftUseCase() }
    var deleteDraftUseCase: DeleteDraftUseCase { Container.shared.deleteDraftUseCase() }
    var learnMerchantCategoryUseCase: LearnMerchantCategoryUseCase { Container.shared.learnMerchantCategoryUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appReviewService: AppReviewService { Container.shared.appReviewService() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
