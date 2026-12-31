@testable import AutomergeStore
import CoreDomain
import Foundation
import LocalFileStorage
import StorageApi
import XCTest

/// Writes the space files the end-to-end tests start from (`android/e2e/fixtures/`).
///
/// Opt-in: `android/scripts/record-e2e-fixtures.sh` runs it on the emulator and pulls the files. It writes through the
/// app's own store, so a fixture is what the app itself would have saved. The dates are fixed, so the flows show All
/// time; ids are fixed, so a new recording holds the same data.
final class EndToEndFixtureRecorder: XCTestCase {
    func testRecordFixtures() async throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["RECORD_E2E_FIXTURES"] == "1",
            "Records the end-to-end fixtures; see the type's documentation"
        )
        try await record("space") { store in
            for category in Space.categories {
                try await store.save(category, id: category.id)
            }
            for account in Space.accounts {
                try await store.save(account, id: account.id)
            }
            for transaction in Space.transactions {
                try await store.save(transaction, id: transaction.id)
            }
        }
        try await record("shared") { store in
            try await store.save(Shared.account, id: Shared.account.id)
            try await store.save(Shared.category, id: Shared.category.id)
            try await store.save(Shared.transaction, id: Shared.transaction.id)
        }
    }

    // MARK: - Constants

    /// The names and amounts the flows in `android/e2e/flows/` look for.
    enum Space {
        static let categories = [
            SpendingCategory(id: "e2e-bills", name: "Bills", icon: "folder"),
            SpendingCategory(id: "e2e-food", name: "Food", icon: "folder")
        ]
        static let accounts = [
            makeAccount(id: "e2e-main", name: "Main Card"),
            makeAccount(id: "e2e-savings", name: "Savings")
        ]
        static let transactions = [
            makeExpense(id: "e2e-tx-111", amount: 111, accountId: "e2e-main", categoryId: "e2e-food", description: "Bakery"),
            makeExpense(id: "e2e-tx-222", amount: 222, accountId: "e2e-main", categoryId: "e2e-bills", description: "Electricity"),
            makeExpense(id: "e2e-tx-333", amount: 333, accountId: "e2e-main", categoryId: "e2e-food", description: "Market")
        ]
    }

    enum Shared {
        static let account = makeAccount(id: "e2e-shared-account", name: "Family Cash")
        static let category = SpendingCategory(id: "e2e-shared-food", name: "Food", icon: "folder")
        static let transaction = makeExpense(
            id: "e2e-shared-tx-4321", amount: 4321, accountId: account.id, categoryId: category.id, description: "Holiday"
        )
    }

    enum Constants {
        static let date = Date(timeIntervalSince1970: 1_790_000_000)
        /// The emulator can't reach the source tree; the script pulls the files from here.
        static let outputDirectory = "/data/local/tmp/keep-e2e"
    }
}

// MARK: - Private Methods

private extension EndToEndFixtureRecorder {
    static func makeAccount(id: String, name: String) -> Account {
        Account(
            id: id,
            name: name,
            type: .bankAccount,
            currencyCode: "USD",
            initialBalance: 0,
            createdAt: Constants.date,
            updatedAt: Constants.date
        )
    }

    static func makeExpense(
        id: String,
        amount: Amount,
        accountId: String,
        categoryId: String,
        description: String
    ) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: amount,
            fromAccountId: accountId,
            categoryId: categoryId,
            description: description,
            date: Constants.date,
            createdAt: Constants.date,
            updatedAt: Constants.date
        )
    }

    /// Creates a space in a folder of its own, fills it and leaves its file as `<name>.keep`.
    func record(_ name: String, fill: (AutomergeStoreImpl) async throws -> Void) async throws {
        let directory = URL(fileURLWithPath: Constants.outputDirectory, isDirectory: true)
            .appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let provider = LocalSpaceFileProvider(directory: directory, temporaryDirectory: directory)
        let storage = MockUserDefaultsStorage()
        let store = AutomergeStoreImpl(
            fileProvider: provider,
            userDefaultsStorage: storage,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: storage)
        )
        try await store.configure()
        try await fill(store)
        try await store.syncNow()
        XCTAssertTrue(FileManager.default.fileExists(atPath: provider.localFileURL.path))
    }
}
