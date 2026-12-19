import CoreUI
import XCTest

final class CategoriesUITests: BaseUITest {
    // MARK: - Public Variables

    override var launchFixture: String? {
        if Self.demoTests.contains(testMethodName) { return UITestFixture.demo }
        return Self.baseTests.contains(testMethodName) ? UITestFixture.base : nil
    }

    func testEmptyStateCTAOpensAddCategory() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        tapElement(UITestIdentifiers.Categories.emptyStateCTA)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.nameField).exists)
        assertNavigationBarTitle("Add Category")
    }

    func testToolbarAddOpensAddCategory() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        waitFor(UITestIdentifiers.Categories.addButton).tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.nameField).exists)
        assertNavigationBarTitle("Add Category")
    }

    // MARK: - Icon picker

    func testIconPickerAppliesOnlyOnConfirm() {
        openAddCategoryForm(named: "Groceries")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        XCTAssertFalse(waitForButton(UITestIdentifiers.IconPicker.confirmButton).isEnabled, "Confirm enabled before a change")

        waitForButton(UITestIdentifiers.IconPicker.tile("salad")).tap()
        XCTAssertTrue(isIconSelected("salad"), "Tapped icon isn't selected")
        XCTAssertTrue(waitForButton(UITestIdentifiers.IconPicker.confirmButton).isEnabled, "Confirm disabled after a change")

        tapElement(UITestIdentifiers.IconPicker.closeButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IconPicker.confirmButton), "Close didn't dismiss the sheet")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        XCTAssertFalse(isIconSelected("salad"), "Close applied the selection")

        waitForButton(UITestIdentifiers.IconPicker.tile("salad")).tap()
        tapElement(UITestIdentifiers.IconPicker.confirmButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IconPicker.confirmButton), "Confirm didn't dismiss the sheet")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        XCTAssertTrue(isIconSelected("salad"), "Confirm didn't apply the selection")
        XCTAssertFalse(waitForButton(UITestIdentifiers.IconPicker.confirmButton).isEnabled, "Confirm enabled without a change")
    }

    func testSavedIconIsSelectedOnEditAndListedAsRecentlyUsed() {
        openAddCategoryForm(named: "Groceries")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        waitForButton(UITestIdentifiers.IconPicker.tile("salad")).tap()
        tapElement(UITestIdentifiers.IconPicker.confirmButton)
        tapElement(UITestIdentifiers.Categories.saveButton)

        tapElement(UITestIdentifiers.Categories.row(name: "Groceries"))
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)

        XCTAssertTrue(isIconSelected("salad"), "Saved icon isn't selected")
        XCTAssertTrue(waitFor(UITestIdentifiers.IconPicker.sectionPrefix + "recent").exists, "Saved icon isn't in Recently used")
    }

    func testIconPickerSearchShowsResultsAndEmptyState() {
        openAddCategoryForm(named: "Transport")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        let field = waitFor(UITestIdentifiers.IconPicker.searchField)
        field.tap()

        field.typeText("qwxzv")
        XCTAssertTrue(waitFor(UITestIdentifiers.IconPicker.emptyState).exists, "No empty state")

        app.buttons["Clear search"].firstMatch.tap()
        field.typeText("car")
        XCTAssertTrue(waitFor(UITestIdentifiers.IconPicker.resultsHeader).exists, "No result count")
        XCTAssertTrue(waitForButton(UITestIdentifiers.IconPicker.tile("car")).isHittable, "Car isn't in the results")
    }

    func testIconPickerHidesSuggestedWithoutANameOrParentAndOrdersCategorySections() {
        openAddCategoryForm()
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)

        XCTAssertFalse(element(UITestIdentifiers.IconPicker.chipPrefix + "suggested").exists, "Suggested shown with nothing to suggest from")
        assertIconPickerChipOrder(["food", "health_beauty", "household", "shopping", "clothes", "pets_animals", "family_education", "transportation", "activities", "places_travel", "finance", "brands"])
    }

    func testIconPickerChipsJumpToTheirSection() {
        openAddCategoryForm(named: "Groceries")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        let household = UITestIdentifiers.IconPicker.sectionPrefix + "household"
        XCTAssertFalse(element(household).exists && element(household).isHittable, "Household is already on screen")

        tapElement(UITestIdentifiers.IconPicker.chipPrefix + "household")
        XCTAssertTrue(waitFor(household).isHittable, "The Household chip didn't jump to its section")

        // The tapped chip centres itself, which can push this one off-screen; a real tap scrolls to it.
        waitForButton(UITestIdentifiers.IconPicker.chipPrefix + "suggested").tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.IconPicker.sectionPrefix + "suggested").isHittable, "The Suggested chip didn't jump back")
    }

    func testIconPickerScrollsToCurrentIconOutsideTheTopSections() {
        openAddCategoryForm(named: "Qwxzv")
        openIconPicker(from: UITestIdentifiers.Categories.iconRow)
        searchAndSelectIcon("netflix", iconId: "netflix")
        tapElement(UITestIdentifiers.IconPicker.confirmButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IconPicker.confirmButton), "Confirm didn't dismiss the sheet")

        openIconPicker(from: UITestIdentifiers.Categories.iconRow)

        let tile = waitForButton(UITestIdentifiers.IconPicker.tile("netflix"))
        XCTAssertTrue(tile.isSelected, "Current icon isn't selected")
        XCTAssertTrue(tile.isHittable, "The grid didn't scroll to the current icon")
    }

    func testAddCategoryHappyPath() {
        addCategory(named: "Food")
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Food")).exists)
    }

    func testReorderModeToggle() {
        openBaseCategories()
        tapEditButton(UITestIdentifiers.Categories.reorderButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.doneButton).exists)
        tapDoneButton(UITestIdentifiers.Categories.doneButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.reorderButton).exists)
    }

    func testRowTapOpensEditForm() {
        openBaseCategories()
        tapElement(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory))
        let nameField = waitFor(UITestIdentifiers.Categories.nameField)
        XCTAssertEqual(nameField.value as? String, UITestFixtureData.foodCategory)
        assertNavigationBarTitle("Edit Category")
    }

    // MARK: - Category type (income / expense)

    func testTypePickerVisibleWhenListIsEmpty() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.typePicker).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.emptyStateCTA).exists)
    }

    func testTypePickerVisibleWhenListHasCategories() {
        openBaseCategories()
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.typePicker).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory)).exists)
    }

    func testSwitchingTypeFiltersCategoryList() {
        openBaseCategories()

        selectCategoriesScreenType(.expense)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory)).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: UITestFixtureData.salaryCategory)).waitForExistence(timeout: 1))

        selectCategoriesScreenType(.income)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: UITestFixtureData.salaryCategory)).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory)).waitForExistence(timeout: 1))
    }

    func testEmptyStateAddUsesSelectedListType() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        selectCategoriesScreenType(.income)
        tapElement(UITestIdentifiers.Categories.emptyStateCTA)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.typeRow).exists)
        let nameField = waitFor(UITestIdentifiers.Categories.nameField)
        nameField.tap()
        nameField.typeText("Bonus")
        tapElement(UITestIdentifiers.Categories.saveButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Bonus")).exists)

        selectCategoriesScreenType(.expense)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: "Bonus")).waitForExistence(timeout: 1))

        selectCategoriesScreenType(.income)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Bonus")).exists)
    }

    func testToolbarAddUsesSelectedListType() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        selectCategoriesScreenType(.income)
        waitFor(UITestIdentifiers.Categories.addButton).tap()
        let nameField = waitFor(UITestIdentifiers.Categories.nameField)
        nameField.tap()
        nameField.typeText("Freelance")
        tapElement(UITestIdentifiers.Categories.saveButton)
        _ = waitFor(UITestIdentifiers.Categories.row(name: "Freelance"))

        selectCategoriesScreenType(.expense)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: "Freelance")).waitForExistence(timeout: 1))
    }

    func testReorderModeDoesNotOpenEditFormAndKeepsTypeSwitch() {
        openBaseCategories()
        tapElement(UITestIdentifiers.Categories.reorderButton)
        tapElement(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory))
        XCTAssertFalse(element(UITestIdentifiers.Categories.nameField).exists)
        XCTAssertTrue(element(UITestIdentifiers.Categories.doneButton).exists)
        XCTAssertTrue(element(UITestIdentifiers.Categories.typePicker).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.addButton).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.searchField).exists)
    }

    func testCollapseAndSearchFindsHiddenSubcategory() {
        openDemoCategories()
        revealElement(UITestIdentifiers.Categories.row(name: "Housing"), in: UITestIdentifiers.Categories.list)
        tapElement(UITestIdentifiers.Categories.collapse(id: "housing"))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Categories.row(name: "Utilities")))
        let search = categorySearchField()
        search.tap()
        search.typeText("Utilities")
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Utilities")).exists)
        XCTAssertTrue(element(UITestIdentifiers.Categories.row(name: "Housing")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: "Food")).exists)
    }

    func testSwipeDeleteLeaveUncategorizedAndUndoRestoresSubtree() {
        openDemoCategories()
        swipeDeleteCategory(named: "Housing")
        tapElement(UITestIdentifiers.Categories.leaveUncategorized)
        tapElement(UITestIdentifiers.Categories.deleteButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Categories.row(name: "Housing")))
        tapElement(UITestIdentifiers.Categories.undoButton)
        revealElement(UITestIdentifiers.Categories.row(name: "Housing"), in: UITestIdentifiers.Categories.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Housing")).exists)
        revealElement(UITestIdentifiers.Categories.row(name: "Utilities"), in: UITestIdentifiers.Categories.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Utilities")).exists)
    }

    func testCancellingSwipeDeleteKeepsCategorySelectable() {
        openDemoCategories()
        swipeDeleteCategory(named: "Housing")
        tapElement(UITestIdentifiers.Categories.cancelDeleteButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Categories.deleteConfirmation))
        recordState("After cancelling swipe deletion")
        tapElement(UITestIdentifiers.Categories.row(name: "Housing"))
        let field = waitFor(UITestIdentifiers.Categories.nameField)
        XCTAssertEqual(field.value as? String, "Housing")
    }

    func testDeleteMoveAndUndoRestoresCategory() {
        openDemoCategories()
        swipeDeleteCategory(named: "Housing")
        tapElement(UITestIdentifiers.Categories.moveTransactions)
        // The grouped picker hides the category being deleted together with its subcategories.
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.destinationRow(name: "Food")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.destinationRow(name: "Housing")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.destinationRow(name: "Utilities")).exists)
        XCTAssertTrue(element(UITestIdentifiers.Categories.destinationRow(name: "Groceries")).exists)
        tapElement(UITestIdentifiers.Categories.destinationRow(name: "Food"))
        tapElement(UITestIdentifiers.Categories.deleteButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Categories.row(name: "Housing")))
        tapElement(UITestIdentifiers.Categories.undoButton)
        revealElement(UITestIdentifiers.Categories.row(name: "Housing"), in: UITestIdentifiers.Categories.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Housing")).exists)
        revealElement(UITestIdentifiers.Categories.row(name: "Utilities"), in: UITestIdentifiers.Categories.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Utilities")).exists)
    }

    func testEditFormExposesDeleteAndImmutableType() {
        openBaseCategories()
        tapElement(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory))
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.immutableTypeRow).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.typeRow).exists)
        tapElement(UITestIdentifiers.Categories.formDeleteButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.deleteConfirmation).exists)
    }

    func testDeleteFromEditFormShowsUndoOnListAndUndoRestores() {
        openDemoCategories()
        tapElement(UITestIdentifiers.Categories.row(name: "Food"))
        tapElement(UITestIdentifiers.Categories.formDeleteButton)
        tapElement(UITestIdentifiers.Categories.leaveUncategorized)
        tapElement(UITestIdentifiers.Categories.deleteButton)
        // The form closes with the sheet; the toast belongs to the list underneath.
        let undo = waitFor(UITestIdentifiers.Categories.undoButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Categories.row(name: "Food")))
        XCTAssertFalse(element(UITestIdentifiers.Categories.nameField).exists)
        undo.tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Food")).exists)
    }

    func testParentPickerHasNoneAndOnlySameTypeRootCategories() {
        openDemoCategories()
        tapElement(UITestIdentifiers.Categories.addButton)
        tapElement(UITestIdentifiers.Categories.parentRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.parentNoneRow).exists)
        XCTAssertTrue(element(UITestIdentifiers.Categories.row(name: "Housing")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: "Utilities")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.row(name: "Salary / wages")).exists)
        tapElement(UITestIdentifiers.Categories.parentNoneRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.nameField).exists)
    }

    func testTransactionPickerHasNoManagementControls() {
        tapAddTab()
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        revealElement(UITestIdentifiers.Categories.row(name: "Housing"), in: UITestIdentifiers.Categories.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.row(name: "Housing")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.addButton).exists)
        XCTAssertFalse(element(UITestIdentifiers.Categories.reorderButton).exists)
        element(UITestIdentifiers.Categories.row(name: "Housing")).swipeLeft()
        // Scoped to the list: the Add Transaction keypad underneath has a "Delete" key too.
        XCTAssertFalse(swipeDeleteAction.exists)
    }

    func testWholeSectionReorderPersistsAcrossNavigation() {
        openDemoCategories()
        selectCategoriesScreenType(.income)
        tapElement(UITestIdentifiers.Categories.reorderButton)
        let freelance = waitFor(UITestIdentifiers.Categories.row(name: "Freelance / business"))
        let salary = waitFor(UITestIdentifiers.Categories.row(name: "Salary / wages"))
        XCTAssertLessThan(freelance.frame.minY, salary.frame.minY)
        freelance.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
            .press(forDuration: 0.8, thenDragTo: salary.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 1)))
        tapElement(UITestIdentifiers.Categories.doneButton)
        XCTAssertLessThan(salary.frame.minY, freelance.frame.minY)
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        selectCategoriesScreenType(.income)
        XCTAssertLessThan(
            waitFor(UITestIdentifiers.Categories.row(name: "Salary / wages")).frame.minY,
            waitFor(UITestIdentifiers.Categories.row(name: "Freelance / business")).frame.minY
        )
    }

    func testChildReordersWithinParent() {
        openDemoCategories()
        tapElement(UITestIdentifiers.Categories.reorderButton)
        let groceries = waitFor(UITestIdentifiers.Categories.row(name: "Groceries"))
        let restaurants = waitFor(UITestIdentifiers.Categories.row(name: "Restaurants & cafes"))
        groceries.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
            .press(forDuration: 0.8, thenDragTo: restaurants.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 1)))
        tapElement(UITestIdentifiers.Categories.doneButton)
        XCTAssertLessThan(restaurants.frame.minY, groceries.frame.minY)
        XCTAssertLessThan(waitFor(UITestIdentifiers.Categories.row(name: "Food")).frame.minY, restaurants.frame.minY)
    }

    // MARK: - Constants

    private enum Constants {
        /// Title of the swipe action (`Strings.Common.delete` in the English UI the tests launch with).
        static let swipeDeleteTitle = "Delete"
    }
}

