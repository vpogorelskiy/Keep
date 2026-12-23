import CoreDomain
import Foundation
import GRDB
@testable import SQLiteStore
import TestSupport
import XCTest

/// Drafts are local-only: stored in the local store, read whole, replaced by id (ADR 0037).
@MainActor
final class DraftRepositorySQLiteImplTests: XCTestCase {
    private var sut: DraftRepositorySQLiteImpl!
    private var store: LocalStore!

    override func setUp() async throws {
        store = try LocalStore.inMemory()
        sut = DraftRepositorySQLiteImpl(store: store)
    }

    func testSave_thenRead_roundTripsTheDraft() async throws {
        let draft = makeDraft(id: "d1", pending: Data("request".utf8))

        try await sut.saveDraft(draft)

        let stored = try await sut.getDraft(id: "d1")
        XCTAssertEqual(stored, draft)
        XCTAssertEqual(stored?.needsInterpretation, true)
    }

    func testSave_normalizesTags() async throws {
        let draft = makeDraft(id: "d1")
        var transaction = draft.transaction
        transaction.tags = ["  Groceries ", "groceries"]
        var tagged = draft
        tagged.replaceTransaction(transaction)

        try await sut.saveDraft(tagged)

        let stored = try await sut.getDraft(id: "d1")
        XCTAssertEqual(stored?.transaction.tags, ["groceries"])
    }

    func testSave_sameId_replacesTheDraft() async throws {
        try await sut.saveDraft(makeDraft(id: "d1", amount: 5, pending: Data("request".utf8)))

        try await sut.saveDraft(makeDraft(id: "d1", amount: 20, pending: nil))

        let drafts = try await sut.getDrafts()
        XCTAssertEqual(drafts.count, 1)
        XCTAssertEqual(drafts.first?.transaction.fromAmount, 20)
        XCTAssertEqual(drafts.first?.needsInterpretation, false)
    }

    func testGetDrafts_oldestFirst() async throws {
        try await sut.saveDraft(makeDraft(id: "new", createdAt: Date(timeIntervalSince1970: 200)))
        try await sut.saveDraft(makeDraft(id: "old", createdAt: Date(timeIntervalSince1970: 100)))

        let ids = try await sut.getDrafts().map(\.id)

        XCTAssertEqual(ids, ["old", "new"])
    }

    func testDelete_andDeleteAll() async throws {
        try await sut.saveDraft(makeDraft(id: "a"))
        try await sut.saveDraft(makeDraft(id: "b"))

        try await sut.deleteDraft(id: "a")
        let remaining = try await sut.getDrafts().map(\.id)
        XCTAssertEqual(remaining, ["b"])

        try await sut.deleteAllDrafts()
        let afterDeleteAll = try await sut.getDrafts()
        XCTAssertTrue(afterDeleteAll.isEmpty)
    }

    func testUpdatePending_writesOnlyWhileStillPending() async throws {
        try await sut.saveDraft(makeDraft(id: "pending", amount: 0, pending: Data("request".utf8)))
        try await sut.saveDraft(makeDraft(id: "done", amount: 5, pending: nil))

        let pendingUpdated = try await sut.updatePendingDraft(makeDraft(id: "pending", amount: 20, pending: nil))
        let doneUpdated = try await sut.updatePendingDraft(makeDraft(id: "done", amount: 99, pending: nil))
        let missingUpdated = try await sut.updatePendingDraft(makeDraft(id: "deleted", amount: 99, pending: nil))

        XCTAssertTrue(pendingUpdated)
        XCTAssertFalse(doneUpdated)
        XCTAssertFalse(missingUpdated, "a deleted draft isn't brought back")
        let pendingAmount = try await sut.getDraft(id: "pending")?.transaction.fromAmount
        let doneAmount = try await sut.getDraft(id: "done")?.transaction.fromAmount
        let missing = try await sut.getDraft(id: "deleted")
        XCTAssertEqual(pendingAmount, 20)
        XCTAssertEqual(doneAmount, 5)
        XCTAssertNil(missing)
    }

    func testUnreadableRow_isRemoved_otherDraftsStillRead() async throws {
        try await sut.saveDraft(makeDraft(id: "good"))
        try await insertRow(
            id: "corrupt",
            transactionData: Data("not json".utf8),
            createdAt: Date(timeIntervalSince1970: 50)
        )

        let ids = try await sut.getDrafts().map(\.id)
        let idsAfter = try await sut.getDrafts().map(\.id)

        XCTAssertEqual(ids, ["good"])
        XCTAssertEqual(idsAfter, ["good"])
        let storedIds = try await store.writer.read { db in try DraftRecord.fetchAll(db).map(\.id) }
        XCTAssertEqual(storedIds, ["good"])
    }

