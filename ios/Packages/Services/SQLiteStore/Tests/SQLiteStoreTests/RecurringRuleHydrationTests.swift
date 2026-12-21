import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
@testable import SQLiteStore
import StorageApi
import XCTest

/// Shared rules mirror the document; private rules and reminder settings are this device's own.
@MainActor
final class RecurringRuleHydrationTests: XCTestCase {
    private var storage: MockSyncableStorage!
    private var documentRules: [RecurringRule] = []
    private let date = Date(timeIntervalSince1970: 1_790_000_000)

    override func setUp() async throws {
        try await super.setUp()
        storage = MockSyncableStorage()
        documentRules = [makeRule(id: "s1"), makeRule(id: "s2")]
        storage.fetchAllHandler = { [unowned self] type in
            switch type {
            case is RecurringRule.Type: documentRules
            case is Account.Type: [Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "EUR", createdAt: date, updatedAt: date)]
            default: []
            }
        }
    }

    func testFullRebuild_replacesSharedRules_keepsPrivateRulesAndReminders() async throws {
        let (service, store) = try makeService()
        let privateRule = makeRule(id: "p1", scope: .private)
        let reminder = RecurringReminder(ruleId: "s1", isEnabled: true, timeOfDayMinutes: 480)
        let stale = makeRule(id: "stale")
        try await store.writer.write { db in
            try RecurringRuleRecord(privateRule).upsert(into: .private, db)
            try RecurringRuleRecord(stale).upsert(into: .shared, db)
            try RecurringReminderRecord.from(reminder).insert(db)
        }

        await service.applyExternalChanges(.all)

        XCTAssertEqual(try rules(in: .shared, of: store), documentRules)
        XCTAssertEqual(try rules(in: .private, of: store), [privateRule])
        let reminders = try await store.writer.read { db in try RecurringReminderRecord.fetchAll(db).map { $0.toDomain() } }
        XCTAssertEqual(reminders, [reminder])
    }

    func testChange_createEditDelete_isAppliedIncrementally() async throws {
        let (service, store) = try makeService()
        await service.applyExternalChanges(.all)
        let privateRule = makeRule(id: "p1", scope: .private)
        try await store.writer.write { db in try RecurringRuleRecord(privateRule).upsert(into: .private, db) }

        documentRules[0].description = "Edited"
        documentRules.removeAll { $0.id == "s2" }
        documentRules.append(makeRule(id: "s3"))
        let incremental = await service.applyExternalChanges(.entities([.recurringRule: ["s1", "s2", "s3"]]))

        XCTAssertTrue(incremental, "rules never need the full rebuild")
        XCTAssertEqual(try rules(in: .shared, of: store).sorted { $0.id < $1.id }, documentRules)
        XCTAssertEqual(try rules(in: .private, of: store), [privateRule])
    }

    func testChange_ruleMadePrivateElsewhere_dropsTheSharedRowOnly() async throws {
        let (service, store) = try makeService()
        await service.applyExternalChanges(.all)
        // This device has its own private rule with the same id (unlikely, but it must survive).
        let localTwin = makeRule(id: "s2", scope: .private)
        try await store.writer.write { db in try RecurringRuleRecord(localTwin).upsert(into: .private, db) }

        documentRules.removeAll { $0.id == "s2" }
        let incremental = await service.applyExternalChanges(.entities([.recurringRule: ["s2"]]))

        XCTAssertTrue(incremental)
        XCTAssertEqual(try rules(in: .shared, of: store).map(\.id), ["s1"])
        XCTAssertEqual(try rules(in: .private, of: store).map(\.id), ["s2"])
    }

    func testStoreChangesPublisher_reportsWhatTheStoreApplied() async throws {
        let (service, _) = try makeService()
        var received: [DocumentChanges] = []
        let subscription = service.storeChangesPublisher.sink { received.append($0) }

        await service.applyExternalChanges(.entities([.recurringRule: ["s1"]]))
        await service.applyExternalChanges(.all)

        XCTAssertEqual(received, [.entities([.recurringRule: ["s1"]]), .all])
        subscription.cancel()
    }

    func testRecovery_writesSharedRulesBack_notPrivateOnes() async throws {
        let store = try LocalStore.inMemory()
        let shared = makeRule(id: "s1")
        let privateRule = makeRule(id: "p1", scope: .private)
        try await store.writer.write { db in
            try RecurringRuleRecord(shared).upsert(into: .shared, db)
            try RecurringRuleRecord(privateRule).upsert(into: .private, db)
        }
        let rebuilding = RecordingRebuilding()
        let sut = DocumentRecoveryService(deps: RecoveryDeps(
            store: store,
            documentRebuilding: rebuilding,
            cloudSharing: MockCloudSharing(),
            writeGate: SyncWriteGate()
        ))

        _ = try await sut.prepareNewSharedFile()

        XCTAssertEqual(rebuilding.rules.map(\.id), ["s1"])
        XCTAssertEqual(rebuilding.rules.first?.scope, .shared)
    }

    func testRuleWithUnreadableDays_isHydrated_andRecoveryWritesItBackUnchanged() async throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(makeRule(id: "odd"))) as? [String: Any] ?? [:]
        json["frequency"] = "hourly"
        json["startDate"] = "01.02.2026"
        let odd = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))
        documentRules = [odd]
        let (service, store) = try makeService()

        await service.applyExternalChanges(.all)

        let hydrated = try rules(in: .shared, of: store)
        XCTAssertEqual(hydrated, [odd])
        XCTAssertFalse(hydrated.first?.isSupported ?? true)
        let rebuilding = RecordingRebuilding()
        let sut = DocumentRecoveryService(deps: RecoveryDeps(
            store: store,
            documentRebuilding: rebuilding,
            cloudSharing: MockCloudSharing(),
            writeGate: SyncWriteGate()
        ))
        _ = try await sut.prepareNewSharedFile()
        let written = try XCTUnwrap(rebuilding.rules.first)
        let writtenJSON = try JSONSerialization.jsonObject(with: JSONEncoder().encode(written)) as? [String: Any]
        XCTAssertEqual(writtenJSON?["startDate"] as? String, "01.02.2026")
        XCTAssertEqual(writtenJSON?["frequency"] as? String, "hourly")
    }
}

