@testable import CoreUI
import XCTest

final class MoneyFormattingTests: XCTestCase {
    func testExpenseUsesMinusSignAndNeutralColor() {
        XCTAssertEqual(MoneyFormatting.signedText("$4.50", kind: .expense), "\u{2212}$4.50")
        XCTAssertEqual(MoneyFormatting.color(for: .expense), AppColors.Money.expense)
    }

    func testIncomeUsesPlusSignAndIncomeColor() {
        XCTAssertEqual(MoneyFormatting.signedText("$2,500.00", kind: .income), "+$2,500.00")
        XCTAssertEqual(MoneyFormatting.color(for: .income), AppColors.Money.income)
    }

    func testTransferHasNoSign() {
        XCTAssertEqual(MoneyFormatting.signedText("$100.00", kind: .transfer), "$100.00")
        XCTAssertEqual(MoneyFormatting.color(for: .transfer), AppColors.Money.transfer)
    }

    func testNegativeBalanceIsTheOnlyRedAmount() {
        XCTAssertEqual(MoneyFormatting.signedText("$450.20", kind: .balance(isNegative: true)), "\u{2212}$450.20")
        XCTAssertEqual(MoneyFormatting.color(for: .balance(isNegative: true)), AppColors.Money.negative)
        XCTAssertEqual(MoneyFormatting.signedText("$15,140.30", kind: .balance(isNegative: false)), "$15,140.30")
        XCTAssertEqual(MoneyFormatting.color(for: .balance(isNegative: false)), AppColors.Text.primary)
    }
}
