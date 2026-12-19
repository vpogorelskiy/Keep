import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

/// Recurring rules in the document: their layout, the `RecurringRule` root map that older
/// documents get on open (and two devices may create offline), and occurrence ids merging.
final class RecurringRuleDocumentTests: XCTestCase {
    let writer = AutomergeDiffWriter()
    let reader = AutomergeEntityReader()
    let date = Date(timeIntervalSince1970: 1_790_000_000)
    let collection = DocumentCollection.recurringRule.rawValue

    // MARK: - Layout

    func testWrite_StoresGroupsAndSets_AndReadsBack() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1", tags: ["home", "bills"], skipped: ["2026-03-31", "2026-02-28"], end: "2026-12-31")

        try writer.write(rule, collection: collection, id: rule.id, into: document)

        let entity = try entityMap(rule.id, in: document)
        XCTAssertEqual(Set(document.keys(obj: try childMap("routing", of: entity, in: document))), ["type", "amount", "accountId"])
        XCTAssertEqual(
            Set(document.keys(obj: try childMap("schedule", of: entity, in: document))),
            ["frequency", "interval", "startDate", "endDate"]
        )
        XCTAssertEqual(document.keys(obj: try childMap("tags", of: entity, in: document)).sorted(), ["bills", "home"])
        XCTAssertEqual(document.keys(obj: try childMap("skippedDates", of: entity, in: document)).sorted(), ["2026-02-28", "2026-03-31"])
        XCTAssertNil(try document.get(obj: entity, key: "scope"), "everything in the document is shared")
        XCTAssertEqual(try document.get(obj: try childMap("routing", of: entity, in: document), key: "amount"), .Scalar(.Int(9_000_000)))

