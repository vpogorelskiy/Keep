import Combine
import CoreDomain
import Foundation
import XCTest

@testable import Export

final class ExportTransactionsUseCaseTests: XCTestCase {
    private var transactionRepo: StubTransactionRepository!
    private var accountRepo: StubAccountRepository!
    private var categoryRepo: StubCategoryRepository!

    override func setUp() {
        super.setUp()
        transactionRepo = StubTransactionRepository()
        accountRepo = StubAccountRepository()
        categoryRepo = StubCategoryRepository()
    }

    override func tearDown() {
        transactionRepo = nil
        accountRepo = nil
        categoryRepo = nil
        super.tearDown()
    }

    func testExecute_PassesTheDateRangeOnly() async throws {
        let from = Date(timeIntervalSince1970: 1_700_000_123)
        let to = Date(timeIntervalSince1970: 1_710_000_456)
        let sut = makeSUT()

        _ = try await sut.execute(from: from, to: to)

        let last = try XCTUnwrap(transactionRepo.lastGetTransactionsPredicates)
        XCTAssertEqual(last.count, 1)
        let cal = Calendar.current
        let expectedFrom = cal.startOfDay(for: from)
        let expectedTo = cal.date(byAdding: DateComponents(day: 1, second: -1), to: cal.startOfDay(for: to))
            ?? to

        XCTAssertTrue(last.contains(where: {
            if case .dateInRange(let a, let b) = $0 {
                return a == expectedFrom && b == expectedTo
            }
            return false
        }))
    }

    func testExecute_SwapsWhenStartAfterEnd() async throws {
        let late = Date(timeIntervalSince1970: 1_720_000_000)
        let early = Date(timeIntervalSince1970: 1_700_000_000)
        let sut = makeSUT()

        _ = try await sut.execute(from: late, to: early)

        let last = try XCTUnwrap(transactionRepo.lastGetTransactionsPredicates)
        let range = last.compactMap { pred -> (Date, Date)? in
            if case .dateInRange(let a, let b) = pred { return (a, b) }
            return nil
        }.first
        let pair = try XCTUnwrap(range)
        let cal = Calendar.current
        XCTAssertEqual(pair.0, cal.startOfDay(for: early))
        XCTAssertEqual(pair.1, cal.date(byAdding: DateComponents(day: 1, second: -1), to: cal.startOfDay(for: late)))
    }

    func testExecuteAll_PassesNoPredicates() async throws {
        let sut = makeSUT()

        _ = try await sut.executeAll()

        XCTAssertEqual(transactionRepo.lastGetTransactionsPredicates, [])
    }

    func testSummaryAll_countsEveryRowTheFileWillHave() async throws {
        let first = Date(timeIntervalSince1970: 1_700_000_000)
        let last = Date(timeIntervalSince1970: 1_710_000_000)
        transactionRepo.transactionsToReturn = [
            makeTransaction(date: last),
            makeTransaction(date: first, groupId: "split"),
            makeTransaction(date: first, groupId: "split")
        ]

        let summary = try await makeSUT().summaryAll()

        XCTAssertEqual(summary.transactionCount, 3, "a split is one row per part, as in the file")
        XCTAssertEqual(summary.firstDate, first)
        XCTAssertEqual(summary.lastDate, last)
        XCTAssertTrue(summary.fileName.hasPrefix("keep_all_"))
        XCTAssertTrue(summary.fileName.hasSuffix(".csv"))
    }

    func testSummaryAll_noTransactions_hasNoDates() async throws {
        let summary = try await makeSUT().summaryAll()

        XCTAssertEqual(summary.transactionCount, 0)
        XCTAssertNil(summary.firstDate)
        XCTAssertNil(summary.lastDate)
    }

    func testSummaryRange_usesTheSameDaysAsTheExport() async throws {
        let from = Date(timeIntervalSince1970: 1_700_000_123)
        let to = Date(timeIntervalSince1970: 1_710_000_456)
        let sut = makeSUT()

        _ = try await sut.execute(from: from, to: to)
        let exportDates = dateRange(in: try XCTUnwrap(transactionRepo.lastGetTransactionsPredicates))
        _ = try await sut.summary(from: from, to: to)
        let summaryDates = dateRange(in: try XCTUnwrap(transactionRepo.lastGetTransactionsPredicates))

        XCTAssertNotNil(summaryDates)
        XCTAssertEqual(summaryDates?.0, exportDates?.0)
        XCTAssertEqual(summaryDates?.1, exportDates?.1)
    }

    func testSummaryRange_fileNameUsesTheDevicesDays() async throws {
        let calendar = Calendar.current
        let from = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))
        let to = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 9)))

        let summary = try await makeSUT().summary(from: from, to: to)

        XCTAssertEqual(summary.fileName, "keep_2026-01-01_2026-11-09.csv")
    }

    // MARK: - Split tags

    func testExecuteAll_eachSplitPartCarriesItsTagsAndGroupId() async throws {
        seedSplitWithTags()

        let url = try await makeSUT().executeAll()

        try assertSplitTagRows(in: url)
    }

    func testExecuteRange_eachSplitPartCarriesItsTagsAndGroupId() async throws {
        seedSplitWithTags()

        let url = try await makeSUT().execute(from: Date(timeIntervalSince1970: 0), to: Date())

        try assertSplitTagRows(in: url)
    }

    func testExecuteAll_readFails_throws() async throws {
        transactionRepo.error = StubError()

        do {
            _ = try await makeSUT().executeAll()
            XCTFail("expected the export to fail")
        } catch {
            XCTAssertTrue(error is StubError)
        }
    }

    // MARK: - SUT

    private func makeSUT() -> ExportTransactionsUseCaseImpl {
        ExportTransactionsUseCaseImpl(
            transactionRepository: transactionRepo,
            accountRepository: accountRepo,
            categoryRepository: categoryRepo,
            fileManager: .default
        )
    }
}

