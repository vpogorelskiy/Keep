import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import TestSupport
import XCTest

/// Budget lines in the document: the `value` group, deletes and restores, and the
/// `BudgetLine` root map that older documents get on open (and two devices may create offline).
final class BudgetLineDocumentTests: XCTestCase {
    let writer = AutomergeDiffWriter()
    let reader = AutomergeEntityReader()
    let collection = DocumentCollection.budgetLine.rawValue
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

    // MARK: - Layout

    func testWrite_StoresValueGroup_AndReadsBack() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let line = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")

        try writer.write(line, collection: collection, id: line.id, into: document)

        let entity = try entityMap(line.id, in: document)
        let value = try childMap("value", of: entity, in: document)
        XCTAssertEqual(Set(document.keys(obj: value)), ["amount", "currencyCode"])
        XCTAssertEqual(try document.get(obj: value, key: "amount"), .Scalar(.Int(5_000_000)))
        XCTAssertEqual(try document.get(obj: value, key: "currencyCode"), .Scalar(.String("EUR")))
        XCTAssertEqual(try document.get(obj: entity, key: "kind"), .Scalar(.String("category")))
        XCTAssertEqual(try document.get(obj: entity, key: "categoryId"), .Scalar(.String("food")))
        XCTAssertNil(try document.get(obj: entity, key: "amount"), "amount lives in the group only")
        XCTAssertEqual(try read(from: document), [line])
    }

    func testIncomeAndOtherLines_HaveNoCategoryId_AndReadBack() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let lines = [
            BudgetLine.income(amount: Amount(rawValue: 42_000_000), currencyCode: "USD"),
            BudgetLine.other(amount: Amount(rawValue: 3_000_000), currencyCode: "USD")
        ]

        for line in lines {
            try writer.write(line, collection: collection, id: line.id, into: document)
        }

        XCTAssertNil(try document.get(obj: try entityMap(BudgetLine.incomeId, in: document), key: "categoryId"))
        XCTAssertEqual(Set(try read(from: document)), Set(lines))
    }

    func testConcurrentAmountAndCurrencyEdits_OneDeviceWinsTheWholeValue() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let line = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(line, collection: collection, id: line.id, into: base)
        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedOnA = line
        editedOnA.amount = Amount(rawValue: 6_000_000)
        var editedOnB = line
        editedOnB.amount = Amount(rawValue: 700_000_000)
        editedOnB.currencyCode = "RUB"
        try writer.write(editedOnA, collection: collection, id: line.id, into: deviceA)
        try writer.write(editedOnB, collection: collection, id: line.id, into: deviceB)

        try deviceA.merge(other: deviceB)
        try deviceB.merge(other: deviceA)

        let merged = try XCTUnwrap(try read(from: deviceA).first)
        XCTAssertTrue([editedOnA, editedOnB].contains(merged), "amount and currency come from one device: \(merged)")
        XCTAssertEqual(try read(from: deviceB).first, merged, "both devices agree")
    }

    func testConcurrentEditsOfDifferentLines_BothSurviveMerge() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let food = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        let income = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        for line in [food, income] {
            try writer.write(line, collection: collection, id: line.id, into: base)
        }
        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedFood = food
        editedFood.amount = Amount(rawValue: 6_000_000)
        var editedIncome = income
        editedIncome.amount = Amount(rawValue: 45_000_000)
        let other = BudgetLine.other(amount: Amount(rawValue: 2_000_000), currencyCode: "EUR")
        try writer.write(editedFood, collection: collection, id: food.id, into: deviceA)
        try writer.write(editedIncome, collection: collection, id: income.id, into: deviceB)
        try writer.write(other, collection: collection, id: other.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(Set(try read(from: deviceA)), [editedFood, editedIncome, other])
    }

    // MARK: - Deletes

    func testDeleteThenRestoreDeleted_AllowsSavingTheLineAgain() async throws {
        let sut = makeStore(at: tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)"))
        try await sut.configure()
        let line = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try await sut.save(line, id: line.id)
        try await sut.deleteBatch(ids: [line.id], type: BudgetLine.self)

        try await sut.save(line, id: line.id)
        let ignored: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(ignored, [], "a write to a deleted line is dropped")

        try await sut.restoreDeleted(ids: [line.id], type: BudgetLine.self)
        try await sut.save(line, id: line.id)

        let restored: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(restored, [line])
    }

    func testDeleteBatch_RemovesLinesFromTheLosingMapToo() async throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromA = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        let fromB = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(fromA, collection: collection, id: fromA.id, into: deviceA)
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)
        try deviceA.merge(other: deviceB)
        let url = tempDirectory.appendingPathComponent("merged.\(AutomergeDocumentFileNaming.fileExtension)")
        try deviceA.save().write(to: url)
        let sut = makeStore(at: url)
        try await sut.configure()
        let before: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(Set(before), [fromA, fromB])

        try await sut.deleteBatch(ids: [fromA.id, fromB.id], type: BudgetLine.self)

        let after: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(after, [])
        try await sut.restoreDeleted(ids: [fromB.id], type: BudgetLine.self)
        let stillGone: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(stillGone, [], "restoring removes the tombstone, but the entity was removed from every map")
    }

    // MARK: - Conflicting root maps

    func testRootMapsCreatedOnTwoDevices_BothLinesVisible() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromA = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        let fromB = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(fromA, collection: collection, id: fromA.id, into: deviceA)
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try deviceA.getAll(obj: .ROOT, key: collection).count, 2, "the setup must produce a conflict")
        XCTAssertEqual(Set(try read(from: deviceA)), [fromA, fromB])
    }

    func testRootMapsCreatedOnTwoDevices_SameLineOnBoth_VisibleMapWins() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let onA = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        let onB = BudgetLine.income(amount: Amount(rawValue: 50_000_000), currencyCode: "EUR")
        try writer.write(onA, collection: collection, id: onA.id, into: deviceA)
        try writer.write(onB, collection: collection, id: onB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        // The previous reader reads only the visible map, so it names the line that must win. (An
        // `ObjId` from before the merge can't be compared: it indexes the document's actor table.)
        let visibleOnly = try LegacyAutomergeEntityReader()
            .read(BudgetLine.self, collection: collection, from: deviceA)
            .map { try $0.result.get() }
        XCTAssertEqual(visibleOnly.count, 1)
        XCTAssertEqual(try read(from: deviceA), visibleOnly, "one line per id, from the visible map")
        XCTAssertEqual(try read(from: deviceA, ids: [onA.id]), visibleOnly)
    }

    func testRootMapsCreatedOnTwoDevices_ReadByIds_FindsLinesInEitherMap() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromA = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        let fromB = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(fromA, collection: collection, id: fromA.id, into: deviceA)
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        let lines = try read(from: deviceA, ids: [fromB.id, fromA.id, "missing"])
        XCTAssertEqual(lines, [fromB, fromA], "both maps are searched; a missing id has no result")
    }

    func testRootMapsCreatedOnTwoDevices_EditOfALosingMapLine_GoesToTheVisibleMapAndWins() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromB = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)
        try deviceA.merge(other: deviceB)
        var edited = fromB
        edited.amount = Amount(rawValue: 9_000_000)

        try writer.write(edited, collection: collection, id: edited.id, into: deviceA)

        // Whichever map won, the edit lands in the visible one, which wins for the id.
        XCTAssertEqual(try read(from: deviceA), [edited])
        XCTAssertEqual(try DocumentSchema.idsOutsideVisibleMap(collection, in: deviceA), [])
    }

    func testRootMapsCreatedOnTwoDevices_MergeReportsTheLinesNotAll() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromA = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        let fromB = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(fromA, collection: collection, id: fromA.id, into: deviceA)
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)
        let receiverA = deviceA.fork()
        let receiverB = deviceB.fork()

        let patchesAtA = try receiverA.mergeWithPatches(other: deviceB)
        let patchesAtB = try receiverB.mergeWithPatches(other: deviceA)

        let expected = DocumentChanges.entities([.budgetLine: [fromA.id, fromB.id]])
        XCTAssertEqual(DocumentChangeExtractor.changes(from: patchesAtA, in: receiverA), expected)
        XCTAssertEqual(DocumentChangeExtractor.changes(from: patchesAtB, in: receiverB), expected)
    }

    func testLineAddedToALosingMap_IsReportedByTheNextMerge() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let first = BudgetLine.category("food", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        try writer.write(first, collection: collection, id: first.id, into: deviceB)
        let receiver = deviceA.fork()
        try receiver.merge(other: deviceB)
        let losingDevice = try losingMapOwner(receiver: receiver, deviceA: deviceA, deviceB: deviceB)
        let late = BudgetLine.other(amount: Amount(rawValue: 1_000_000), currencyCode: "EUR")
        try writer.write(late, collection: collection, id: late.id, into: losingDevice)
        let account = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "EUR")
        try writer.write(account, collection: DocumentCollection.account.rawValue, id: account.id, into: losingDevice)

        let patches = try receiver.mergeWithPatches(other: losingDevice)

        guard case .entities(let entities) = DocumentChangeExtractor.changes(from: patches, in: receiver) else {
            return XCTFail("expected entities")
        }
        XCTAssertTrue(entities[.budgetLine]?.contains(late.id) == true)
        XCTAssertTrue(try read(from: receiver).contains(late))
    }

    func testFirstPlanWrittenOnlyIntoALosingMap_IsReportedWithoutAnyPatch() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let receiver = deviceA.fork()
        try receiver.merge(other: deviceB)
        let creator = try losingMapOwner(receiver: receiver, deviceA: deviceA, deviceB: deviceB)
        let plan = [
            BudgetLine.income(amount: Amount(rawValue: 42_000_000), currencyCode: "EUR"),
            BudgetLine.other(amount: Amount(rawValue: 5_000_000), currencyCode: "EUR")
        ]
        for line in plan {
            try writer.write(line, collection: collection, id: line.id, into: creator)
        }
        XCTAssertTrue(try receiver.fork().mergeWithPatches(other: creator).isEmpty, "the setup must produce no patches")

        let changes = try DocumentChangeExtractor.merge(creator, into: receiver)

        XCTAssertEqual(changes, .entities([.budgetLine: Set(plan.map(\.id))]))
        XCTAssertEqual(Set(try read(from: receiver)), Set(plan))
    }

    func testMerge_NothingNew_ReportsNothing() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        try deviceA.merge(other: deviceB)

        XCTAssertNil(try DocumentChangeExtractor.merge(deviceB, into: deviceA))
    }

    @MainActor
    func testStore_FirstPlanFromAnotherDeviceInALosingMap_ReachesObservers() async throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let receiver = deviceA.fork()
        try receiver.merge(other: deviceB)
        let creator = try losingMapOwner(receiver: receiver, deviceA: deviceA, deviceB: deviceB)
        let receiverURL = tempDirectory.appendingPathComponent("receiver.\(AutomergeDocumentFileNaming.fileExtension)")
        try receiver.save().write(to: receiverURL)
        let sut = makeStore(at: receiverURL)
        try await sut.configure()
        let line = BudgetLine.income(amount: Amount(rawValue: 42_000_000), currencyCode: "EUR")
        try writer.write(line, collection: collection, id: line.id, into: creator)
        let creatorURL = tempDirectory.appendingPathComponent("creator.\(AutomergeDocumentFileNaming.fileExtension)")
        try creator.save().write(to: creatorURL)
        let reported = StreamRecorder(sut.externalChanges())
        defer { reported.stop() }

        try await sut._test_simulateExternalChange(from: creatorURL)

        await waitUntil { reported.values == [.entities([.budgetLine: [line.id]])] }
        // Asserting that no second change follows: let the reader take what is still buffered.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(reported.values, [.entities([.budgetLine: [line.id]])])
        let lines: [BudgetLine] = try await sut.fetchAll(type: BudgetLine.self)
        XCTAssertEqual(lines, [line])
    }

    func testMerge_LineEdit_IsReportedAsThatLine() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let line = BudgetLine.income(amount: Amount(rawValue: 40_000_000), currencyCode: "EUR")
        try writer.write(line, collection: collection, id: line.id, into: base)
        let receiver = base.fork()
        let sender = base.fork()
        var edited = line
        edited.amount = Amount(rawValue: 41_000_000)
        try writer.write(edited, collection: collection, id: line.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches, in: receiver), .entities([.budgetLine: [line.id]]))
    }

    func testOnlyCollectionsAddedAfterDocumentsExisted_MergeConflictingMaps() {
        let merging: Set<DocumentCollection> = [.recurringRule, .budgetLine, .merchantCategory]
        for collection in DocumentCollection.allCases {
            XCTAssertEqual(
                DocumentSchema.layout(for: collection).mergesConflictingMaps,
                merging.contains(collection),
                "\(collection)"
            )
        }
    }
}

