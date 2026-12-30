import Automerge
@testable import AutomergeStore
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// The snapshot reader must return exactly what the reader before it returned: the same
/// entity for every id the old reader decoded, and no entity for every id it couldn't decode.
/// Which error a failing id reports, and whether an id the old reader skipped silently now reports a
/// failure, may differ; both end with the entity skipped. Recurring rules are compared
/// with the old reader's handling of conflicting `RecurringRule` root maps.
final class EntityReaderParityTests: XCTestCase {
    let writer = AutomergeDiffWriter()

    func testEdgeCaseDocument_ReadsAsBefore() throws {
        let document = try makeEdgeCaseDocument()

        let transactions = try assertParity(Transaction.self, .transaction, in: document)
        let accounts = try assertParity(Account.self, .account, in: document)
        let categories = try assertParity(SpendingCategory.self, .spendingCategory, in: document)

        // The cases decode as expected, so the parity above isn't two readers failing alike.
        XCTAssertEqual(transactions["t-plain"]?.tags, ["a", "b"])
        XCTAssertNotNil(transactions["t-stored-children"], "a childrenIds list from older builds is ignored")
        XCTAssertEqual(transactions["t-flat-type"]?.type, .income)
        XCTAssertEqual(transactions["t-tags-list"]?.tags, ["z", "y"])
        XCTAssertNil(transactions["t-null-notes"]?.notes)
        XCTAssertNotNil(transactions["t-unknown-keys"])
        XCTAssertNotNil(transactions["t-conflict"])
        XCTAssertNil(transactions["t-deleted-a"])
        XCTAssertNil(transactions["t-deleted-b"])
        XCTAssertNil(transactions["t-uint-amount"])
        XCTAssertNil(transactions["t-no-isDraft"])
        XCTAssertNil(transactions["t-not-a-map"])
        XCTAssertEqual(transactions["t-transfer"]?.type, .transfer)
        XCTAssertNotNil(transactions["t-bare"])
        // A Text object doesn't decode as a keyed `String`, in either reader.
        XCTAssertNil(transactions["t-text-notes"])
        XCTAssertNil(transactions["t-bad-type"])
        // Created on both devices: one device's map wins whole, with its own routing group.
        XCTAssertNotNil(transactions["t-created-on-both"])
        XCTAssertTrue(["this-device", "other-device"].contains(transactions["t-created-on-both"]?.fromAccountId ?? ""))
        XCTAssertNil(accounts["a-null-included"])
        XCTAssertEqual(accounts["a-icon"]?.icon, "wallet")
        XCTAssertEqual(categories["c-child"]?.parentCategoryId, "c-plain")
        XCTAssertNotNil(categories["c-group-on-both"])
        XCTAssertEqual(accounts["a-debit"]?.type, .bankAccount)
        XCTAssertEqual(accounts["a-future"]?.type, .other)
        XCTAssertEqual(accounts["a-plain"]?.transactionsBalance, .zero)
        XCTAssertEqual(accounts["a-stored-balance"]?.transactionsBalance, Amount(rawValue: 500))
        XCTAssertEqual(categories["c-legacy-color"]?.name, "Legacy")
        XCTAssertEqual(categories["c-no-type"]?.type, .expense)
        XCTAssertEqual(categories["c-flat-parent"]?.parentCategoryId, "c-plain")
        XCTAssertEqual(categories["c-no-group"]?.type, .income)
    }

    func testEdgeCaseDocument_ReadByIds_ReadsAsBefore() throws {
        let document = try makeEdgeCaseDocument()
        let ids = ["t-plain", "t-deleted-a", "t-deleted-b", "t-missing", "t-not-a-map", "t-uint-amount", "t-conflict"]

        let transactions = try assertParity(Transaction.self, .transaction, in: document, ids: ids)

        XCTAssertEqual(Set(transactions.keys), ["t-plain", "t-conflict"])

        let accounts = try assertParity(Account.self, .account, in: document, ids: ["a-plain", "a-debit", "a-missing"])
        let categories = try assertParity(SpendingCategory.self, .spendingCategory, in: document, ids: ["c-child", "c-no-group", "c-missing"])

        XCTAssertEqual(Set(accounts.keys), ["a-plain", "a-debit"])
        XCTAssertEqual(Set(categories.keys), ["c-child", "c-no-group"])
    }

