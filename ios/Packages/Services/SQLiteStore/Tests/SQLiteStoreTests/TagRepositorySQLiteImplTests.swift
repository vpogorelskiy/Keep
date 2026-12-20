import Analytics
import CoreDomain
import GRDB
@testable import SQLiteStore
import TestSupport
import XCTest

/// Tag usage, rename and remove, across favorites, drafts and recurring rules.
@MainActor
final class TagRepositorySQLiteImplTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        sut = TagRepositorySQLiteImpl(store: store, automergeStorage: storage, now: { Constants.now })
    }

    // MARK: - Usage

    func testUsageCountsASplitOnceAndListsUnusedLocalTagsWithZero() async throws {
        try QueryFixture.insert([
            tagged("t1", ["trip", "food"]),
            tagged("t2", ["trip"]),
            tagged("split-1", ["home"], groupId: "split"),
            tagged("split-2", ["home"], groupId: "split"),
            tagged("draft", ["trip"], isDraft: true)
        ], into: store)
        try await sut.addTag("  Kids ")
        try await sut.addTag("trip")

        let usage = try await sut.tagUsage()

        XCTAssertEqual(usage, [
            TagUsage(name: "food", count: 1),
            TagUsage(name: "home", count: 1),
            TagUsage(name: "kids", count: 0),
            TagUsage(name: "trip", count: 2)
        ])
        let allTags = try await sut.getAllTags()
        XCTAssertEqual(allTags, ["food", "home", "kids", "trip"])
    }

    func testUsageIgnoresLocalDraftsAndFavorites() async throws {
        try await insertFavorite("fav", tags: ["coffee"])
        try await insertDraft("draft", tags: ["groceries"])

        let usage = try await sut.tagUsage()

        XCTAssertEqual(usage, [])
    }

    func testUsageUpdatesStartWithTheCurrentListAndShowAnOwnWriteOnceItReturns() async throws {
        try await sut.addTag("kids")

        let current = await sut.currentUsage()

        XCTAssertEqual(current, [TagUsage(name: "kids", count: 0)])
    }

    func testUsageUpdatesStopWhenTheReadingTaskIsCancelled() async throws {
        let sut = try XCTUnwrap(sut)
        try await sut.addTag("kids")
        var received: [[TagUsage]] = []
        let reading = Task { for await usage in sut.tagUsageUpdates() { received.append(usage) } }
        await waitUntil { !received.isEmpty }

        reading.cancel()
        await reading.value
        try await sut.addTag("work")

        XCTAssertEqual(received, [[TagUsage(name: "kids", count: 0)]])
    }

    func testUsageUpdatesFollowTransactionWritesMadeElsewhere() async throws {
        let sut = try XCTUnwrap(sut)
        var latest: [TagUsage] = []
        let reading = Task { for await usage in sut.tagUsageUpdates() { latest = usage } }
        defer { reading.cancel() }
        let repository = TransactionRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: NoOpAnalyticsService())

        try await repository.createTransaction(tagged("t1", ["trip"]))

        await waitUntil { latest == [TagUsage(name: "trip", count: 1)] }
    }

    // MARK: - Rename

    func testRenameChangesEveryTransactionInOneDocumentBatch() async throws {
        try QueryFixture.insert([
            tagged("t1", ["trip", "food"]),
            tagged("split-1", ["trip"], groupId: "split"),
            tagged("split-2", ["trip"], groupId: "split"),
            tagged("other", ["food"])
        ], into: store)

        try await sut.renameTag("trip", to: "travel")

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["travel", "food"])
        XCTAssertEqual(transactions["split-1"]?.tags, ["travel"])
        XCTAssertEqual(transactions["split-2"]?.tags, ["travel"])
        XCTAssertEqual(transactions["other"]?.tags, ["food"])
        XCTAssertEqual(transactions["t1"]?.updatedAt, Constants.now)
        XCTAssertEqual(Set(storage.savedIds), ["t1", "split-1", "split-2"])
        XCTAssertEqual(storage.saveCallCount, 3)
        let usage = try await sut.tagUsage()
        XCTAssertEqual(usage, [TagUsage(name: "food", count: 2), TagUsage(name: "travel", count: 2)])
    }

    func testRenameOntoAnExistingTagMerges() async throws {
        try QueryFixture.insert([tagged("t1", ["trip", "travel"]), tagged("t2", ["trip"])], into: store)

        try await sut.renameTag("trip", to: "travel")

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["travel"])
        XCTAssertEqual(transactions["t2"]?.tags, ["travel"])
        let usage = try await sut.tagUsage()
        XCTAssertEqual(usage, [TagUsage(name: "travel", count: 2)])
    }

    func testRenameChangesFavoritesAndDraftsInTheSameWrite() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)
        try await insertFavorite("fav", tags: ["trip", "food"])
        try await insertFavorite("other-fav", tags: ["food"])
        try await insertDraft("draft", tags: ["trip"])

        try await sut.renameTag("trip", to: "travel")

        let favorites = try await favoriteTags()
        XCTAssertEqual(favorites["fav"], ["travel", "food"])
        XCTAssertEqual(favorites["other-fav"], ["food"])
        let drafts = try await draftTags()
        XCTAssertEqual(drafts["draft"], ["travel"])
        XCTAssertEqual(storage.savedIds, ["t1"], "favorites and drafts never reach the document")
    }

    func testRenameChangesRecurringRules_SharedOnesReachTheDocument() async throws {
        try await insertRule("shared-rule", table: .shared, tags: ["trip", "home"])
        try await insertRule("private-rule", table: .private, tags: ["trip"])
        try await insertRule("other-rule", table: .private, tags: ["home"])

        try await sut.renameTag("trip", to: "travel")

        let rules = try await ruleTags()
        XCTAssertEqual(rules["shared-rule"], ["travel", "home"])
        XCTAssertEqual(rules["private-rule"], ["travel"])
        XCTAssertEqual(rules["other-rule"], ["home"])
        XCTAssertEqual(storage.savedIds, ["shared-rule"], "private rules never reach the document")
        let saved = try XCTUnwrap(storage.savedEntities.first as? RecurringRule)
        XCTAssertEqual(saved.tags, ["travel", "home"])
        XCTAssertEqual(saved.updatedAt, Constants.now)
    }

    func testRenameOntoATagTheRuleAlreadyHas_Merges_SharedOneReachesTheDocumentWithoutDuplicates() async throws {
        try await insertRule("shared-rule", table: .shared, tags: ["trip", "travel"])
        try await insertRule("private-rule", table: .private, tags: ["trip", "travel"])
        try await insertRule("untouched-rule", table: .shared, tags: ["home"])

        try await sut.renameTag("trip", to: "travel")

        let rules = try await ruleTags()
        XCTAssertEqual(rules["shared-rule"], ["travel"])
        XCTAssertEqual(rules["private-rule"], ["travel"])
        XCTAssertEqual(storage.savedIds, ["shared-rule"])
        let saved = try XCTUnwrap(storage.savedEntities.first as? RecurringRule)
        XCTAssertEqual(saved.tags, ["travel"])
        let updatedAt = try await ruleUpdatedAt()
        XCTAssertEqual(updatedAt["shared-rule"], Constants.now)
        XCTAssertEqual(updatedAt["private-rule"], Constants.now)
        XCTAssertEqual(
            updatedAt["untouched-rule"],
            Constants.now.addingTimeInterval(-1_000),
            "a rule without the tag isn't rewritten"
        )
    }

    func testRemoveTakesTheTagOffRecurringRules() async throws {
        try await insertRule("shared-rule", table: .shared, tags: ["trip"])
        try await insertRule("private-rule", table: .private, tags: ["trip", "home"])

        try await sut.removeTag("trip")

        let rules = try await ruleTags()
        XCTAssertEqual(rules["shared-rule"], [])
        XCTAssertEqual(rules["private-rule"], ["home"])
        XCTAssertEqual(storage.savedIds, ["shared-rule"])
    }

    func testRenameOntoAnExistingTagMergesInFavoritesAndDrafts() async throws {
        try await insertFavorite("fav", tags: ["trip", "travel"])
        try await insertDraft("draft", tags: ["travel", "trip"])

        try await sut.renameTag("trip", to: "travel")

        let favorites = try await favoriteTags()
        XCTAssertEqual(favorites["fav"], ["travel"])
        let drafts = try await draftTags()
        XCTAssertEqual(drafts["draft"], ["travel"])
    }

    func testRenameNormalizesTheNewName() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)

        try await sut.renameTag("trip", to: "  Road Trip\n")

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["road trip"])
    }

    func testRenameFindsATagStoredUnnormalized() async throws {
        // Written by another app that doesn't normalize: matched as stored.
        try QueryFixture.insert([tagged("t1", ["Coffee"]), tagged("t2", ["coffee"])], into: store)

        try await sut.renameTag("Coffee", to: "coffee")

        let usage = try await sut.tagUsage()
        XCTAssertEqual(usage, [TagUsage(name: "coffee", count: 2)])
    }

    func testRenameToAnEmptyNameThrowsAndChangesNothing() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)

        do {
            try await sut.renameTag("trip", to: " \n")
            XCTFail("expected TagNameError.empty")
        } catch {
            XCTAssertEqual(error as? TagNameError, .empty)
        }

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["trip"])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testRenameSkipsAnUnreadableDraft() async throws {
        try await insertDraft("draft", tags: ["trip"])
        try await store.writer.write { db in
            try DraftRecord(
                id: Constants.corruptDraftId,
                transactionData: Data("not json".utf8),
                spokenText: "",
                pendingInterpretation: nil,
                createdAt: 0
            ).insert(db)
        }

        try await sut.renameTag("trip", to: "travel")

        let drafts = try await draftTags()
        XCTAssertEqual(drafts["draft"], ["travel"])
    }

    func testRenameKeepsAnUnusedLocalTagUnderItsNewName() async throws {
        try await sut.addTag("trip")

        try await sut.renameTag("trip", to: "travel")

        let usage = try await sut.tagUsage()
        XCTAssertEqual(usage, [TagUsage(name: "travel", count: 0)])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testRenameUpdatesKeywordSearch() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)

        try await sut.renameTag("trip", to: "vacation")

        let hits = try await store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: [.text("vacat")]), in: db).transactions.map(\.id)
        }
        let staleHits = try await store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: [.text("trip")]), in: db).transactions.map(\.id)
        }
        XCTAssertEqual(hits, ["t1"])
        XCTAssertEqual(staleHits, [])
    }

    // MARK: - Remove

    func testRemoveTakesTheTagOffEveryTransactionAndTheLocalList() async throws {
        try QueryFixture.insert([tagged("t1", ["trip", "food"]), tagged("t2", ["food"])], into: store)
        try await sut.addTag("trip")

        try await sut.removeTag("trip")

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["food"])
        XCTAssertEqual(storage.savedIds, ["t1"])
        let usage = try await sut.tagUsage()
        XCTAssertEqual(usage, [TagUsage(name: "food", count: 2)])
    }

    func testRemoveTakesTheTagOffFavoritesAndDrafts() async throws {
        try await insertFavorite("fav", tags: ["trip", "food"])
        try await insertDraft("draft", tags: ["trip"])

        try await sut.removeTag("trip")

        let favorites = try await favoriteTags()
        XCTAssertEqual(favorites["fav"], ["food"])
        let drafts = try await draftTags()
        XCTAssertEqual(drafts["draft"], [])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testRefusedRemoveChangesNothing() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)
        try await insertFavorite("fav", tags: ["trip"])
        try await insertDraft("draft", tags: ["trip"])
        try await sut.addTag("trip")
        sut = TagRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            writeGate: SyncWriteGate(access: .refusing(.unavailable(.missing)))
        )

        do {
            try await sut.removeTag("trip")
            XCTFail("expected the gate to refuse the write")
        } catch {}

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["trip"])
        let favorites = try await favoriteTags()
        XCTAssertEqual(favorites["fav"], ["trip"])
        let drafts = try await draftTags()
        XCTAssertEqual(drafts["draft"], ["trip"])
        let unusedTags = try await store.writer.read { db in try TagRecord.fetchAll(db).map(\.name) }
        XCTAssertEqual(unusedTags, ["trip"])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    func testRemoveFailingInTheStoreChangesNothingAndThrows() async throws {
        try QueryFixture.insert([tagged("t1", ["trip"])], into: store)
        try await insertFavorite("fav", tags: ["trip"])
        // Makes the store write fail after the transactions were rewritten, inside the same transaction.
        try await store.writer.write { db in
            try db.execute(sql: """
                CREATE TRIGGER fail_draft_update BEFORE UPDATE ON draft
                BEGIN SELECT RAISE(ABORT, 'test failure'); END
                """)
        }
        try await insertDraft("draft", tags: ["trip"])

        do {
            try await sut.removeTag("trip")
            XCTFail("expected the store write to fail")
        } catch let error as DatabaseError {
            XCTAssertEqual(error.message, "test failure")
        }

        let transactions = try await allTransactions()
        XCTAssertEqual(transactions["t1"]?.tags, ["trip"])
        let favorites = try await favoriteTags()
        XCTAssertEqual(favorites["fav"], ["trip"])
        XCTAssertEqual(storage.saveCallCount, 0)
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var sut: TagRepositorySQLiteImpl!

    // MARK: - Constants

    private enum Constants {
        static let now = Date(timeIntervalSince1970: 1_795_000_000)
        static let corruptDraftId = "corrupt"
    }
}

