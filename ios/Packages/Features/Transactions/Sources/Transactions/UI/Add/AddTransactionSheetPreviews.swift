#if DEBUG
import AccountsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
import FavoritesApi
import HelpApi
import PreviewMocks
import RecurringApi
import SwiftUI
import TagsApi
import TransactionsApi
import WalletPaymentsApi

#Preview("Expense") {
    SheetPreview(prefill: AddTransactionPrefill(categoryId: PreviewData.foodCategory.id, fromAmount: 12.5))
}

#Preview("Transfer") {
    SheetPreview(
        prefill: AddTransactionPrefill(
            fromAccountId: PreviewData.checkingAccount.id,
            toAccountId: PreviewData.savingsAccount.id,
            type: .transfer,
            fromAmount: 100
        )
    )
}

#Preview("Split") {
    SheetPreview(prefill: AddTransactionPrefill(fromAmount: 120), splits: true)
}

private struct SheetPreview: View {
    // MARK: - Constructors

    init(
        prefill: AddTransactionPrefill,
        splits: Bool = false
    ) {
        Container.shared.userDefaultsStorage.register { MockUserDefaultsStorage(defaultCurrencyId: "USD") }
        Container.shared.getTransactionsUseCase.register { PreviewGetTransactionsUseCase() }
        Container.shared.createTransactionUseCase.register { PreviewCreateTransactionUseCase() }
        Container.shared.updateTransactionUseCase.register { PreviewUpdateTransactionUseCase() }
        viewModel = AddTransactionSheetViewModel(
            deps: PreviewAddTransactionSheetDeps(
                observeAccountsUseCase: PreviewObserveAccountsUseCase(PreviewData.accounts),
                observeCategoriesUseCase: PreviewObserveCategoriesUseCase(PreviewData.categories),
                observeFavoritesUseCase: PreviewObserveFavoritesUseCase(previewFavorites),
                saveFavoriteFromTransactionUseCase: PreviewSaveFavoriteUseCase(),
                getRecentTagsUseCase: PreviewGetRecentTagsUseCase(["groceries", "transport"]),
                recordTagUsageUseCase: PreviewRecordTagUsageUseCase(),
                getTagsUseCase: PreviewGetTagsUseCase([]),
                getCurrenciesUseCase: MockGetCurrenciesUseCase(currencies: PreviewData.currencies),
                recurringOccurrences: PreviewRecurringServices(),
                featureTipEvents: PreviewFeatureTipEvents()
            ),
            mode: .create(prefill: prefill)
        )
        if splits { viewModel.beginSplit() }
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            AddTransactionSheet(
                viewModel: viewModel,
                tagsViewsFactory: PreviewTagsViewsFactory(),
                recurringViewsFactory: PreviewRecurringViewsFactory(),
                categoryPicker: PreviewSplitCategoryPicker()
            )
        }
    }

    // MARK: - Private Variables

    private let viewModel: AddTransactionSheetViewModel
}

// MARK: - Dependencies

private final class PreviewObserveAccountsUseCase: ObserveAccountsUseCase {
    private let accounts: [Account]
    init(_ accounts: [Account]) { self.accounts = accounts }
    func execute() -> AnyPublisher<[Account], Never> {
        Just(accounts).eraseToAnyPublisher()
    }
}

private final class PreviewObserveCategoriesUseCase: ObserveCategoriesUseCase {
    private let categories: [SpendingCategory]
    init(_ categories: [SpendingCategory]) { self.categories = categories }
    func execute() -> AnyPublisher<[SpendingCategory], Never> {
        Just(categories).eraseToAnyPublisher()
    }
}

private final class PreviewObserveFavoritesUseCase: ObserveFavoritesUseCase {
    private let favorites: [Favorite]
    init(_ favorites: [Favorite]) { self.favorites = favorites }
    func execute() -> AnyPublisher<[Favorite], Never> {
        Just(favorites).eraseToAnyPublisher()
    }
}

private final class PreviewSaveFavoriteUseCase: SaveFavoriteFromTransactionUseCase {
    func execute(
        transaction: CoreDomain.Transaction,
        target: FavoriteSaveTarget
    ) async throws {}
}

private final class PreviewGetTransactionsUseCase: GetTransactionsUseCase {
    func execute(predicates: [TransactionPredicate]) async throws -> [CoreDomain.Transaction] { [] }
    func execute(ids: [String]) async throws -> [CoreDomain.Transaction] { [] }
}