    func testGeneratedDocument_ReadsAsBefore() throws {
        var generator = SeededGenerator(seed: Constants.seed)
        let document = DocumentSchema.makeEmptyDocument()
        for index in 0..<Constants.generatedCount {
            try writeGeneratedEntities(index: index, into: document, using: &generator)
        }

        let transactions = try assertParity(Transaction.self, .transaction, in: document)
        let accounts = try assertParity(Account.self, .account, in: document)
        let categories = try assertParity(SpendingCategory.self, .spendingCategory, in: document)
        let rules = try assertParity(RecurringRule.self, .recurringRule, in: document)

        // Most generated entities are valid; a few lose a required field on purpose.
        XCTAssertGreaterThan(transactions.count, Constants.generatedCount / 2)
        XCTAssertGreaterThan(accounts.count, Constants.generatedCount / 2)
        XCTAssertGreaterThan(categories.count, Constants.generatedCount / 2)
        XCTAssertGreaterThan(rules.count, Constants.generatedCount / 2)
    }

    /// Recurring rules: field groups, sets, an optional amount, required account and
    /// category, unreadable values that load as unsupported, and `RecurringRule` root maps created on
    /// two devices (`mergesConflictingMaps`), read from every map.
    func testRecurringRuleDocument_ReadsAsBefore() throws {
        let document = try makeRecurringRuleDocument()
        XCTAssertEqual(try document.getAll(obj: .ROOT, key: DocumentCollection.recurringRule.rawValue).count, 2, "the setup must produce a conflict")

        let rules = try assertParity(RecurringRule.self, .recurringRule, in: document)

        XCTAssertEqual(rules["r-plain"]?.tags, ["bills", "home"])
        XCTAssertEqual(rules["r-plain"]?.skippedDates.map(\.stringValue).sorted(), ["2026-02-28", "2026-03-31"])
        XCTAssertNotNil(rules["r-no-amount"])
        XCTAssertNil(rules["r-no-amount"]?.amount)
        XCTAssertNil(rules["r-no-account"])
        XCTAssertNil(rules["r-no-category"])
        XCTAssertEqual(rules["r-unreadable-day"]?.unreadableDays, [.startDate: "31.01.2026"])
        XCTAssertEqual(rules["r-unreadable-day"]?.isSupported, false)
        XCTAssertEqual(rules["r-hourly"]?.frequency, RecurrenceFrequency(storedValue: "hourly"))
        XCTAssertNil(rules["r-day-not-string"])
        XCTAssertEqual(rules["r-tags-list"]?.tags, ["z", "y"])
        XCTAssertNil(rules["r-deleted"])
        XCTAssertNotNil(rules["r-only-b"], "a rule only in the losing map is read too")
        XCTAssertTrue(["Device A", "Device B"].contains(rules["r-on-both"]?.description ?? ""))
        XCTAssertNotNil(rules["r-scalar-on-a"], "the rule's map in the other root map is read")
    }

    func testRecurringRuleDocument_ReadByIds_ReadsAsBefore() throws {
        let document = try makeRecurringRuleDocument()
        let ids = ["r-only-b", "r-plain", "r-deleted", "r-missing", "r-no-account", "r-on-both", "r-scalar-on-a"]

        let rules = try assertParity(RecurringRule.self, .recurringRule, in: document, ids: ids)

        XCTAssertEqual(Set(rules.keys), ["r-only-b", "r-plain", "r-on-both", "r-scalar-on-a"])
    }
}

// MARK: - Private Methods

private extension EntityReaderParityTests {
    enum Constants {
        static let seed: UInt64 = 0x5EED_0095
        static let generatedCount = 500
        static let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
        static let tagPool = ["food", "трава", "🍕", "a b", "", "Z", "z"]
        static let textPool: [String?] = [nil, "", "Coffee", "Кофе ☕️", "line\nbreak", String(repeating: "x", count: 300)]
        static let storedAccountTypes = ["debitCard", "hologram"]
        /// One in this many generated entities gets a random edit (removed field, null, unknown key).
        static let editEvery = 7
    }

