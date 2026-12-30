import Foundation
import XCTest
import CoreDomain

final class AmountTests: XCTestCase {
    // MARK: - Construction

    func test_decimal_isStoredInTenThousandths() {
        XCTAssertEqual(Amount(Decimal(string: "12.3456")!).rawValue, 123_456)
    }

    func test_decimal_roundsHalfAwayFromZero() {
        XCTAssertEqual(Amount(Decimal(string: "0.00005")!).rawValue, 1)
        XCTAssertEqual(Amount(Decimal(string: "-0.00005")!).rawValue, -1)
        XCTAssertEqual(Amount(Decimal(string: "0.00004")!).rawValue, 0)
    }

    func test_decimal_roundsOnceToFractionDigits() {
        XCTAssertEqual(Amount(Decimal(string: "2.12345")!, fractionDigits: 3), Amount(Decimal(string: "2.123")!))
        XCTAssertEqual(Amount(Decimal(string: "0.5")!, fractionDigits: 0), 1)
    }

    func test_approximateDouble_doesNotTruncateBinaryError() {
        // 0.29 is 0.28999999999999998 as a Double; truncating ×10⁴ would give 2899.
        XCTAssertEqual(Amount(approximately: 0.29)?.rawValue, 2_900)
        XCTAssertEqual(Amount(approximately: 0.1 + 0.2)?.rawValue, 3_000)
    }

    func test_approximateDouble_rejectsOutOfRangeAndNonFinite() {
        XCTAssertEqual(Amount(approximately: 1e12), Amount.maxInputMagnitude)
        XCTAssertNil(Amount(approximately: 1e13))
        XCTAssertNil(Amount(approximately: -1e20))
        XCTAssertNil(Amount(approximately: .infinity))
        XCTAssertNil(Amount(approximately: .nan))
    }

    func test_literals_areExact() {
        XCTAssertEqual((0.29 as Amount).rawValue, 2_900)
        XCTAssertEqual((5 as Amount).rawValue, 50_000)
    }

    func test_string_parsesPlainDecimals() {
        XCTAssertEqual(Amount(string: "12.5"), 12.5)
        XCTAssertEqual(Amount(string: "-3"), -3)
        XCTAssertEqual(Amount(string: ".5"), 0.5)
        XCTAssertEqual(Amount(string: "2.12345", fractionDigits: 3), Amount(Decimal(string: "2.123")!))
        XCTAssertEqual(Amount(string: "1500.5", fractionDigits: 0), 1_501)
        XCTAssertNil(Amount(string: "abc"))
        XCTAssertNil(Amount(string: "12abc"))
        XCTAssertNil(Amount(string: "1.2.3"))
        XCTAssertNil(Amount(string: "-"))
        XCTAssertNil(Amount(string: ""))
    }

    func test_string_rejectsMagnitudeAboveInputLimit() {
        XCTAssertEqual(Amount(string: "-1000000000000"), -Amount.maxInputMagnitude)
        XCTAssertNil(Amount(string: "1000000000000.0001"))
        XCTAssertNil(Amount(string: "-99999999999999999999"))
    }

    func test_hugeDecimal_isClamped() {
        XCTAssertEqual(Amount(Decimal(string: "1e30")!).rawValue, .max)
    }

    // MARK: - Arithmetic

    func test_repeatedAddition_isExact() {
        let total = Array(repeating: Amount(0.1), count: 10_000).sum()

        XCTAssertEqual(total, 1_000)
    }

    func test_decimal_roundTrips() {
        XCTAssertEqual(Amount(rawValue: 123_456).decimal, Decimal(string: "12.3456"))
    }

    func test_magnitudeAndNegation() {
        XCTAssertEqual((-Amount(7.5)).magnitude, 7.5)
        XCTAssertEqual(Amount(7.5) - 10, -2.5)
    }

