import CoreUI
import XCTest

/// States match the Penpot page "Tags": Settings › Tags with its alerts, delete sheet and
/// Undo toast, and the tag picker. `demo` tags transactions with family, work, subscription and vacation.
final class TagsScreenshotTests: BaseScreenshotTest {
    // MARK: - Settings › Tags

    func test_tags() {
        openTags()
        capture("Tags")
    }

    func test_empty() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.tagsRow)
        _ = waitFor(UITestIdentifiers.Tags.emptyState)
        capture("Tags — Empty")
    }

    func test_search() {
        openTags()
        search("Fam")
        _ = waitFor(UITestIdentifiers.Tags.addRow)
        capture("Tags — Search")
    }

    func test_noResults() {
        openTags()
        search("Trip")
        _ = waitFor(UITestIdentifiers.Tags.addRow)
        capture("Tags — No Results")
    }

    func test_swipeActions() {
        openTags()
        waitFor(UITestIdentifiers.Tags.row(Constants.usedTag)).swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        capture("Tags — Swipe Actions")
    }

    func test_newTag() {
        openTags()
        tapElement(UITestIdentifiers.Tags.addButton)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        capture("Tags — New Tag")
    }

    func test_rename() {
        openTags()
        tapElement(UITestIdentifiers.Tags.row(Constants.usedTag))
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        capture("Tags — Rename")
    }

    func test_renameNameExists() {
        openTags()
        tapElement(UITestIdentifiers.Tags.row(Constants.usedTag))
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        let field = alert.textFields.firstMatch
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: Constants.usedTag.count) + Constants.otherTag)
        tapAlertButton(alert.buttons["Save"])
        XCTAssertTrue(app.alerts.staticTexts["“\(Constants.otherTag)” already exists. Enter a different name."].waitForExistence(timeout: 5))
        capture("Tags — Rename, Name Exists")
    }

    func test_delete() {
        openTags()
        waitFor(UITestIdentifiers.Tags.row(Constants.usedTag)).swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        app.buttons["Delete"].tap()
        _ = waitFor(UITestIdentifiers.Tags.deleteConfirmButton)
        capture("Tags — Delete")
    }

    func test_deletedUndo() {
        openTags()
        tapElement(UITestIdentifiers.Tags.addButton)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.textFields.firstMatch.typeText(Constants.unusedTag)
        alert.buttons["Add"].tap()
        waitFor(UITestIdentifiers.Tags.row(Constants.unusedTag)).swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        app.buttons["Delete"].tap()
        _ = waitFor(UITestIdentifiers.Tags.undoButton)
        capture("Tags — Deleted, Undo")
    }

    func test_largeText() {
        openTags(extraArguments: Constants.largestTextArguments)
        capture("Tags — Largest Text")
    }

    // MARK: - Picker

    func test_picker() {
        openPicker()
        capture("Tag Picker")
    }

    func test_pickerSearch() {
        openPicker()
        search("Fam")
        _ = waitFor(UITestIdentifiers.Tags.addRow)
        capture("Tag Picker — Search")
    }

    func test_pickerNoMatch() {
        openPicker()
        search("Road trip")
        _ = waitFor(UITestIdentifiers.Tags.addRow)
        capture("Tag Picker — No Match")
    }

    func test_pickerLargeText() {
        openPicker(extraArguments: Constants.largestTextArguments)
        capture("Tag Picker — Largest Text")
    }

    // MARK: - Constants

    private enum Constants {
        static let fixture = "demo"
        static let usedTag = "vacation"
        static let otherTag = "work"
        static let unusedTag = "kids"
        /// "Lunch delivery", today, tagged work.
        static let taggedAmount = "13.9"
        static let largestTextArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        /// Recent tags for the picker's Recent section (newest first).
        static let recentTagsArguments = ["-recentTags", "(family, subscription, work)"]
    }
}

// MARK: - Private Methods

private extension TagsScreenshotTests {
    func openTags(extraArguments: [String] = []) {
        launch(fixture: Constants.fixture, extraArguments: extraArguments)
        tapTab(UITestIdentifiers.TabBar.transactions)
        // Fixture data arrives after launch-time hydration: give the first wait a longer timeout.
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.taggedAmount), timeout: 15)
        openSettingsDestination(UITestIdentifiers.Settings.tagsRow)
        _ = waitFor(UITestIdentifiers.Tags.row(Constants.usedTag))
    }

    /// The picker over Edit Transaction for a transaction tagged work: Selected, Recent, All Tags.
    func openPicker(extraArguments: [String] = []) {
        launch(fixture: Constants.fixture, extraArguments: Constants.recentTagsArguments + extraArguments)
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.row(amount: Constants.taggedAmount))
        tapElement(UITestIdentifiers.Transactions.tagsAddButton)
        _ = waitFor(UITestIdentifiers.Tags.row(Constants.otherTag))
    }

    func search(_ text: String) {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }
}
