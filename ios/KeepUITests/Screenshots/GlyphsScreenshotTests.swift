import CoreUI
import XCTest

/// Phosphor glyphs in app chrome (ADR 0051): the tab bar and the main screens, each also at the
/// largest accessibility text size ("AX"). Compare with the Penpot page "Phosphor" and "Icons — SF vs Phosphor".
final class GlyphsScreenshotTests: BaseScreenshotTest {
    func test_transactions() {
        openTransactions()
        capture("Transactions")
    }

    func test_transactionsAX() {
        openTransactions(extraArguments: Constants.largestTextArguments)
        capture("Transactions AX")
    }

    func test_addTransaction() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
        enterAmountOnKeypad("12.50")
        _ = waitFor(UITestIdentifiers.Transactions.splitButton)
        capture("Add Transaction")
    }

    func test_budget() {
        launch(fixture: Constants.budgetFixture)
        tapTab(UITestIdentifiers.TabBar.budget)
        _ = waitFor(UITestIdentifiers.Budget.linesList, timeout: 15)
        capture("Budget")
    }

    func test_overview() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        _ = waitFor(UITestIdentifiers.Overview.list)
        capture("Overview")
    }

    func test_home() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.home)
        _ = waitFor(UITestIdentifiers.Home.monthCard, timeout: 15)
        _ = waitFor(UITestIdentifiers.Home.allFavoritesButton, timeout: 15)
        capture("Home")
    }

    func test_settings() {
        launch()
        openSettings()
        _ = waitFor(UITestIdentifiers.Settings.headerCard)
        capture("Settings")
    }

    func test_settingsAX() {
        launch(extraArguments: Constants.largestTextArguments)
        openSettings()
        _ = waitFor(UITestIdentifiers.Settings.headerCard)
        capture("Settings AX")
    }

    // MARK: - Constants

    private enum Constants {
        static let fixture = "demo"
        static let budgetFixture = "budget"
        static let largestTextArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    }
}

// MARK: - Private Methods

private extension GlyphsScreenshotTests {
    func openTransactions(extraArguments: [String] = []) {
        launch(fixture: Constants.fixture, extraArguments: extraArguments)
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.list, timeout: 15)
    }
}
