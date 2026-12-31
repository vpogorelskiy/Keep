import CoreUI
import XCTest

final class AccountsUITests: BaseUITest {
    override var launchFixture: String? {
        Self.fixtureTests.contains(testMethodName) ? UITestFixture.base : nil
    }

    func testAddAccountViaAddAccountRow() {
        addAccount(named: "Test Account")
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.row(name: "Test Account")).exists, "New account not listed: \(rowsSummary())")
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.addAccountRow).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.netWorthCard).exists, "No net worth card with an account")
    }

    func testEmptyStateShowsOnlyAddAccount() {
        openAccounts()
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.addAccountRow).exists)
        XCTAssertFalse(element(UITestIdentifiers.Accounts.netWorthCard).exists, "Net worth card shown without accounts")
        XCTAssertFalse(element(UITestIdentifiers.Accounts.menuButton).exists, "Group-by menu shown without accounts")
    }

    func testDefaultMarkerFollowsDefaultAccount() {
        addAccount(named: "First Account")
        addAccount(named: "Second Account")
        let first = UITestIdentifiers.Accounts.row(name: "First Account")
        let second = UITestIdentifiers.Accounts.row(name: "Second Account")
        // The first account becomes the default automatically; the star (read as "Default account")
        // arrives asynchronously.
        XCTAssertTrue(waitForLabel(of: first, toContain: Constants.defaultMarker), "First account isn't marked Default: \(rowsSummary())")
        XCTAssertFalse(waitFor(second).label.contains(Constants.defaultMarker), "Second account is marked Default too: \(rowsSummary())")

        let cell = app.collectionViews.cells.containing(.any, identifier: second).firstMatch
        cell.swipeRight()
        let setDefault = app.buttons["Set as Default"].firstMatch
        XCTAssertTrue(setDefault.waitForExistence(timeout: BaseUITest.loadedMachineTimeout), "No Set as Default swipe action: \(rowsSummary())")
        setDefault.tap()

        // Check the rows are still there first, so a vanished row and a stale label fail differently.
        XCTAssertTrue(waitFor(second).exists, "Second account row vanished after Set as Default: \(rowsSummary())")
        XCTAssertTrue(waitFor(first).exists, "First account row vanished after Set as Default: \(rowsSummary())")
        XCTAssertTrue(waitForLabel(of: second, toContain: Constants.defaultMarker), "Second account isn't marked Default: \(rowsSummary())")
        XCTAssertFalse(waitFor(first).label.contains(Constants.defaultMarker), "First account still marked Default: \(rowsSummary())")
        // Both are in one section: the new default moves to its top (animated, so wait for it).
        XCTAssertTrue(
            waitUntil(timeout: BaseUITest.loadedMachineTimeout) { element(second).frame.minY < element(first).frame.minY },
            "The new default isn't first in its section: \(rowsSummary())"
        )
    }

    func testAccountRowTapOpensEditForm() {
        openFixtureAccounts()
        tapElement(UITestIdentifiers.Accounts.row(name: UITestFixtureData.mainAccount))
        let nameField = waitFor(UITestIdentifiers.Accounts.nameField)
        XCTAssertEqual(nameField.value as? String, UITestFixtureData.mainAccount, "Edit form isn't prefilled with the account name")
        assertNavigationBarTitle("Edit Account")
    }

    func testGroupingMenu_ShowsGroupByWithTheThreeOptions() {
        openFixtureAccounts()
        // Category is the default: the list opens on the category sections.
        XCTAssertTrue(app.staticTexts["Cash & Bank"].waitForExistence(timeout: 3), "List doesn't open grouped by category: \(rowsSummary())")
        tapElement(UITestIdentifiers.Accounts.menuButton)
        XCTAssertTrue(app.staticTexts["Group by:"].waitForExistence(timeout: 3), "No 'Group by:' title in the menu")
        for title in ["Category", "Type", "Currency"] {
            XCTAssertTrue(app.buttons[title].exists, "No '\(title)' option in the Group-by menu")
        }
        // Choosing the already-selected option just closes the menu.
        app.buttons["Category"].tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.row(name: UITestFixtureData.mainAccount)).exists, "Menu choice lost the list: \(rowsSummary())")
    }

    func testChooseTypeGrouping_RegroupsSectionsLive() {
        openFixtureAccounts()
        chooseAccountsGrouping(.type, untilHeader: "Bank account")
        XCTAssertFalse(app.staticTexts["Cash & Bank"].exists, "Category header still shown after switching to Type: \(rowsSummary())")
    }

    func testChooseCurrencyGrouping_RegroupsSectionsLive() {
        openFixtureAccounts()
        chooseAccountsGrouping(.currency, untilHeader: "USD")
        XCTAssertFalse(app.staticTexts["Cash & Bank"].exists, "Category header still shown after switching to Currency: \(rowsSummary())")
    }

    func testEmptyStateAddAccountOpensAddAccount() {
        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.nameField).exists)
        assertNavigationBarTitle("Add Account")
    }

    func testPickedIconIsSavedAndSelectedOnEdit() {
        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        let nameField = waitFor(UITestIdentifiers.Accounts.nameField)
        nameField.tap()
        nameField.typeText("Coffee Fund")

        openIconPicker(from: UITestIdentifiers.Accounts.iconRow)
        searchAndSelectIcon("coffee", iconId: "coffee")
        tapElement(UITestIdentifiers.IconPicker.confirmButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IconPicker.confirmButton), "Confirm didn't dismiss the sheet")
        tapElement(UITestIdentifiers.Accounts.saveButton)

        tapElement(UITestIdentifiers.Accounts.row(name: "Coffee Fund"))
        openIconPicker(from: UITestIdentifiers.Accounts.iconRow)
        XCTAssertTrue(isIconSelected("coffee"), "Saved icon isn't selected on edit")
    }

    func testIconPickerSuggestsFromTheTypeWithoutANameAndLeadsWithFinance() {
        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        openIconPicker(from: UITestIdentifiers.Accounts.iconRow)

        assertIconPickerChipOrder(["suggested", "finance", "brands", "food", "health_beauty"])
    }

    func testClosingIconPickerKeepsTheAccountIcon() {
        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)

        openIconPicker(from: UITestIdentifiers.Accounts.iconRow)
        searchAndSelectIcon("coffee", iconId: "coffee")
        tapElement(UITestIdentifiers.IconPicker.closeButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IconPicker.confirmButton), "Close didn't dismiss the sheet")

        openIconPicker(from: UITestIdentifiers.Accounts.iconRow)
        searchIcons("coffee")
        XCTAssertFalse(isIconSelected("coffee"), "Close applied the selection")
    }

    func testPickedTypeIsSavedWithTheAccount() {
        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        let nameField = waitFor(UITestIdentifiers.Accounts.nameField)
        nameField.tap()
        nameField.typeText("Rainy Day")

        tapElement(UITestIdentifiers.Accounts.typeRow)
        assertNavigationBarTitle("Account Type")
        tapElement(UITestIdentifiers.Accounts.typeOption("savings"))
        XCTAssertTrue(
            waitForLabel(of: UITestIdentifiers.Accounts.typeRow, toContain: "Savings"),
            "Type row doesn't show the picked type: \(waitFor(UITestIdentifiers.Accounts.typeRow).label)"
        )

        tapElement(UITestIdentifiers.Accounts.saveButton)
        let row = UITestIdentifiers.Accounts.row(name: "Rainy Day")
        XCTAssertTrue(waitForLabel(of: row, toContain: "Savings"), "Saved account isn't a Savings account: \(rowsSummary())")
    }

    func testDeleteFromEditFormAsksToConfirmAndDeletesTheAccount() {
        openFixtureAccounts()
        let keep = UITestIdentifiers.Accounts.row(name: UITestFixtureData.mainAccount)
        let remove = UITestIdentifiers.Accounts.row(name: UITestFixtureData.savingsAccount)
        tapElement(remove)

        tapElement(UITestIdentifiers.Accounts.deleteAccountButton)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3), "No delete confirmation")
        XCTAssertTrue(alert.label.contains(UITestFixtureData.savingsAccount), "Alert names the wrong account: \(alert.label)")
        alert.buttons["Delete"].tap()

        XCTAssertTrue(waitForNonExistence(remove), "Deleted account is still listed: \(rowsSummary())")
        XCTAssertTrue(waitFor(keep).exists, "The other account disappeared: \(rowsSummary())")
    }

    func testSwipeDeleteAsksToConfirmAndDeletesThatAccount() {
        openFixtureAccounts()
        let keep = UITestIdentifiers.Accounts.row(name: UITestFixtureData.mainAccount)
        let delete = UITestIdentifiers.Accounts.row(name: UITestFixtureData.savingsAccount)
        _ = waitFor(delete)

        app.collectionViews.cells.containing(.any, identifier: delete).firstMatch.swipeLeft()
        tapElement(UITestIdentifiers.Accounts.swipeDelete)

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3), "No delete confirmation: \(rowsSummary())")
        XCTAssertTrue(alert.label.contains(UITestFixtureData.savingsAccount), "Alert names the wrong account: \(alert.label)")
        alert.buttons["Delete"].tap()

        XCTAssertTrue(waitForNonExistence(delete), "Deleted account is still listed: \(rowsSummary())")
        XCTAssertTrue(waitFor(keep).exists, "The other account disappeared: \(rowsSummary())")
    }

    // MARK: - Constants

    private enum Constants {
        /// What VoiceOver reads for the default account's star.
        static let defaultMarker = "Default account"
    }
}

// MARK: - Private Methods

private extension AccountsUITests {
    static let fixtureTests: Set<String> = [
        "testAccountRowTapOpensEditForm",
        "testGroupingMenu_ShowsGroupByWithTheThreeOptions",
        "testChooseTypeGrouping_RegroupsSectionsLive",
        "testChooseCurrencyGrouping_RegroupsSectionsLive",
        "testDeleteFromEditFormAsksToConfirmAndDeletesTheAccount",
        "testSwipeDeleteAsksToConfirmAndDeletesThatAccount"
    ]

    func openFixtureAccounts() {
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: UITestFixtureData.mainAccount))
    }

    func waitForLabel(of identifier: String, toContain text: String, timeout: TimeInterval = BaseUITest.loadedMachineTimeout) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    /// The account rows on screen with their labels, for failure messages.
    func rowsSummary() -> String {
        let rows = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", UITestIdentifiers.Accounts.rowPrefix))
            .allElementsBoundByIndex
        guard !rows.isEmpty else { return "no account rows" }
        return rows.map { "\($0.identifier) = \"\($0.label)\"" }.joined(separator: "; ")
    }
}
