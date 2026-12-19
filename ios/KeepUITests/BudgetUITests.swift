import CoreUI
import XCTest

/// Budget tab: the plan card, creating a plan, editing and deleting it.
final class BudgetUITests: BaseUITest {
    override var launchFixture: String? { UITestFixture.transactions }

    func testBudgetTabShowsMonthResultsAndPlanCardWithoutAPlan() {
        tapTab(UITestIdentifiers.TabBar.budget)
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.spendingCard, timeout: 15).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.planCard).exists)
        XCTAssertFalse(element(UITestIdentifiers.Budget.editPlanButton).exists, "Edit shown without a plan")
    }

    func testCreateEditAndDeletePlan() {
        tapTab(UITestIdentifiers.TabBar.budget)
        tapElement(UITestIdentifiers.Budget.createPlanButton)

        // Income first: Save stays disabled until it's set.
        XCTAssertFalse(waitFor(UITestIdentifiers.BudgetEditor.saveButton).isEnabled)
        enterAmount("4200", into: UITestIdentifiers.BudgetEditor.incomeField)
        enterAmount("500", into: UITestIdentifiers.BudgetEditor.everythingElseRow)
        tapElement(UITestIdentifiers.BudgetEditor.saveButton)

        // The tab now shows the plan: Spending, Income and Savings against it, then the lines.
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.linesList).exists)
        XCTAssertTrue(element(UITestIdentifiers.Budget.incomeCard).label.contains("4,200"), "expected income shown on the Income card")
        XCTAssertTrue(element(UITestIdentifiers.Budget.savingsCard).exists)
        // The previous month uses the same plan.
        tapElement(UITestIdentifiers.Budget.dateSwitcherPrevious)
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.linesList).exists)
        XCTAssertTrue(element(UITestIdentifiers.Budget.savingsCard).exists)
        tapElement(UITestIdentifiers.Budget.dateSwitcherNext)
        // The pencil opens the plan again.
        tapElement(UITestIdentifiers.Budget.editPlanButton)
        tapElement(UITestIdentifiers.BudgetEditor.deletePlanButton)
        // The dialog's button, not the editor's Delete Plan button with the same label.
        let confirm = app.buttons
            .matching(NSPredicate(format: "label == %@ AND identifier != %@", "Delete Plan", UITestIdentifiers.BudgetEditor.deletePlanButton))
            .firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.planCard).exists)
    }

    func testAddCategoryPickerAddsALine() {
        tapTab(UITestIdentifiers.TabBar.budget)
        tapElement(UITestIdentifiers.Budget.createPlanButton)
        tapElement(UITestIdentifiers.BudgetEditor.addCategoryButton)
        let list = waitFor(UITestIdentifiers.BudgetCategoryPicker.list)
        let firstRow = list.buttons.firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5))
        let rowIdentifier = firstRow.identifier
        firstRow.tap()
        tapElement(UITestIdentifiers.BudgetCategoryPicker.addButton)
        let categoryId = rowIdentifier.replacingOccurrences(of: UITestIdentifiers.BudgetCategoryPicker.row(""), with: "")
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.line(categoryId)).exists)
    }

    func testRemoveCategoryWithDeleteIcon() {
        let billsId = "fixture-ui-bills"
        let foodId = "fixture-ui-food"
        tapTab(UITestIdentifiers.TabBar.budget)
        tapElement(UITestIdentifiers.Budget.createPlanButton)
        tapElement(UITestIdentifiers.BudgetEditor.addCategoryButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetCategoryPicker.list).exists)
        tapElement(UITestIdentifiers.BudgetCategoryPicker.row(billsId))
        tapElement(UITestIdentifiers.BudgetCategoryPicker.row(foodId))
        tapElement(UITestIdentifiers.BudgetCategoryPicker.addButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.line(billsId)).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.line(foodId)).exists)
        enterAmount("1000", into: UITestIdentifiers.BudgetEditor.incomeField)

        let deleteBills = waitFor(UITestIdentifiers.BudgetEditor.deleteLine(billsId))
        let deleteFood = waitFor(UITestIdentifiers.BudgetEditor.deleteLine(foodId))
        XCTAssertTrue(deleteBills.exists)
        XCTAssertTrue(deleteFood.exists)
        XCTAssertEqual(deleteBills.label, "Remove Bills")
        XCTAssertEqual(deleteFood.label, "Remove Food")
        XCTAssertGreaterThanOrEqual(deleteBills.frame.width, 44)
        XCTAssertGreaterThanOrEqual(deleteBills.frame.height, 44)
        XCTAssertFalse(element(UITestIdentifiers.BudgetEditor.deleteLine("income")).exists)
        XCTAssertFalse(element(UITestIdentifiers.BudgetEditor.deleteLine("other")).exists)

        tapElement(UITestIdentifiers.BudgetEditor.line(foodId))
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.amountSheet).exists)
        XCTAssertFalse(app.buttons["Remove"].exists)
        tapElement(UITestIdentifiers.BudgetEditor.amountSheetClose)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.BudgetEditor.amountSheet))

        deleteBills.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.BudgetEditor.line(billsId)))
        XCTAssertTrue(element(UITestIdentifiers.BudgetEditor.line(foodId)).exists)
        tapElement(UITestIdentifiers.BudgetEditor.saveButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.linesList).exists)

        tapElement(UITestIdentifiers.Budget.editPlanButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.summary).exists)
        XCTAssertFalse(element(UITestIdentifiers.BudgetEditor.line(billsId)).exists)
        XCTAssertTrue(element(UITestIdentifiers.BudgetEditor.line(foodId)).exists)
    }
}

// MARK: - Private Methods

private extension BudgetUITests {
    func enterAmount(
        _ digits: String,
        into identifier: String
    ) {
        tapElement(identifier)
        _ = waitFor(UITestIdentifiers.BudgetEditor.amountSheetDone)
        for digit in digits {
            tapElement(UITestIdentifiers.Keypad.key(String(digit)))
        }
        tapElement(UITestIdentifiers.BudgetEditor.amountSheetDone)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.BudgetEditor.amountSheetDone))
    }
}
