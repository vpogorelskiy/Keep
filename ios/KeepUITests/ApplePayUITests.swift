import CoreUI
import XCTest

/// Settings › Apple Pay. Needs an iOS 27 simulator: the Settings row is hidden below.
final class ApplePayUITests: BaseUITest {
    // MARK: - Public Variables

    override var launchFixture: String? { Constants.fixture }

    override var extraLaunchArguments: [String] {
        testMethodName == "testApplePayRowOpensTheSetupChecklist" ? [] : [AppLaunchArguments.applePay, "connected"]
    }

    // MARK: - Tests

    func testApplePayRowOpensTheSetupChecklist() {
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)

        assertNavigationBarTitle("Apple Pay")
        for step in ["addShortcut", "testShortcut", "turnOnAutomation", "allowNotifications", "firstPayment"] {
            XCTAssertTrue(waitFor(UITestIdentifiers.ApplePay.step(step)).exists, step)
        }
        XCTAssertEqual(element(UITestIdentifiers.ApplePay.step("testShortcut")).value as? String, "Not done")
        // Debug has the dev shortcut's link (KEEP_APPLE_PAY_SHORTCUT_URL). Not tapped: it leaves the app.
        XCTAssertTrue(element(UITestIdentifiers.ApplePay.stepButton("addShortcut")).isEnabled)
        XCTAssertFalse(element(UITestIdentifiers.ApplePay.cardPicker("DebitMastercard")).exists)
    }

    func testConnected_cardAccountCanBeChanged() {
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        let picker = waitFor(UITestIdentifiers.ApplePay.cardPicker("DebitMastercard"), timeout: 15)
        XCTAssertEqual(element(UITestIdentifiers.ApplePay.step("firstPayment")).value as? String, "Done")
        XCTAssertTrue(picker.label.contains("Everyday Card"))

        picker.tap()
        app.buttons["Cash"].firstMatch.tap()

        XCTAssertTrue(waitForLabel(of: picker, containing: "Cash"))
    }

    /// AC #13: confirming the payment's draft with another account offers to change the card's.
    func testConfirmingWithAnotherAccount_AlwaysUse_ChangesTheCardsAccount() {
        tapTab(UITestIdentifiers.TabBar.transactions)
        // The fixture is loaded after launch-time hydration.
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.draftAmount), timeout: 15)
        tapElement(UITestIdentifiers.Transactions.row(amount: Constants.draftAmount))
        selectAccountInForm(accountName: "Cash", accountRowIdentifier: UITestIdentifiers.Transactions.accountRow)
        tapElement(UITestIdentifiers.Transactions.saveButton)

        let alwaysUse = app.alerts.buttons["Always Use"]
        XCTAssertTrue(alwaysUse.waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.staticTexts["Always use Cash for DebitMastercard?"].exists)
        alwaysUse.tap()

        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        let picker = waitFor(UITestIdentifiers.ApplePay.cardPicker("DebitMastercard"))
        XCTAssertTrue(waitForLabel(of: picker, containing: "Cash"))
    }

    /// A category the merchant doesn't get yet asks after the card question; Always Use
    /// changes the merchant's category for its next payments.
    func testConfirmingWithANewCategory_AsksAfterTheCardQuestion_AlwaysUse_LearnsIt() {
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.draftAmount), timeout: 15)
        tapElement(UITestIdentifiers.Transactions.row(amount: Constants.draftAmount))
        selectAccountInForm(accountName: "Cash", accountRowIdentifier: UITestIdentifiers.Transactions.accountRow)
        selectCategoryInForm(categoryName: Constants.newCategory, categoryRowIdentifier: UITestIdentifiers.Transactions.categoryRow)
        tapElement(UITestIdentifiers.Transactions.saveButton)

        let cardQuestion = app.alerts.staticTexts["Always use Cash for DebitMastercard?"]
        XCTAssertTrue(cardQuestion.waitForExistence(timeout: 5))
        app.alerts.buttons["Only This Time"].tap()

        let merchantQuestion = app.alerts.staticTexts["Always use \(Constants.newCategory) for Lidl?"]
        XCTAssertTrue(merchantQuestion.waitForExistence(timeout: 5), "the merchant's question follows the card's")
        app.alerts.buttons["Always Use"].tap()

        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        tapElement(UITestIdentifiers.ApplePay.merchantsRow)
        let lidl = waitFor(UITestIdentifiers.ApplePay.merchantRow("Lidl"))
        XCTAssertTrue(waitForLabel(of: lidl, containing: Constants.newCategory))
    }

    // MARK: - Constants

    private enum Constants {
        /// Lidl maps to Groceries in the fixture.
        static let newCategory = "Restaurants & cafes"
        static let fixture = "apple-pay"
        /// The Lidl payment's draft, as its row's identifier shows the amount.
        static let draftAmount = "5.8"
    }
}

// MARK: - Private Methods

private extension ApplePayUITests {
    func waitForLabel(
        of element: XCUIElement,
        containing text: String
    ) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 5) == .completed
    }
}