// MARK: - Private Methods
private extension ExportTransactionsUseCaseTests {
    func makeTransaction(date: Date, groupId: String? = nil) -> Transaction {
        Transaction(
            type: .expense,
            fromAmount: 1,
            toAmount: 0,
            fromAccountId: "account",
            toAccountId: "",
            date: date,
            groupId: groupId
        )
    }

    /// A split whose parts share their tags, and a plain transaction.
    func seedSplitWithTags() {
        accountRepo.accountsToReturn = [Account(id: "account", name: "Cash", type: .cash, currencyCode: "USD")]
        transactionRepo.transactionsToReturn = [
            Transaction(
                id: "part-1", type: .expense, fromAmount: 1, fromAccountId: "account",
                tags: ["costco", "weekly"], groupId: "split"
            ),
            Transaction(
                id: "part-2", type: .expense, fromAmount: 2, fromAccountId: "account",
                tags: ["costco", "weekly"], groupId: "split"
            ),
            Transaction(id: "plain", type: .expense, fromAmount: 5, fromAccountId: "account", tags: ["trip"])
        ]
    }

    /// Reads the file back with the import's parser: each part has its tags and the split's groupId.
    func assertSplitTagRows(
        in url: URL,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let parsed = try CSVParser().parse(String(contentsOf: url, encoding: .utf8))
        XCTAssertEqual(parsed.errors, [], file: file, line: line)
        let rows = parsed.rows.map { "\($0.groupId ?? ""):\($0.tags.joined(separator: "|"))" }
        XCTAssertEqual(
            rows.sorted(),
            ["split:costco|weekly", "split:costco|weekly", ":trip"].sorted(),
            file: file,
            line: line
        )
    }

    func dateRange(in predicates: [TransactionPredicate]) -> (Date, Date)? {
        predicates.compactMap { predicate -> (Date, Date)? in
            if case .dateInRange(let from, let to) = predicate { return (from, to) }
            return nil
        }.first
    }
}

// MARK: - Stubs

private struct StubError: Error {}

private final class StubTransactionRepository: TransactionRepository, @unchecked Sendable {
    var lastGetTransactionsPredicates: [TransactionPredicate]?
    var transactionsToReturn: [Transaction] = []
    var error: Error?

    var transactionsPublisher: AnyPublisher<[Transaction], Never> {
        Just([]).eraseToAnyPublisher()
    }


    func getTransactions() async throws -> [Transaction] { [] }
    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] { [] }
    func getTransactions(accountId: String) async throws -> [Transaction] { [] }
    func getTransactions(categoryId: String) async throws -> [Transaction] { [] }

    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        lastGetTransactionsPredicates = predicates
        if let error { throw error }
        return transactionsToReturn
    }

    func countTransactions() async throws -> Int { 0 }
    func getTransaction(id: String) async throws -> Transaction? { nil }
    func getTransactions(ids: [String]) async throws -> [Transaction] { [] }
    func searchTransactions(query: String) async throws -> [Transaction] { [] }
    func createTransaction(_ transaction: Transaction) async throws {}
    func updateTransaction(_ transaction: Transaction) async throws {}
    func deleteTransaction(id: String) async throws {}
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {}
}

private final class StubAccountRepository: AccountRepository, @unchecked Sendable {
    var accountsPublisher: AnyPublisher<[Account], Never> {
        Just([]).eraseToAnyPublisher()
    }

    var accountsToReturn: [Account] = []
    func getAccounts() async throws -> [Account] { accountsToReturn }
    func getAccount(id: String) async throws -> Account? { nil }
    func createAccount(_ account: Account) async throws {}
    func createAccounts(_ accounts: [Account]) async throws {}
    func updateAccount(_ account: Account) async throws {}
    func deleteAccount(id: String) async throws {}
    func getTotalBalance(baseCurrency: String) async throws -> Money {
        Money(amount: 0, currencyCode: baseCurrency)
    }
}

private final class StubCategoryRepository: CategoryRepository, @unchecked Sendable {
    var categoriesPublisher: AnyPublisher<[SpendingCategory], Never> {
        Just([]).eraseToAnyPublisher()
    }

    func getCategories() async throws -> [SpendingCategory] { [] }
    func getTopLevelCategories() async throws -> [SpendingCategory] { [] }
    func getSubcategories(parentId: String) async throws -> [SpendingCategory] { [] }
    func getCategory(id: String) async throws -> SpendingCategory? { nil }
    func createCategory(_ category: SpendingCategory) async throws {}
    func createCategories(_ categories: [SpendingCategory]) async throws {}
    func updateCategory(_ category: SpendingCategory) async throws {}
    func deleteCategory(id: String) async throws {}
    func restoreCategories(_ categories: [SpendingCategory]) async throws {}
    func deleteCategories(ids: [String]) async throws {}
}