    func testStoredDraftMissingNewFields_stillReads() async throws {
        // A draft stored by an older build: only some keys (a later Transaction field must not break it).
        try await insertRow(
            id: "old",
            transactionData: Data(#"{"id":"old","notes":"Siri: coffee"}"#.utf8),
            createdAt: Date(timeIntervalSince1970: 100)
        )

        let draft = try await sut.getDraft(id: "old")

        XCTAssertEqual(draft?.transaction.notes, "Siri: coffee")
        XCTAssertEqual(draft?.transaction.type, .expense)
        XCTAssertEqual(draft?.transaction.date, Date(timeIntervalSince1970: 100))
    }

    func testStoredDraftWithRemovedField_stillReads() async throws {
        // A draft stored before projects were removed (ADR 0047) still carries `projectId`.
        try await insertRow(
            id: "legacy",
            transactionData: Data(#"{"id":"legacy","notes":"Siri: taxi","projectId":"trip"}"#.utf8),
            createdAt: Date(timeIntervalSince1970: 100)
        )

        let draft = try await sut.getDraft(id: "legacy")

        XCTAssertEqual(draft?.transaction.notes, "Siri: taxi")
    }

    func testMissingId_getIsNil_deleteIsNoOp() async throws {
        try await sut.saveDraft(makeDraft(id: "a"))

        let missing = try await sut.getDraft(id: "missing")
        try await sut.deleteDraft(id: "missing")

        XCTAssertNil(missing)
        let ids = try await sut.getDrafts().map(\.id)
        XCTAssertEqual(ids, ["a"])
    }

    func testStream_yieldsAfterDeleteAndDeleteAll() async throws {
        let received = StreamRecorder(sut.draftsUpdates())
        defer { received.stop() }
        try await sut.saveDraft(makeDraft(id: "a", createdAt: Date(timeIntervalSince1970: 1)))
        try await sut.saveDraft(makeDraft(id: "b", createdAt: Date(timeIntervalSince1970: 2)))
        await waitUntil { received.values.last?.map(\.id) == ["a", "b"] }

        try await sut.deleteDraft(id: "a")
        await waitUntil { received.values.last?.map(\.id) == ["b"] }

        try await sut.deleteAllDrafts()
        await waitUntil { received.values.last?.isEmpty == true }
    }

    // MARK: - Recurring drafts

    func testRecurrence_roundTrips_andSiriDraftsHaveNone() async throws {
        let reference = RecurrenceReference(ruleId: "rule-1", occurrenceDay: try XCTUnwrap(CalendarDay(string: "2026-02-28")))
        try await sut.saveDraft(makeDraft(id: "recurring", recurrence: reference))
        try await sut.saveDraft(makeDraft(id: "siri"))

        let recurring = try await sut.getDraft(id: "recurring")
        let siri = try await sut.getDraft(id: "siri")

        XCTAssertEqual(recurring?.recurrence, reference)
        XCTAssertNil(siri?.recurrence)
        let columns = try await store.writer.read { db in
            try Row.fetchOne(db, sql: "SELECT recurringRuleId, occurrenceDay FROM draft WHERE id = 'recurring'")
        }
        let storedRuleId: String? = columns?["recurringRuleId"]
        let storedDay: String? = columns?["occurrenceDay"]
        XCTAssertEqual(storedRuleId, "rule-1")
        XCTAssertEqual(storedDay, "2026-02-28")
    }

    func testWalletFields_roundTrip_andSurviveAnEdit_siriDraftsHaveNone() async throws {
        let wallet = TransactionDraft(
            transaction: makeDraft(id: "wallet").transaction,
            spokenText: "",
            walletMerchant: "Pet Zone Sm",
            walletCard: "DebitMastercard",
            createdAt: Date(timeIntervalSince1970: 100)
        )
        try await sut.saveDraft(wallet)
        try await sut.saveDraft(makeDraft(id: "siri"))

        let saved = try await sut.getDraft(id: "wallet")
        var edited = try XCTUnwrap(saved)
        var transaction = edited.transaction
        transaction.description = "Pet food"
        edited.replaceTransaction(transaction)
        try await sut.saveDraft(edited)

        let stored = try await sut.getDraft(id: "wallet")
        XCTAssertEqual(stored?.transaction.description, "Pet food")
        XCTAssertEqual(stored?.walletMerchant, "Pet Zone Sm")
        XCTAssertEqual(stored?.walletCard, "DebitMastercard")
        let siri = try await sut.getDraft(id: "siri")
        XCTAssertNil(siri?.walletMerchant)
        XCTAssertNil(siri?.walletCard)
    }

    func testDeleteDraftsOfARule_keepsOtherDrafts() async throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-28"))
        try await sut.saveDraft(makeDraft(id: "a1", recurrence: RecurrenceReference(ruleId: "rule-a", occurrenceDay: day)))
        try await sut.saveDraft(makeDraft(id: "a2", recurrence: RecurrenceReference(ruleId: "rule-a", occurrenceDay: day.adding(days: 1))))
        try await sut.saveDraft(makeDraft(id: "b1", recurrence: RecurrenceReference(ruleId: "rule-b", occurrenceDay: day)))
        try await sut.saveDraft(makeDraft(id: "siri"))

        try await sut.deleteDrafts(recurringRuleId: "rule-a")

        let ids = Set(try await sut.getDrafts().map(\.id))
        XCTAssertEqual(ids, ["b1", "siri"])
    }

    func testHalfSetRecurrence_isAnUnreadableRow() async throws {
        try await sut.saveDraft(makeDraft(id: "good"))
        try await sut.saveDraft(makeDraft(id: "broken"))
        try await store.writer.write { db in
            try db.execute(sql: "UPDATE draft SET recurringRuleId = 'rule-a' WHERE id = 'broken'")
        }

        let ids = try await sut.getDrafts().map(\.id)

        XCTAssertEqual(ids, ["good"])
    }

    func testStream_yieldsAfterChanges() async throws {
        let received = StreamRecorder(sut.draftsUpdates())
        defer { received.stop() }

        try await sut.saveDraft(makeDraft(id: "a"))

        await waitUntil { received.values.last?.map(\.id) == ["a"] }
    }

    /// The badge counts what this yields first (ADR 0069): a new repository over stored drafts starts
    /// with them, not with an empty placeholder.
    func testStream_firstValueIsTheStoredDrafts() async throws {
        try await sut.saveDraft(makeDraft(id: "a"))
        try await sut.saveDraft(makeDraft(id: "b"))
        let reopened = DraftRepositorySQLiteImpl(store: store)

        let received = StreamRecorder(reopened.draftsUpdates())
        defer { received.stop() }

        await waitUntil { !received.values.isEmpty }
        XCTAssertEqual(received.values.first?.map(\.id), ["a", "b"])
    }

    func testStream_emptyStore_yieldsEmptyListAfterTheRead() async throws {
        let received = StreamRecorder(sut.draftsUpdates())
        defer { received.stop() }

        await waitUntil { !received.values.isEmpty }
        XCTAssertEqual(received.values.map { $0.map(\.id) }, [[]])
    }

    func testStream_endsWhenTheReaderIsCancelled() async throws {
        let received = StreamRecorder(sut.draftsUpdates())
        await waitUntil { !received.values.isEmpty }

        received.stop()

        await waitUntil { received.hasFinished }
    }
}

// MARK: - Private Methods

private extension DraftRepositorySQLiteImplTests {
    func makeDraft(
        id: String,
        amount: Amount = 5,
        pending: Data? = nil,
        recurrence: RecurrenceReference? = nil,
        createdAt: Date = Date(timeIntervalSince1970: 100)
    ) -> TransactionDraft {
        TransactionDraft(
            transaction: Transaction(
                id: id,
                type: .expense,
                fromAmount: amount,
                fromAccountId: "card",
                notes: "Siri: coffee",
                date: createdAt,
                isDraft: true,
                createdAt: createdAt,
                updatedAt: createdAt
            ),
            spokenText: "coffee",
            pendingInterpretation: pending,
            recurrence: recurrence,
            createdAt: createdAt
        )
    }

    /// Plants a row as an older build (or corruption) could have left it.
    func insertRow(
        id: String,
        transactionData: Data,
        createdAt: Date
    ) async throws {
        let record = DraftRecord(
            id: id,
            transactionData: transactionData,
            spokenText: "coffee",
            pendingInterpretation: nil,
            createdAt: StoredValue.milliseconds(createdAt)
        )
        try await store.writer.write { db in try record.insert(db) }
    }
}
