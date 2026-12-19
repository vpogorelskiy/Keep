import CoreUI
import XCTest

/// B09 management and form states, captured in light and dark by the screenshot lane.
final class CategoriesScreenshotTests: BaseScreenshotTest {
    func test_empty() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        _ = waitFor(UITestIdentifiers.Categories.emptyStateCTA)
        capture("Empty")
    }

    func test_expense() {
        openCategories()
        capture("Expense")
    }

    func test_income() {
        openCategories()
        selectCategoriesScreenType(.income)
        _ = waitFor(UITestIdentifiers.Categories.row(name: "Salary / wages"))
        capture("Income")
    }

    func test_reorder() {
        openCategories()
        tapElement(UITestIdentifiers.Categories.reorderButton)
        _ = waitFor(UITestIdentifiers.Categories.doneButton)
        capture("Reorder")
    }

    func test_incomeReorder() {
        openCategories()
        selectCategoriesScreenType(.income)
        tapElement(UITestIdentifiers.Categories.reorderButton)
        _ = waitFor(UITestIdentifiers.Categories.doneButton)
        capture("Income, Reorder")
    }

    func test_addCategory() {
        openCategories()
        tapElement(UITestIdentifiers.Categories.addButton)
        _ = waitFor(UITestIdentifiers.Categories.nameField)
        capture("Add Category")
    }

    func test_editCategory() {
        openCategories()
        tapElement(UITestIdentifiers.Categories.row(name: "Food"))
        _ = waitFor(UITestIdentifiers.Categories.nameField)
        capture("Edit Category")
    }

    func test_parentPicker() {
        openCategories()
        tapElement(UITestIdentifiers.Categories.addButton)
        tapElement(UITestIdentifiers.Categories.parentRow)
        _ = waitFor(UITestIdentifiers.Categories.parentNoneRow)
        capture("Parent Picker")
    }

    func test_delete() {
        openCategories()
        showDeleteFood()
        capture("Delete")
    }

    func test_deleteDestination() {
        openCategories()
        showDeleteFood()
        tapElement(UITestIdentifiers.Categories.moveTransactions)
        _ = waitFor(UITestIdentifiers.Categories.destinationRow(name: "Housing"))
        capture("Delete, Choose Category")
    }

    func test_deletedUndo() {
        openCategories()
        showDeleteFood()
        tapElement(UITestIdentifiers.Categories.leaveUncategorized)
        tapElement(UITestIdentifiers.Categories.deleteButton)
        _ = waitFor(UITestIdentifiers.Categories.undoButton)
        capture("Deleted, Undo")
    }
}

// MARK: - Private Methods

private extension CategoriesScreenshotTests {
    func openCategories() {
        launch(fixture: "demo")
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        _ = waitFor(UITestIdentifiers.Categories.row(name: "Food"), timeout: 15)
    }

    func showDeleteFood() {
        waitFor(UITestIdentifiers.Categories.row(name: "Food")).swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        _ = waitFor(UITestIdentifiers.Categories.deleteConfirmation)
    }
}