    func test_extremes_saturateInsteadOfTrapping() {
        let max = Amount(rawValue: .max)
        let min = Amount(rawValue: .min)

        XCTAssertEqual(min.magnitude, max)
        XCTAssertEqual(-min, max)
        XCTAssertEqual(max + 1, max)
        XCTAssertEqual(min - 1, min)
        XCTAssertEqual(min + -1, min)
        XCTAssertEqual(max - -1, max)
        XCTAssertEqual(Array(repeating: Amount.maxInputMagnitude, count: 1_000).sum(), max)
    }

    // MARK: - Rounding

    func test_roundedToCurrencyPrecision() {
        let amount = Amount(Decimal(string: "1234.5678")!)

        XCTAssertEqual(amount.rounded(toFractionDigits: 0), 1_235)
        XCTAssertEqual(amount.rounded(toFractionDigits: 2), 1_234.57)
        XCTAssertEqual(amount.rounded(toFractionDigits: 3), Amount(Decimal(string: "1234.568")!))
        XCTAssertEqual(amount.rounded(toFractionDigits: 4), amount)
    }

    func test_fractionDigits_dependOnCurrency() {
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "USD"), 2)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "JPY"), 0)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "KWD"), 3)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "CLF"), 4)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: ""), Amount.scale)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "jpy"), 0)
        XCTAssertEqual(Amount.fractionDigits(currencyCode: "???"), 2)
    }

    #if !os(Android)
    // Android's Foundation gives every currency 2 digits, so only Apple platforms can check the table.
    func test_fractionDigits_matchFoundationForEveryCurrency() {
        let codes = Set(Locale.commonISOCurrencyCodes).union(Locale.Currency.isoCurrencies.map(\.identifier))
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .currency
        for code in codes.sorted() {
            formatter.currencyCode = code
            XCTAssertEqual(Amount.fractionDigits(currencyCode: code), formatter.maximumFractionDigits, code)
        }
    }
    #endif

    func test_roundedToCurrency() {
        XCTAssertEqual(Amount(1234.5678).rounded(toCurrency: "JPY"), 1_235)
        XCTAssertEqual(Amount(1234.5678).rounded(toCurrency: "EUR"), 1_234.57)
    }

    func test_plainString_hasFixedDigits() {
        XCTAssertEqual(Amount(12.5).plainString(fractionDigits: 2), "12.50")
        XCTAssertEqual(Amount(1234.5).plainString(fractionDigits: 0), "1235")
        XCTAssertEqual(Amount(-0.125).plainString(fractionDigits: 3), "-0.125")
        XCTAssertEqual(Amount(12.5).plainString(), "12.5")
        XCTAssertEqual(Amount(12).plainString(), "12")
        XCTAssertEqual(Amount(rawValue: -1).plainString(fractionDigits: 2), "0.00")
        XCTAssertEqual(Amount(-0.005).plainString(fractionDigits: 2), "-0.01")
        XCTAssertEqual(Amount(0.0001).plainString(), "0.0001")
        XCTAssertEqual(Amount(rawValue: .min).plainString(), "-922337203685477.5808")
    }

    func test_converted_roundsToScale() {
        XCTAssertEqual(Amount(10).converted(rate: 0.333333), Amount(Decimal(string: "3.3333")!))
        XCTAssertEqual(Amount(100).converted(rate: 1.1), 110)
    }

    // MARK: - Split

    func test_split_partsAddUpToTotal() {
        let parts = Amount(10).split(into: 3)

        XCTAssertEqual(parts.map(\.rawValue), [33_334, 33_333, 33_333])
        XCTAssertEqual(parts.sum(), 10)
    }

    func test_split_negativeAmount() {
        let parts = Amount(-10).split(into: 3)

        XCTAssertEqual(parts.sum(), -10)
    }

    // MARK: - Codable

    func test_codable_encodesRawInteger() throws {
        let data = try JSONEncoder().encode([Amount(12.5)])

        XCTAssertEqual(String(data: data, encoding: .utf8), "[125000]")
        XCTAssertEqual(try JSONDecoder().decode([Amount].self, from: data), [12.5])
    }
}
