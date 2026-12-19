#if ALLOW_IAP_BYPASS
import StorageApi
import XCTest

@testable import DevTools

/// The canonical content checksum of the Data Store Inspector: determinism, order
/// independence (entities, set-valued fields), sensitivity, tombstone inclusion.
final class StoreContentChecksumTests: XCTestCase {
    // MARK: - Tests

    func testCanonicalData_IsDeterministicForEqualContent() throws {
        let first = try StoreContentChecksum.canonicalData(of: thing(id: "a", tags: ["home", "bills"], amount: 100))
        let second = try StoreContentChecksum.canonicalData(of: thing(id: "a", tags: ["home", "bills"], amount: 100))

        XCTAssertEqual(first, second)
    }

    func testCanonicalData_IndependentOfSetAndArrayOrder() throws {
        // A `Set` iterates in per-process random order and a document list can merge differently
        // per device; canonical bytes must not depend on either.
        let first = try StoreContentChecksum.canonicalData(of: thing(id: "a", items: ["a", "b", "c"]))
        let second = try StoreContentChecksum.canonicalData(of: thing(id: "a", items: ["c", "a", "b"]))

        XCTAssertEqual(first, second)
    }

    func testCanonicalData_DistinguishesContent() throws {
        let base = thing(id: "a")
        XCTAssertNotEqual(
            try StoreContentChecksum.canonicalData(of: base),
            try StoreContentChecksum.canonicalData(of: thing(id: "a", name: "Other"))
        )
        XCTAssertNotEqual(
            try StoreContentChecksum.canonicalData(of: base),
            try StoreContentChecksum.canonicalData(of: thing(id: "a", amount: 101))
        )
        XCTAssertNotEqual(
            try StoreContentChecksum.canonicalData(of: base),
            try StoreContentChecksum.canonicalData(of: thing(id: "a", note: "present"))
        )
    }

    func testCollectionChecksum_IndependentOfEntityOrder() throws {
        let entities = [thing(id: "a"), thing(id: "b"), thing(id: "c")]

        let first = try checksum(entities: entities)
        let second = try checksum(entities: entities.reversed())

        XCTAssertEqual(first, second)
    }

    func testCollectionChecksum_ChangesWithEditDeleteAndRestore() throws {
        let entity = thing(id: "a")
        let edited = thing(id: "a", name: "Edited")
        // A delete is a tombstone on the id; a restore removes it again.
        let deleted: Set<String> = ["a"]

        let original = try checksum(entities: [entity])
        XCTAssertEqual(try checksum(entities: [edited]), try checksum(entities: [thing(id: "a", name: "Edited")]))
        XCTAssertNotEqual(try checksum(entities: [edited]), original)
        XCTAssertNotEqual(try checksum(entities: [], tombstones: deleted), try checksum(entities: [entity]))
        XCTAssertEqual(
            try checksum(entities: [entity], tombstones: []),
            original,
            "restoring the tombstone returns the original checksum"
        )
    }

    func testCollectionChecksum_FoldsTombstonesIn() throws {
        // Same live content, different tombstones: a device that deleted more must differ.
        let first = try checksum(entities: [thing(id: "a")], tombstones: ["gone"])
        let second = try checksum(entities: [thing(id: "a")], tombstones: ["gone", "other"])

        XCTAssertNotEqual(first, second)
    }

    func testDocumentChecksum_FollowsTheCollections() throws {
        let healthy = StoreContentChecksum.documentChecksum(perCollection: [
            (.account, try checksum(entities: [thing(id: "a")])),
            (.transaction, try checksum(entities: [thing(id: "t1")]))
        ])
        let edited = StoreContentChecksum.documentChecksum(perCollection: [
            (.account, try checksum(entities: [thing(id: "a", name: "Edited")])),
            (.transaction, try checksum(entities: [thing(id: "t1")]))
        ])

        XCTAssertEqual(healthy.count, 64)
        XCTAssertNotEqual(healthy, edited)
    }
}

// MARK: - Private Methods

private extension StoreContentChecksumTests {
    func checksum(entities: [Thing], tombstones: Set<String> = []) throws -> String {
        try StoreContentChecksum.collectionChecksum(
            collection: .account,
            entities: entities,
            tombstoneIds: tombstones
        )
    }

    func thing(
        id: String,
        name: String = "Thing",
        tags: Set<String> = [],
        items: [String] = [],
        amount: Int64 = 100,
        createdAt: Date = Date(timeIntervalSince1970: 1_790_000_000),
        note: String? = nil
    ) -> Thing {
        Thing(id: id, name: name, tags: tags, items: items, amount: amount, createdAt: createdAt, note: note)
    }
}

/// A stand-in entity with the shapes that matter: a set-valued field (`tags`), an ordered list
/// (`items`), Int64 money (`amount`), a `Date` and an optional.
private struct Thing: Codable, Identifiable {
    let id: String
    var name: String
    var tags: Set<String>
    var items: [String]
    var amount: Int64
    var createdAt: Date
    var note: String?
}
#endif
