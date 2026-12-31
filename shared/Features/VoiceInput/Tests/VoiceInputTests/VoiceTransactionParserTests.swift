import CoreDomain
import Foundation
import VoiceInput
import XCTest

final class VoiceTransactionParserTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }


    // MARK: - Private Variables

    private let locale = Locale(identifier: "en")

    private let coffeeExpense = SpendingCategory(id: "coffee", name: "Coffee", type: .expense)
    private let consultingIncome = SpendingCategory(id: "consulting", name: "Consulting", type: .income)
    private let groceriesExpense = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)
    private let salaryIncome = SpendingCategory(id: "salary-cat", name: "Salary", type: .income)

    private let cardAccount = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
    private let savingsAccount = Account(id: "savings", name: "Savings", type: .bankAccount, currencyCode: "USD")

    // MARK: - Rule 1: only category recognized → type derived from category

    func testParse_onlyExpenseCategoryNoKeyword_typeFromCategory() {
        let result = parse("coffee 5", categories: [coffeeExpense])

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertEqual(result.categoryId, "coffee")
        XCTAssertEqual(result.amount, 5)
    }

    func testParse_onlyIncomeCategoryNoKeyword_typeFromCategory() {
        let result = parse("consulting 500", categories: [consultingIncome])

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertEqual(result.categoryId, "consulting")
        XCTAssertEqual(result.amount, 500)
    }

    // MARK: - Rule 2: both recognized → category type wins

    func testParse_incomeKeywordWithExpenseCategory_categoryWins() {
        // "received" is an income keyword, but category is expense
        let result = parse("received coffee 5", categories: [coffeeExpense])

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertEqual(result.categoryId, "coffee")
    }

    func testParse_expenseKeywordWithIncomeCategory_categoryWins() {
        // "spent" is an expense keyword, but category is income
        let result = parse("spent consulting 500", categories: [consultingIncome])

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertEqual(result.categoryId, "consulting")
    }

    func testParse_matchingKeywordAndCategory_typeFromCategory() {
        // Both agree: "salary" is an income keyword AND an income category
        let result = parse("salary 1000", categories: [salaryIncome])

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertEqual(result.categoryId, "salary-cat")
    }

    // MARK: - Rule 3: only keyword, no category match → keyword type used

    func testParse_incomeKeywordNoCategoryMatch_typeIsIncome() {
        let result = parse("received 100", categories: [coffeeExpense])

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertNil(result.categoryId)
    }

    func testParse_expenseKeywordNoCategoryMatch_typeIsExpense() {
        let result = parse("spent 100", categories: [consultingIncome])

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertNil(result.categoryId)
    }

    func testParse_incomeKeywordNoCategories_typeIsIncome() {
        let result = parse("received 100", categories: [])

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertNil(result.categoryId)
    }

    // MARK: - Transfer

    func testParse_transferKeyword_typeIsTransfer() {
        let result = parse("transfer 100 from card to savings", accounts: [cardAccount, savingsAccount], categories: [coffeeExpense])

        XCTAssertEqual(result.transactionType, .transfer)
        XCTAssertEqual(result.accountId, "card")
        XCTAssertEqual(result.toAccountId, "savings")
    }

    // MARK: - Default

    func testParse_noKeywordNoCategory_defaultsToExpense() {
        let result = parse("100 bucks", categories: [])

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertNil(result.categoryId)
    }

    // MARK: - Amount parsing

    func testParse_singleIntegerAmount() {
        let result = parse("spent 42 coffee", categories: [coffeeExpense])

        XCTAssertEqual(result.amount, 42)
    }

    func testParse_decimalAmountWithPeriod() {
        let result = parse("spent 42.50 coffee", categories: [coffeeExpense])

        XCTAssertEqual(result.amount, 42.50)
    }

    func testParse_decimalAmountWithComma() {
        let result = parse("spent 42,50 coffee", categories: [coffeeExpense])

        XCTAssertEqual(result.amount, 42.50)
    }

    func testParse_groupedThousands_isOneAmount() {
        // Siri and the speech recognizer write "100000" with grouping: a space, a non-breaking or
        // narrow space, a comma or a dot (device check: "100 000 Salary" was saved as 100).
        let cases: [(spoken: String, expected: Amount)] = [
            ("100 000 salary", 100_000),
            ("100\u{00A0}000 salary", 100_000),
            ("100\u{202F}000 salary", 100_000),
            ("1 000 000 salary", 1_000_000),
            ("1,500 salary", 1_500),
            ("1.234,50 salary", Amount(string: "1234.50")!),
            ("1,234.50 salary", Amount(string: "1234.50")!),
        ]

        for (spoken, expected) in cases {
            XCTAssertEqual(parse(spoken, categories: []).amount, expected, "for \(spoken)")
        }
    }

    func testParse_separatorBeforeOtherThanThreeDigits_isNotGrouping() {
        XCTAssertEqual(parse("spent 42 50 coffee", categories: []).amounts, [42, 50])
        XCTAssertEqual(parse("card 1234 5678", categories: []).amount, 1234)
    }

    func testParse_noAmount_amountIsNil() {
        let result = parse("coffee", categories: [coffeeExpense])

        XCTAssertNil(result.amount)
    }

    // MARK: - Serbian (Latin)

    func testParse_serbianLatinIncomeKeyword_underScriptAndRegionLocale() {
        let result = parse("primio 500", categories: [], locale: Locale(identifier: "sr_Latn_RS"))

        XCTAssertEqual(result.transactionType, .income)
        XCTAssertEqual(result.amount, 500)
    }

    func testParse_serbianLatinExpenseKeyword_underScriptOnlyLocale() {
        let result = parse("potrošio 50", categories: [], locale: Locale(identifier: "sr-Latn"))

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertEqual(result.amount, 50)
    }

    func testParse_serbianLatinKeywordWithoutDiacritics() {
        let result = parse("potrosio 50 za kafu", categories: [], locale: Locale(identifier: "sr-Latn"))

        XCTAssertEqual(result.transactionType, .expense)
        XCTAssertEqual(result.amount, 50)
    }

    // MARK: - Account matching

    func testParse_accountMatchedByFullName() {
        let result = parse("spent 50 from card", accounts: [cardAccount, savingsAccount], categories: [])

        XCTAssertEqual(result.accountId, "card")
    }

    func testParse_twoAccountsForTransfer_orderedByOccurrence() {
        let result = parse("transfer 100 from card to savings", accounts: [cardAccount, savingsAccount], categories: [])

        XCTAssertEqual(result.accountId, "card")
        XCTAssertEqual(result.toAccountId, "savings")
    }

    func testParse_noAccountInText_accountIdIsNil() {
        let result = parse("spent 50 on coffee", accounts: [cardAccount], categories: [coffeeExpense])

        XCTAssertNil(result.accountId)
    }
}

// MARK: - Private Methods

private extension VoiceTransactionParserTests {

    func parse(
        _ text: String,
        accounts: [Account] = [],
        categories: [SpendingCategory],
        locale: Locale? = nil
    ) -> VoiceTransactionParser.ParseResult {
        VoiceTransactionParser.parse(
            text: text,
            accounts: accounts,
            categories: categories,
            locale: locale ?? self.locale
        )
    }
}
