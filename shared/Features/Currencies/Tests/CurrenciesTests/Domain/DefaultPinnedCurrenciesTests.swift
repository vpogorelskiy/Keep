import XCTest
@testable import Currencies

final class DefaultPinnedCurrenciesTests: XCTestCase {
    private let available: Set<String> = ["RSD", "EUR", "USD", "AUD", "NZD", "MOP", "HKD", "CNY", "DKK", "SEK", "NOK", "GBP"]

    func testLocalThenEuroAndDollar() {
        XCTAssertEqual(
            DefaultPinnedCurrencies.currencyIds(localCurrencyId: "RSD", regionCode: "RS", availableIds: available),
            ["RSD", "EUR", "USD"]
        )
    }

    func testDeduplicatesLocalEuro() {
        XCTAssertEqual(
            DefaultPinnedCurrencies.currencyIds(localCurrencyId: "EUR", regionCode: "DE", availableIds: available),
            ["EUR", "USD"]
        )
    }

    func testRegionalExtras() {
        XCTAssertEqual(
            DefaultPinnedCurrencies.currencyIds(localCurrencyId: "AUD", regionCode: "AU", availableIds: available),
            ["AUD", "EUR", "USD", "NZD"]
        )
    }

    func testCappedAtFive() {
        XCTAssertEqual(
            DefaultPinnedCurrencies.currencyIds(localCurrencyId: "MOP", regionCode: "MO", availableIds: available),
            ["MOP", "EUR", "USD", "HKD", "CNY"]
        )
    }

    func testSkipsUnavailableCodes() {
        XCTAssertEqual(
            DefaultPinnedCurrencies.currencyIds(localCurrencyId: "XYZ", regionCode: nil, availableIds: available),
            ["EUR", "USD"]
        )
    }
}