// MARK: - Private Methods

private extension RecurringRuleHydrationTests {
    struct RecoveryDeps: DocumentRecoveryServiceDeps {
        let store: LocalStore
        let documentRebuilding: DocumentRebuilding
        let cloudSharing: CloudSharingConfigurable
        let writeGate: SyncWriteGate
    }

    final class RecordingRebuilding: DocumentRebuilding, RebuildDocumentWriting {
        private(set) var rules: [RecurringRule] = []

        func add<T: Codable>(_ items: [(entity: T, id: String)]) throws {
            rules.append(contentsOf: items.compactMap { $0.entity as? RecurringRule })
        }

        func makeRebuiltDocument(_ populate: @escaping (RebuildDocumentWriting) throws -> Void) async throws -> Data {
            try populate(self)
            return Data()
        }

        func adoptRebuiltDocumentLocally(_ data: Data) async throws {}
        func writeRebuiltDocumentToTemporaryFile(_ data: Data) throws -> URL { URL(fileURLWithPath: "/tmp/new.keep") }
        func adoptRebuiltSharedFile(at url: URL) async throws {}
        func saveSnapshotOfOpenDocument() throws -> Bool { false }
        func saveSnapshot(_ data: Data) throws {}
        func deleteExpiredSnapshots() {}
        func deleteAllSnapshots() {}
    }

    func makeService() throws -> (LocalStoreHydrationService, LocalStore) {
        let store = try LocalStore.inMemory()
        let service = LocalStoreHydrationService(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService(),
            categoryRepository: MockCategoryRepository(),
            accountRepository: MockAccountRepository(),
            transactionRepository: MockTransactionRepository(),
            favoriteRepository: MockFavoriteRepository(),
            budgetLineRepository: MockBudgetLineRepository(),
            merchantCategoryRepository: MockMerchantCategoryRepository(),
            userDefaults: UserDefaultsStorage(defaults: Foundation.UserDefaults(suiteName: "RecurringRuleHydrationTests-\(UUID().uuidString)") ?? .standard)
        )
        return (service, store)
    }

    func rules(in table: RecurringRuleRecord.Table, of store: LocalStore) throws -> [RecurringRule] {
        try store.writer.read { db in try RecurringRuleRecord.fetchRules(db, table: table) }
    }

    func makeRule(
        id: String,
        scope: RecurringRule.Scope = .shared
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent \(id)",
            frequency: .monthly,
            startDate: CalendarDay(year: 2026, month: 1, day: 31) ?? CalendarDay(date, in: .current),
            // Create as decides the scope: a shared rule is automatic, a private one a draft.
            addAutomatically: scope == .shared,
            createdAt: date,
            updatedAt: date
        )
    }
}
