import CoreDomain
import CoreUtilities
import Foundation
import VoiceInput
import XCTest

/// The line Siri reads back and the notification shows.
final class VoiceDraftSummaryTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    private let locale = Locale(identifier: "en_US")
    private let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
    private let savings = Account(id: "savings", name: "Savings", type: .savings, currencyCode: "EUR")
    private let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)
    private let salary = SpendingCategory(id: "salary", name: "Salary", type: .income)

    func testExpense_amountInFromAccountCurrency_categoryAndAccount() {
        let transaction = Transaction(type: .expense, fromAmount: 20, fromAccountId: "card", categoryId: "groceries")

        let summary = makeSummary(transaction)

        XCTAssertEqual(summary.amount, money(20, "USD"))
        XCTAssertEqual(summary.text, "\(money(20, "USD")) · Groceries · Card")
    }

    func testIncome_usesToAmountAndToAccount() {
        let transaction = Transaction(
            type: .income,
            fromAmount: 0,
            toAmount: 1500,
            fromAccountId: "",
            toAccountId: "savings",
            categoryId: "salary"
        )

        let summary = makeSummary(transaction)

        XCTAssertEqual(summary.amount, money(1500, "EUR"))
        XCTAssertEqual(summary.category, "Salary")
        XCTAssertEqual(summary.accounts, "Savings")
    }

    func testTransfer_namesBothAccounts() {
        let transaction = Transaction(
            type: .transfer,
            fromAmount: 100,
            toAmount: 92,
            fromAccountId: "card",
            toAccountId: "savings"
        )

        let summary = makeSummary(transaction)

        XCTAssertEqual(summary.accounts, "Card → Savings")
        XCTAssertEqual(summary.amount, money(100, "USD"))
        XCTAssertNil(summary.category)
    }

    func testTransfer_withOnlyOneKnownAccount_namesThatOne() {
        let transaction = Transaction(type: .transfer, fromAmount: 100, fromAccountId: "card", toAccountId: "")

        XCTAssertEqual(makeSummary(transaction).accounts, "Card")
    }

    func testZeroAmount_isLeftOut() {
        let transaction = Transaction(type: .expense, fromAmount: 0, fromAccountId: "card", categoryId: "groceries")

        let summary = makeSummary(transaction)

        XCTAssertNil(summary.amount)
        XCTAssertEqual(summary.text, "Groceries · Card")
    }

    func testUnknownAccount_plainAmountWithoutCurrency() {
        let transaction = Transaction(type: .expense, fromAmount: Amount(string: "4.5")!, fromAccountId: "gone")

        let summary = makeSummary(transaction)

        XCTAssertEqual(summary.amount, "4.5")
        XCTAssertNil(summary.accounts)
        XCTAssertEqual(summary.text, "4.5")
    }
}

// MARK: - Private Methods

private extension VoiceDraftSummaryTests {
    func makeSummary(_ transaction: Transaction) -> VoiceDraftSummary {
        VoiceDraftSummary(
            transaction: transaction,
            accounts: [card, savings],
            categories: [groceries, salary],
            locale: locale
        )
    }

    func money(_ value: Decimal, _ currencyCode: String) -> String {
        CurrencyFormatter.format(amount: value, currencyCode: currencyCode, locale: locale)
    }
}
