import AccountsApi
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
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
    var recurringViewsFactory: any RecurringViewsFactory { get }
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
        let deps = deps
        return AnyView(TransactionsScreen(viewModel: TransactionsViewModel(
            selectedCategoryIds: categoryIds,
            initialSelectedPeriod: initialSelectedPeriod,
            getCategoriesUseCase: deps.getCategoriesUseCase,
            getAccountsUseCase: deps.getAccountsUseCase,
            getCurrenciesUseCase: deps.getCurrenciesUseCase,
            getRecurringRulesUseCase: deps.getRecurringRulesUseCase
        )))
    }

    public func buildTransactionsListView(
        accountId: String
    ) -> AnyView {
        let deps = deps
        return AnyView(TransactionsScreen(viewModel: TransactionsViewModel(
            selectedAccountId: accountId,
            getCategoriesUseCase: deps.getCategoriesUseCase,
            getAccountsUseCase: deps.getAccountsUseCase,
            getCurrenciesUseCase: deps.getCurrenciesUseCase,
            getRecurringRulesUseCase: deps.getRecurringRulesUseCase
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

    // MARK: - Private Methods

    @MainActor
    private func buildTransactionForm(mode: AddTransactionSheetViewModel.Mode) -> TransactionFormViewResult {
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
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase
    let recurringOccurrences: any RecurringOccurrencesRunning
    let walletCardStore: any WalletCardStoring
    let featureTipEvents: any FeatureTipEventReporting
}
