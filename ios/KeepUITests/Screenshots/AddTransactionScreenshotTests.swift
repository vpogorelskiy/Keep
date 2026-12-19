import CoreUI
import XCTest

/// Add Transaction sheet (B4). States match the Penpot boards on page "Add Transaction".
final class AddTransactionScreenshotTests: BaseScreenshotTest {
    func test_default() {
        openForm()
        enterAmountOnKeypad("12.50")
        selectCategoryInForm(categoryName: Constants.category, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        _ = waitFor(UITestIdentifiers.Transactions.splitButton)
        capture("Default")
    }

    func test_noCategory() {
        openForm()
        enterAmountOnKeypad("12.50")
        capture("No Category")
    }

    /// The header's ↻ next to the date while Repeat is off.
    func test_repeatOff() {
        openForm()
        enterAmountOnKeypad("12.50")
        selectCategoryInForm(categoryName: Constants.category, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        _ = waitFor(UITestIdentifiers.Transactions.repeatButton)
        capture("Repeat Off")
    }

    /// The header after ✓ on the Repeat sheet: ↻ Monthly in the accent color.
    func test_repeatOn() {
        openForm()
        enterAmountOnKeypad("12.50")
        selectCategoryInForm(categoryName: Constants.category, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.repeatButton)
        tapElement(UITestIdentifiers.Repeat.confirmButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Repeat.confirmButton))
        capture("Repeat On")
    }

    /// The note field over the dimmed sheet (`NoteInputOverlay`).
    func test_note() {
        openNote()
        capture("Note")
    }

    func test_transfer() {
        openForm()
        selectTransactionType(UITestTransactionTypeTitle.transfer)
        // The From account defaults to the last used one; pick both so the currencies differ.
        selectAccountInForm(accountName: Constants.fromAccount, accountRowIdentifier: UITestIdentifiers.Transactions.accountRow)
        selectAccountInForm(accountName: Constants.toAccount, accountRowIdentifier: UITestIdentifiers.Transactions.toAccountRow)
        enterAmountOnKeypad("100")
        _ = waitFor(UITestIdentifiers.Transactions.exchangeRate)
        capture("Transfer")
    }
}

// MARK: - Private Methods

private extension AddTransactionScreenshotTests {
    func openNote() {
        openForm()
        tapElement(UITestIdentifiers.Transactions.noteRow)
        _ = waitFor(UITestIdentifiers.Transactions.notesField)
    }

    func openForm() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "demo"
    static let category = "Food"
    /// USD and EUR accounts in `demo`, so the To card shows the exchange rate.
    static let fromAccount = "Everyday Card"
    static let toAccount = "Euro Savings"
}
