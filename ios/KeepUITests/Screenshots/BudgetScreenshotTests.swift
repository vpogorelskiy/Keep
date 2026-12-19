import CoreUI
import XCTest

/// Budget tab and plan editor. State names follow the Penpot boards on page "Budgets".
final class BudgetScreenshotTests: BaseScreenshotTest {
    func test_default() {
        openBudget(fixture: "budget")
        _ = waitFor(UITestIdentifiers.Budget.linesList, timeout: 15)
        capture("Default")
    }

    func test_pastMonth() {
        openBudget(fixture: "budget")
        _ = waitFor(UITestIdentifiers.Budget.linesList, timeout: 15)
        tapElement(UITestIdentifiers.Budget.dateSwitcherPrevious)
        _ = waitFor(UITestIdentifiers.Budget.linesList)
        capture("Past Month")
    }

    func test_noPlan() {
        openBudget(fixture: "overview")
        _ = waitFor(UITestIdentifiers.Budget.planCard, timeout: 15)
        capture("No Plan")
    }

    func test_editor() {
        openBudget(fixture: "budget")
        tapElement(UITestIdentifiers.Budget.editPlanButton)
        _ = waitFor(UITestIdentifiers.BudgetEditor.summary)
        capture("Edit Budget")
    }

    func test_amountSheet() {
        openBudget(fixture: "budget")
        tapElement(UITestIdentifiers.Budget.editPlanButton)
        _ = waitFor(UITestIdentifiers.BudgetEditor.summary)
        tapElement(UITestIdentifiers.BudgetEditor.line("housing"))
        _ = waitFor(UITestIdentifiers.BudgetEditor.amountSheet)
        capture("Edit Budget — Amount")
    }

    func test_largeText() {
        openBudget(fixture: "budget", extraArguments: Constants.largestTextArguments)
        tapElement(UITestIdentifiers.Budget.editPlanButton)
        _ = waitFor(UITestIdentifiers.BudgetEditor.summary)
        // The rows sit below the fold at this size: scroll until the last category's delete button is on
        // screen, so the shot shows it above the indented Everything else row.
        // `isHittable` is true below the fold of a non-lazy scroll view, so compare frames instead.
        let deleteButtons = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH %@", Constants.deleteSuffix))
        XCTAssertTrue(deleteButtons.firstMatch.waitForExistence(timeout: 5))
        let lastDelete = deleteButtons.element(boundBy: deleteButtons.count - 1)
        let screenBottom = app.windows.firstMatch.frame.maxY
        for _ in 0..<Constants.maxScrolls where lastDelete.frame.maxY > screenBottom - Constants.bottomMargin {
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        }
        capture("Edit Budget — Largest Text")
    }

    func test_addCategories() {
        openBudget(fixture: "budget")
        tapElement(UITestIdentifiers.Budget.editPlanButton)
        tapElement(UITestIdentifiers.BudgetEditor.addCategoryButton)
        _ = waitFor(UITestIdentifiers.BudgetCategoryPicker.list)
        capture("Add Categories")
    }

    // MARK: - Constants

    private enum Constants {
        static let largestTextArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        static let maxScrolls = 6
        static let deleteSuffix = ".delete"
        static let bottomMargin: CGFloat = 100
    }
}

// MARK: - Private Methods

private extension BudgetScreenshotTests {
    func openBudget(
        fixture: String,
        extraArguments: [String] = []
    ) {
        launch(fixture: fixture, extraArguments: extraArguments)
        tapTab(UITestIdentifiers.TabBar.budget)
        _ = waitFor(UITestIdentifiers.Budget.spendingCard, timeout: 15)
    }
}
