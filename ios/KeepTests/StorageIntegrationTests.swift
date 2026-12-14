//
//  StorageIntegrationTests.swift
//  KeepTests
//
//  Created for testing Storage module functionality
//

@testable import AppleFileStorage
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

final class AutomergeStoreIntegrationTests: XCTestCase {
    var tempDirectory: URL!
    var fileManager: FileManager!

    override func setUp() {
        super.setUp()
        fileManager = FileManager.default
        tempDirectory = fileManager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? fileManager.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? fileManager.removeItem(at: tempDirectory)
        tempDirectory = nil
        fileManager = nil
        super.tearDown()
    }

    // MARK: - Save and Fetch Tests

    func testSaveAndFetchSingleAccount() async throws {
        // Given
        let account = Account(
            id: "test-123",
            name: "Test Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 100.0
        )

        let fileURL = tempDirectory.appendingPathComponent("test.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        print("🧪 TEST: Saving account...")
        do {
            try await store.save(account, id: account.id)
            print("✅ Save succeeded")
        } catch {
            print("❌ Save failed: \(error)")
            throw error
        }

        print("🧪 TEST: Fetching account...")
        do {
            let fetched: Account? = try await store.fetch(id: account.id)
            print("✅ Fetch succeeded: \(String(describing: fetched))")

            // Then
            XCTAssertNotNil(fetched, "Failed to fetch account from same instance")
            if let fetched = fetched {
                XCTAssertEqual(fetched.id, account.id, "ID mismatch")
                XCTAssertEqual(fetched.name, account.name, "Name mismatch")
                XCTAssertEqual(fetched.type, account.type, "Type mismatch")
                XCTAssertEqual(fetched.currencyCode, account.currencyCode, "Currency mismatch")
                XCTAssertEqual(fetched.initialBalance, account.initialBalance, "Balance mismatch")
            }
        } catch {
            print("❌ Fetch failed: \(error)")
            throw error
        }
    }

    func testSaveAndFetchAllAccounts() async throws {
        // Given
        let account1 = Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 100)
        let account2 = Account(id: "2", name: "Bank", type: .bankAccount, currencyCode: "EUR", initialBalance: 200)

        let fileURL = tempDirectory.appendingPathComponent("test2.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        try await store.save(account1, id: account1.id)
        try await store.save(account2, id: account2.id)

        let accounts: [Account] = try await store.fetchAll(type: Account.self)

        // Then
        XCTAssertEqual(accounts.count, 2)
        XCTAssertTrue(accounts.contains { $0.id == account1.id })
        XCTAssertTrue(accounts.contains { $0.id == account2.id })
    }

    func testFetchNonExistentAccount() async throws {
        // Given
        let fileURL = tempDirectory.appendingPathComponent("test3.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        let fetched: Account? = try await store.fetch(id: "non-existent")

        // Then
        XCTAssertNil(fetched)
    }

    func testFetchAllFromEmptyCollection() async throws {
        // Given
        let fileURL = tempDirectory.appendingPathComponent("test4.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        let accounts: [Account] = try await store.fetchAll(type: Account.self)

        // Then
        XCTAssertEqual(accounts.count, 0)
    }

    // MARK: - Persistence Tests (Critical for bug investigation)

    func testDataPersistsAcrossInstances() async throws {
        // Given
        let account = Account(
            id: "persist-test",
            name: "Persistent Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 500.0
        )

        let fileURL = tempDirectory.appendingPathComponent("persist.\(AutomergeDocumentFileNaming.fileExtension)")

        // When - Save with first instance
        let store1 = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))
        try await store1.save(account, id: account.id)

        print("🔍 DEBUG: Saved account with first instance")
        print("🔍 DEBUG: File exists: \(fileManager.fileExists(atPath: fileURL.path))")
        if let fileSize = try? fileManager.attributesOfItem(atPath: fileURL.path)[.size] as? Int {
            print("🔍 DEBUG: File size: \(fileSize) bytes")
        }

        // Create a new instance pointing to the same file
        let store2 = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))
        let fetched: Account? = try await store2.fetch(id: account.id)