// MARK: - Private Methods

private extension BudgetLineDocumentTests {
    func makeStore(at url: URL) -> AutomergeStoreImpl {
        AutomergeStoreImpl.makeForTesting(fileProvider: PlainFileSpaceFileProvider(localFileURL: url))
    }

    func read(
        from document: Document,
        ids: [String]? = nil
    ) throws -> [BudgetLine] {
        try reader.read(BudgetLine.self, collection: collection, ids: ids, from: document).map { try $0.result.get() }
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

    /// A document from before budgets (no `BudgetLine` map), opened offline on two devices: each
    /// creates the map (`ensureCollections`).
    func devicesThatEachCreatedTheRootMap() throws -> (Document, Document) {
        let base = DocumentSchema.makeEmptyDocument()
        try base.delete(obj: .ROOT, key: collection)
        let deviceA = base.fork()
        let deviceB = base.fork()
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceA))
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceB))
        return (deviceA, deviceB)
    }

    /// The device whose map lost in `receiver`, so its later writes land in the hidden map: a line
    /// written into that device's own map reaches `receiver` without any patch. (Map ids can't be
    /// compared across documents: an `ObjId` indexes the document's actor table.)
    func losingMapOwner(
        receiver: Document,
        deviceA: Document,
        deviceB: Document
    ) throws -> Document {
        let probe = BudgetLine.other(amount: Amount(rawValue: 1), currencyCode: "EUR")
        for device in [deviceA, deviceB] {
            let candidate = device.fork()
            try writer.write(probe, collection: collection, id: probe.id, into: candidate)
            if try receiver.fork().mergeWithPatches(other: candidate).isEmpty {
                return device
            }
        }
        XCTFail("neither device's map lost in the receiver")
        throw CocoaError(.coderValueNotFound)
    }
}
