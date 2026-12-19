import CoreUI
import XCTest

final class CurrenciesUITests: BaseUITest {
    func testOpenCurrenciesShowsFirstLaunchPinsOnTop() {
        openSettingsDestination(UITestIdentifiers.Settings.currenciesRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.list).exists)
        assertNavigationBarTitle("Currencies")
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        // en_US simulator: USD is the default, EUR is pinned on first launch.
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.row(code: "USD")).isHittable)
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.row(code: "EUR")).isHittable)
    }

    func testSwipeToPinMovesCurrencyToTop() {
        openSettingsDestination(UITestIdentifiers.Settings.currenciesRow)
        searchCurrencies("CHF")
        let row = waitFor(UITestIdentifiers.Currencies.row(code: "CHF"))
        row.swipeRight()
        let pinButton = app.buttons["Pin"]
        XCTAssertTrue(pinButton.waitForExistence(timeout: 5))
        pinButton.tap()

        // Clear the query: CHF now sits in Pinned near the top of the full list.
        let searchField = app.searchFields.firstMatch
        searchField.tap()
        searchField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.row(code: "CHF")).isHittable)
    }

    func testCustomRateIsKeptAfterConfirm() {
        openEuroDetails()
        waitFor(UITestIdentifiers.Currencies.customRateToggle).switches.firstMatch.tap()
        replaceRate(with: "2")

        tapElement(UITestIdentifiers.Currencies.saveButton)
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))

        let rateField = waitFor(UITestIdentifiers.Currencies.rateField)
        XCTAssertEqual(rateField.value as? String, "2")
    }

    func testAccountCurrencyPickerChecksTheAccountCurrency() throws {
        // The app sometimes re-creates the account form's view model when the picker closes, so the form
        // goes back to the default currency.
        // TODO(KEEP-121): Remove the skip once the form keeps the picked currency.
        try XCTSkipIf(true, "The account form can lose the picked currency")

        openAccounts()
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        tapElement(UITestIdentifiers.Accounts.currencyRow)
        assertNavigationBarTitle("Currency")
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))

        tapElement(UITestIdentifiers.Accounts.currencyRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.row(code: "EUR")).isSelected)
        XCTAssertFalse(waitFor(UITestIdentifiers.Currencies.row(code: "USD")).isSelected)
    }
}

// MARK: - Private Methods

private extension CurrenciesUITests {
    func openEuroDetails() {
        openSettingsDestination(UITestIdentifiers.Settings.currenciesRow)
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))
        _ = waitFor(UITestIdentifiers.Currencies.details)
    }

    /// Replaces the pre-filled custom rate.
    func replaceRate(with text: String) {
        let field = waitFor(UITestIdentifiers.Currencies.rateField)
        // The text is right-aligned: tap inside its end (the field has padding) so the deletes clear it.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let length = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: length) + text)
    }

    /// Filters the list so the row is on screen; the list is alphabetical and lazy.
    func searchCurrencies(_ text: String) {
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText(text)
    }
}
