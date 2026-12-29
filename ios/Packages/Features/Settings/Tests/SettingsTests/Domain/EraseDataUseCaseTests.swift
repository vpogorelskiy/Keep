import CoreDomain
import Foundation
@testable import Settings
import StorageApi
import TestSupport
import XCTest

/// Erasing the data: what goes with it, and in which order.
@MainActor
final class EraseDataUseCaseTests: XCTestCase {
    private var log: EventLog!
    private var recovery: FakeRecovery!
    private var sharing: FakeSharing!
    private var drafts: FakeDrafts!
    private var rules: FakeRecurringRules!
    private var reminders: FakeReminders!

    override func setUp() async throws {
        try await super.setUp()
        log = EventLog()
        recovery = FakeRecovery(log: log)
        sharing = FakeSharing(log: log)
        drafts = FakeDrafts(log: log)
        rules = FakeRecurringRules(log: log)
        reminders = FakeReminders(log: log)
    }

    func testErase_DraftDeleteFails_StopsBeforeDeletingSnapshots() async {
        drafts.deleteError = NSError(domain: "store", code: 1)
        let sut = makeErase()

        do {
            try await sut.execute()
            XCTFail("expected the erase to report the failure")
        } catch {}

        XCTAssertEqual(log.events, ["reset"], "snapshots stay, so the data can still be restored")
    }

    func testErase_TakesNoSnapshotAndDeletesExistingOnes() async throws {
        let sut = makeErase()

        try await sut.execute()

        XCTAssertEqual(
            log.events,
            ["reset", "deleteAllDrafts", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllSnapshots"]
        )
    }

    func testErase_RuleDeleteFails_StopsBeforeDeletingSnapshots() async {
        rules.deleteError = NSError(domain: "store", code: 1)
        let sut = makeErase()

        do {
            try await sut.execute()
            XCTFail("expected the erase to report the failure")
        } catch {}

        XCTAssertEqual(log.events, ["reset", "deleteAllDrafts"])
    }
}

// MARK: - Private Methods

private extension EraseDataUseCaseTests {
    func makeErase() -> EraseDataUseCaseImpl {
        EraseDataUseCaseImpl(
            cloudSharing: sharing,
            favoriteRepository: FakeFavorites(),
            draftRepository: drafts,
            recurringRuleRepository: rules,
            recurringReminderRepository: reminders,
            documentRecovery: recovery
        )
    }
}

// MARK: - Fakes

private final class EventLog {
    var events: [String] = []
}

@MainActor
private final class FakeRecovery: DocumentRecovering {
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    func snapshotCurrentData() async throws {
        log.events.append("snapshot")
    }

    func deleteAllSnapshots() { log.events.append("deleteAllSnapshots") }
    func repairLocalDocument() async throws {}
    func moveToLocalStorage() async throws {}
    func useLocalStorageFromThisDevice() async throws {}
    func prepareNewSharedFile() async throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func adoptNewSharedFile(at url: URL) async throws {}
    func deleteExpiredSnapshots() {}
    func recheckOpenDocument() async {}
}

private final class FakeSharing: CloudSharingConfigurable {
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    var sharingFileURL: URL? { nil }
    var hasSharedFileLink: Bool { false }
    var documentVersion: Data? { nil }
    var documentAvailability: DocumentAvailability { .available }
    func documentAvailabilityUpdates() -> AsyncStream<DocumentAvailability> { AsyncStream { $0.finish() } }
    func externalChanges() -> AsyncStream<DocumentChanges> { AsyncStream { $0.finish() } }

    func openExistingSharedFile(url: URL) async throws {
        log.events.append("open")
    }
    func resetToNewDocument() async throws { log.events.append("reset") }
    func configureSharedFile(folderURL: URL, fileName: String) async throws {}
    func configureSharedFile(destinationURL: URL) async throws {}
    func moveSharedDocumentToLocal() async throws {}
    func openCopyLocally(from url: URL) async throws {}
    func disableSharing() async throws {}
    func writeTemporaryDocumentCopy() throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func writeNewDocument(name: String) throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func changesSinceLastReflected() -> DocumentChanges { .all }
    func markReflected(_ version: Data) {}
    func recheckOpenSharedFile() async {}
    func cancelOpening() {}
}

private final class FakeFavorites: FavoriteRepository {
    func favoritesUpdates() -> AsyncStream<[Favorite]> { .finished() }

    func getFavorites() async throws -> [Favorite] { [] }
    func getFavorite(id: String) async throws -> Favorite? { nil }
    func createFavorite(_ favorite: Favorite) async throws {}
    func updateFavorite(_ favorite: Favorite) async throws {}
    func deleteFavorite(id: String) async throws {}
    func deleteAllFavorites() async throws {}
}

private final class FakeDrafts: DraftRepository {
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    func draftsUpdates() -> AsyncStream<[TransactionDraft]> { .just([]) }
    func getDrafts() async throws -> [TransactionDraft] { [] }
    func getDraft(id: String) async throws -> TransactionDraft? { nil }
    func saveDraft(_ draft: TransactionDraft) async throws {}
    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool { false }
    func deleteDraft(id: String) async throws {}
    func deleteDrafts(recurringRuleId: String) async throws {}
    var deleteError: Error?
    func deleteAllDrafts() async throws {
        if let deleteError { throw deleteError }
        log.events.append("deleteAllDrafts")
    }
}

private final class FakeRecurringRules: RecurringRuleRepository {
    var deleteError: Error?
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    func rulesUpdates() -> AsyncStream<[RecurringRule]> { .just([]) }
    func getRules() async throws -> [RecurringRule] { [] }
    func getRule(id: String) async throws -> RecurringRule? { nil }
    func saveRule(_ rule: RecurringRule) async throws {}
    func deleteRule(id: String) async throws {}
    func addSkippedDay(_ day: CalendarDay, toRuleId id: String) async throws {}
    func deleteLeftoverPrivateCopies() async throws -> [String] { [] }

    func deleteAllPrivateRules() async throws {
        if let deleteError { throw deleteError }
        log.events.append("deleteAllPrivateRules")
    }
}

private final class FakeReminders: RecurringReminderRepository {
    var deleteError: Error?
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    func remindersUpdates() -> AsyncStream<[RecurringReminder]> { .just([]) }
    func getReminders() async throws -> [RecurringReminder] { [] }
    func getReminder(ruleId: String) async throws -> RecurringReminder? { nil }
    func saveReminder(_ reminder: RecurringReminder) async throws {}
    func deleteReminder(ruleId: String) async throws {}
    func deleteAllReminders() async throws {
        if let deleteError { throw deleteError }
        log.events.append("deleteAllReminders")
    }
}
