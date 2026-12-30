#if ALLOW_IAP_BYPASS
import CoreDomain
import GRDB
@testable import SQLiteStore
import StorageApi
import XCTest

/// The local-store diagnostics behind the Data Store Inspector: file facts, per-table row
/// counts, and content checksums that are independent of row order.
final class LocalStoreDiagnosticsTests: XCTestCase {
    var url: URL!

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appending(path: LocalStore.fileName)
    }

    override func tearDown() {
        LocalStore.removeFiles(at: url)
        super.tearDown()
    }

    // MARK: - Tests

    func testFileStore_ReportsFileFactsAndTableOrder() async throws {
        let store = try LocalStore.open(at: url)
        try await store.writer.write { db in
            try insertAccount(id: "cash", name: "Cash", in: db)
            try insertTag("home", in: db)
        }

        let diagnostics = try await store.localStoreDiagnostics()

        XCTAssertEqual(diagnostics.fileURL, url)
        XCTAssertGreaterThan(try XCTUnwrap(diagnostics.fileSizeBytes), 0)
        XCTAssertEqual(
            diagnostics.syncedTables.map(\.name),
            ["transaction", "transaction_tag", "account", "category", "recurring_rule", "budget_line", "merchant_category"]
        )
        XCTAssertEqual(
            diagnostics.localOnlyTables.map(\.name),
            ["favorite", "tag", "draft", "recurring_rule_local", "recurring_reminder"]
        )
        XCTAssertEqual(rowCount(of: "account", in: diagnostics.syncedTables), 1)
        XCTAssertEqual(rowCount(of: "transaction", in: diagnostics.syncedTables), 0)
        XCTAssertEqual(rowCount(of: "tag", in: diagnostics.localOnlyTables), 1)
        XCTAssertEqual(diagnostics.contentChecksumHex.count, 64)
    }

    func testChecksums_AreIndependentOfInsertOrder() async throws {
        let first = try LocalStore.inMemory()
        try await first.writer.write { db in
            try insertAccount(id: "a", name: "Alpha", in: db)
            try insertAccount(id: "b", name: "Beta", in: db)
            try insertTag("home", in: db)
        }
        let second = try LocalStore.inMemory()
        try await second.writer.write { db in
            try insertTag("home", in: db)
            try insertAccount(id: "b", name: "Beta", in: db)
            try insertAccount(id: "a", name: "Alpha", in: db)
        }

        let firstDiagnostics = try await first.localStoreDiagnostics()
        let secondDiagnostics = try await second.localStoreDiagnostics()

        XCTAssertEqual(firstDiagnostics.contentChecksumHex, secondDiagnostics.contentChecksumHex)
        XCTAssertEqual(
            checksum(of: "account", in: firstDiagnostics.syncedTables),
            checksum(of: "account", in: secondDiagnostics.syncedTables)
        )
    }

    func testChecksums_ChangeWithTheContent() async throws {
        let store = try LocalStore.inMemory()
        try await store.writer.write { db in
            try insertAccount(id: "a", name: "Alpha", in: db)
        }
        let checksumBefore = try await store.localStoreDiagnostics().contentChecksumHex

        try await store.writer.write { db in
            try insertAccount(id: "b", name: "Beta", in: db)
        }
        let checksumAfter = try await store.localStoreDiagnostics().contentChecksumHex

        XCTAssertEqual(checksumBefore.count, 64)
        XCTAssertNotEqual(checksumBefore, checksumAfter)
    }

    func testInMemoryStore_HasNoFileURL_AndStillReportsTables() async throws {
        let diagnostics = try await LocalStore.inMemory().localStoreDiagnostics()

        XCTAssertNil(diagnostics.fileURL)
        XCTAssertNil(diagnostics.fileSizeBytes)
        XCTAssertNil(diagnostics.walFileSizeBytes)
        XCTAssertEqual(diagnostics.syncedTables.count, 7)
        XCTAssertEqual(diagnostics.localOnlyTables.count, 5)
        XCTAssertEqual(diagnostics.contentChecksumHex.count, 64)
    }
}

// MARK: - Private Methods

private extension LocalStoreDiagnosticsTests {
    func insertAccount(id: String, name: String, in db: Database) throws {
        try AccountRecord(
            id: id,
            name: name,
            type: AccountType.cash.rawValue,
            currencyCode: "USD",
            initialBalance: 0,
            isIncludedInTotal: true,
            icon: nil,
            color: nil,
            createdAt: 1_790_000_000_000,
            updatedAt: 1_790_000_000_000
        ).insert(db)
    }

    func insertTag(_ name: String, in db: Database) throws {
        try TagRecord(name: name, createdAt: 1_790_000_000_000).insert(db)
    }

    func rowCount(of table: String, in tables: [LocalTableDiagnostics]) -> Int? {
        tables.first { $0.name == table }?.rowCount
    }

    func checksum(of table: String, in tables: [LocalTableDiagnostics]) -> String? {
        tables.first { $0.name == table }?.contentChecksumHex
    }
}
#endif
