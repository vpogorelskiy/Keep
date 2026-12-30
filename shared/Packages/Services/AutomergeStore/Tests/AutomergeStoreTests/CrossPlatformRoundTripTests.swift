@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// A space file crosses platforms: iOS writes it, Android reads and edits it, iOS merges the edit back.
///
/// The two files under `Fixtures/RoundTrip` were written by each platform's own build of this package (ADR 0077):
/// - `written-on-ios.keep`: the seed below, saved by the iOS app's store
///   (`TEST_RUNNER_RECORD_ROUNDTRIP_FIXTURES=1 bundle exec fastlane test_package package:AutomergeStore`).
/// - `edited-on-android.keep`: that file opened on Android and changed as in `applyAndroidEdits`
///   (`android/scripts/record-roundtrip-fixture.sh`).
/// Every test here runs on both platforms, so each reads the other's file.
final class CrossPlatformRoundTripTests: XCTestCase {
    var tempDirectory: URL!

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }

    // MARK: - iOS → Android

    func testFileWrittenOnIOS_ReadsTheSeed() async throws {
        let store = try await openCopy(of: Constants.iOSFixture)

        let accounts: [Account] = try await store.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["cash"])
        XCTAssertEqual(accounts.first?.name, "Cash")
        XCTAssertEqual(accounts.first?.initialBalance, 10_000)
        let categories: [SpendingCategory] = try await store.fetchAll(type: SpendingCategory.self)
        XCTAssertEqual(categories, [Seed.food])
        let transactions = try await sortedTransactions(in: store)
        XCTAssertEqual(transactions, [Seed.lunch, Seed.taxi].sorted { $0.id < $1.id })
        let deletedIsTombstoned = try await store.isDeleted(collection: .transaction, id: Seed.deletedId)
        XCTAssertTrue(deletedIsTombstoned)
    }

    // MARK: - Android → iOS

    func testFileEditedOnAndroid_HasTheAndroidEdits() async throws {
        let store = try await openCopy(of: Constants.androidFixture)

        let transactions = try await sortedTransactions(in: store)
        XCTAssertEqual(transactions, Self.expectedAfterAndroidEdits)
    }

    func testFileEditedOnAndroid_MergesWithAConcurrentLocalEdit() async throws {
        let store = try await openCopy(of: Constants.iOSFixture)
        // Edits made here while the Android edits were made there: another field of the same transaction,
        // the transaction Android deleted, and a new one.
        var lunch = Seed.lunch
        lunch.description = "Bistro"
        try await store.save(lunch, id: lunch.id)
        var taxi = Seed.taxi
        taxi.fromAmount = 3_000
        try await store.save(taxi, id: taxi.id)
        try await store.save(Seed.localOnly, id: Seed.localOnly.id)

        try await store._test_simulateExternalChange(from: fixtureURL(Constants.androidFixture))

        var expectedLunch = Seed.lunch
        expectedLunch.description = "Bistro"
        expectedLunch.notes = Seed.androidNotes
        let expected = [expectedLunch, Seed.androidOnly, Seed.localOnly].sorted { $0.id < $1.id }
        let transactions = try await sortedTransactions(in: store)
        XCTAssertEqual(transactions, expected, "both sides' edits are kept and Android's delete wins")
        let taxiIsTombstoned = try await store.isDeleted(collection: .transaction, id: Seed.taxi.id)
        XCTAssertTrue(taxiIsTombstoned)
    }

    // MARK: - Recording

    /// Writes this platform's fixture when `RECORD_ROUNDTRIP_FIXTURES=1`.
    func testRecordFixture() async throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["RECORD_ROUNDTRIP_FIXTURES"] == "1",
            "Records the round-trip fixtures; see the type's documentation"
        )
        #if os(Android)
        let store = try await openCopy(of: Constants.iOSFixture)
        try await applyAndroidEdits(to: store)
        let transactions = try await sortedTransactions(in: store)
        XCTAssertEqual(transactions, Self.expectedAfterAndroidEdits)
        guard transactions == Self.expectedAfterAndroidEdits else { return }
        // The emulator can't reach the source tree; the script pulls the file from here.
        let output = URL(fileURLWithPath: Constants.androidOutputPath)
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: output)
        try FileManager.default.copyItem(at: tempDirectory.appendingPathComponent(Constants.workingFileName), to: output)
        #else
        let url = tempDirectory.appendingPathComponent(Constants.workingFileName)
        let store = AutomergeStoreImpl.makeForTesting(fileProvider: PlainFileSpaceFileProvider(localFileURL: url))
        try await store.configure()
        try await store.save(Seed.cash, id: Seed.cash.id)
        try await store.save(Seed.food, id: Seed.food.id)
        for transaction in [Seed.lunch, Seed.taxi, Seed.deleted] {
            try await store.save(transaction, id: transaction.id)
        }
        try await store.delete(id: Seed.deletedId, type: Transaction.self)
        try await store.syncNow()
        // The simulator writes into the source tree of the Mac it runs on.
        let destination = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/RoundTrip/\(Constants.iOSFixture)")
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.copyItem(at: url, to: destination)
        #endif
    }
}

