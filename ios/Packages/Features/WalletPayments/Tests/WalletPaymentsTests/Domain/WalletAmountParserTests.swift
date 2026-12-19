import CoreDomain
import XCTest
@testable import WalletPayments

final class WalletAmountParserTests: XCTestCase {
    // MARK: - Samples recorded on an iPhone

    func testRecordedSamples() {
        XCTAssertEqual(parse("580\u{A0}RSD"), expected("580", "RSD"))
        XCTAssertEqual(parse("125\u{A0}RSD"), expected("125", "RSD"))
        XCTAssertEqual(parse("365\u{A0}RSD"), expected("365", "RSD"))
        XCTAssertEqual(parse("6.471\u{A0}RSD"), expected("6471", "RSD"))
    }

    // MARK: - Separators

    func testPlainSpaceAndLowercaseCode() {
        XCTAssertEqual(parse("580 rsd"), expected("580", "RSD"))
    }

    func testCodeBeforeNumber() {
        XCTAssertEqual(parse("EUR\u{A0}12.50"), expected("12.50", "EUR"))
    }

    func testDecimalPointAndDecimalComma() {
        XCTAssertEqual(parse("12.5 EUR"), expected("12.5", "EUR"))
        XCTAssertEqual(parse("12,50 EUR"), expected("12.50", "EUR"))
    }

    func testCommaGroupsBeforeThreeDigits() {
        XCTAssertEqual(parse("1,250 USD"), expected("1250", "USD"))
    }

    func testBothMarksTheLastIsDecimal() {
        XCTAssertEqual(parse("1.234,56 EUR"), expected("1234.56", "EUR"))
        XCTAssertEqual(parse("1,234.56 USD"), expected("1234.56", "USD"))
    }

    func testRepeatedMarkOnlyGroups() {
        XCTAssertEqual(parse("1.234.567 RSD"), expected("1234567", "RSD"))
    }

    func testSpaceAndApostropheGroups() {
        XCTAssertEqual(parse("1\u{202F}234,50 EUR"), expected("1234.50", "EUR"))
        XCTAssertEqual(parse("1'234.50 CHF"), expected("1234.50", "CHF"))
    }

    func testThreeDigitsAreDecimalsForThreeDigitCurrency() {
        XCTAssertEqual(parse("1.250 KWD"), expected("1.250", "KWD"))
    }

    // MARK: - Symbols

    func testSymbolResolvesToTheFirstMatchingCandidate() {
        let candidates = [
            WalletCurrencyCandidate(code: "SEK", symbol: "kr"),
            WalletCurrencyCandidate(code: "NOK", symbol: "kr"),
        ]
        XCTAssertEqual(parse("125 kr", candidates: candidates), expected("125", "SEK"))
        XCTAssertEqual(parse("$4.50", candidates: [usd]), expected("4.50", "USD"))
    }

    func testUnknownSymbolIsUnreadable() {
        XCTAssertNil(parse("£4.50", candidates: [usd]))
    }

    // MARK: - Unreadable

    func testUnreadableTexts() {
        let unreadable = [
            "",
            "   ",
            "RSD",
            "580",
            "-580 RSD",
            "USD 5 EUR",
            "12.34.5 EUR",
            "1,23.45 EUR",
            "1.2345 EUR",
            "0 RSD",
            "abc RSD",
            "5 RSDX",
        ]
        for text in unreadable {
            XCTAssertNil(parse(text, candidates: [usd]), "\"\(text)\" should be unreadable")
        }
    }

    // MARK: - Private Variables

    private let usd = WalletCurrencyCandidate(code: "USD", symbol: "$")
}

// MARK: - Private Methods

private extension WalletAmountParserTests {
    func parse(
        _ text: String,
        candidates: [WalletCurrencyCandidate] = []
    ) -> WalletAmount? {
        WalletAmountParser().parse(text, candidates: candidates)
    }

    func expected(
        _ number: String,
        _ code: String
    ) -> WalletAmount? {
        Amount(string: number).map { WalletAmount(amount: $0, currencyCode: code) }
    }
}
