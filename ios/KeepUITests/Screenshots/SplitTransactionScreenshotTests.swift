import CoreUI
import XCTest

/// Split Transaction (B5): the Add Transaction sheet in split mode and its short sheets. States match
/// the Penpot boards on page "Split Transaction".
final class SplitTransactionScreenshotTests: BaseScreenshotTest {
    func test_receiptTotal() {
        openForm()
        tapElement(UITestIdentifiers.Transactions.splitButton)
        enterAmountOnKeypad("120")
        capture("Receipt Total")
    }

    func test_addCategory() {
        openSplitWithCategory(amount: "120")
        enterAmountOnKeypad("18")
        capture("Add Category")
    }

    func test_default() {
        openSplitWithCategory(amount: "120")
        enterAmountOnKeypad("62.40")
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)
        _ = waitFor(UITestIdentifiers.Split.assignRemainingRow)
        capture("Default")
    }

    func test_overTotal() {
        openSplitWithCategory(amount: "120")
        enterAmountOnKeypad("130")
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)
        _ = waitFor(UITestIdentifiers.Split.overRow)
        capture("Over Total")
    }

    func test_addCategoryOverTotal() {
        openSplitWithCategory(amount: "120")
        enterAmountOnKeypad("130")
        capture("Add Category, Over Total")
    }

    /// A saved split opened from its list row: every part as a row, fully assigned. It is loaded by
    /// `groupId`; there is no parent record.
    func test_editSaved() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.savedSplitTotal), timeout: 15)
        tapElement(UITestIdentifiers.Transactions.row(amount: Constants.savedSplitTotal))
        _ = waitFor(UITestIdentifiers.Split.totalCard)
        capture("Edit Saved")
    }
}

// MARK: - Private Methods

private extension SplitTransactionScreenshotTests {
    func openForm() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
    }

    /// Amount and category on Add Transaction, then split: opens Add Category for that category.
    func openSplitWithCategory(amount: String) {
        openForm()
        enterAmountOnKeypad(amount)
        selectCategoryInForm(categoryName: Constants.category, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.splitButton)
        _ = waitFor(UITestIdentifiers.Split.sheetAmount)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "demo"
    static let category = "Food"
    /// The demo "Weekly shopping" split: 54.20 + 18.90 + 24.00.
    static let savedSplitTotal = "97.1"
}
