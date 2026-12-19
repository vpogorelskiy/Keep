import CoreDomain
import CurrenciesApi
import XCTest
@testable import Overview

final class CurrencyConverterTests: XCTestCase {
    func testConvertsAccountAmountsToTheDefaultCurrency() {
        XCTAssertEqual(sut.toDefault(90, accountId: "eur"), 100, "90 EUR at 0.9 per USD")
        XCTAssertEqual(sut.toDefault(90, accountId: "usd"), 90)
    }

    func testUnknownAccountCountsAsDefaultCurrency() {
        XCTAssertEqual(sut.toDefault(42, accountId: "missing"), 42)
    }
}

// MARK: - Private Methods

private extension CurrencyConverterTests {
    /// USD default; "usd" (USD) and "eur" (EUR at 0.9 per USD).
    var sut: CurrencyConverter {
        CurrencyConverter(
            defaultCurrencyCode: "USD",
            currencies: [
                Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 1.0),
                Currency(id: "EUR", name: "EUR", symbol: "€", country: "EU", exchangeRate: 0.9)
            ],
            accounts: [
                Account(id: "usd", name: "USD", type: .cash, currencyCode: "USD"),
                Account(id: "eur", name: "EUR", type: .cash, currencyCode: "EUR")
            ]
        )
    }
}
