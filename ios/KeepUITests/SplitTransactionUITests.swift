import CoreUI
import XCTest

/// Split Transaction (B5): the Add Transaction sheet turned into a split in place, its Receipt Total
/// and Add Category sheets, the over-total state, and the four Add → Split entry cases.
final class SplitTransactionUITests: BaseUITest {
    override var launchFixture: String? { UITestFixture.base }

    // MARK: - Entry cases (amount × category)

    func testZeroAmount_Category_OpensReceiptTotalThenAddCategory() {
        openAddTransactionForm()
        selectCategoryInForm(categoryName: "Groceries", categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.splitButton)

        XCTAssertTrue(app.staticTexts["Receipt Total"].waitForExistence(timeout: 3))
        enterAmountOnKeypad("120")
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)

        XCTAssertTrue(app.staticTexts["Add Category"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Groceries"].exists)
        enterAmountOnKeypad("120")
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Split.row(name: "Groceries")).exists)
        XCTAssertTrue(waitForButton(UITestIdentifiers.Transactions.saveButton).isEnabled)
    }

    func testAmount_NoCategory_BecomesTotalWithAssignRemaining() {
        openAddTransactionForm()
        enterAmountOnKeypad("50")
        tapElement(UITestIdentifiers.Transactions.splitButton)

        XCTAssertFalse(app.staticTexts["Receipt Total"].waitForExistence(timeout: 1), "No sheet opens")
        tapElement(UITestIdentifiers.Split.assignRemainingRow)
        tapElement(UITestIdentifiers.Categories.row(name: "Books"))

        XCTAssertTrue(waitFor(UITestIdentifiers.Split.row(name: "Books")).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Split.assignRemainingRow, timeout: 2))
        let save = waitForButton(UITestIdentifiers.Transactions.saveButton)
        XCTAssertTrue(save.isEnabled)

        save.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Split.totalCard))
    }

    func testAmount_Category_OpensAddCategory_AndCancelRestores() {
        openAddTransactionForm()
        enterAmountOnKeypad("30")
        selectCategoryInForm(categoryName: "Groceries", categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.splitButton)

        XCTAssertTrue(app.staticTexts["Add Category"].waitForExistence(timeout: 3))
        // The hint is part of the amount card's combined accessibility label.
        let amountCard = waitFor(UITestIdentifiers.Split.sheetAmount)
        XCTAssertTrue(amountCard.label.contains("30") && amountCard.label.contains("left to split"), "The amount starts empty: \(amountCard.label)")

        tapElement(UITestIdentifiers.Split.sheetCloseButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).label.contains("30"))
        XCTAssertTrue(app.staticTexts["Groceries"].exists, "Cancel restores the category")
        XCTAssertFalse(app.navigationBars["Split Transaction"].exists)
    }

    // MARK: - Rows

    func testSwipeDeletesRow() {
        openAddTransactionForm()
        enterAmountOnKeypad("40")
        tapElement(UITestIdentifiers.Transactions.splitButton)
        tapElement(UITestIdentifiers.Split.assignRemainingRow)
        tapElement(UITestIdentifiers.Categories.row(name: "Books"))

        let row = waitFor(UITestIdentifiers.Split.row(name: "Books"))
        row.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Split.row(name: "Books"), timeout: 2))
        XCTAssertTrue(waitFor(UITestIdentifiers.Split.assignRemainingRow).exists)
    }

    func testTapRow_ReopensAddCategoryWithValues() {
        openAddTransactionForm()
        enterAmountOnKeypad("40")
        tapElement(UITestIdentifiers.Transactions.splitButton)
        tapElement(UITestIdentifiers.Split.assignRemainingRow)
        tapElement(UITestIdentifiers.Categories.row(name: "Books"))

        tapElement(UITestIdentifiers.Split.row(name: "Books"))

        XCTAssertTrue(app.staticTexts["Edit Category"].waitForExistence(timeout: 3))
        XCTAssertTrue(waitFor(UITestIdentifiers.Split.sheetAmount).label.contains("40"))
    }
}
