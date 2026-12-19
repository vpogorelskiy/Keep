import CoreUI
import XCTest

/// The Repeat sheet over Add Transaction (Penpot "Recurring Transactions"). Create as has its
/// own card; its footnote says where the rule lives (this iPhone for Draft, the space for Transaction).
/// Then "Keep from this transaction" (Account, Amount, Tags; only Tags for Transaction) and Remind me.
final class RepeatSheetScreenshotTests: BaseScreenshotTest {
    /// Opened from a form with Repeat off: Monthly, Create as Draft.
    func test_draft() {
        openRepeatSheet()
        _ = waitFor(UITestIdentifiers.Repeat.createAsFootnote)
        capture("Draft")
    }

    /// Draft with Account off: Amount off and disabled, the longer footnote.
    func test_anyAccount() {
        openRepeatSheet()
        waitFor(UITestIdentifiers.Repeat.keepAccountToggle).switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { self.value(of: UITestIdentifiers.Repeat.keepAccountToggle) == Constants.off })
        capture("Any Account")
    }

    /// Create as Transaction: only the Tags switch.
    func test_automatic() {
        openRepeatSheet()
        chooseMenuOption(Constants.createAsTransaction, in: UITestIdentifiers.Repeat.createAsMenu)
        XCTAssertTrue(waitUntil { self.value(of: UITestIdentifiers.Repeat.createAsMenu) == Constants.createAsTransaction })
        capture("Automatic")
    }

    /// The Repeat menu open over the sheet.
    func test_repeatMenu() {
        openRepeatSheet()
        tapElement(UITestIdentifiers.Repeat.frequencyMenu)
        XCTAssertTrue(app.buttons[Constants.weekly].firstMatch.waitForExistence(timeout: 3))
        capture("Repeat Menu")
    }
}

// MARK: - Private Methods

private extension RepeatSheetScreenshotTests {
    func openRepeatSheet() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
        enterAmountOnKeypad("15.99")
        selectCategoryInForm(categoryName: Constants.category, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.repeatButton)
        _ = waitFor(UITestIdentifiers.Repeat.summary)
    }

    func chooseMenuOption(
        _ title: String,
        in menuIdentifier: String
    ) {
        tapElement(menuIdentifier)
        let option = app.buttons[title].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 3), "No \(title) in \(menuIdentifier)")
        option.tap()
    }

    func value(of identifier: String) -> String? {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.value as? String
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "demo"
    static let category = "Food"
    static let createAsTransaction = "Transaction"
    static let weekly = "Weekly"
    /// A switch's accessibility value when off.
    static let off = "0"
}
