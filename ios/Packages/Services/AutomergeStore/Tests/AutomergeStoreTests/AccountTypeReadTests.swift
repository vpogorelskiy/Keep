import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

/// An account in the synced document must load whatever its stored `type` is (ADR 0024).
final class AccountTypeReadTests: XCTestCase {
    func testRead_RetiredAndUnknownTypes_LoadWithTheirMappedType() throws {
        let document = DocumentSchema.makeEmptyDocument()
        try writeAccount(id: "legacy", storedType: "debitCard", into: document)
        try writeAccount(id: "future", storedType: "hologram", into: document)
        try writeAccount(id: "current", storedType: "savings", into: document)

        let results = try AutomergeEntityReader().read(
            Account.self,
            collection: DocumentCollection.account.rawValue,
            from: document
        )
        let types = try Dictionary(uniqueKeysWithValues: results.map { ($0.id, try $0.result.get().type) })

        XCTAssertEqual(types, ["legacy": .bankAccount, "future": .other, "current": .savings])
    }
}

// MARK: - Private Methods

private extension AccountTypeReadTests {
    /// Writes an account, then replaces its stored `type` with `storedType` as another app version would.
    func writeAccount(id: String, storedType: String, into document: Document) throws {
        let collection = DocumentCollection.account.rawValue
        let account = Account(id: id, name: id, type: .cash, currencyCode: "USD")
        try AutomergeDiffWriter().write(account, collection: collection, id: id, into: document)
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection),
              case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) else {
            return XCTFail("Account \(id) wasn't written as a map")
        }
        try document.put(obj: entityId, key: "type", value: .String(storedType))
    }
}