// MARK: - Private Methods

private extension TagRepositorySQLiteImplTests {
    func tagged(
        _ id: String,
        _ tags: [String],
        groupId: String? = nil,
        isDraft: Bool = false
    ) -> Transaction {
        var transaction = QueryFixture.make(id: id, groupId: groupId, isDraft: isDraft)
        transaction.tags = tags
        return transaction
    }

    func insertFavorite(
        _ id: String,
        tags: [String]
    ) async throws {
        let favorite = Favorite(id: id, accountId: "a0", tags: tags, createdAt: Constants.now, updatedAt: Constants.now)
        try await store.writer.write { db in try FavoriteRecord.from(favorite).insert(db) }
    }

    func insertDraft(
        _ id: String,
        tags: [String]
    ) async throws {
        var transaction = QueryFixture.make(id: id)
        transaction.tags = tags
        let draft = TransactionDraft(transaction: transaction, spokenText: "", createdAt: Constants.now)
        try await store.writer.write { db in try DraftRecord.from(draft).insert(db) }
    }

    func insertRule(
        _ id: String,
        table: RecurringRuleRecord.Table,
        tags: [String]
    ) async throws {
        let rule = RecurringRule(
            id: id,
            scope: table.scope,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "a0",
            categoryId: "c0",
            description: "Rent",
            tags: tags,
            frequency: .monthly,
            interval: 1,
            startDate: CalendarDay(Constants.now, in: .current),
            addAutomatically: table == .shared,
            createdAt: Constants.now.addingTimeInterval(-1_000),
            updatedAt: Constants.now.addingTimeInterval(-1_000)
        )
        try await store.writer.write { db in try RecurringRuleRecord(rule).upsert(into: table, db) }
    }

