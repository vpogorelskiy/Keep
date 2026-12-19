import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import StorageApi
@testable import SQLiteStore
import XCTest

/// Measures the SQLite half of a full rebuild (`rehydrateFromAutomerge`): replacing every synced
/// table in an on-disk store with entities the document already returned. The document read is
/// measured by `DocumentCostBenchmarkTests` (AutomergeStore); a full rebuild costs both.
///
/// Skipped by default. Run with:
/// `TEST_RUNNER_RUN_BENCHMARKS=1 bundle exec fastlane test_package package:SQLiteStore configuration:Release`
@MainActor
final class LocalStoreRebuildBenchmarkTests: XCTestCase {
    var tempDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["RUN_BENCHMARKS"] == "1",
            "Set TEST_RUNNER_RUN_BENCHMARKS=1 to run the rebuild benchmark"
        )
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory {
            try? FileManager.default.removeItem(at: tempDirectory)
        }
        try super.tearDownWithError()
    }

    func testRebuildCost() async throws {
        var rows = ["transactions | rebuild ms (SQLite write, on disk)"]
        for count in Constants.transactionCounts {
            rows.append("\(count) | \(milliseconds(try await measureRebuild(transactionCount: count)))")
        }
        print("\n[LocalStoreRebuildBenchmark]\n" + rows.joined(separator: "\n") + "\n")
    }
}

// MARK: - Private Methods

private extension LocalStoreRebuildBenchmarkTests {
    enum Constants {
        static let transactionCounts = [1_000, 5_000, 10_000]
        static let accountCount = 5
        static let categoryCount = 40
        static let repetitions = 3
    }

    func measureRebuild(transactionCount: Int) async throws -> Duration {
        let store = try LocalStore.open(at: tempDirectory.appendingPathComponent("rebuild-\(transactionCount).sqlite"))
        let storage = MockSyncableStorage()
        let transactions = makeTransactions(count: transactionCount)
        let accounts = (0..<Constants.accountCount).map {
            Account(id: "account-\($0)", name: "Account \($0)", type: .cash, currencyCode: "USD")
        }
        let categories = (0..<Constants.categoryCount).map {
            SpendingCategory(id: "category-\($0)", name: "Category \($0)", type: .expense)
        }
        storage.fetchAllHandler = { type in
            switch type {
            case is Transaction.Type: return transactions
            case is Account.Type: return accounts
            case is SpendingCategory.Type: return categories
            default: return []
            }
        }
        let service = LocalStoreHydrationService(
            store: store,
            automergeStorage: storage,
            cloudSharing: MockCloudSharing(),
            analytics: NoOpAnalyticsService(),
            categoryRepository: MockCategoryRepository(),
            accountRepository: MockAccountRepository(),
            transactionRepository: MockTransactionRepository(),
            favoriteRepository: MockFavoriteRepository(),
            budgetLineRepository: MockBudgetLineRepository(),
            merchantCategoryRepository: MockMerchantCategoryRepository(),
            userDefaults: UserDefaultsStorage(defaults: UserDefaults(suiteName: "RebuildBenchmark-\(UUID().uuidString)")!)
        )

        let clock = ContinuousClock()
        var durations: [Duration] = []
        for _ in 0..<Constants.repetitions {
            let start = clock.now
            let succeeded = await service.rehydrateFromAutomerge()
            durations.append(clock.now - start)
            XCTAssertTrue(succeeded)
        }
        return durations.sorted()[Constants.repetitions / 2]
    }

    func makeTransactions(count: Int) -> [Transaction] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        return (0..<count).map { index in
            Transaction(
                id: "transaction-\(index)",
                type: .expense,
                fromAmount: Amount(Decimal(index % 500)) + 0.99,
                fromAccountId: "account-\(index % Constants.accountCount)",
                categoryId: "category-\(index % Constants.categoryCount)",
                description: "Merchant \(index % 300)",
                notes: index.isMultiple(of: 4) ? "Note for transaction \(index)" : nil,
                date: start.addingTimeInterval(Double(index) * 3_600),
                tags: index.isMultiple(of: 10) ? ["tag\(index % 7)"] : [],
                createdAt: start,
                updatedAt: start
            )
        }
    }

    func milliseconds(_ duration: Duration) -> String {
        let (seconds, attoseconds) = duration.components
        return String(format: "%.1f", Double(seconds) * 1_000 + Double(attoseconds) / 1e15)
    }
}
