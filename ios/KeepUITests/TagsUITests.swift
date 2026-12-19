import CoreUI
import XCTest

/// Settings › Tags and the tag picker. `ui-transactions` tags two transactions with
/// "groceries" and one of them also with "work"; the empty-state test launches with `ui-base`.
final class TagsUITests: BaseUITest {
    override var launchFixture: String? {
        testMethodName == "testEmptyStateAddsATag" ? UITestFixture.base : UITestFixture.transactions
    }

    // MARK: - Settings › Tags

    func testListShowsCountsAndRenamesATag() {
        openTags()
        let groceries = waitFor(UITestIdentifiers.Tags.row("groceries"))
        XCTAssertEqual(groceries.value as? String, "Used by 2 transactions.")

        groceries.tap()
        submitNameAlert("Food", button: "Save")

        _ = waitFor(UITestIdentifiers.Tags.row("food"))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Tags.row("groceries")))
    }

    func testRenameOntoAnExistingTagAsksForAnotherName() {
        openTags()
        tapElement(UITestIdentifiers.Tags.row("groceries"))
        submitNameAlert("work", button: "Save", refusal: "“work” already exists. Enter a different name.")

        let alert = app.alerts.firstMatch
        XCTAssertEqual(alert.textFields.firstMatch.value as? String, "work", "the typed name stays")
        alert.buttons["Cancel"].tap()

        XCTAssertTrue(element(UITestIdentifiers.Tags.row("groceries")).exists, "nothing was merged")
        XCTAssertTrue(element(UITestIdentifiers.Tags.row("work")).exists)
    }

    func testNewUnusedTagIsDeletedWithUndo() {
        openTags()
        tapElement(UITestIdentifiers.Tags.addButton)
        submitNameAlert("Kids", button: "Add")
        let kids = waitFor(UITestIdentifiers.Tags.row("kids"))
        XCTAssertEqual(kids.value as? String, "Unused")

        kids.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "labelled swipe action")
        XCTAssertFalse(app.buttons["Rename"].exists, "rename is a tap on the row, not a swipe action")
        delete.tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Tags.row("kids")))
        tapElement(UITestIdentifiers.Tags.undoButton)
        _ = waitFor(UITestIdentifiers.Tags.row("kids"))
    }

    func testDeletingAUsedTagAsksFirst() {
        openTags()
        waitFor(UITestIdentifiers.Tags.row("groceries")).swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        app.buttons["Delete"].tap()

        let confirm = waitForButton(UITestIdentifiers.Tags.deleteConfirmButton)
        XCTAssertTrue(app.staticTexts["It will be removed from 2 transactions. The transactions stay."].exists)
        XCTAssertTrue(element(UITestIdentifiers.Tags.row("groceries")).exists, "nothing deleted before confirming")
        confirm.tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Tags.row("groceries")))
        XCTAssertTrue(element(UITestIdentifiers.Tags.row("work")).exists)
    }

    func testSearchOffersToAddTheNormalizedName() {
        openTags()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Road Trip")

        let addRow = waitFor(UITestIdentifiers.Tags.addRow)
        XCTAssertEqual(addRow.label, "Add “road trip”")
        addRow.tap()

        _ = waitFor(UITestIdentifiers.Tags.row("road trip"))
    }

    func testEmptyStateAddsATag() {
        openTags()
        _ = waitFor(UITestIdentifiers.Tags.emptyState)

        tapElement(UITestIdentifiers.Tags.emptyStateCTA)
        submitNameAlert("vacation", button: "Add")

        _ = waitFor(UITestIdentifiers.Tags.row("vacation"))
    }

    // MARK: - Picker

    func testPickerAddsAndSelectsATag() {
        openPicker()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Road Trip")
        tapElement(UITestIdentifiers.Tags.addRow)

        let created = waitFor(UITestIdentifiers.Tags.row("road trip"))
        XCTAssertTrue(created.isSelected)
        tapElement(UITestIdentifiers.Tags.confirmButton)

        let chip = element(UITestIdentifiers.Transactions.tagsRow).buttons["road trip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        XCTAssertTrue(chip.isSelected)
    }

    func testPickerCloseKeepsTheFormsTags() {
        openPicker()
        let work = waitFor(UITestIdentifiers.Tags.row("work"))
        XCTAssertFalse(work.isSelected)
        work.tap()
        XCTAssertTrue(work.isSelected)

        tapElement(UITestIdentifiers.Tags.closeButton)
        tapElement(UITestIdentifiers.Transactions.tagsAddButton)

        XCTAssertFalse(waitFor(UITestIdentifiers.Tags.row("work")).isSelected)
    }
}

// MARK: - Private Methods

private extension TagsUITests {
    func openTags() {
        openSettingsDestination(UITestIdentifiers.Settings.tagsRow)
        _ = waitFor(UITestIdentifiers.Tags.addButton)
    }

    func openPicker() {
        openAddTransactionForm()
        tapElement(UITestIdentifiers.Transactions.tagsAddButton)
        _ = waitFor(UITestIdentifiers.Tags.confirmButton)
    }

    /// Replaces the text in the open New Tag or Rename Tag alert and taps `button`.
    ///
    /// Then checks that the tap took effect: the alert closes or, when the name is refused, comes back
    /// with `refusal`.
    func submitNameAlert(
        _ name: String,
        button: String,
        refusal: String? = nil
    ) {
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let field = alert.textFields.firstMatch
        if let current = field.value as? String, !current.isEmpty, current != field.placeholderValue {
            // Tap inside the end of the text so the deletes clear it all. An empty field needs no tap:
            // it has focus already, and a second tap opens the edit menu.
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText(name)
        tapAlertButton(alert.buttons[button])
        if let refusal {
            XCTAssertTrue(alert.staticTexts[refusal].waitForExistence(timeout: 5), "\(button) didn't refuse the name")
        } else {
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5), "\(button) didn't close the alert")
        }
    }
}