    /// Reads `collection` with both readers and asserts they decode the same entities.
    /// Returns what the new reader decoded, by id.
    @discardableResult
    func assertParity<T: Decodable & Equatable>(
        _ type: T.Type,
        _ collection: DocumentCollection,
        in document: Document,
        ids: [String]? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> [String: T] {
        let old = try LegacyAutomergeEntityReader().read(type, collection: collection.rawValue, ids: ids, from: document)
        let new = try AutomergeEntityReader().read(type, collection: collection.rawValue, ids: ids, from: document)
        let oldEntities = successes(old)
        let newEntities = successes(new)

        for id in Set(oldEntities.keys).union(newEntities.keys).sorted() {
            XCTAssertEqual(newEntities[id], oldEntities[id], "\(collection.rawValue)/\(id)", file: file, line: line)
        }
        return newEntities
    }

    func successes<T>(_ results: [(id: String, result: Result<T, Error>)]) -> [String: T] {
        var entities: [String: T] = [:]
        for (id, result) in results {
            if case .success(let entity) = result {
                entities[id] = entity
            }
        }
        return entities
    }

    // MARK: - Edge-case document

    func makeEdgeCaseDocument() throws -> Document {
        // Without a `Tombstones` map, so two devices each create their own (see `Tombstones`).
        let document = Document()
        for collection in DocumentCollection.allCases {
            _ = try document.putObject(obj: .ROOT, key: collection.rawValue, ty: .Map)
        }
        try writeEdgeCaseTransactions(into: document)
        try writeEdgeCaseAccounts(into: document)
        try writeEdgeCaseCategories(into: document)

        let other = document.fork()
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: "t-deleted-a", in: document)
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: "t-deleted-b", in: other)
        var conflict = transaction("t-conflict")
        conflict.fromAccountId = "this-device"
        try write(conflict, .transaction, into: document)
        try put(.String("this device"), at: "notes", of: "t-conflict", .transaction, in: document)
        conflict.fromAccountId = "other-device"
        try write(conflict, .transaction, into: other)
        try put(.String("other device"), at: "notes", of: "t-conflict", .transaction, in: other)
        try writeConcurrentCreations(this: document, other: other)
        try document.merge(other: other)

