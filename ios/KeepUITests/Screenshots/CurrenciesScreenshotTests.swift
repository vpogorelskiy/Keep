import CoreUI
import XCTest

/// States match the Penpot page "Currencies": "Currency Picker", "Currencies", "Currency Details".
final class CurrenciesScreenshotTests: BaseScreenshotTest {
    func test_picker() {
        launch(fixture: "demo")
        openAccountCurrencyPicker()
        capture("Currency Picker")
    }

    func test_pickerSearch() {
        launch(fixture: "demo")
        openAccountCurrencyPicker()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("dinar")
        _ = waitFor(UITestIdentifiers.Currencies.row(code: "RSD"))
        capture("Currency Picker — Search")
    }

    func test_manage() {
        launch(fixture: "demo")
        openCurrencies()
        capture("Currencies")
    }

    func test_details() {
        launch(fixture: "demo")
        openCurrencies()
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))
        _ = waitFor(UITestIdentifiers.Currencies.pinToggle)
        capture("Currency Details")
    }

    func test_detailsCustomRate() {
        launch(fixture: "demo")
        openCurrencies()
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))
        waitFor(UITestIdentifiers.Currencies.customRateToggle).switches.firstMatch.tap()
        _ = waitFor(UITestIdentifiers.Currencies.rateField)
        capture("Currency Details — Custom Rate")
    }

    func test_detailsInvalidRate() {
        launch(fixture: "demo")
        openCurrencies()
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))
        waitFor(UITestIdentifiers.Currencies.customRateToggle).switches.firstMatch.tap()
        let field = waitFor(UITestIdentifiers.Currencies.rateField)
        // The text is right-aligned: tap inside its end (the field has padding) so the deletes clear it.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let length = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: length) + "0")
        capture("Currency Details — Invalid Rate")
    }

    func test_detailsMakeDefault() {
        launch(fixture: "demo")
        openCurrencies()
        tapElement(UITestIdentifiers.Currencies.row(code: "EUR"))
        revealElement(UITestIdentifiers.Currencies.makeDefaultToggle, in: UITestIdentifiers.Currencies.details)
        waitFor(UITestIdentifiers.Currencies.makeDefaultToggle).switches.firstMatch.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Currencies.customRateToggle))
        capture("Currency Details — Make Default")
    }

    func test_detailsDefaultCurrency() {
        launch(fixture: "demo")
        openCurrencies()
        tapElement(UITestIdentifiers.Currencies.row(code: "USD"))
        _ = waitFor(UITestIdentifiers.Currencies.defaultCurrencyRow)
        capture("Currency Details — Default Currency")
    }
}

// MARK: - Private Methods

private extension CurrenciesScreenshotTests {
    func openCurrencies() {
        // Fixture accounts arrive after hydration; wait so their currencies are pinned.
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Euro Savings"), timeout: 15)
        openSettingsDestination(UITestIdentifiers.Settings.currenciesRow)
        _ = waitFor(UITestIdentifiers.Currencies.row(code: "EUR"))
    }

    func openAccountCurrencyPicker() {
        openAccounts()
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Euro Savings"), timeout: 15)
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        tapElement(UITestIdentifiers.Accounts.currencyRow)
        _ = waitFor(UITestIdentifiers.Currencies.row(code: "EUR"))
    }
}