private final class PreviewCreateTransactionUseCase: CreateTransactionUseCase {
    func execute(transaction: CoreDomain.Transaction) async throws {}
}

private final class PreviewUpdateTransactionUseCase: UpdateTransactionUseCase {
    func execute(transaction: CoreDomain.Transaction) async throws {}
}

private final class PreviewGetRecentTagsUseCase: GetRecentTagsUseCase {
    private let tags: [String]
    init(_ tags: [String]) { self.tags = tags }
    func execute() -> [String] { tags }
}

private final class PreviewRecordTagUsageUseCase: RecordTagUsageUseCase {
    func execute(tags: [String]) {}
}

private final class PreviewGetTagsUseCase: GetTagsUseCase {
    private let tags: [String]
    init(_ tags: [String]) { self.tags = tags }
    func execute() async throws -> [TagUsage] { tags.map { TagUsage(name: $0, count: 1) } }
}

private final class PreviewTagsViewsFactory: TagsViewsFactory {
    func buildTagsPickerSheet(selectedTags: Binding<[String]>) -> AnyView {
        AnyView(Text("Tags"))
    }
    func buildTagsManagementView() -> AnyView {
        AnyView(Text("Tags"))
    }
}

private struct PreviewSplitCategoryPicker: SplitCategoryPickerProviding {
    func categoryPicker(type: CategoryType, onSelect: @escaping (String) -> Void) -> AnyView {
        AnyView(Text("Categories"))
    }
}

private let previewFavorites: [Favorite] = [
    Favorite(
        type: .expense,
        amount: 12,
        accountId: PreviewData.checkingAccount.id,
        categoryId: PreviewData.foodCategory.id,
        description: "Lunch",
        order: 0
    )
]

private struct PreviewSaveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase {
    func execute(
        transaction: CoreDomain.Transaction,
        repeat settings: RepeatSettings,
        origin: RepeatOrigin
    ) async throws -> SaveTransactionWithRepeatResult {
        SaveTransactionWithRepeatResult(transaction: transaction, repeatOutcome: .notApplicable)
    }
}

private struct PreviewRecurringViewsFactory: RecurringViewsFactory {
    func buildRecurringRulesView() -> AnyView { AnyView(EmptyView()) }

    func buildRecurringRuleFormView(ruleId: String?) -> RecurringRuleFormViewResult {
        RecurringRuleFormViewResult(view: AnyView(EmptyView()), context: PreviewRecurringRuleFormContext())
    }

    func buildRepeatSheet(
        settings: RepeatSettings?,
        startDate: Date,
        onApply: @escaping (RepeatSettings?) -> Void
    ) -> AnyView {
        AnyView(Text("Repeat"))
    }
}

@MainActor
private final class PreviewRecurringRuleFormContext: RecurringRuleFormContext {
    var categoryType: CategoryType { .expense }
    func setAccount(accountId: String) {}
    func setCategory(categoryId: String) {}
}

@MainActor
private final class PreviewRecurringServices: RecurringOccurrencesRunning {
    var runCompletedPublisher: AnyPublisher<RecurringOccurrencesReport, Never> { Empty().eraseToAnyPublisher() }
    func start() {}
    func runNow() async -> RecurringOccurrencesReport { RecurringOccurrencesReport() }
}

private struct PreviewAddTransactionSheetDeps: AddTransactionSheetViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let observeFavoritesUseCase: ObserveFavoritesUseCase
    let saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase
    let getRecentTagsUseCase: GetRecentTagsUseCase
    let recordTagUsageUseCase: RecordTagUsageUseCase
    let getTagsUseCase: GetTagsUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase = PreviewSaveTransactionWithRepeatUseCase()
    let recurringOccurrences: any RecurringOccurrencesRunning
    let walletCardStore: any WalletCardStoring = PreviewWalletCardStore()
    let featureTipEvents: any FeatureTipEventReporting
}

@MainActor
private final class PreviewFeatureTipEvents: FeatureTipEventReporting {
    func report(_ event: FeatureTipEvent) {}
}

private final class PreviewWalletCardStore: WalletCardStoring, @unchecked Sendable {
    func cards() -> [WalletCard] { [] }
    func record(cardName: String) {}
    func assign(
        accountId: String?,
        toCard cardName: String
    ) {}
    func assignedAccountId(
        forCard cardName: String,
        existingAccountIds: Set<String>
    ) -> String? { nil }
}
#endif