// MARK: - Private Methods

private extension CategoriesUITests {
    static let demoTests: Set<String> = [
        "testCollapseAndSearchFindsHiddenSubcategory",
        "testSwipeDeleteLeaveUncategorizedAndUndoRestoresSubtree",
        "testCancellingSwipeDeleteKeepsCategorySelectable",
        "testDeleteMoveAndUndoRestoresCategory",
        "testDeleteFromEditFormShowsUndoOnListAndUndoRestores",
        "testParentPickerHasNoneAndOnlySameTypeRootCategories",
        "testTransactionPickerHasNoManagementControls",
        "testWholeSectionReorderPersistsAcrossNavigation",
        "testChildReordersWithinParent"
    ]

    static let baseTests: Set<String> = [
        "testReorderModeToggle",
        "testRowTapOpensEditForm",
        "testTypePickerVisibleWhenListHasCategories",
        "testSwitchingTypeFiltersCategoryList",
        "testReorderModeDoesNotOpenEditFormAndKeepsTypeSwitch",
        "testEditFormExposesDeleteAndImmutableType"
    ]

    func openAddCategoryForm(named name: String? = nil) {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        if element(UITestIdentifiers.Categories.emptyStateCTA).waitForExistence(timeout: 1) {
            tapElement(UITestIdentifiers.Categories.emptyStateCTA)
        } else {
            waitFor(UITestIdentifiers.Categories.addButton).tap()
        }
        let nameField = waitFor(UITestIdentifiers.Categories.nameField)
        guard let name else { return }
        nameField.tap()
        nameField.typeText(name)
    }

