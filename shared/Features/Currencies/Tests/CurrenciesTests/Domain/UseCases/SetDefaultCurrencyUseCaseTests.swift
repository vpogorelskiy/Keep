import XCTest
import CoreUtilities
import CurrenciesApi
@testable import Currencies

final class SetDefaultCurrencyUseCaseTests: XCTestCase {
    func testStoresDefaultPinsItAndRefreshesRates() async {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "USD")
        deps.preferences.seedPinsIfNeeded(["USD"])

        await SetDefaultCurrencyUseCaseImpl(deps: deps).execute(currencyId: "eur")

        XCTAssertEqual(deps.defaults.rawDefaultCurrencyId, "EUR")
        XCTAssertEqual(deps.preferences.pinnedCurrencyIds, ["EUR", "USD"])
        XCTAssertEqual(deps.refresh.callCount, 1)
    }

    func testRefreshFailureDoesNotUndoTheDefault() async {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "USD")
        deps.refresh.error = CurrenciesDataError.resourceNotFound

        await SetDefaultCurrencyUseCaseImpl(deps: deps).execute(currencyId: "EUR")

        XCTAssertEqual(deps.defaults.rawDefaultCurrencyId, "EUR")
    }

    func testSameCurrencyDoesNothing() async {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "USD")

        await SetDefaultCurrencyUseCaseImpl(deps: deps).execute(currencyId: "USD")

        XCTAssertEqual(deps.refresh.callCount, 0)
    }
}
