import CoreUI
import XCTest

/// Accounts list in Settings. Also the example of a fixture-backed state.
final class AccountsScreenshotTests: BaseScreenshotTest {
    func test_empty() {
        launch()
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.addAccountRow)
        capture("Empty")
    }

    func test_populated() {
        launch(fixture: "demo")
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"), timeout: 15)
        _ = waitFor(UITestIdentifiers.Accounts.netWorthCard)
        capture("Populated")
    }

    func test_groupedByCurrency() {
        launch(fixture: "demo")
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"), timeout: 15)
        chooseAccountsGrouping(.currency, untilHeader: "EUR")
        capture("Grouped by Currency")
    }

    /// The default account's star after a name too long for the row: the name truncates, the star stays.
    /// The fixture's first account is the long-named default.
    func test_longDefaultName() {
        launch(fixture: Constants.longNameFixture)
        openLongNameAccounts()
        capture("Long Default Name")
    }

    /// As `test_longDefaultName`, at the largest accessibility text size.
    func test_longDefaultNameLargestText() {
        launch(fixture: Constants.longNameFixture, extraArguments: Constants.largestTextArguments)
        openLongNameAccounts()
        capture("Long Default Name — Largest Text")
    }

    /// The account picker (selection mode) from Add Transaction, with the default account's star.
    func test_accountPicker() {
        launch(fixture: "demo")
        openAddTransactionForm()
        tapElement(UITestIdentifiers.Transactions.accountRow)
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"), timeout: 15)
        _ = waitFor(UITestIdentifiers.Accounts.addAccountRow)
        capture("Account Picker")
    }

    func test_addAccount() {
        launch(fixture: "demo")
        openAddAccountForm()
        capture("Add Account")
    }

    func test_accountType() {
        launch(fixture: "demo")
        openAddAccountForm()
        tapElement(UITestIdentifiers.Accounts.typeRow)
        _ = waitFor(UITestIdentifiers.Accounts.typeOption("bankAccount"))
        capture("Account Type")
    }

    func test_editAccount() {
        launch(fixture: "demo")
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Euro Savings"), timeout: 15)
        tapElement(UITestIdentifiers.Accounts.row(name: "Euro Savings"))
        _ = waitFor(UITestIdentifiers.Accounts.deleteAccountButton)
        capture("Edit Account")
    }

    // MARK: - Constants

    private enum Constants {
        static let longName = "Family Everyday Spending Card With A Long Name"
        /// Accounts only; the first, the default, has `longName`.
        static let longNameFixture = "accounts-long-name"
        static let largestTextArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        /// What VoiceOver reads for the default account's star; part of the default row's label.
        static let defaultMarker = "Default account"
    }
}

// MARK: - Private Methods

private extension AccountsScreenshotTests {
    /// New account form with a name and the Bank account type, like the mockup.
    func openAddAccountForm() {
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"), timeout: 15)
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        let nameField = waitFor(UITestIdentifiers.Accounts.nameField)
        nameField.tap()
        nameField.typeText("Chase Checking")
        tapElement(UITestIdentifiers.Accounts.typeRow)
        tapElement(UITestIdentifiers.Accounts.typeOption("bankAccount"))
        _ = waitFor(UITestIdentifiers.Accounts.saveButton)
    }

    /// Opens the accounts list of the long-name fixture and scrolls to its default account. At the largest
    /// text sizes the rows start below the fold, and the lazy list only creates them once scrolled to.
    func openLongNameAccounts() {
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.netWorthCard, timeout: 15)
        let defaultRow = UITestIdentifiers.Accounts.row(name: Constants.longName)
        revealElement(defaultRow, in: UITestIdentifiers.Accounts.list)
        // The default is assigned once the accounts load, so its star may arrive a moment later.
        XCTAssertTrue(
            waitUntil { self.element(defaultRow).label.contains(Constants.defaultMarker) },
            "The long-named account isn't marked as the default"
        )
    }
}
