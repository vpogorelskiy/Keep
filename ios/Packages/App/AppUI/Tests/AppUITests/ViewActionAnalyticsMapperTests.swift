import AccountsApi
import Analytics
import BudgetsApi
import CoreUI
import FavoritesApi
import OverviewApi
import RecurringApi
import TransactionsApi
import XCTest
@testable import AppUI

final class ViewActionAnalyticsMapperTests: XCTestCase {
    // MARK: - TransactionsNavigationActions

    func testEditTransaction() {
        let event = ViewActionAnalyticsMapper.event(for: TransactionsNavigationActions.editTransaction(id: "123"))
        XCTAssertEqual(event?.name, "transaction_edit_tapped")
    }

    func testCopyTransaction() {
        let event = ViewActionAnalyticsMapper.event(for: TransactionsNavigationActions.copyTransaction(id: "123"))
        XCTAssertEqual(event?.name, "transaction_copy_tapped")
    }

    func testAddFavoriteFromTransaction() {
        let event = ViewActionAnalyticsMapper.event(for: TransactionsNavigationActions.addFavorite(transactionId: "123"))
        XCTAssertEqual(event?.name, "favorite_add_tapped")
    }

    func testEditGroupTransaction_isNil() {
        let event = ViewActionAnalyticsMapper.event(for: TransactionsNavigationActions.editGroupTransaction(id: "123"))
        XCTAssertNil(event)
    }

    func testEditDraft_isNil() {
        let event = ViewActionAnalyticsMapper.event(for: TransactionsNavigationActions.editDraft(id: "123"))
        XCTAssertNil(event)
    }

    // MARK: - Recurring rules

    func testRecurringActions_areNotTracked() {
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: RecurringRulesActions.addRule))
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: RecurringRulesActions.editRule(id: "rule-1")))
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: RecurringRuleFormActions.selectAccount))
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: RecurringRuleFormActions.selectCategory(categoryType: .expense)))
    }

    // MARK: - SplitTransactionActions

    func testRequestSplit() {
        let event = ViewActionAnalyticsMapper.event(for: SplitTransactionActions.requestSplit)
        XCTAssertEqual(event?.name, AnalyticsEvent.transactionGroupAddTapped.name)
    }

    // MARK: - FavoritesActions

    func testFavoritesAddTransaction() {
        let event = ViewActionAnalyticsMapper.event(for: FavoritesActions.addTransaction)
        XCTAssertEqual(event?.name, "transaction_add_tapped")
        XCTAssertEqual(event?.parameters["entry_point"], "fab")
    }

    func testFavoritesAddFavorite() {
        let event = ViewActionAnalyticsMapper.event(for: FavoritesActions.addFavorite)
        XCTAssertEqual(event?.name, "favorite_add_tapped")
    }

    func testFavoritesTapFavorite_isNil() {
        let event = ViewActionAnalyticsMapper.event(for: FavoritesActions.tapFavorite(id: "1"))
        XCTAssertNil(event)
    }

    // MARK: - OverviewActions

    func testCategoryTapped_withChildren() {
        let event = ViewActionAnalyticsMapper.event(for: OverviewActions.tapCategory(
            category: .init(id: "1", name: "Food", type: .expense),
            hasChildren: true,
            selectedPeriod: .month(1, year: 2026)
        ))
        XCTAssertEqual(event?.name, "category_tapped")
        XCTAssertEqual(event?.parameters["has_children"], "true")
    }

    func testCategoryTapped_noChildren() {
        let event = ViewActionAnalyticsMapper.event(for: OverviewActions.tapCategory(
            category: .init(id: "1", name: "Food", type: .expense),
            hasChildren: false,
            selectedPeriod: .month(1, year: 2026)
        ))
        XCTAssertEqual(event?.parameters["has_children"], "false")
    }

    func testShowCategoryTransactions_isNotTracked() {
        let event = ViewActionAnalyticsMapper.event(for: OverviewActions.showCategoryTransactions(
            categoryIds: ["1", "2"],
            title: "Food",
            selectedPeriod: .month(1, year: 2026)
        ))
        XCTAssertNil(event)
    }

    // MARK: - AccountsActions

    func testSelectAccount() {
        let event = ViewActionAnalyticsMapper.event(for: AccountsActions.selectAccount(id: "abc"))
        XCTAssertEqual(event?.name, "account_selected")
    }

    func testAddAccount_isNil() {
        let event = ViewActionAnalyticsMapper.event(for: AccountsActions.addAccount)
        XCTAssertNil(event)
    }

    // MARK: - Home navigation

    func testHomeNavigationSendsNoEventOfItsOwn() {
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: FavoritesActions.showAllFavorites))
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: AccountsActions.showAccounts))
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: BudgetsActions.openBudget))
    }

    func testHomePlanYourMonthIsCreatePlan() {
        XCTAssertEqual(ViewActionAnalyticsMapper.event(for: BudgetsActions.createPlan)?.name, "budget_create_plan_tapped")
    }

    // MARK: - Unmapped actions return nil

    func testUnmappedAction_isNil() {
        struct UnknownAction: ViewAction {
            var id: String { "unknown" }
        }
        XCTAssertNil(ViewActionAnalyticsMapper.event(for: UnknownAction()))
    }
}
