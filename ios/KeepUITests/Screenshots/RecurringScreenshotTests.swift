import CoreUI
import XCTest

/// Settings › Manage › Recurring and New / Edit Recurring (Penpot "Recurring Transactions").
/// The `recurring` fixture has active rules (draft and automatic) and an ended one.
final class RecurringScreenshotTests: BaseScreenshotTest {
    func test_populated() {
        launch(fixture: Constants.fixture)
        openRecurring()
        _ = waitFor(UITestIdentifiers.Recurring.row(name: Constants.sharedRule), timeout: 15)
        _ = waitFor(UITestIdentifiers.Recurring.endedSection)
        capture("Populated")
    }

    func test_empty() {
        launch(fixture: Constants.emptyFixture)
        openRecurring()
        _ = waitFor(UITestIdentifiers.Recurring.emptyState, timeout: 15)
        capture("Empty")
    }

    func test_new() {
        launch(fixture: Constants.emptyFixture)
        openRecurring()
        _ = waitFor(UITestIdentifiers.Recurring.emptyState, timeout: 15)
        tapElement(UITestIdentifiers.Recurring.addButton)
        _ = waitFor(UITestIdentifiers.Recurring.nameField)
        _ = waitFor(UITestIdentifiers.Repeat.summary)
        capture("New")
    }

    /// New Recurring with the account cleared: Any account, Any amount disabled, the footnote.
    func test_newAnyAccount() {
        launch(fixture: Constants.emptyFixture)
        openRecurring()
        _ = waitFor(UITestIdentifiers.Recurring.emptyState, timeout: 15)
        tapElement(UITestIdentifiers.Recurring.addButton)
        _ = waitFor(UITestIdentifiers.Repeat.summary)
        tapElement(UITestIdentifiers.Recurring.accountClearButton)
        _ = waitFor(UITestIdentifiers.Recurring.accountFootnote)
        capture("New Any Account")
    }

    /// The shared automatic Rent rule, at the top and scrolled down to Delete Recurring.
    func test_edit() {
        launch(fixture: Constants.fixture)
        openRecurring()
        tapElement(UITestIdentifiers.Recurring.row(name: Constants.sharedRule))
        let nameField = waitFor(UITestIdentifiers.Recurring.nameField)
        XCTAssertEqual(nameField.value as? String, Constants.sharedRule)
        capture("Edit")

        // `isHittable` is true below the fold of a non-lazy scroll view, so compare frames instead.
        let deleteButton = app.buttons.matching(identifier: UITestIdentifiers.Recurring.deleteButton).firstMatch
        let screenBottom = app.windows.firstMatch.frame.maxY
        for _ in 0..<Constants.maxScrolls where deleteButton.frame.maxY > screenBottom - Constants.bottomMargin {
            app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        }
        XCTAssertLessThan(deleteButton.frame.maxY, screenBottom, "Delete Recurring isn't on screen")
        capture("Edit Scrolled")
    }
}

// MARK: - Private Methods

private extension RecurringScreenshotTests {
    func openRecurring() {
        openSettingsDestination(UITestIdentifiers.Settings.recurringRow)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "recurring"
    /// No rules: the shared demo data.
    static let emptyFixture = "demo"
    static let sharedRule = "Rent"
    static let maxScrolls = 4
    /// Clear of the home indicator.
    static let bottomMargin: CGFloat = 40
}