// MARK: - Helpers

private extension CrossPlatformRoundTripTests {
    enum Constants {
        static let iOSFixture = "written-on-ios.keep"
        static let androidFixture = "edited-on-android.keep"
        static let workingFileName = "space.keep"
        static let androidOutputPath = "/data/local/tmp/keep-roundtrip/edited-on-android.keep"
    }

    /// The data written on iOS. Ids and dates are fixed so both platforms can compare with it.
    enum Seed {
        static let date = Date(timeIntervalSince1970: 1_766_000_000)
        static let cash = Account(
            id: "cash", name: "Cash", type: .cash, currencyCode: "EUR", initialBalance: 10_000,
            createdAt: date, updatedAt: date
        )
        static let food = SpendingCategory(id: "food", name: "Food", icon: "fork.knife")
        static let lunch = Transaction(
            id: "tx-lunch", type: .expense, fromAmount: 1_250, fromAccountId: "cash", categoryId: "food",
            notes: "lunch", date: date, tags: ["food", "work"], createdAt: date, updatedAt: date
        )
        static let taxi = Transaction(
            id: "tx-taxi", type: .expense, fromAmount: 2_000, fromAccountId: "cash",
            description: "Taxi", date: date, createdAt: date, updatedAt: date
        )
        static let deletedId = "tx-deleted"
        static let deleted = Transaction(
            id: deletedId, type: .expense, fromAmount: 100, fromAccountId: "cash", date: date, createdAt: date, updatedAt: date
        )
        static let androidNotes = "lunch with the team"
        static let androidOnly = Transaction(
            id: "tx-android", type: .expense, fromAmount: 450, fromAccountId: "cash", categoryId: "food",
            description: "Coffee", date: date, tags: ["café"], createdAt: date, updatedAt: date
        )
        static let localOnly = Transaction(
            id: "tx-ios", type: .income, fromAmount: 50_000, fromAccountId: "cash",
            description: "Salary", date: date, createdAt: date, updatedAt: date
        )
    }

    static var expectedAfterAndroidEdits: [Transaction] {
        var lunch = Seed.lunch
        lunch.notes = Seed.androidNotes
        return [lunch, Seed.androidOnly].sorted { $0.id < $1.id }
    }

    /// The changes `edited-on-android.keep` holds: a field edited, a transaction added, one deleted.
    func applyAndroidEdits(to store: AutomergeStoreImpl) async throws {
        var lunch = Seed.lunch
        lunch.notes = Seed.androidNotes
        try await store.save(lunch, id: lunch.id)
        try await store.save(Seed.androidOnly, id: Seed.androidOnly.id)
        try await store.delete(id: Seed.taxi.id, type: Transaction.self)
        try await store.syncNow()
    }

    func fixtureURL(_ name: String) throws -> URL {
        try XCTUnwrap(
            // `Foundation.`: the skipstone module exports an internal `Bundle` of its own on Android.
            Foundation.Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures/RoundTrip"),
            "missing fixture \(name)"
        )
    }

    /// Opens a store on a copy of the fixture, so the committed file never changes.
    func openCopy(of fixture: String) async throws -> AutomergeStoreImpl {
        let url = tempDirectory.appendingPathComponent(Constants.workingFileName)
        try FileManager.default.copyItem(at: try fixtureURL(fixture), to: url)
        let store = AutomergeStoreImpl.makeForTesting(fileProvider: PlainFileSpaceFileProvider(localFileURL: url))
        try await store.configure()
        return store
    }

    func sortedTransactions(in store: AutomergeStoreImpl) async throws -> [Transaction] {
        let transactions: [Transaction] = try await store.fetchAll(type: Transaction.self)
        return transactions.sorted { $0.id < $1.id }
    }
}
