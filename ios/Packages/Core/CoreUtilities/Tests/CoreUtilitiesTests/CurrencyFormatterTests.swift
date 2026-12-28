@testable import CoreUtilities
import XCTest

/// Expected strings use `\u{00A0}` for the no-break spaces Foundation puts between number, word and currency.
final class CurrencyFormatterTests: XCTestCase {
    // MARK: - Full amounts

    func testFormatUsesTheCurrencysOwnFractionDigits() {
        let locale = Locale(identifier: "en_US")
        let amount = Decimal(string: "1234.5") ?? 0
        XCTAssertEqual(CurrencyFormatter.format(amount: 1_234, currencyCode: "JPY", locale: locale), "¥1,234")
        XCTAssertEqual(CurrencyFormatter.format(amount: 1_234, currencyCode: "HUF", locale: locale), "HUF\u{00A0}1,234")
        XCTAssertEqual(CurrencyFormatter.format(amount: amount, currencyCode: "USD", locale: locale), "$1,234.50")
        XCTAssertEqual(CurrencyFormatter.format(amount: amount, currencyCode: "KWD", locale: locale), "KWD\u{00A0}1,234.500")
        // The currency isn't known yet.
        XCTAssertTrue(CurrencyFormatter.format(amount: amount, currencyCode: "", locale: locale).hasSuffix("1,234.50"))
    }

    // MARK: - Compact: thousands and millions

    func testCompactUsesTheLocalesOwnAbbreviationAndCurrencyPlace() {
        let cases: [Case] = [
            Case("en_US", "USD", 55_612, "$55.6K"),
            Case("en_US", "USD", 1_234_567, "$1.2M"),
            Case("ru_RU", "RUB", 55_612, "55,6\u{00A0}тыс.\u{00A0}₽"),
            Case("ru_RU", "RUB", 1_234_567, "1,2\u{00A0}млн\u{00A0}₽"),
            Case("cs_CZ", "CZK", 14_200, "14,2\u{00A0}tis.\u{00A0}Kč"),
            Case("cs_CZ", "CZK", 2_500_000, "2,5\u{00A0}mil.\u{00A0}Kč"),
            Case("uk_UA", "UAH", 25_300, "25,3\u{00A0}тис.\u{00A0}₴"),
            Case("uk_UA", "UAH", 1_234_567, "1,2\u{00A0}млн\u{00A0}₴"),
            Case("ro_RO", "RON", 1_234_567, "1,2\u{00A0}mil.\u{00A0}RON"),
            Case("pt_BR", "BRL", 3_100, "R$\u{00A0}3,1\u{00A0}mil"),
            Case("pt_BR", "BRL", 1_234_567, "R$\u{00A0}1,2\u{00A0}mi"),
            Case("sr_RS", "RSD", 55_612, "55,6\u{00A0}хиљ.\u{00A0}RSD"),
            Case("sr_RS", "RSD", 1_234_567, "1,2\u{00A0}мил.\u{00A0}RSD"),
            Case("en_US", "RSD", 55_612, "RSD\u{00A0}55.6K")
        ]
        for item in cases {
            XCTAssertEqual(item.compact, item.expected, item.description)
        }
    }

    func testCompactNeverAppendsALatinKAfterTheCurrency() {
        let cases: [Case] = [
            Case("ru_RU", "RUB", 55_612, ""),
            Case("cs_CZ", "CZK", 14_200, ""),
            Case("uk_UA", "UAH", 25_300, ""),
            Case("ro_RO", "RON", 3_000, ""),
            Case("pt_BR", "BRL", 3_100, "")
        ]
        for item in cases {
            XCTAssertFalse(item.compact.hasSuffix("K"), item.description + " → " + item.compact)
        }
    }

    func testCompactRoundsUpToTheNextUnit() {
        XCTAssertEqual(Case("en_US", "USD", 999_950, "").compact, "$1M")
    }

    func testCompactKeepsTheSignOfNegativeAmounts() {
        let item = Case("en_US", "USD", -55_612, "-$55.6K")
        XCTAssertEqual(item.compact, item.expected)
        XCTAssertEqual(item.pattern, item.expected)
    }

    // MARK: - Compact: below the threshold