        XCTAssertEqual(try document.getAll(obj: .ROOT, key: Tombstones.mapKey).count, 2)
        return document
    }

    /// Objects both devices create at the same key: conflicting entity maps, group maps, and a map
    /// against a scalar. A merge keeps all of them; reads see one winner.
    func writeConcurrentCreations(this document: Document, other: Document) throws {
        var created = transaction("t-created-on-both")
        created.fromAccountId = "this-device"
        created.tags = ["mine"]
        try write(created, .transaction, into: document)
        created.fromAccountId = "other-device"
        created.tags = ["theirs"]
        try write(created, .transaction, into: other)

        // A flat category from before field groups; each device's write adds a `placement` map.
        try write(SpendingCategory(id: "c-group-on-both", name: "Both", parentCategoryId: "c-plain", type: .expense), .spendingCategory, into: document)
        try write(SpendingCategory(id: "c-group-on-both", name: "Both", parentCategoryId: "c-child", type: .income), .spendingCategory, into: other)

        // One device replaces the routing group with a scalar, the other rewrites the group.
        try put(.String("not a group"), at: "routing", of: "t-mixed-routing", .transaction, in: document)
        var mixed = transaction("t-mixed-routing")
        mixed.fromAccountId = "other-device"
        try write(mixed, .transaction, into: other)
    }

    func writeEdgeCaseTransactions(into document: Document) throws {
        var plain = transaction("t-plain")
        plain.tags = ["b", "a"]
        plain.notes = "Notes"
        try write(plain, .transaction, into: document)

        var transfer = transaction("t-transfer")
        transfer.type = .transfer
        transfer.toAmount = 12.0
        transfer.toAccountId = "savings"
        try write(transfer, .transaction, into: document)

        var bare = transaction("t-bare")
        bare.categoryId = nil
        bare.description = nil
        try write(bare, .transaction, into: document)

        for id in ["t-conflict", "t-deleted-a", "t-deleted-b", "t-stored-children", "t-flat-type", "t-tags-list",
                   "t-null-notes", "t-unknown-keys", "t-uint-amount", "t-no-isDraft", "t-text-notes", "t-bad-type",
                   "t-mixed-routing"] {
            try write(transaction(id), .transaction, into: document)
        }

        let children = try putObject(.List, at: "childrenIds", of: "t-stored-children", .transaction, in: document)
        try document.insert(obj: children, index: 0, value: .String("child-1"))
        // A flat field from before field groups, next to the group: the later key ("type") wins.
        try put(.String("income"), at: "type", of: "t-flat-type", .transaction, in: document)
        let tagList = try putObject(.List, at: "tags", of: "t-tags-list", .transaction, in: document)
        try document.insert(obj: tagList, index: 0, value: .String("z"))
        try document.insert(obj: tagList, index: 1, value: .String("y"))
        try put(.Null, at: "notes", of: "t-null-notes", .transaction, in: document)
        try put(.String("future"), at: "futureField", of: "t-unknown-keys", .transaction, in: document)
        let unknownMap = try putObject(.Map, at: "futureGroup", of: "t-unknown-keys", .transaction, in: document)
        try document.put(obj: unknownMap, key: "nested", value: .Int(1))
        let routing = try objectId(at: "routing", of: "t-uint-amount", .transaction, in: document)
        try document.put(obj: routing, key: "fromAmount", value: .Uint(5))
        try delete("isDraft", of: "t-no-isDraft", .transaction, in: document)
        let text = try putObject(.Text, at: "notes", of: "t-text-notes", .transaction, in: document)
        try document.updateText(obj: text, value: "Text object")
        try put(.String("teleport"), at: "type", of: "t-bad-type", .transaction, in: document)

        let collection = try collectionId(.transaction, in: document)
        try document.put(obj: collection, key: "t-not-a-map", value: .String("oops"))
    }

    func writeEdgeCaseAccounts(into document: Document) throws {
        for id in ["a-plain", "a-debit", "a-future", "a-stored-balance", "a-null-included"] {
            try write(Account(id: id, name: id, type: .cash, currencyCode: "EUR", initialBalance: 10.0, createdAt: Constants.baseDate, updatedAt: Constants.baseDate), .account, into: document)
        }
        try write(Account(id: "a-icon", name: "Icon", type: .savings, currencyCode: "USD", icon: "wallet", color: "#00FF00", createdAt: Constants.baseDate, updatedAt: Constants.baseDate), .account, into: document)
        try put(.String("debitCard"), at: "type", of: "a-debit", .account, in: document)
        try put(.String("hologram"), at: "type", of: "a-future", .account, in: document)
        try put(.Int(500), at: "transactionsBalance", of: "a-stored-balance", .account, in: document)
        try put(.Null, at: "isIncludedInTotal", of: "a-null-included", .account, in: document)
    }

    func writeEdgeCaseCategories(into document: Document) throws {
        try write(SpendingCategory(id: "c-plain", name: "Plain", icon: "salad", type: .expense), .spendingCategory, into: document)
        try write(SpendingCategory(id: "c-child", name: "Child", parentCategoryId: "c-plain", type: .income), .spendingCategory, into: document)
        for id in ["c-legacy-color", "c-no-type", "c-flat-parent"] {
            try write(SpendingCategory(id: id, name: "Legacy", type: .income), .spendingCategory, into: document)
        }
        try put(.String("#FF0000"), at: "color", of: "c-legacy-color", .spendingCategory, in: document)
        let placement = try objectId(at: "placement", of: "c-no-type", .spendingCategory, in: document)
        try document.delete(obj: placement, key: "type")
        // "parentCategoryId" sorts before "placement", so the group's value wins.
        try put(.String("stale-parent"), at: "parentCategoryId", of: "c-flat-parent", .spendingCategory, in: document)
        let flatPlacement = try objectId(at: "placement", of: "c-flat-parent", .spendingCategory, in: document)
        try document.put(obj: flatPlacement, key: "parentCategoryId", value: .String("c-plain"))

        // A category written before field groups: flat fields, no `placement` map.
        let collection = try collectionId(.spendingCategory, in: document)
        let flat = try document.putObject(obj: collection, key: "c-no-group", ty: .Map)
        try document.put(obj: flat, key: "id", value: .String("c-no-group"))
        try document.put(obj: flat, key: "name", value: .String("No group"))
        try document.put(obj: flat, key: "type", value: .String("income"))
        let flatBoth = try document.putObject(obj: collection, key: "c-group-on-both", ty: .Map)
        try document.put(obj: flatBoth, key: "id", value: .String("c-group-on-both"))
        try document.put(obj: flatBoth, key: "name", value: .String("Both"))
    }

    // MARK: - Recurring rule document

    /// A document from before recurring rules, opened on two devices that each created the
    /// `RecurringRule` map offline and wrote rules into it, then merged.
    func makeRecurringRuleDocument() throws -> Document {
        let collection = DocumentCollection.recurringRule
        let base = DocumentSchema.makeEmptyDocument()
        try base.delete(obj: .ROOT, key: collection.rawValue)
        let deviceA = base.fork()
        let deviceB = base.fork()
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceA))
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceB))

        var plain = try recurringRule("r-plain")
        plain.tags = ["home", "bills"]
        plain.skippedDates = [try day("2026-03-31"), try day("2026-02-28")]
        try write(plain, collection, into: deviceA)
        for id in ["r-no-amount", "r-no-account", "r-no-category", "r-unreadable-day", "r-hourly",
                   "r-day-not-string", "r-tags-list", "r-deleted"] {
            try write(try recurringRule(id), collection, into: deviceA)
        }
        try deleteGroupField("amount", inGroup: "routing", of: "r-no-amount", in: deviceA)
        try deleteGroupField("accountId", inGroup: "routing", of: "r-no-account", in: deviceA)
        try delete("categoryId", of: "r-no-category", collection, in: deviceA)
        let unreadable = try objectId(at: "schedule", of: "r-unreadable-day", collection, in: deviceA)
        try deviceA.put(obj: unreadable, key: "startDate", value: .String("31.01.2026"))
        let hourly = try objectId(at: "schedule", of: "r-hourly", collection, in: deviceA)
        try deviceA.put(obj: hourly, key: "frequency", value: .String("hourly"))
        let notString = try objectId(at: "schedule", of: "r-day-not-string", collection, in: deviceA)
        try deviceA.put(obj: notString, key: "endDate", value: .Int(5))
        let tagList = try putObject(.List, at: "tags", of: "r-tags-list", collection, in: deviceA)
        try deviceA.insert(obj: tagList, index: 0, value: .String("z"))
        try deviceA.insert(obj: tagList, index: 1, value: .String("y"))
        try Tombstones.markDeleted(collection: collection.rawValue, id: "r-deleted", in: deviceA)
        var onBoth = try recurringRule("r-on-both")
        onBoth.description = "Device A"
        try write(onBoth, collection, into: deviceA)
        try deviceA.put(obj: try collectionId(collection, in: deviceA), key: "r-scalar-on-a", value: .String("oops"))

        try write(try recurringRule("r-only-b"), collection, into: deviceB)
        onBoth.description = "Device B"
        try write(onBoth, collection, into: deviceB)
        try write(try recurringRule("r-scalar-on-a"), collection, into: deviceB)

        try deviceA.merge(other: deviceB)
        return deviceA
    }

    func deleteGroupField(_ key: String, inGroup group: String, of id: String, in document: Document) throws {
        try document.delete(obj: try objectId(at: group, of: id, .recurringRule, in: document), key: key)
    }

    func recurringRule(_ id: String) throws -> RecurringRule {
        RecurringRule(
            id: id,
            scope: .shared,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent",
            tags: [],
            createdBy: "Anna",
            frequency: .monthly,
            interval: 1,
            startDate: try day("2026-01-31"),
            endDate: nil,
            generateFrom: try day("2026-02-01"),
            addAutomatically: true,
            skippedDates: [],
            createdAt: Constants.baseDate,
            updatedAt: Constants.baseDate
        )
    }

    func day(_ string: String) throws -> CalendarDay {
        try XCTUnwrap(CalendarDay(string: string))
    }

    func randomRule(index: Int, date: Date, using generator: inout SeededGenerator) throws -> RecurringRule {
        let start = try day("2026-01-01").adding(days: Int.random(in: 0...2_000, using: &generator))
        let skipped = (0..<Int.random(in: 0...3, using: &generator)).map { _ in
            start.adding(days: Int.random(in: 0...400, using: &generator))
        }
        return RecurringRule(
            id: "r-\(index)",
            scope: .shared,
            type: RecurringRuleType.supported.randomElement(using: &generator) ?? .expense,
            amount: Bool.random(using: &generator) ? nil : Amount(rawValue: Int64.random(in: 1...1_000_000_000, using: &generator)),
            accountId: "a-\(index % 5)",
            categoryId: "c-\(index % 40)",
            description: Constants.textPool.compactMap { $0 }.randomElement(using: &generator) ?? "",
            tags: Constants.tagPool.filter { _ in Int.random(in: 0..<4, using: &generator) == 0 },
            createdBy: Bool.random(using: &generator) ? nil : "device-\(index % 2)",
            frequency: RecurrenceFrequency.supported.randomElement(using: &generator) ?? .monthly,
            interval: Int.random(in: 1...999, using: &generator),
            startDate: start,
            endDate: Bool.random(using: &generator) ? nil : start.adding(days: Int.random(in: 0...1_000, using: &generator)),
            generateFrom: start,
            addAutomatically: true,
            skippedDates: Set(skipped),
            createdAt: date,
            updatedAt: date
        )
    }

    // MARK: - Generated document

    func writeGeneratedEntities(index: Int, into document: Document, using generator: inout SeededGenerator) throws {
        let date = Constants.baseDate.addingTimeInterval(Double(Int.random(in: 0...100_000_000, using: &generator)) / 1_000)
        let transaction = Transaction(
            id: "t-\(index)",
            type: TransactionType.allCases.randomElement(using: &generator) ?? .expense,
            fromAmount: Amount(rawValue: Int64.random(in: -1_000_000_000...1_000_000_000, using: &generator)),
            toAmount: Amount(rawValue: Int64.random(in: 0...1_000_000, using: &generator)),
            fromAccountId: "a-\(index % 5)",
            toAccountId: Bool.random(using: &generator) ? "" : "a-\(index % 3)",
            categoryId: Bool.random(using: &generator) ? nil : "c-\(index % 40)",
            description: Constants.textPool.randomElement(using: &generator) ?? nil,
            notes: Constants.textPool.randomElement(using: &generator) ?? nil,
            date: date,
            tags: Constants.tagPool.filter { _ in Int.random(in: 0..<4, using: &generator) == 0 },
            isDraft: Bool.random(using: &generator),
            createdBy: Bool.random(using: &generator) ? nil : "device-\(index % 2)",
            groupId: Int.random(in: 0..<10, using: &generator) == 0 ? "g-\(index / 2)" : nil,
            createdAt: date,
            updatedAt: date
        )
        try write(transaction, .transaction, into: document)

        let account = Account(
            id: "a-\(index)",
            name: Constants.textPool.compactMap { $0 }.randomElement(using: &generator) ?? "Account",
            type: AccountType.allCases.randomElement(using: &generator) ?? .cash,
            currencyCode: ["USD", "EUR", "RSD"].randomElement(using: &generator) ?? "USD",
            initialBalance: Amount(rawValue: Int64.random(in: -1_000_000...1_000_000, using: &generator)),
            isIncludedInTotal: Bool.random(using: &generator),
            icon: Bool.random(using: &generator) ? nil : "wallet",
            color: Bool.random(using: &generator) ? nil : "#ABCDEF",
            createdAt: date,
            updatedAt: date
        )
        try write(account, .account, into: document)
        if Int.random(in: 0..<Constants.editEvery, using: &generator) == 0 {
            try put(.String(Constants.storedAccountTypes.randomElement(using: &generator) ?? ""), at: "type", of: account.id, .account, in: document)
        }

        let category = SpendingCategory(
            id: "c-\(index)",
            name: "Category \(index)",
            parentCategoryId: Bool.random(using: &generator) ? nil : "c-\(index / 3)",
            icon: Bool.random(using: &generator) ? nil : "salad",
            type: Bool.random(using: &generator) ? .expense : .income
        )
        try write(category, .spendingCategory, into: document)

        let rule = try randomRule(index: index, date: date, using: &generator)
        try write(rule, .recurringRule, into: document)

        if Int.random(in: 0..<Constants.editEvery, using: &generator) == 0 {
            try applyRandomEdit(to: rule.id, .recurringRule, in: document, using: &generator)
            try applyRandomEdit(to: transaction.id, .transaction, in: document, using: &generator)
            try applyRandomEdit(to: category.id, .spendingCategory, in: document, using: &generator)
        }
    }

    /// Removes a stored key, nulls it or adds an unknown key, as another app version might.
    func applyRandomEdit(to id: String, _ collection: DocumentCollection, in document: Document, using generator: inout SeededGenerator) throws {
        let entity = try objectId(of: id, collection, in: document)
        let keys = document.keys(obj: entity)
        guard let key = keys.randomElement(using: &generator) else { return }
        switch Int.random(in: 0..<3, using: &generator) {
        case 0:
            try document.delete(obj: entity, key: key)
        case 1:
            try document.put(obj: entity, key: key, value: .Null)
        default:
            try document.put(obj: entity, key: "unknown-\(key)", value: .Boolean(true))
        }
    }

    // MARK: - Document helpers

    func transaction(_ id: String) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: 4.5,
            fromAccountId: "cash",
            categoryId: "food",
            description: "Lunch",
            date: Constants.baseDate,
            createdAt: Constants.baseDate,
            updatedAt: Constants.baseDate
        )
    }

    func write<T: Codable>(_ entity: T, _ collection: DocumentCollection, into document: Document) throws where T: Identifiable, T.ID == String {
        try writer.write(entity, collection: collection.rawValue, id: entity.id, into: document)
    }

    func collectionId(_ collection: DocumentCollection, in document: Document) throws -> ObjId {
        guard case .Object(let id, .Map) = try document.get(obj: .ROOT, key: collection.rawValue) else {
            throw MissingObject(path: collection.rawValue)
        }
        return id
    }

    func objectId(of id: String, _ collection: DocumentCollection, in document: Document) throws -> ObjId {
        guard case .Object(let entity, .Map) = try document.get(obj: try collectionId(collection, in: document), key: id) else {
            throw MissingObject(path: "\(collection.rawValue)/\(id)")
        }
        return entity
    }

    func objectId(at key: String, of id: String, _ collection: DocumentCollection, in document: Document) throws -> ObjId {
        guard case .Object(let object, _) = try document.get(obj: try objectId(of: id, collection, in: document), key: key) else {
            throw MissingObject(path: "\(collection.rawValue)/\(id)/\(key)")
        }
        return object
    }

    func put(_ value: ScalarValue, at key: String, of id: String, _ collection: DocumentCollection, in document: Document) throws {
        try document.put(obj: try objectId(of: id, collection, in: document), key: key, value: value)
    }

    func putObject(_ type: ObjType, at key: String, of id: String, _ collection: DocumentCollection, in document: Document) throws -> ObjId {
        try document.putObject(obj: try objectId(of: id, collection, in: document), key: key, ty: type)
    }

    func delete(_ key: String, of id: String, _ collection: DocumentCollection, in document: Document) throws {
        try document.delete(obj: try objectId(of: id, collection, in: document), key: key)
    }
}

/// A test document lacks an object the test expected to edit.
private struct MissingObject: Error {
    let path: String
}

/// A reproducible random sequence (SplitMix64), so a parity failure can be replayed.
private struct SeededGenerator: RandomNumberGenerator {
    // MARK: - Constructors

    init(seed: UInt64) {
        state = seed
    }

    // MARK: - Public Methods

    mutating func next() -> UInt64 {
        state &+= Constants.increment
        var value = state
        value = (value ^ (value >> 30)) &* Constants.firstMultiplier
        value = (value ^ (value >> 27)) &* Constants.secondMultiplier
        return value ^ (value >> 31)
    }

    // MARK: - Private Variables

    private var state: UInt64

    // MARK: - Constants

    private enum Constants {
        static let increment: UInt64 = 0x9E37_79B9_7F4A_7C15
        static let firstMultiplier: UInt64 = 0xBF58_476D_1CE4_E5B9
        static let secondMultiplier: UInt64 = 0x94D0_49BB_1331_11EB
    }
}
