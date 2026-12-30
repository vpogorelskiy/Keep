import CoreDomain
import XCTest
@testable import Export

final class CSVSerializerTests: XCTestCase {
    private let sut = CSVSerializer()

    // MARK: - Tests

    func testSerialize_headerIsWrittenFirst() {
        let csv = sut.serialize(transactions: [], accounts: [], categories: [])
        XCTAssertEqual(csv, CSVSchema.headerRow)
    }

    func testSerialize_standaloneExpense() {
        let account = makeAccount()
        let category = makeCategory()
        let transaction = Transaction(
            id: "t1",
            type: .expense,
            fromAmount: 12.5,
            toAmount: 0,
            fromAccountId: account.id,
            toAccountId: "",
            categoryId: category.id,
            date: date("2024-01-15")
        )

        let csv = sut.serialize(
            transactions: [transaction],
            accounts: [account],
            categories: [category]
        )

        let lines = csv.split(separator: "\n")
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0], Substring(CSVSchema.headerRow))
        XCTAssertEqual(lines[1], "2024-01-15,expense,12.5,USD,Checking,,,,Groceries,,,,")
    }

    func testSerialize_writesEverySplitPartWithItsGroupId() {
        let account = makeAccount()
        let amounts: [Int64] = [12, 18]
        let parts = amounts.map { amount in
            Transaction(
                id: "part-\(amount)",
                type: .expense,
                fromAmount: Amount(integerLiteral: amount),
                toAmount: 0,
                fromAccountId: account.id,
                toAccountId: "",
                date: date("2024-02-03"),
                groupId: "group"
            )
        }

        let csv = sut.serialize(
            transactions: parts,
            accounts: [account],
            categories: []
        )

        let lines = csv.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.count, 3, "header + one row per part")
        XCTAssertTrue(lines.contains { $0.contains(",12,") && $0.hasSuffix(",group,") })
        XCTAssertTrue(lines.contains { $0.contains(",18,") && $0.hasSuffix(",group,") })
    }

    func testSerialize_crossCurrencyTransferPopulatesToAmountAndToCurrency() {
        let from = makeAccount(id: "usd", name: "USD Cash", currency: "USD")
        let to = makeAccount(id: "eur", name: "EUR Cash", currency: "EUR")
        let transfer = Transaction(
            id: "t-fx",
            type: .transfer,
            fromAmount: 1000,
            toAmount: 920,
            fromAccountId: from.id,
            toAccountId: to.id,
            date: date("2024-01-20")
        )

        let csv = sut.serialize(
            transactions: [transfer],
            accounts: [from, to],
            categories: []
        )

        let row = csv.split(separator: "\n").last!
        XCTAssertEqual(
            row,
            "2024-01-20,transfer,1000,USD,USD Cash,920,EUR,EUR Cash,,,,,"
        )
    }

    func testSerialize_sameCurrencyTransferLeavesToAmountEmpty() {
        let from = makeAccount(id: "from", name: "Savings", currency: "USD")
        let to = makeAccount(id: "to", name: "Checking", currency: "USD")
        let transfer = Transaction(
            id: "t-tr",
            type: .transfer,
            fromAmount: 200,
            toAmount: 200,
            fromAccountId: from.id,
            toAccountId: to.id,
            date: date("2024-01-16")
        )

        let csv = sut.serialize(
            transactions: [transfer],
            accounts: [from, to],
            categories: []
        )

        let row = csv.split(separator: "\n").last!
        XCTAssertEqual(
            row,
            "2024-01-16,transfer,200,USD,Savings,,,Checking,,,,,"
        )
    }

    func testSerialize_groupIdColumnCarriesTheGroupId() {
        let account = makeAccount()
        let child = Transaction(
            id: "c1",
            type: .expense,
            fromAmount: 5,
            toAmount: 0,
            fromAccountId: account.id,
            toAccountId: "",
            date: date("2024-01-10"),
            groupId: "grp-abc"
        )

        let csv = sut.serialize(
            transactions: [child],
            accounts: [account],
            categories: []
        )

        XCTAssertTrue(csv.hasSuffix(",grp-abc,"))
    }

    func testSerialize_escapesCommasQuotesAndNewlines() {
        let account = makeAccount()
        let transaction = Transaction(
            id: "t1",
            type: .expense,
            fromAmount: 1,
            toAmount: 0,
            fromAccountId: account.id,
            toAccountId: "",
            notes: "a \"quoted\" note, with comma\nand newline",
            date: date("2024-01-01")
        )

        let csv = sut.serialize(
            transactions: [transaction],
            accounts: [account],
            categories: []
        )

        let row = csv.split(separator: "\n", omittingEmptySubsequences: false).dropFirst().joined(separator: "\n")
        // The row should contain the note wrapped in quotes with the inner quote doubled.
        XCTAssertTrue(row.contains("\"a \"\"quoted\"\" note, with comma\nand newline\""))
    }
}

// MARK: - Private Methods

private extension CSVSerializerTests {
    func makeAccount(
        id: String = "acc-1",
        name: String = "Checking",
        currency: String = "USD"
    ) -> Account {
        Account(
            id: id,
            name: name,
            type: .bankAccount,
            currencyCode: currency,
            initialBalance: 0
        )
    }

    func makeCategory(id: String = "cat-1", name: String = "Groceries") -> SpendingCategory {
        SpendingCategory(id: id, name: name)
    }

    func date(_ yyyymmdd: String) -> Date {
        CSVSchema.dateFormatter.date(from: yyyymmdd)!
    }
}