    func testCompactShowsAmountsBelowAThousandInFull() {
        let cases: [Case] = [
            Case("en_US", "USD", 0, "$0.00"),
            Case("en_US", "USD", 999, "$999.00"),
            Case("en_US", "USD", Decimal(string: "999.5") ?? 0, "$999.50"),
            Case("en_US", "USD", -999, "-$999.00"),
            Case("ru_RU", "RUB", Decimal(string: "999.5") ?? 0, "999,50\u{00A0}₽")
        ]
        for item in cases {
            XCTAssertEqual(item.compact, item.expected, item.description)
        }
    }

    // MARK: - Compact notation (chart axis)

    func testCompactNotationDropsDecimalsBelowAThousand() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(CurrencyFormatter.formatCompactNotation(amount: 500, currencyCode: "USD", locale: locale), "$500")
        XCTAssertEqual(CurrencyFormatter.formatCompactNotation(amount: 0, currencyCode: "USD", locale: locale), "$0")
        XCTAssertEqual(CurrencyFormatter.formatCompactNotation(amount: 2_500, currencyCode: "USD", locale: locale), "$2.5K")
    }

    // MARK: - iOS 17 fallback

    func testPatternFallbackMatchesTheExpectedStrings() {
        let cases: [Case] = [
            Case("en_US", "USD", 55_612, "$55.6K"),
            Case("en_US", "USD", 500, "$500"),
            Case("ru_RU", "RUB", 55_612, "55,6\u{00A0}тыс.\u{00A0}₽"),
            Case("cs_CZ", "CZK", 2_500_000, "2,5\u{00A0}mil.\u{00A0}Kč"),
            Case("ro_RO", "RON", 1_234_567, "1,2\u{00A0}mil.\u{00A0}RON"),
            Case("pt_BR", "BRL", 3_100, "R$\u{00A0}3,1\u{00A0}mil"),
            Case("en_US", "RSD", 55_612, "RSD\u{00A0}55.6K")
        ]
        for item in cases {
            XCTAssertEqual(item.pattern, item.expected, item.description)
        }
    }

    // The fallback never runs on Android, and Foundation there words some locales differently (es, ro, nb, ar, he).
    #if !os(Android)
    func testPatternFallbackMatchesFoundationsCompactCurrency() throws {
        guard #available(iOS 18, macOS 15, *) else {
            throw XCTSkip("Foundation's compact currency notation needs iOS 18")
        }
        let locales = ["en_US", "en_GB", "ru_RU", "de_DE", "fr_FR", "es_ES", "pt_BR", "pl_PL", "cs_CZ", "uk_UA",
                       "ro_RO", "hu_HU", "sr_Latn_RS", "sv_SE", "nb_NO", "fi_FI", "ja_JP", "ar_SA", "he_IL", "hi_IN"]
        let currencies = ["USD", "EUR", "RUB", "RSD", "JPY"]
        let amounts: [Decimal] = [0, 500, 55_612, 999_950, 1_234_567, -55_612]
        // Hebrew negatives differ only in where the invisible bidi marks sit around the minus; Hebrew isn't
        // an app language.
        let rightToLeftWithoutNegatives: Set = ["he_IL"]
        for identifier in locales {
            let locale = Locale(identifier: identifier)
            for currency in currencies {
                for amount in amounts where amount >= 0 || !rightToLeftWithoutNegatives.contains(identifier) {
                    XCTAssertEqual(
                        CurrencyFormatter.patternCompactNotation(amount: amount, currencyCode: currency, locale: locale),
                        CurrencyFormatter.systemCompactNotation(amount: amount, currencyCode: currency, locale: locale),
                        "\(identifier) \(currency) \(amount)"
                    )
                }
            }
        }
    }
    #endif
}

// MARK: - Case

private struct Case: CustomStringConvertible {
    // MARK: - Public Variables

    let locale: Locale
    let currencyCode: String
    let amount: Decimal
    let expected: String

    var compact: String {
        CurrencyFormatter.formatCompact(amount: amount, currencyCode: currencyCode, locale: locale)
    }

    var pattern: String {
        CurrencyFormatter.patternCompactNotation(amount: amount, currencyCode: currencyCode, locale: locale)
    }

    var description: String { "\(locale.identifier) \(currencyCode) \(amount)" }

    // MARK: - Constructors

    init(
        _ locale: String,
        _ currencyCode: String,
        _ amount: Decimal,
        _ expected: String
    ) {
        self.locale = Locale(identifier: locale)
        self.currencyCode = currencyCode
        self.amount = amount
        self.expected = expected
    }
}