    /// Tags of every recurring rule, both tables.
    func ruleTags() async throws -> [String: [String]] {
        try await store.writer.read { db in
            var tags: [String: [String]] = [:]
            for table in RecurringRuleRecord.Table.allCases {
                for record in try RecurringRuleRecord.fetchAll(db, table: table) {
                    tags[record.id] = record.tags
                }
            }
            return tags
        }
    }

    /// `updatedAt` of every recurring rule, both tables.
    func ruleUpdatedAt() async throws -> [String: Date] {
        try await store.writer.read { db in
            var dates: [String: Date] = [:]
            for table in RecurringRuleRecord.Table.allCases {
                for record in try RecurringRuleRecord.fetchAll(db, table: table) {
                    dates[record.id] = record.toDomain(scope: table.scope).updatedAt
                }
            }
            return dates
        }
    }

    func favoriteTags() async throws -> [String: [String]] {
        try await store.writer.read { db in
            Dictionary(uniqueKeysWithValues: try FavoriteRecord.fetchAll(db).map { ($0.id, $0.tags) })
        }
    }

    /// Tags of every draft but the one planted as unreadable.
    func draftTags() async throws -> [String: [String]] {
        try await store.writer.read { db in
            let rows = try DraftRecord.filter(DraftRecord.Columns.id != Constants.corruptDraftId).fetchAll(db)
            return Dictionary(uniqueKeysWithValues: try rows.map { row in
                let draft = try row.toDomain()
                return (draft.id, draft.transaction.tags)
            })
        }
    }

    func allTransactions() async throws -> [String: Transaction] {
        try await store.writer.read { db in
            Dictionary(uniqueKeysWithValues: try TransactionRecord.fetchAll(db).map { ($0.id, $0.toDomain()) })
        }
    }
}

private extension TagRepositorySQLiteImpl {
    /// The list a new reader gets first.
    func currentUsage() async -> [TagUsage]? {
        var updates = tagUsageUpdates().makeAsyncIterator()
        return await updates.next()
    }
}
