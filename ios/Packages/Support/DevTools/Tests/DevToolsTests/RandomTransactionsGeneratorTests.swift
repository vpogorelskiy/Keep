import CoreDomain
import XCTest
@testable import DevTools

final class RandomTransactionsGeneratorTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-03-10 10:00 UTC
    private let now = Date(timeIntervalSince1970: 1_773_136_800)
    private let accounts = [
        Account(id: "a1", name: "A1", type: .cash, currencyCode: "USD"),
        Account(id: "a2", name: "A2", type: .bankAccount, currencyCode: "USD"),
    ]
    private let categories = [
        SpendingCategory(id: "food", name: "Food", type: .expense),
        SpendingCategory(id: "salary", name: "Salary", type: .income),
    ]

    func testCreatesRequestedCountWithinRanges() throws {
        let start = now.addingTimeInterval(-5 * 86_400)
        var generator = SeededGenerator(seed: 42)

        let transactions = try make(
            request(count: 200, min: 10, max: 20, start: start, end: now, tags: ["Work", " family ", ""], types: [.expense]),
            using: &generator
        )

        XCTAssertEqual(transactions.count, 200)
        for transaction in transactions {
            XCTAssertEqual(transaction.type, .expense)
            XCTAssertGreaterThanOrEqual(transaction.fromAmount, Amount(string: "10")!)
            XCTAssertLessThanOrEqual(transaction.fromAmount, Amount(string: "20")!)
            XCTAssertGreaterThanOrEqual(transaction.date, calendar.startOfDay(for: start))
            XCTAssertLessThanOrEqual(transaction.date, now)
            XCTAssertTrue(["a1", "a2"].contains(transaction.fromAccountId))
            XCTAssertEqual(transaction.categoryId, "food")
            XCTAssertTrue(Set(transaction.tags).isSubset(of: ["work", "family"]))
        }
        let tagged = transactions.filter { !$0.tags.isEmpty }.count
        XCTAssertGreaterThan(tagged, 0)
        XCTAssertLessThan(tagged, transactions.count)
    }

    func testCreatesEverySelectedTypeWithMatchingFields() throws {
        var generator = SeededGenerator(seed: 7)

        let transactions = try make(request(count: 300, min: 1, max: 50), using: &generator)

        XCTAssertEqual(Set(transactions.map(\.type)), [.income, .expense, .transfer])
        for transaction in transactions {
            switch transaction.type {
            case .expense:
                XCTAssertGreaterThan(transaction.fromAmount, .zero)
                XCTAssertEqual(transaction.toAmount, .zero)
                XCTAssertFalse(transaction.fromAccountId.isEmpty)
                XCTAssertEqual(transaction.toAccountId, "")
                XCTAssertEqual(transaction.categoryId, "food")
            case .income:
                XCTAssertEqual(transaction.fromAmount, .zero)
                XCTAssertGreaterThan(transaction.toAmount, .zero)
                XCTAssertEqual(transaction.fromAccountId, "")
                XCTAssertFalse(transaction.toAccountId.isEmpty)
                XCTAssertEqual(transaction.categoryId, "salary")
            case .transfer:
                XCTAssertGreaterThan(transaction.fromAmount, .zero)
                XCTAssertEqual(transaction.toAmount, transaction.fromAmount)
                XCTAssertNotEqual(transaction.fromAccountId, transaction.toAccountId)
                XCTAssertTrue(["a1", "a2"].contains(transaction.fromAccountId))
                XCTAssertTrue(["a1", "a2"].contains(transaction.toAccountId))
                XCTAssertNil(transaction.categoryId)
            }
        }
    }

    func testCreatesOnlySelectedTypes() throws {
        var generator = SeededGenerator(seed: 3)
        let transactions = try make(request(count: 100, types: [.income, .transfer]), using: &generator)
        XCTAssertEqual(Set(transactions.map(\.type)), [.income, .transfer])
    }

    func testSplitsAreShapedLikeTheGroupForm() throws {
        var generator = SeededGenerator(seed: 11)

        let transactions = try make(
            request(count: 150, min: 1, max: 50, tags: ["trip"], types: [.income, .expense], splits: true),
            using: &generator
        )

        let plain = transactions.filter { $0.groupId == nil }
        let splits = Dictionary(grouping: transactions.filter { $0.groupId != nil }) { $0.groupId ?? "" }
        XCTAssertEqual(plain.count + splits.count, 150, "the count is of list rows: a split counts once")
        XCTAssertFalse(splits.isEmpty, "Expected some splits")
        XCTAssertFalse(plain.isEmpty, "Expected some plain transactions too")

        for parts in splits.values {
            XCTAssertGreaterThanOrEqual(parts.count, 2)
            let first = try XCTUnwrap(parts.first)
            XCTAssertNotEqual(first.type, .transfer)
            let isIncome = first.type == .income
            for part in parts {
                XCTAssertEqual(part.type, first.type)
                XCTAssertEqual(part.fromAccountId, first.fromAccountId)
                XCTAssertEqual(part.toAccountId, first.toAccountId)
                XCTAssertEqual(part.date, first.date)
                XCTAssertEqual(part.tags, first.tags, "parts share their tags")
                XCTAssertEqual(part.categoryId, isIncome ? "salary" : "food")
                XCTAssertGreaterThan(isIncome ? part.toAmount : part.fromAmount, .zero)
            }
        }
    }

    func testNoSplitsWhenSwitchedOff() throws {
        var generator = SeededGenerator(seed: 11)
        let transactions = try make(request(count: 150, types: [.income, .expense]), using: &generator)
        XCTAssertEqual(transactions.count, 150)
        XCTAssertTrue(transactions.allSatisfy { $0.groupId == nil })
    }

    func testZeroRangeStillProducesValidAmounts() throws {
        var generator = SeededGenerator(seed: 1)
        let transactions = try make(request(count: 5, min: 0, max: 0, start: now, end: now), using: &generator)
        // Incomes carry the amount on the receiving side, expenses and transfers on the sending side.
        XCTAssertTrue(transactions.allSatisfy { ($0.type == .income ? $0.toAmount : $0.fromAmount) > .zero })
    }

    func testRejectsInvalidInputAndMissingData() {
        var generator = SeededGenerator(seed: 1)
        XCTAssertThrowsError(try make(request(count: 0), using: &generator)) {
            XCTAssertEqual($0 as? RandomTransactionsError, .invalidCount)
        }
        XCTAssertThrowsError(try make(request(min: 5, max: 1), using: &generator)) {
            XCTAssertEqual($0 as? RandomTransactionsError, .invalidRange)
        }
        XCTAssertThrowsError(try make(request(start: now, end: now.addingTimeInterval(-86_400 * 2)), using: &generator)) {
            XCTAssertEqual($0 as? RandomTransactionsError, .invalidDates)
        }
        XCTAssertThrowsError(try make(request(types: []), using: &generator)) {
            XCTAssertEqual($0 as? RandomTransactionsError, .noTypes)
        }
        XCTAssertThrowsError(try make(request(types: [.transfer], splits: true), using: &generator)) {
            XCTAssertEqual($0 as? RandomTransactionsError, .splitsNeedIncomesOrExpenses)
        }
        XCTAssertThrowsError(try RandomTransactionsGenerator.makeTransactions(
            request: request(types: [.transfer]), accounts: [accounts[0]], categories: categories,
            now: now, calendar: calendar, using: &generator
        )) {
            XCTAssertEqual($0 as? RandomTransactionsError, .notEnoughAccountsForTransfers)
        }
        XCTAssertThrowsError(try RandomTransactionsGenerator.makeTransactions(
            request: request(types: [.income]), accounts: accounts, categories: [categories[0]],
            now: now, calendar: calendar, using: &generator
        )) {
            XCTAssertEqual($0 as? RandomTransactionsError, .noIncomeCategories)
        }
        // A single account is enough when transfers aren't selected.
        XCTAssertNoThrow(try RandomTransactionsGenerator.makeTransactions(
            request: request(types: [.income, .expense]), accounts: [accounts[0]], categories: categories,
            now: now, calendar: calendar, using: &generator
        ))
        XCTAssertThrowsError(try RandomTransactionsGenerator.makeTransactions(
            request: request(), accounts: [], categories: categories, now: now, calendar: calendar, using: &generator
        )) {
            XCTAssertEqual($0 as? RandomTransactionsError, .noAccounts)
        }
        XCTAssertThrowsError(try RandomTransactionsGenerator.makeTransactions(
            request: request(types: [.expense]), accounts: accounts, categories: [categories[1]], now: now, calendar: calendar, using: &generator
        )) {
            XCTAssertEqual($0 as? RandomTransactionsError, .noExpenseCategories)
        }
    }

    // MARK: - Helpers

    private func request(
        count: Int = 1,
        min: Decimal = 0,
        max: Decimal = 1000,
        start: Date? = nil,
        end: Date? = nil,
        tags: [String] = [],
        types: Set<TransactionType> = [.income, .expense, .transfer],
        splits: Bool = false
    ) -> RandomTransactionsRequest {
        RandomTransactionsRequest(
            count: count, minValue: min, maxValue: max,
            startDate: start ?? now, endDate: end ?? now, tags: tags, types: types,
            includeSplits: splits
        )
    }

    private func make(_ request: RandomTransactionsRequest, using generator: inout SeededGenerator) throws -> [Transaction] {
        try RandomTransactionsGenerator.makeTransactions(
            request: request, accounts: accounts, categories: categories,
            now: now, calendar: calendar, using: &generator
        )
    }
}

/// Deterministic SplitMix64, so failures reproduce.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
