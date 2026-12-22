import Analytics
import Combine
import CoreDomain
import Foundation
@testable import Settings
import StorageApi
import XCTest

/// Snapshots around the use cases that replace or erase the data.
@MainActor
final class DocumentReplaceUseCaseTests: XCTestCase {
    private var log: EventLog!
    private var recovery: FakeRecovery!
    private var sharing: FakeSharing!
    private var drafts: FakeDrafts!
    private var rules: FakeRecurringRules!
    private var reminders: FakeReminders!
    private var analytics: ErrorRecorder!

    override func setUp() async throws {
        try await super.setUp()
        log = EventLog()
        recovery = FakeRecovery(log: log)
        sharing = FakeSharing(log: log)
        drafts = FakeDrafts(log: log)
        rules = FakeRecurringRules(log: log)
        reminders = FakeReminders(log: log)
        analytics = ErrorRecorder()
    }

    func testOpenSharedFile_SnapshotsBeforeOpening() async throws {
        let sut = makeOpenSharedFile()

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))

        // Drafts belong to the previous file (ADR 0037), and so do private rules and reminders.
        // Rules go first, so a generator run between the deletes can't draft them again.
        XCTAssertEqual(log.events, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertTrue(analytics.errors.isEmpty)
    }

    func testOpenSharedFile_FailedOpen_KeepsDrafts() async {
        sharing.openError = NSError(domain: "icloud", code: 1)
        let sut = makeOpenSharedFile()

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertEqual(log.events, ["snapshot"])
    }

    func testOpenSharedFile_FailedSnapshot_StopsTheOpen() async {
        recovery.snapshotError = NSError(domain: "disk", code: 1)
        let sut = makeOpenSharedFile()

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(log.events, [])
    }

    func testOpenSharedFile_DraftDeleteFails_OpenStillSucceeds() async throws {
        drafts.deleteError = NSError(domain: "store", code: 1)
        let sut = makeOpenSharedFile()

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))

        XCTAssertEqual(log.events, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllReminders"])
        XCTAssertEqual(analytics.metadata, [["layer": "local_store", "entity_type": "transaction", "operation": "delete"]])
    }

    func testOpenSharedFile_RuleDeleteFails_OpenStillSucceedsAndRemindersGo() async throws {
        rules.deleteError = NSError(domain: "store", code: 1)
        let sut = makeOpenSharedFile()

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))

        XCTAssertEqual(log.events, ["snapshot", "open", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertEqual(analytics.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenSharedFile_ReminderDeleteFails_OpenStillSucceeds_AndTracksIt() async throws {
        reminders.deleteError = NSError(domain: "store", code: 1)
        let sut = makeOpenSharedFile()

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/other.keep"))

        XCTAssertEqual(log.events, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllDrafts"])
        XCTAssertEqual(analytics.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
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

private extension DocumentReplaceUseCaseTests {
    func makeOpenSharedFile() -> OpenSharedFileUseCaseImpl {
        OpenSharedFileUseCaseImpl(
            cloudSharing: sharing,
            documentRecovery: recovery,
            draftRepository: drafts,
            recurringRuleRepository: rules,
            recurringReminderRepository: reminders,
            analytics: analytics
        )
    }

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

private final class ErrorRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var errors: [Error] = []
    private(set) var metadata: [[String: String]] = []

    func track(_ event: AnalyticsEvent) {}

    func recordError(_ error: Error, metadata: [String: String]) {
        errors.append(error)
        self.metadata.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

private final class EventLog {
    var events: [String] = []
}

@MainActor
private final class FakeRecovery: DocumentRecovering {
    var snapshotError: Error?
    private let log: EventLog

    init(log: EventLog) {
        self.log = log
    }

    func snapshotCurrentData() async throws {
        if let snapshotError { throw snapshotError }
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
    var documentAvailabilityPublisher: AnyPublisher<DocumentAvailability, Never> { Empty().eraseToAnyPublisher() }
    var externalChangesPublisher: AnyPublisher<DocumentChanges, Never> { Empty().eraseToAnyPublisher() }

    var openError: Error?
    func openExistingSharedFile(url: URL) async throws {
        if let openError { throw openError }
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
    var favoritesPublisher: AnyPublisher<[Favorite], Never> { Empty().eraseToAnyPublisher() }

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

    var draftsPublisher: AnyPublisher<[TransactionDraft], Never> { Just([]).eraseToAnyPublisher() }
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

    var rulesPublisher: AnyPublisher<[RecurringRule], Never> { Just([]).eraseToAnyPublisher() }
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

    var remindersPublisher: AnyPublisher<[RecurringReminder], Never> { Just([]).eraseToAnyPublisher() }
    func getReminders() async throws -> [RecurringReminder] { [] }
    func getReminder(ruleId: String) async throws -> RecurringReminder? { nil }
    func saveReminder(_ reminder: RecurringReminder) async throws {}
    func deleteReminder(ruleId: String) async throws {}
    func deleteAllReminders() async throws {
        if let deleteError { throw deleteError }
        log.events.append("deleteAllReminders")
    }
}