        var expected = rule
        expected.tags = ["bills", "home"] // sets read back sorted
        XCTAssertEqual(try read(from: document), [expected])
    }

    func testMissingAmount_HasNoAmountKey_AndReadsBackNil() throws {
        // Writers always write an amount (every rule in the document is automatic); one without (a
        // damaged file) still reads back.
        let document = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1", amount: nil)

        try writer.write(rule, collection: collection, id: rule.id, into: document)

        let routing = try childMap("routing", of: try entityMap(rule.id, in: document), in: document)
        XCTAssertNil(try document.get(obj: routing, key: "amount"))
        XCTAssertNil(try read(from: document).first?.amount)
    }

    func testConcurrentSkips_BothSurviveMerge() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1")
        try writer.write(rule, collection: collection, id: rule.id, into: base)
        let deviceA = base.fork()
        let deviceB = base.fork()
        var skippedOnA = rule
        skippedOnA.skippedDates.insert(try day("2026-02-28"))
        var skippedOnB = rule
        skippedOnB.skippedDates.insert(try day("2026-03-31"))
        try writer.write(skippedOnA, collection: collection, id: rule.id, into: deviceA)
        try writer.write(skippedOnB, collection: collection, id: rule.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try read(from: deviceA).first?.skippedDates, [try day("2026-02-28"), try day("2026-03-31")])
    }

    func testUnknownFrequencyAndUnreadableDay_LoadAsUnsupported_AndRoundTripUnchanged() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1")
        try writer.write(rule, collection: collection, id: rule.id, into: document)
        // As another app (or a damaged file) would have written it.
        let schedule = try childMap("schedule", of: try entityMap(rule.id, in: document), in: document)
        try document.put(obj: schedule, key: "frequency", value: .String("hourly"))
        try document.put(obj: schedule, key: "startDate", value: .String("31.01.2026"))

        let loaded = try XCTUnwrap(try read(from: document).first)

        XCTAssertFalse(loaded.isSupported)
        XCTAssertEqual(loaded.frequency, RecurrenceFrequency(storedValue: "hourly"))
        XCTAssertEqual(loaded.unreadableDays, [.startDate: "31.01.2026"])

        var skipped = loaded
        skipped.skippedDates.insert(try day("2026-03-31"))
        try writer.write(skipped, collection: collection, id: rule.id, into: document)

        let scheduleAfter = try childMap("schedule", of: try entityMap(rule.id, in: document), in: document)
        XCTAssertEqual(try document.get(obj: scheduleAfter, key: "frequency"), .Scalar(.String("hourly")))
        XCTAssertEqual(try document.get(obj: scheduleAfter, key: "startDate"), .Scalar(.String("31.01.2026")))
        XCTAssertEqual(try read(from: document), [skipped])
    }

    func testConcurrentScheduleEdits_OneForkWinsTheWholeGroup() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1")
        try writer.write(rule, collection: collection, id: rule.id, into: base)
        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedOnA = rule
        editedOnA.frequency = .weekly
        editedOnA.interval = 2
        var editedOnB = rule
        editedOnB.startDate = try day("2026-03-15")
        try writer.write(editedOnA, collection: collection, id: rule.id, into: deviceA)
        try writer.write(editedOnB, collection: collection, id: rule.id, into: deviceB)

        try deviceA.merge(other: deviceB)
        try deviceB.merge(other: deviceA)

        let merged = try XCTUnwrap(try read(from: deviceA).first)
        let schedule = ScheduleFields(merged)
        XCTAssertTrue(
            [ScheduleFields(editedOnA), ScheduleFields(editedOnB)].contains(schedule),
            "frequency, interval and start must all come from one fork, not a mix: \(schedule)"
        )
        XCTAssertEqual(try read(from: deviceB).first.map(ScheduleFields.init), schedule, "both devices agree")
    }

    func testConcurrentEditAndDelete_TombstoneWins() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1")
        try writer.write(rule, collection: collection, id: rule.id, into: base)
        let deviceA = base.fork()
        let deviceB = base.fork()
        var edited = rule
        edited.description = "Edited"
        edited.interval = 3
        try writer.write(edited, collection: collection, id: rule.id, into: deviceA)
        // As `AutomergeStoreImpl.delete`: tombstone, then remove from the root map.
        try Tombstones.markDeleted(collection: collection, id: rule.id, in: deviceB)
        for map in try DocumentSchema.collectionMaps(collection, in: deviceB) {
            try deviceB.delete(obj: map, key: rule.id)
        }

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try read(from: deviceA), [], "the edit doesn't bring the rule back")
        XCTAssertTrue(try Tombstones.isDeleted(collection: collection, id: rule.id, in: deviceA))
    }

    // MARK: - Conflicting root maps

    func testRootMapsCreatedOnTwoDevices_ReadsMergeEveryMap() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let ruleA = try makeRule(id: "from-a")
        let ruleB = try makeRule(id: "from-b")
        try writer.write(ruleA, collection: collection, id: ruleA.id, into: deviceA)
        try writer.write(ruleB, collection: collection, id: ruleB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try deviceA.getAll(obj: .ROOT, key: collection).count, 2, "the setup must produce a conflict")
        XCTAssertEqual(Set(try read(from: deviceA).map(\.id)), ["from-a", "from-b"])
        let fetched = try reader.read(RecurringRule.self, collection: collection, ids: ["from-b", "from-a"], from: deviceA)
        XCTAssertEqual(fetched.compactMap { try? $0.result.get().id }, ["from-b", "from-a"])
    }

    func testRootMapsCreatedOnTwoDevices_WritesGoToTheVisibleMapAndWin() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let ruleA = try makeRule(id: "from-a")
        let ruleB = try makeRule(id: "from-b")
        try writer.write(ruleA, collection: collection, id: ruleA.id, into: deviceA)
        try writer.write(ruleB, collection: collection, id: ruleB.id, into: deviceB)
        try deviceA.merge(other: deviceB)

        var editedA = ruleA
        editedA.description = "Edited A"
        var editedB = ruleB
        editedB.description = "Edited B"
        try writer.write(editedA, collection: collection, id: editedA.id, into: deviceA)
        try writer.write(editedB, collection: collection, id: editedB.id, into: deviceA)

        let visible = try XCTUnwrap(DocumentSchema.collectionMaps(collection, in: deviceA).first)
        XCTAssertEqual(Set(deviceA.keys(obj: visible)).intersection(["from-a", "from-b"]).count, 2, "both now in the visible map")
        XCTAssertEqual(Set(try read(from: deviceA).map(\.description)), ["Edited A", "Edited B"])
    }

    func testRootMapsCreatedOnTwoDevices_TombstoneHidesARuleInTheLosingMap() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        try writer.write(try makeRule(id: "from-a"), collection: collection, id: "from-a", into: deviceA)
        try writer.write(try makeRule(id: "from-b"), collection: collection, id: "from-b", into: deviceB)
        try deviceA.merge(other: deviceB)

        for id in ["from-a", "from-b"] {
            try Tombstones.markDeleted(collection: collection, id: id, in: deviceA)
        }

        XCTAssertEqual(try read(from: deviceA), [])
    }

    func testRootMapsCreatedOnTwoDevices_MergeReportsTheRulesNotAll() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        try writer.write(try makeRule(id: "from-a"), collection: collection, id: "from-a", into: deviceA)
        try writer.write(try makeRule(id: "from-b"), collection: collection, id: "from-b", into: deviceB)
        let receiverA = deviceA.fork()
        let receiverB = deviceB.fork()

        let patchesAtA = try receiverA.mergeWithPatches(other: deviceB)
        let patchesAtB = try receiverB.mergeWithPatches(other: deviceA)

        // One device sees its map replaced, the other a conflict on its map: both re-read the rules.
        let expected = DocumentChanges.entities([.recurringRule: ["from-a", "from-b"]])
        XCTAssertEqual(DocumentChangeExtractor.changes(from: patchesAtA, in: receiverA), expected)
        XCTAssertEqual(DocumentChangeExtractor.changes(from: patchesAtB, in: receiverB), expected)
    }

    func testEditInsideALosingMap_IsReportedByTheNextMerge() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        try writer.write(try makeRule(id: "from-b"), collection: collection, id: "from-b", into: deviceB)
        let receiver = deviceA.fork()
        try receiver.merge(other: deviceB)
        let losingDevice = try losingMapOwner(receiver: receiver, deviceA: deviceA, deviceB: deviceB)
        let newRule = try makeRule(id: "late")
        try writer.write(newRule, collection: collection, id: newRule.id, into: losingDevice)
        try writer.write(try makeTransaction(id: "t1"), collection: DocumentCollection.transaction.rawValue, id: "t1", into: losingDevice)

        let patches = try receiver.mergeWithPatches(other: losingDevice)

        guard case .entities(let entities) = DocumentChangeExtractor.changes(from: patches, in: receiver) else {
            return XCTFail("expected entities")
        }
        XCTAssertTrue(entities[.recurringRule]?.contains("late") == true)
        XCTAssertTrue(try read(from: receiver).contains { $0.id == "late" })
    }

    func testMerge_RuleEdit_IsReportedAsThatRule() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let rule = try makeRule(id: "r1")
        try writer.write(rule, collection: collection, id: rule.id, into: base)
        let receiver = base.fork()
        let sender = base.fork()
        var edited = rule
        edited.interval = 2
        try writer.write(edited, collection: collection, id: rule.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches, in: receiver), .entities([.recurringRule: ["r1"]]))
    }

    // MARK: - Occurrence ids

    func testSameOccurrenceWrittenOfflineOnTwoDevices_MergesIntoOneTransaction() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let deviceA = base.fork()
        let deviceB = base.fork()
        let occurrenceId = try makeRule(id: "rule-on-a").occurrenceId(on: try day("2026-02-28"))
        XCTAssertEqual(occurrenceId, try makeRule(id: "rule-on-b").occurrenceId(on: try day("2026-02-28")))
        let transaction = try makeTransaction(id: occurrenceId)
        try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: occurrenceId, into: deviceA)
        try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: occurrenceId, into: deviceB)

        try deviceA.merge(other: deviceB)

        let transactions = try reader.read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: deviceA)
        XCTAssertEqual(transactions.count, 1)
        XCTAssertEqual(try transactions.first?.result.get(), transaction)
    }

    // MARK: - isDeleted

    func testIsDeleted_ReportsTombstonesOfTheOpenDocument() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AutomergeStoreImpl(
            fileURLOverride: directory.appendingPathComponent("a.keep"),
            bookmarkStore: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage())
        )
        let notOpen = try await store.isDeleted(collection: .recurringRule, id: "r1")
        XCTAssertFalse(notOpen, "no document, no tombstones; the store isn't opened by the read")
        try await store.configure()
        let rule = try makeRule(id: "r1")
        try await store.save(rule, id: rule.id)

        try await store.delete(id: rule.id, type: RecurringRule.self)

        let deleted = try await store.isDeleted(collection: .recurringRule, id: "r1")
        let otherCollection = try await store.isDeleted(collection: .transaction, id: "r1")
        let otherId = try await store.isDeleted(collection: .recurringRule, id: "r2")
        XCTAssertTrue(deleted)
        XCTAssertFalse(otherCollection)
        XCTAssertFalse(otherId)
    }
}

