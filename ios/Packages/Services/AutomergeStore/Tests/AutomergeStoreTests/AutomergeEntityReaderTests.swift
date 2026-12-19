import Automerge
@testable import AutomergeStore
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// An entity that can't be read is reported for its id and skipped; the others still load.
final class AutomergeEntityReaderTests: XCTestCase {
    var tempDirectory: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
        try super.tearDownWithError()
    }

    func testRead_BrokenEntities_FailAlone() throws {
        let document = try makeDocumentWithBrokenAccounts()

        let results = try AutomergeEntityReader().read(Account.self, collection: Constants.accounts, from: document)
        let outcomes = Dictionary(uniqueKeysWithValues: results.map { ($0.id, $0.result) })

        XCTAssertEqual(Set(outcomes.keys), Set(Constants.validIds + Constants.brokenIds))
        for id in Constants.validIds {
            XCTAssertEqual(try outcomes[id]?.get().name, id)
        }
        for id in Constants.brokenIds {
            XCTAssertThrowsError(try outcomes[id]?.get(), id)
        }
    }

    func testRead_ByIds_SkipsMissingAndDeletedIds() throws {
        let document = try makeDocumentWithBrokenAccounts()
        try Tombstones.markDeleted(collection: Constants.accounts, id: "cash", in: document)

        let results = try AutomergeEntityReader().read(
            Account.self,
            collection: Constants.accounts,
            ids: ["cash", "bank", "missing", "not-a-map"],
            from: document
        )

        XCTAssertEqual(results.map { $0.id }, ["bank", "not-a-map"])
        XCTAssertEqual(try results.first?.result.get().id, "bank")
        XCTAssertThrowsError(try results.last?.result.get())
    }

    func testRead_MissingCollection_ReturnsNothing() throws {
        let results = try AutomergeEntityReader().read(Account.self, collection: Constants.accounts, from: Document())

        XCTAssertTrue(results.isEmpty)
    }

    func testStoreFetchAll_SkipsBrokenEntities() async throws {
        let fileURL = tempDirectory.appendingPathComponent("broken.\(AutomergeDocumentFileNaming.fileExtension)")
        try makeDocumentWithBrokenAccounts().save().write(to: fileURL)
        let store = AutomergeStoreImpl(
            fileURLOverride: fileURL,
            bookmarkStore: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage()),
            documentFileManager: DocumentFileManager(fileManager: .default)
        )
        try await store.configure()

        let accounts: [Account] = try await store.fetchAll(type: Account.self)
        let broken: Account? = try await store.fetch(id: "wrong-name-type")

        XCTAssertEqual(Set(accounts.map(\.id)), Set(Constants.validIds))
        XCTAssertNil(broken)
    }
}

// MARK: - Private Methods

private extension AutomergeEntityReaderTests {
    enum Constants {
        static let accounts = DocumentCollection.account.rawValue
        static let validIds = ["cash", "bank", "savings"]
        static let brokenIds = ["wrong-name-type", "no-currency", "not-a-map"]
    }

    func makeDocumentWithBrokenAccounts() throws -> Document {
        let document = DocumentSchema.makeEmptyDocument()
        let writer = AutomergeDiffWriter()
        for id in Constants.validIds + ["wrong-name-type", "no-currency"] {
            let account = Account(id: id, name: id, type: .cash, currencyCode: "EUR")
            try writer.write(account, collection: Constants.accounts, id: id, into: document)
        }
        guard case .Object(let collection, .Map) = try document.get(obj: .ROOT, key: Constants.accounts),
              case .Object(let wrongName, .Map) = try document.get(obj: collection, key: "wrong-name-type"),
              case .Object(let noCurrency, .Map) = try document.get(obj: collection, key: "no-currency") else {
            XCTFail("Accounts weren't written as maps")
            return document
        }
        try document.put(obj: wrongName, key: "name", value: .Int(5))
        try document.delete(obj: noCurrency, key: "currencyCode")
        try document.put(obj: collection, key: "not-a-map", value: .String("oops"))
        return document
    }
}
