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

    // MARK: - Private Variables

    private var url: URL!
}
