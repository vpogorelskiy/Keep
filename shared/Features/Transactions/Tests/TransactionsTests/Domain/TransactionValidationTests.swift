import CoreDomain
import XCTest
@testable import Transactions

final class TransactionValidationTests: XCTestCase {
    // MARK: - parsedAmount

    func testParsedAmount_roundsToCurrencyPrecision() {
        XCTAssertEqual(TransactionValidation.parsedAmount("12.345", currencyCode: "USD"), 12.35)
        XCTAssertEqual(TransactionValidation.parsedAmount("999.5", currencyCode: "JPY"), 1_000)
        XCTAssertEqual(TransactionValidation.parsedAmount("2.12345", currencyCode: "KWD"), 2.123)
    }

    func testParsedAmount_withoutCurrencyKeepsFullPrecision() {
        XCTAssertEqual(TransactionValidation.parsedAmount("0.1234")?.rawValue, 1_234)
    }

    func testParsedAmount_rejectsNonNumbers() {
        XCTAssertNil(TransactionValidation.parsedAmount(""))
        XCTAssertNil(TransactionValidation.parsedAmount("."))
        XCTAssertNil(TransactionValidation.parsedAmount("12abc"))
    }

    func testParsedAmount_maxInputMagnitudeBoundary() {
        XCTAssertEqual(TransactionValidation.parsedAmount("1000000000000"), Amount.maxInputMagnitude)
        XCTAssertNil(TransactionValidation.parsedAmount("1000000000000.0001"))
        XCTAssertNil(TransactionValidation.parsedAmount("-99999999999999999999"))
    }

    // MARK: - isFormValid

    func testIsFormValid_rejectsAmountThatRoundsToZeroInCurrency() {
        XCTAssertFalse(TransactionValidation.isFormValid(makeInput(fromAmount: "0.4", currencyCode: "JPY")))
        XCTAssertTrue(TransactionValidation.isFormValid(makeInput(fromAmount: "0.4", currencyCode: "USD")))
    }

    func testIsFormValid_crossCurrencyTransferRejectsToAmountThatRoundsToZero() {
        let input = TransactionValidation.FormInput(
            isDraft: false,
            type: .transfer,
            fromAmount: "10",
            toAmount: "0.4",
            fromAccountId: "usd",
            toAccountId: "jpy",
            fromCurrencyCode: "USD",
            toCurrencyCode: "JPY"
        )
        XCTAssertFalse(TransactionValidation.isFormValid(input))
    }

    // MARK: - Helpers

    private func makeInput(fromAmount: String, currencyCode: String) -> TransactionValidation.FormInput {
        TransactionValidation.FormInput(
            isDraft: false,
            type: .expense,
            fromAmount: fromAmount,
            toAmount: "",
            fromAccountId: "account",
            toAccountId: nil,
            fromCurrencyCode: currencyCode,
            toCurrencyCode: ""
        )
    }
}
