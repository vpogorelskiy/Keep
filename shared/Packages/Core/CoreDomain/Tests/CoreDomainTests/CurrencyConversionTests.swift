import CoreDomain
import XCTest

final class CurrencyConversionTests: XCTestCase {
    private let rates: [String: Double] = ["USD": 1.0, "EUR": 0.5, "JPY": 150, "ZERO": 0]

    func testConvert_SameCurrency_ReturnsAmount() {
        XCTAssertEqual(CurrencyConversion.convert(40, from: "EUR", to: "EUR", ratesByCode: rates), 40)
    }

    func testConvert_FromDefaultCurrency_MultipliesByTargetRate() {
        XCTAssertEqual(CurrencyConversion.convert(100, from: "USD", to: "EUR", ratesByCode: rates), 50)
    }

    func testConvert_BetweenNonDefaultCurrencies_UsesCrossRate() {
        XCTAssertEqual(CurrencyConversion.convert(10, from: "EUR", to: "JPY", ratesByCode: rates), 3000)
    }

    func testConvert_MissingRate_FallsBackToOneToOne() {
        XCTAssertEqual(CurrencyConversion.convert(100, from: "USD", to: "GBP", ratesByCode: rates), 100)
        XCTAssertEqual(CurrencyConversion.convert(100, from: "GBP", to: "USD", ratesByCode: rates), 100)
    }

    func testConvert_NonPositiveRate_FallsBackToOneToOne() {
        XCTAssertEqual(CurrencyConversion.convert(100, from: "USD", to: "ZERO", ratesByCode: rates), 100)
    }

    func testConvert_EmptyCurrencyCode_FallsBackToOneToOne() {
        XCTAssertEqual(CurrencyConversion.convert(100, from: "", to: "EUR", ratesByCode: rates), 100)
        XCTAssertEqual(CurrencyConversion.convert(100, from: "USD", to: "", ratesByCode: rates), 100)
    }
}