        // Then
        XCTAssertNotNil(fetched, "Account should be loaded from disk in new instance")
        XCTAssertEqual(fetched?.id, account.id)
        XCTAssertEqual(fetched?.name, account.name)
        XCTAssertEqual(fetched?.type, account.type)
        XCTAssertEqual(fetched?.currencyCode, account.currencyCode)
    }

    func testFetchAllPersistsAcrossInstances() async throws {
        // Given
        let account1 = Account(id: "persist-1", name: "Account 1", type: .cash, currencyCode: "USD", initialBalance: 100)
        let account2 = Account(id: "persist-2", name: "Account 2", type: .bankAccount, currencyCode: "EUR", initialBalance: 200)

        let fileURL = tempDirectory.appendingPathComponent("persist-all.\(AutomergeDocumentFileNaming.fileExtension)")

        // When - Save with first instance
        let store1 = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))
        try await store1.save(account1, id: account1.id)
        try await store1.save(account2, id: account2.id)

        print("🔍 DEBUG: Saved 2 accounts with first instance")

        // Create a new instance and fetch all
        let store2 = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))
        let accounts: [Account] = try await store2.fetchAll(type: Account.self)

        print("🔍 DEBUG: Fetched \(accounts.count) accounts with second instance")

        // Then
        XCTAssertEqual(accounts.count, 2, "Should load 2 accounts from disk in new instance")
        XCTAssertTrue(accounts.contains { $0.id == account1.id })
        XCTAssertTrue(accounts.contains { $0.id == account2.id })
    }

    // MARK: - Update Tests

    func testUpdateAccount() async throws {
        // Given
        let account = Account(
            id: "update-test",
            name: "Original Name",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 100
        )

        let fileURL = tempDirectory.appendingPathComponent("update.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        try await store.save(account, id: account.id)

        var updatedAccount = account
        updatedAccount.name = "Updated Name"
        try await store.save(updatedAccount, id: updatedAccount.id)

        let fetched: Account? = try await store.fetch(id: account.id)

        // Then
        XCTAssertEqual(fetched?.name, "Updated Name")
    }

    // MARK: - Delete Tests

    func testDeleteAccount() async throws {
        // Given
        let account = Account(id: "delete-me", name: "To Delete", type: .cash, currencyCode: "USD", initialBalance: 100)

        let fileURL = tempDirectory.appendingPathComponent("delete.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        try await store.save(account, id: account.id)

        // When
        try await store.delete(id: account.id, type: Account.self)
        let fetched: Account? = try await store.fetch(id: account.id)

        // Then
        XCTAssertNil(fetched)
    }

    // MARK: - Edge Cases

    func testSaveAccountWithOptionalFields() async throws {
        // Given
        let account = Account(
            id: "optional-test",
            name: "Test",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 100,
            transactionsBalance: 150,
            isIncludedInTotal: false,
            icon: "icon-name",
            color: "#FF0000"
        )

        let fileURL = tempDirectory.appendingPathComponent("optional.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        try await store.save(account, id: account.id)
        let fetched: Account? = try await store.fetch(id: account.id)

        // Then
        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.transactionsBalance, 0, "derived; not stored in the document")
        XCTAssertEqual(fetched?.isIncludedInTotal, false)
        XCTAssertEqual(fetched?.icon, "icon-name")
        XCTAssertEqual(fetched?.color, "#FF0000")
    }

    func testSaveAccountWithDecimalBalances() async throws {
        // Given
        let account = Account(
            id: "decimal-test",
            name: "Test",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 123.45,
            transactionsBalance: 678.90
        )

        let fileURL = tempDirectory.appendingPathComponent("decimal.\(AutomergeDocumentFileNaming.fileExtension)")
        let store = AutomergeStoreImpl(fileProvider: AppleSpaceFileProvider(fileURLOverride: fileURL))

        // When
        try await store.save(account, id: account.id)
        let fetched: Account? = try await store.fetch(id: account.id)

        // Then
        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.initialBalance, 123.45)
        XCTAssertEqual(fetched?.transactionsBalance, 0, "derived; not stored in the document")
    }
}
