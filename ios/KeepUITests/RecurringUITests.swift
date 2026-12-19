import CoreUI
import XCTest

/// Settings › Manage › Recurring and New / Edit Recurring. What the list and the form
/// compute (order, Ended, validation, scope) is unit-tested; these check navigation and wiring.
final class RecurringUITests: BaseUITest {
    // MARK: - Public Variables

    override var launchFixture: String? {
        Self.testsWithARule.contains(testMethodName) ? UITestFixture.recurring : UITestFixture.base
    }

    func testEmptyListShowsTheEmptyState() {
        openRecurring()
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.emptyState).exists)
        XCTAssertTrue(element(UITestIdentifiers.Recurring.addButton).exists)
    }

    func testNewRecurringViaAddButton() {
        openRecurring()
        tapElement(UITestIdentifiers.Recurring.addButton)

        let nameField = waitFor(UITestIdentifiers.Recurring.nameField)
        nameField.tap()
        nameField.typeText(Constants.newName)
        tapElement(UITestIdentifiers.Recurring.amountRow)
        _ = waitFor(UITestIdentifiers.AmountSheet.amount)
        enterAmountOnKeypad("19.99")
        tapElement(UITestIdentifiers.AmountSheet.confirmButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.AmountSheet.amount))
        selectAccountInForm(
            accountName: UITestFixtureData.savingsAccount,
            accountRowIdentifier: UITestIdentifiers.Recurring.accountRow
        )
        selectCategoryInForm(
            categoryName: UITestFixtureData.billsCategory,
            categoryRowIdentifier: UITestIdentifiers.Recurring.categoryRow
        )
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.accountRow).label.contains(UITestFixtureData.savingsAccount))

        tapElement(UITestIdentifiers.Recurring.formConfirmButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.row(name: Constants.newName)).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Recurring.emptyState, timeout: 1))
    }

    /// A draft rule's account can be cleared: Any account, the amount goes and its row is disabled.
    func testClearingTheAccountSavesAnAnyAccountRule() {
        openRecurring()
        tapElement(UITestIdentifiers.Recurring.addButton)
        let nameField = waitFor(UITestIdentifiers.Recurring.nameField)
        nameField.tap()
        nameField.typeText(Constants.anyAccountName)
        selectCategoryInForm(
            categoryName: UITestFixtureData.billsCategory,
            categoryRowIdentifier: UITestIdentifiers.Recurring.categoryRow
        )

        tapElement(UITestIdentifiers.Recurring.accountClearButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.accountFootnote).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.accountRow).label.contains(Constants.anyAccount))
        XCTAssertFalse(element(UITestIdentifiers.Recurring.amountRow).isEnabled, "no amount without an account")
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Recurring.accountClearButton, timeout: 1))
        tapElement(UITestIdentifiers.Recurring.formConfirmButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.row(name: Constants.anyAccountName)).exists)
    }

    func testEditingARuleRenamesItInTheList() {
        openRecurring()
        tapElement(UITestIdentifiers.Recurring.row(name: UITestFixtureData.recurringRule))

        let nameField = waitFor(UITestIdentifiers.Recurring.nameField)
        XCTAssertEqual(nameField.value as? String, UITestFixtureData.recurringRule, "Edit opens pre-filled")
        XCTAssertTrue(element(UITestIdentifiers.Recurring.deleteButton).exists)
        // A tap puts the cursor before the trailing-aligned text; a double tap selects the one-word name.
        nameField.doubleTap()
        nameField.typeText(Constants.editedName)
        XCTAssertEqual(nameField.value as? String, Constants.editedName)
        tapElement(UITestIdentifiers.Recurring.formConfirmButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.row(name: Constants.editedName)).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Recurring.row(name: UITestFixtureData.recurringRule), timeout: 2))
    }

    func testSwipeDeleteAsksThenRemovesTheRule() {
        openRecurring()
        waitFor(UITestIdentifiers.Recurring.row(name: UITestFixtureData.recurringRule)).swipeLeft()
        // Swipe actions don't carry their identifiers into the tree; find it by title in the list
        // (the Transactions tab underneath has its own rows).
        let deleteAction = element(UITestIdentifiers.Recurring.list).buttons[Constants.delete].firstMatch
        XCTAssertTrue(deleteAction.waitForExistence(timeout: 3), "No Delete after swiping the rule")
        deleteAction.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3), "No delete confirmation")
        XCTAssertTrue(alert.label.contains(UITestFixtureData.recurringRule), "Unexpected alert: \(alert.label)")
        alert.buttons[Constants.delete].tap()

        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.emptyState).exists)
    }

    /// Any number of rules: with one already there, `+` still opens New Recurring.
    func testWithARule_AddOpensNewRecurring() {
        openRecurring()
        _ = waitFor(UITestIdentifiers.Recurring.row(name: UITestFixtureData.recurringRule))
        tapElement(UITestIdentifiers.Recurring.addButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.nameField).exists)
    }

    // MARK: - Private Variables

    private static let testsWithARule: Set<String> = [
        "testEditingARuleRenamesItInTheList",
        "testSwipeDeleteAsksThenRemovesTheRule",
        "testWithARule_AddOpensNewRecurring"
    ]
}

// MARK: - Private Methods

private extension RecurringUITests {
    func openRecurring() {
        openSettingsDestination(UITestIdentifiers.Settings.recurringRow)
        assertNavigationBarTitle(Constants.listTitle)
    }
}

// MARK: - Constants

private enum Constants {
    static let listTitle = "Recurring"
    static let newName = "Streaming"
    static let editedName = "Gym Plus"
    static let anyAccountName = "Groceries"
    /// `Strings.Recurring.formAnyAccount` in English.
    static let anyAccount = "Any account"
    static let delete = "Delete"
}