// MARK: - Private Methods

private extension RecurringRuleDocumentTests {
    /// The fields of the `schedule` group that can be compared.
    struct ScheduleFields: Equatable {
        let frequency: RecurrenceFrequency
        let interval: Int
        let startDate: CalendarDay
        let endDate: CalendarDay?

        init(_ rule: RecurringRule) {
            frequency = rule.frequency
            interval = rule.interval
            startDate = rule.startDate
            endDate = rule.endDate
        }
    }

    func day(_ string: String) throws -> CalendarDay {
        try XCTUnwrap(CalendarDay(string: string))
    }

    func makeRule(
        id: String,
        amount: Amount? = Amount(rawValue: 9_000_000),
        tags: [String] = [],
        skipped: [String] = [],
        end: String? = nil
    ) throws -> RecurringRule {
        RecurringRule(
            id: id,
            scope: .shared,
            type: .expense,
            amount: amount,
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent",
            tags: tags,
            createdBy: "Anna",
            frequency: .monthly,
            interval: 1,
            startDate: try day("2026-01-31"),
            endDate: try end.map(day),
            generateFrom: try day("2026-02-01"),
            addAutomatically: true,
            skippedDates: Set(try skipped.map(day)),
            createdAt: date,
            updatedAt: date
        )
    }

