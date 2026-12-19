import CoreUI
import XCTest

final class AddTransactionUITests: BaseUITest {
    override var launchFixture: String? { UITestFixture.base }

    func testTypeSegmentSwitchesToTransfer() {
        openAddTransactionForm()
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.categoryRow).exists)
        selectTransactionType(UITestTransactionTypeTitle.transfer)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.toAccountRow).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.categoryRow, timeout: 2))
    }

    func testCategoryPickerRoundTrip() {
        openAddTransactionForm()
        selectCategoryInForm(
            categoryName: UITestFixtureData.billsCategory,
            categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow
        )
        XCTAssertTrue(element(UITestIdentifiers.Transactions.categoryRow).exists)
    }

    func testSwitchingTransactionTypeUpdatesCategoryPickerFilter() {
        openAddTransactionForm()
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        XCTAssertTrue(element(UITestIdentifiers.Categories.row(name: UITestFixtureData.billsCategory)).waitForExistence(timeout: 3))
        popNavigation()

        selectTransactionType(UITestTransactionTypeTitle.income)
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: UITestFixtureData.billsCategory)).waitForExistence(timeout: 1))
        XCTAssertTrue(element(UITestIdentifiers.Categories.row(name: UITestFixtureData.salaryCategory)).waitForExistence(timeout: 3))
    }

    func testAccountPickerRoundTrip() {
        openAddTransactionForm()
        selectAccountInForm(
            accountName: UITestFixtureData.savingsAccount,
            accountRowIdentifier: UITestIdentifiers.Transactions.accountRow
        )
        XCTAssertTrue(element(UITestIdentifiers.Transactions.accountRow).exists)
    }

    func testTransferFocusSwitchesOnCardTap() {
        openAddTransactionForm()
        selectTransactionType(UITestTransactionTypeTitle.transfer)

        let fromAmount = waitFor(UITestIdentifiers.Transactions.fromAmount)
        let toAmount = waitFor(UITestIdentifiers.Transactions.toAmount)
        XCTAssertTrue(fromAmount.isSelected)
        XCTAssertFalse(toAmount.isSelected)

        tapElement(UITestIdentifiers.Transactions.toAmount)
        XCTAssertTrue(waitUntil { toAmount.isSelected })
        XCTAssertFalse(fromAmount.isSelected)

        enterAmountOnKeypad("5")
        XCTAssertTrue((toAmount.label).contains("5"))
    }

    // MARK: - Repeat

    func testRepeatButtonShowsForExpenseAndHidesForTransfer() {
        openAddTransactionForm()
        XCTAssertEqual(waitFor(UITestIdentifiers.Transactions.repeatButton).value as? String, Constants.repeatOff)
        selectTransactionType(UITestTransactionTypeTitle.transfer)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.repeatButton, timeout: 2))
    }

    func testSavingWithMonthlyRepeatListsTheRuleInRecurring() {
        openAddTransactionForm()
        enterAmountOnKeypad("25")
        selectCategoryInForm(
            categoryName: UITestFixtureData.billsCategory,
            categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow
        )
        tapElement(UITestIdentifiers.Transactions.repeatButton)
        // Repeat opens on Monthly when it was off.
        XCTAssertEqual(waitFor(UITestIdentifiers.Repeat.frequencyMenu).value as? String, Constants.monthly)
        tapElement(UITestIdentifiers.Repeat.confirmButton)
        XCTAssertTrue(waitUntil { self.repeatButtonValue == Constants.monthly }, "Repeat reads \(repeatButtonValue ?? "nil")")

        tapElement(UITestIdentifiers.Transactions.saveButton)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: "25"))
        openSettingsDestination(UITestIdentifiers.Settings.recurringRow)
        // A rule without a name shows its category.
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.row(name: UITestFixtureData.billsCategory)).exists)
    }

    func testRepeatSetBackToNeverSavesNoRule() {
        openAddTransactionForm()
        enterAmountOnKeypad("26")
        tapElement(UITestIdentifiers.Transactions.repeatButton)
        tapElement(UITestIdentifiers.Repeat.confirmButton)
        XCTAssertTrue(waitUntil { self.repeatButtonValue == Constants.monthly })

        tapElement(UITestIdentifiers.Transactions.repeatButton)
        tapElement(UITestIdentifiers.Repeat.frequencyMenu)
        let never = app.buttons[Constants.never].firstMatch
        XCTAssertTrue(never.waitForExistence(timeout: 3), "No Never in the Repeat menu")
        never.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Repeat.summary, timeout: 2), "Never still shows the schedule")
        tapElement(UITestIdentifiers.Repeat.confirmButton)
        XCTAssertTrue(waitUntil { self.repeatButtonValue == Constants.repeatOff })

        tapElement(UITestIdentifiers.Transactions.saveButton)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: "26"))
        openSettingsDestination(UITestIdentifiers.Settings.recurringRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Recurring.emptyState).exists)
    }

    /// On a screen too short for the form (iPhone SE) its content scrolls under the header;
    /// on a tall one Save is in view at once. Either way Save can be reached.
    func testSaveButtonCanBeReached() {
        openAddTransactionForm()
        let save = element(UITestIdentifiers.Transactions.saveButton)
        for _ in 0..<Constants.maxScrollSwipes where !save.isHittable {
            element(UITestIdentifiers.Transactions.fromAmount).swipeUp(velocity: .slow)
        }
        XCTAssertTrue(save.isHittable, "Save can't be reached")
    }
}

// MARK: - Private Methods

private extension AddTransactionUITests {
    var repeatButtonValue: String? {
        app.buttons.matching(identifier: UITestIdentifiers.Transactions.repeatButton).firstMatch.value as? String
    }
}

// MARK: - Constants

private enum Constants {
    static let repeatOff = "Off"
    static let monthly = "Monthly"
    static let never = "Never"
    static let maxScrollSwipes = 4
}
