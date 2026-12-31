import XCTest
import CurrenciesApi
@testable import Currencies

final class CurrencyRateFormatterTests: XCTestCase {
    private let sut = CurrencyRateFormatter(locale: Locale(identifier: "en_US"))

    func testFormatsByMagnitude() {
        XCTAssertEqual(sut.format(117.1834), "117.18")
        XCTAssertEqual(sut.format(1_084.216), "1,084.22")
        XCTAssertEqual(sut.format(1.08421), "1.0842")
        XCTAssertEqual(sut.format(1.5), "1.50")
        XCTAssertEqual(sut.format(0.0085337), "0.00853")
    }

    func testRateLineIsInverseOfStoredRate() {
        let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 0.008)

        let line = sut.rateLine(currencyId: "EUR", baseId: "RSD", basePerUnit: CurrencyRateFormatter.basePerUnit(eur))

        XCTAssertEqual(line, "1 EUR = 125.00 RSD")
    }

    func testNoRateGivesNil() {
        let missing = Currency(id: "XYZ", name: "X", symbol: "X", country: "X", exchangeRate: 0)

        XCTAssertNil(CurrencyRateFormatter.basePerUnit(missing))
    }

    func testEditableTextKeepsPrecisionForTinyRates() {
        XCTAssertEqual(sut.editableText(0.0000238095), "0.0000238095")
        XCTAssertEqual(sut.editableText(130), "130")
    }

    func testParseAcceptsCommaAndDot() {
        XCTAssertEqual(sut.parse("117.5"), 117.5)
        XCTAssertEqual(CurrencyRateFormatter(locale: Locale(identifier: "de_DE")).parse("117,5"), 117.5)
        XCTAssertNil(sut.parse("0"))
        XCTAssertNil(sut.parse("abc"))
    }
}