    /// The swipe action of a categories list row (UIKit gives it no identifier, only its title).
    var swipeDeleteAction: XCUIElement {
        element(UITestIdentifiers.Categories.list).buttons[Constants.swipeDeleteTitle].firstMatch
    }

    func recordState(_ name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "\(name) accessibility hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }

    func openDemoCategories() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        _ = waitFor(UITestIdentifiers.Categories.row(name: "Food"), timeout: 15)
    }

    func openBaseCategories() {
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        _ = waitFor(UITestIdentifiers.Categories.row(name: UITestFixtureData.foodCategory))
    }

    func categorySearchField() -> XCUIElement {
        let search = app.searchFields.matching(identifier: UITestIdentifiers.Categories.searchField).firstMatch
        let text = app.textFields.matching(identifier: UITestIdentifiers.Categories.searchField).firstMatch
        let list = waitFor(UITestIdentifiers.Categories.list)
        for _ in 0..<6 {
            if search.exists && search.isHittable { return search }
            if text.exists && text.isHittable { return text }
            list.swipeDown(velocity: .slow)
        }
        let field = search.exists ? search : text
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertTrue(field.isHittable)
        return field
    }

    func swipeDeleteCategory(named name: String) {
        revealElement(UITestIdentifiers.Categories.row(name: name), in: UITestIdentifiers.Categories.list)
        waitFor(UITestIdentifiers.Categories.row(name: name)).swipeLeft()
        XCTAssertTrue(swipeDeleteAction.waitForExistence(timeout: 2))
        swipeDeleteAction.tap()
        _ = waitFor(UITestIdentifiers.Categories.deleteConfirmation)
    }
}
