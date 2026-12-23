import AccountsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import FavoritesApi
import HelpApi
import RecurringApi
import SwiftUI
import TagsApi
import TestSupport
import TransactionsApi
import WalletPaymentsApi
import XCTest
@testable import Transactions

@MainActor
final class TransactionsViewsFactoryImplTests: XCTestCase {
    var deps: TransactionsViewsFactoryImplDeps!
    var sut: TransactionsViewsFactoryImpl!
    var mockObserveCategories: MockObserveCategoriesUseCase!

    override func setUp() {
        super.setUp()
        StorageKeyStubs.register()
        mockObserveCategories = MockObserveCategoriesUseCase()
        deps = StubTransactionsViewsFactoryImplDeps(
            getAccountsUseCase: MockGetAccountsUseCase(),
            getCategoriesUseCase: MockGetCategoriesUseCase(),
            getCurrenciesUseCase: MockGetCurrenciesUseCase(),
            observeAccountsUseCase: MockObserveAccountsUseCase(),
            observeCategoriesUseCase: mockObserveCategories,
            observeFavoritesUseCase: MockObserveFavoritesUseCase(),
            saveFavoriteFromTransactionUseCase: MockSaveFavoriteFromTransactionUseCase(),
            getRecentTagsUseCase: MockGetRecentTagsUseCase(),
            recordTagUsageUseCase: MockRecordTagUsageUseCase(),
            getTagsUseCase: MockGetTagsUseCase(),
            tagsViewsFactory: MockTagsViewsFactory()
        )
        sut = TransactionsViewsFactoryImpl(deps: deps)
    }

    override func tearDown() {
        sut = nil
        deps = nil
        mockObserveCategories = nil
        super.tearDown()
    }

    private func categoryIcon(from state: AddTransactionSheetViewModel.State) -> String? {
        switch state.amountType {
        case .expense(_, let category), .income(_, let category):
            if case .loaded(let icon, _, _) = category {
                return icon
            }
        case .transfer:
            break
        }
        return nil
    }

    func testBuildAddTransactionView_PrefillWithTypeAndCategory_KeepsCategory() async throws {
        mockObserveCategories.send([
            SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cart")
        ])

        let result = sut.buildAddTransactionView(
            prefill: AddTransactionPrefill(
                categoryId: "food",
                type: .expense,
                fromAmount: 4.5
            )
        )

        let context = try XCTUnwrap(result.context as? AddTransactionSheetViewModel)
        start(context)
        await waitUntil { !context.isLoading }
        XCTAssertEqual(
            categoryIcon(from: context.state),
            "cart" as String?,
            "Category selected in the favorite prefill must survive prefill application"
        )
    }

    func testBuildAddTransactionView_PrefillFromIncomeFavorite_AppliesAmountToFormAmount() async throws {
        // Mirrors the prefill FavoritesRouterModifier builds when an income favorite is tapped.
        let prefill = AddTransactionPrefill(
            fromAccountId: "account-1",
            categoryId: "food",
            type: .income,
            fromAmount: 3200
        )

        let result = sut.buildAddTransactionView(prefill: prefill)

        let context = try XCTUnwrap(result.context as? AddTransactionSheetViewModel)
        start(context)
        await waitUntil { !context.isLoading }
        XCTAssertEqual(context.currentTransactionType, .income)
        let fromAmount = context.state.amountType
        if case .income(let amount, _) = fromAmount {
            XCTAssertEqual(amount.value, "3200", "Income favorite amount must land in the form's fromAmount")
        } else {
            XCTFail("Expected income amount type")
        }
    }
}

final class StubTransactionsViewsFactoryImplDeps: TransactionsViewsFactoryImplDeps {
    let getAccountsUseCase: GetAccountsUseCase
    let getCategoriesUseCase: GetCategoriesUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let observeFavoritesUseCase: ObserveFavoritesUseCase
    let saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase
    let getRecentTagsUseCase: GetRecentTagsUseCase
    let recordTagUsageUseCase: RecordTagUsageUseCase
    let getTagsUseCase: GetTagsUseCase
    let tagsViewsFactory: TagsViewsFactory
    let splitCategoryPicker: SplitCategoryPickerProviding = StubSplitCategoryPicker()
    let recurringOccurrences: any RecurringOccurrencesRunning
    let getRecurringRulesUseCase: GetRecurringRulesUseCase = MockGetRecurringRulesUseCase()
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase
    let recurringViewsFactory: any RecurringViewsFactory = StubRecurringViewsFactory()
    let walletCardStore: any WalletCardStoring = FakeWalletCardStore()
    let featureTipEvents: any FeatureTipEventReporting

    @MainActor
    init(
        getAccountsUseCase: GetAccountsUseCase,
        getCategoriesUseCase: GetCategoriesUseCase,
        getCurrenciesUseCase: GetCurrenciesUseCase,
        observeAccountsUseCase: ObserveAccountsUseCase,
        observeCategoriesUseCase: ObserveCategoriesUseCase,
        observeFavoritesUseCase: ObserveFavoritesUseCase,
        saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase,
        getRecentTagsUseCase: GetRecentTagsUseCase,
        recordTagUsageUseCase: RecordTagUsageUseCase,
        getTagsUseCase: GetTagsUseCase,
        tagsViewsFactory: TagsViewsFactory
    ) {
        self.getAccountsUseCase = getAccountsUseCase
        self.getCategoriesUseCase = getCategoriesUseCase
        self.getCurrenciesUseCase = getCurrenciesUseCase
        self.observeAccountsUseCase = observeAccountsUseCase
        self.observeCategoriesUseCase = observeCategoriesUseCase
        self.observeFavoritesUseCase = observeFavoritesUseCase
        self.saveFavoriteFromTransactionUseCase = saveFavoriteFromTransactionUseCase
        self.getRecentTagsUseCase = getRecentTagsUseCase
        self.recordTagUsageUseCase = recordTagUsageUseCase
        self.getTagsUseCase = getTagsUseCase
        self.tagsViewsFactory = tagsViewsFactory
        recurringOccurrences = FakeRecurringOccurrencesRunner()
        saveTransactionWithRepeatUseCase = MockSaveTransactionWithRepeatUseCase()
        featureTipEvents = MockFeatureTipEventReporter()
    }
}

private struct StubRecurringViewsFactory: RecurringViewsFactory {
    func buildRecurringRulesView() -> AnyView { AnyView(EmptyView()) }

    func buildRecurringRuleFormView(ruleId: String?) -> RecurringRuleFormViewResult {
        preconditionFailure("the transaction form doesn't build the rule form")
    }

    func buildRepeatSheet(
        settings: RepeatSettings?,
        startDate: Date,
        onApply: @escaping (RepeatSettings?) -> Void
    ) -> AnyView {
        AnyView(EmptyView())
    }
}

private struct StubSplitCategoryPicker: SplitCategoryPickerProviding {
    func categoryPicker(type: CategoryType, onSelect: @escaping (String) -> Void) -> AnyView {
        AnyView(EmptyView())
    }
}
