import CoreDomain
import Foundation
import GRDB
@testable import SQLiteStore
import StorageApi
import TestSupport
import XCTest

/// Private (draft) rules live only in `recurring_rule_local`; shared (automatic) ones in `recurring_rule`
/// and the document.
@MainActor
final class RecurringRuleRepositorySQLiteImplTests: XCTestCase {
    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var sut: RecurringRuleRepositorySQLiteImpl!
    private let date = Date(timeIntervalSince1970: 1_790_000_000)

    override func setUp() async throws {
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        sut = RecurringRuleRepositorySQLiteImpl(store: store, automergeStorage: storage)
    }

    // MARK: - Save and read

    func testSavePrivate_staysOutOfTheDocument() async throws {
        let rule = makeRule(id: "p1", scope: .private)

        try await sut.saveRule(rule)

        let stored = try await sut.getRule(id: "p1")
        XCTAssertEqual(stored, rule)
        XCTAssertEqual(try ids(in: .private), ["p1"])
        XCTAssertEqual(try ids(in: .shared), [])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testSavePrivate_anyAccountAndAnyAmount_roundTrips() async throws {
        var rule = makeRule(id: "p1", scope: .private)
        rule.accountId = nil
        rule.amount = nil

        try await sut.saveRule(rule)

        let stored = try await sut.getRule(id: "p1")
        XCTAssertEqual(stored, rule)
        XCTAssertNil(stored?.accountId)
        XCTAssertNil(stored?.amount)
    }

    func testSaveShared_writesStoreThenDocument() async throws {
        let rule = makeRule(id: "s1", scope: .shared)

        try await sut.saveRule(rule)

        let stored = try await sut.getRule(id: "s1")
        XCTAssertEqual(stored, rule)
        XCTAssertEqual(try ids(in: .shared), ["s1"])
        XCTAssertEqual(storage.savedIds, ["s1"])
        XCTAssertNil(storage.restoredIds["RecurringRule"], "a rule that never was private has no tombstone to remove")
    }

    func testSave_normalizesTags_inTheStoreAndTheDocument() async throws {
        var rule = makeRule(id: "s1", scope: .shared)
        rule.tags = ["  Home\n", "home", "Café", " "]

        try await sut.saveRule(rule)

        let stored = try await sut.getRule(id: "s1")
        XCTAssertEqual(stored?.tags, ["home", "café"])
        XCTAssertEqual((storage.savedEntities.last as? RecurringRule)?.tags, ["home", "café"])
    }

    func testSave_replacesTheRuleWithTheSameId() async throws {
        var rule = makeRule(id: "s1", scope: .shared)
        try await sut.saveRule(rule)
        rule.description = "Flat"
        rule.amount = Amount(rawValue: 9_500_000)

        try await sut.saveRule(rule)

        let rules = try await sut.getRules()
        XCTAssertEqual(rules, [rule])
    }

    func testSave_scopeNotFollowingCreateAs_throwsAndWritesNothing() async throws {
        let privateAutomatic = makeRule(id: "p1", scope: .private, addAutomatically: true)
        let sharedDraft = makeRule(id: "s1", scope: .shared, addAutomatically: false)

        for rule in [privateAutomatic, sharedDraft] {
            do {
                try await sut.saveRule(rule)
                XCTFail("expected a validation error for \(rule.id)")
            } catch {
                XCTAssertEqual(error as? RecurringRuleValidationError, .scopeDoesNotMatchCreateAs)
            }
        }
        let rules = try await sut.getRules()
        XCTAssertTrue(rules.isEmpty)
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testGetRules_bothScopes_oldestFirst_andPublished() async throws {
        let older = makeRule(id: "b", scope: .shared, createdAt: date)
        let newer = makeRule(id: "a", scope: .private, createdAt: date.addingTimeInterval(60))
        try await sut.saveRule(newer)
        try await sut.saveRule(older)

        let rules = try await sut.getRules()

        XCTAssertEqual(rules.map(\.id), ["b", "a"])
        XCTAssertEqual(rules.map(\.scope), [.shared, .private])
        var published: [RecurringRule] = []
        let subscription = sut.rulesPublisher.sink { published = $0 }
        await waitUntil { published.count == 2 }
        XCTAssertEqual(published, rules)
        subscription.cancel()
    }

    func testRuleInBothTables_isReadAsShared() async throws {
        let rule = makeRule(id: "r1", scope: .shared)
        try await store.writer.write { db in
            try RecurringRuleRecord(rule).upsert(into: .shared, db)
            try RecurringRuleRecord(rule).upsert(into: .private, db)
        }

        let rules = try await sut.getRules()
        let single = try await sut.getRule(id: "r1")

        XCTAssertEqual(rules.map(\.scope), [.shared])
        XCTAssertEqual(single?.scope, .shared)
    }

    func testUnreadableDays_loadAsUnsupported_andAreWrittenBackUnchanged() async throws {
        try await sut.saveRule(makeRule(id: "good", scope: .private))
        let bad = makeRule(id: "bad", scope: .private)
        try await store.writer.write { db in
            try RecurringRuleRecord(bad).upsert(into: .private, db)
            try db.execute(sql: "UPDATE recurring_rule_local SET startDate = 'someday', endDate = '2026-02-30' WHERE id = 'bad'")
        }

        let rules = try await sut.getRules()
        let loaded = try XCTUnwrap(rules.first { $0.id == "bad" })

        XCTAssertEqual(rules.map(\.id).sorted(), ["bad", "good"])
        XCTAssertFalse(loaded.isSupported)
        XCTAssertEqual(loaded.unreadableDays, [.startDate: "someday", .endDate: "2026-02-30"])
        // A skip rewrites the row: the unreadable days must survive it.
        try await sut.addSkippedDay(try XCTUnwrap(CalendarDay(string: "2026-03-01")), toRuleId: "bad")
        let row = try await store.writer.read { db in try RecurringRuleRecord.fetchOne(db, table: .private, id: "bad") }
        XCTAssertEqual(row?.startDate, "someday")
        XCTAssertEqual(row?.endDate, "2026-02-30")
        try await sut.deleteRule(id: "bad")
        let afterDelete = try await sut.getRules()
        XCTAssertEqual(afterDelete.map(\.id), ["good"], "an unsupported rule can still be deleted")
    }

    // MARK: - Delete

    func testDeletePrivate_removesOnlyTheLocalRow() async throws {
        try await sut.saveRule(makeRule(id: "p1", scope: .private))

        try await sut.deleteRule(id: "p1")

        let rule = try await sut.getRule(id: "p1")
        XCTAssertNil(rule)
        XCTAssertEqual(storage.deletedIds, [])
    }

    func testDeleteShared_deletesFromTheDocument() async throws {
        try await sut.saveRule(makeRule(id: "s1", scope: .shared))

        try await sut.deleteRule(id: "s1")

        let rule = try await sut.getRule(id: "s1")
        XCTAssertNil(rule)
        XCTAssertEqual(storage.deletedIds, ["s1"])
    }

    func testDeleteAllPrivateRules_keepsShared() async throws {
        try await sut.saveRule(makeRule(id: "p1", scope: .private))
        try await sut.saveRule(makeRule(id: "p2", scope: .private))
        try await sut.saveRule(makeRule(id: "s1", scope: .shared))

        try await sut.deleteAllPrivateRules()

        let rules = try await sut.getRules()
        XCTAssertEqual(rules.map(\.id), ["s1"])
    }

    func testDeleteLeftoverPrivateCopies_keepsTheSharedRowAndOtherPrivateRules() async throws {
        let leftover = makeRule(id: "r1", scope: .shared)
        try await store.writer.write { db in
            try RecurringRuleRecord(leftover).upsert(into: .shared, db)
            try RecurringRuleRecord(leftover).upsert(into: .private, db)
        }
        try await sut.saveRule(makeRule(id: "p1", scope: .private))

        let removed = try await sut.deleteLeftoverPrivateCopies()
        let again = try await sut.deleteLeftoverPrivateCopies()

        XCTAssertEqual(removed, ["r1"])
        XCTAssertEqual(again, [])
        XCTAssertEqual(try ids(in: .shared), ["r1"])
        XCTAssertEqual(try ids(in: .private), ["p1"])
        XCTAssertEqual(storage.saveCallCount, 0, "the document already has the shared rule")
    }

    // MARK: - Scope moves (Create as changed)

    func testDraftRuleSavedAsAutomatic_movesToSharedKeepingTheId_andRestoresTheTombstoneFirst() async throws {
        try await sut.saveRule(makeRule(id: "r1", scope: .private))

        try await sut.saveRule(makeRule(id: "r1", scope: .shared))

        XCTAssertEqual(try ids(in: .shared), ["r1"])
        XCTAssertEqual(try ids(in: .private), [])
        XCTAssertEqual(storage.restoredIds["RecurringRule"], ["r1"])
        XCTAssertEqual(storage.savedIds, ["r1"])
        let stored = try await sut.getRule(id: "r1")
        XCTAssertEqual(stored?.scope, .shared)
        XCTAssertEqual(stored?.addAutomatically, true)
    }

    func testAutomaticRuleSavedAsDraft_movesToPrivateKeepingTheId_andDeletesFromTheDocument() async throws {
        try await sut.saveRule(makeRule(id: "r1", scope: .shared))

        try await sut.saveRule(makeRule(id: "r1", scope: .private))

        XCTAssertEqual(try ids(in: .private), ["r1"])
        XCTAssertEqual(try ids(in: .shared), [])
        XCTAssertEqual(storage.deletedIds, ["r1"])
        let stored = try await sut.getRule(id: "r1")
        XCTAssertEqual(stored?.scope, .private)
        XCTAssertEqual(stored?.addAutomatically, false)
    }

    func testMoveToShared_documentWriteFails_ruleStaysPrivate() async throws {
        try await sut.saveRule(makeRule(id: "r1", scope: .private))
        storage.shouldThrowOnSave = NSError(domain: "document", code: 1)

        do {
            try await sut.saveRule(makeRule(id: "r1", scope: .shared))
            XCTFail("expected the document write to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }

        // The rebuild the gate asks for replaces the shared table from the document; the private row is still there.
        XCTAssertEqual(try ids(in: .private), ["r1"])
    }

    func testAutomaticRuleSavedAsPrivate_isRefused_andStaysShared() async throws {
        try await sut.saveRule(makeRule(id: "r1", scope: .shared))

        do {
            try await sut.saveRule(makeRule(id: "r1", scope: .private, addAutomatically: true))
            XCTFail("expected a validation error")
        } catch {
            XCTAssertEqual(error as? RecurringRuleValidationError, .scopeDoesNotMatchCreateAs)
        }
        XCTAssertEqual(try ids(in: .shared), ["r1"])
        XCTAssertEqual(try ids(in: .private), [])
    }

    // MARK: - Skips

    func testAddSkippedDay_private_localOnly() async throws {
        try await sut.saveRule(makeRule(id: "p1", scope: .private))
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-28"))

        try await sut.addSkippedDay(day, toRuleId: "p1")
        try await sut.addSkippedDay(day, toRuleId: "p1")

        let rule = try await sut.getRule(id: "p1")
        XCTAssertEqual(rule?.skippedDates, [day])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testAddSkippedDay_shared_writesTheDocumentOnce() async throws {
        try await sut.saveRule(makeRule(id: "s1", scope: .shared))
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-28"))

        try await sut.addSkippedDay(day, toRuleId: "s1")
        try await sut.addSkippedDay(day, toRuleId: "s1")
        try await sut.addSkippedDay(day, toRuleId: "gone")

        let rule = try await sut.getRule(id: "s1")
        XCTAssertEqual(rule?.skippedDates, [day])
        XCTAssertEqual(storage.savedIds, ["s1", "s1"], "the save, then one skip")
    }
}

// MARK: - Private Methods

private extension RecurringRuleRepositorySQLiteImplTests {
    /// A shared rule is automatic and a private one a draft (Create as), unless `addAutomatically` says
    /// otherwise (to build an invalid rule).
    func makeRule(
        id: String,
        scope: RecurringRule.Scope,
        addAutomatically: Bool? = nil,
        createdAt: Date? = nil
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent",
            tags: ["home"],
            createdBy: "Anna",
            frequency: .monthly,
            interval: 1,
            startDate: CalendarDay(year: 2026, month: 1, day: 31) ?? CalendarDay(date, in: .current),
            endDate: CalendarDay(year: 2026, month: 12, day: 31),
            addAutomatically: addAutomatically ?? (scope == .shared),
            skippedDates: [],
            createdAt: createdAt ?? date,
            updatedAt: date
        )
    }

    func ids(in table: RecurringRuleRecord.Table) throws -> [String] {
        try store.writer.read { db in try RecurringRuleRecord.fetchAll(db, table: table).map(\.id) }
    }
}
