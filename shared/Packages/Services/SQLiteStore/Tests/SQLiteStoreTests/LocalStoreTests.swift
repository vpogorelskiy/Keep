import GRDB
@testable import SQLiteStore
import XCTest

final class LocalStoreTests: XCTestCase {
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

    func testOpenCreatesTheFolderAndAMigratedStore() throws {
        let store = try LocalStore.open(at: url)

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        try store.writer.read { db in
            XCTAssertTrue(try db.tableExists("transaction"))
        }
    }

    func testAnUnreadableFileIsReplacedWithAnEmptyStore() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0xAB, count: 8_192).write(to: url)
        try Data(repeating: 0xCD, count: 1_024).write(to: URL(fileURLWithPath: url.path + "-wal"))

        let store = try LocalStore.open(at: url)

        try store.writer.read { db in
            XCTAssertTrue(try db.tableExists("transaction"))
            XCTAssertEqual(try TransactionRecord.fetchCount(db), 0)
        }
    }

    func testRemoveFilesDeletesTheStoreAndItsCompanions() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let companions = ["", "-wal", "-shm"].map { URL(fileURLWithPath: url.path + $0) }
        for file in companions {
            try Data([1]).write(to: file)
        }

        LocalStore.removeFiles(at: url)

        XCTAssertTrue(companions.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    func testTheTrigramIndexMatchesASubstringAfterAWrite() throws {
        let store = try LocalStore.inMemory()

        let matches = try store.writer.write { db in
            try db.execute(sql: "CREATE VIRTUAL TABLE probe USING fts5(text, tokenize='trigram')")
            try db.execute(sql: "INSERT INTO probe(text) VALUES ('Supermarket')")
            return try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM probe WHERE probe MATCH '\"erma\"'")
        }

        XCTAssertEqual(matches, 1)
    }

    #if os(Android)
    /// Android has a SQLite of its own, without the options the store needs.
    func testTheStoreRunsOnTheBundledSQLite() throws {
        let store = try LocalStore.inMemory()

        let version = try store.writer.read { db in try String.fetchOne(db, sql: "SELECT sqlite_version()") }

        // The version android/scripts/prepare-grdb.sh pins.
        XCTAssertEqual(version, "3.55.0")
    }
    #endif

    // MARK: - Private Variables

    private var url: URL!
}