    func makeTransaction(id: String) throws -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: Amount(rawValue: 9_000_000),
            fromAccountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent",
            date: date,
            createdBy: "Anna",
            createdAt: date,
            updatedAt: date
        )
    }

    func read(from document: Document) throws -> [RecurringRule] {
        try reader.read(RecurringRule.self, collection: collection, from: document).map { try $0.result.get() }
    }

    func entityMap(_ id: String, in document: Document) throws -> ObjId {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection),
              case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) else {
            XCTFail("entity \(id) missing")
            throw CocoaError(.coderValueNotFound)
        }
        return entityId
    }

    func childMap(_ key: String, of parent: ObjId, in document: Document) throws -> ObjId {
        guard case .Object(let child, .Map) = try document.get(obj: parent, key: key) else {
            XCTFail("\(key) isn't a map")
            throw CocoaError(.coderValueNotFound)
        }
        return child
    }

    /// A document from before recurring rules (no `RecurringRule` map), opened offline on two devices:
    /// each creates the map (`ensureCollections`).
    func devicesThatEachCreatedTheRootMap() throws -> (Document, Document) {
        let base = DocumentSchema.makeEmptyDocument()
        try base.delete(obj: .ROOT, key: collection)
        let deviceA = base.fork()
        let deviceB = base.fork()
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceA))
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceB))
        return (deviceA, deviceB)
    }

    /// The device whose map lost in `receiver`, so its later writes land in the hidden map.
    func losingMapOwner(
        receiver: Document,
        deviceA: Document,
        deviceB: Document
    ) throws -> Document {
        let visible = try XCTUnwrap(DocumentSchema.collectionMaps(collection, in: receiver).first)
        guard case .Object(let mapOfA, .Map) = try deviceA.get(obj: .ROOT, key: collection) else {
            throw CocoaError(.coderValueNotFound)
        }
        return mapOfA == visible ? deviceB : deviceA
    }
}
