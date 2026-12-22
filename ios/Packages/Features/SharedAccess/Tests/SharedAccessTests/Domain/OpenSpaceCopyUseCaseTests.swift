import Analytics
import Combine
import CoreDomain
import Foundation
@testable import SharedAccess
import StorageApi
import XCTest

/// Opening a copy snapshots the data it replaces first, then cleans up the previous space's
/// local-only data the way opening another file does.
@MainActor
final class OpenSpaceCopyUseCaseTests: XCTestCase {
    private var log: [String] = []
    private var deps: OpenSpaceCopyTestDeps!

    override func setUp() async throws {
        try await super.setUp()
        log = []
        let record: (String) -> Void = { [unowned self] in self.log.append($0) }
        deps = OpenSpaceCopyTestDeps(
            sharing: FakeSharing(log: record),
            recovery: FakeRecovery(log: record),
            drafts: FakeDrafts(log: record),
            rules: FakeRecurringRules(log: record),
            reminders: FakeReminders(log: record),
            recorder: ErrorRecorder()
        )
    }

    func testOpenCopy_SnapshotsBeforeReplacing_ThenDeletesDraftsPrivateRulesAndReminders() async throws {
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        // Rules go first, so a generator run between the deletes can't draft them again.
        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertTrue(deps.recorder.metadata.isEmpty)
    }

    func testOpenCopy_FailedSnapshot_StopsTheReplace() async {
        deps.recovery.snapshotError = NSError(domain: "disk", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(log, [])
    }

    func testOpenCopy_FailedOpen_KeepsDraftsRulesAndReminders() async {
        deps.sharing.openCopyError = NSError(domain: "icloud", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertEqual(log, ["snapshot"])
    }

    func testOpenCopy_DraftDeleteFails_OpenStillSucceeds() async throws {
        deps.drafts.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "transaction", "operation": "delete"]])
    }

    func testOpenCopy_RuleDeleteFails_OpenStillSucceedsAndRemindersGo() async throws {
        deps.rules.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenCopy_ReminderDeleteFails_OpenStillSucceeds() async throws {
        deps.reminders.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }
}

// MARK: - Fakes

private final class OpenSpaceCopyTestDeps: OpenSpaceCopyUseCaseImplDeps {
    // MARK: - Public Variables

    let sharing: FakeSharing
    let recovery: FakeRecovery
    let drafts: FakeDrafts
    let rules: FakeRecurringRules
    let reminders: FakeReminders
    let recorder: ErrorRecorder

    var cloudSharing: CloudSharingConfigurable { sharing }
    var documentRecovery: DocumentRecovering { recovery }
    var draftRepository: DraftRepository { drafts }
    var recurringRuleRepository: RecurringRuleRepository { rules }
    var recurringReminderRepository: RecurringReminderRepository { reminders }
    var analytics: any AnalyticsService { recorder }

    // MARK: - Constructors

    init(
        sharing: FakeSharing,
        recovery: FakeRecovery,
        drafts: FakeDrafts,
        rules: FakeRecurringRules,
        reminders: FakeReminders,
        recorder: ErrorRecorder
    ) {
        self.sharing = sharing
        self.recovery = recovery
        self.drafts = drafts
        self.rules = rules
        self.reminders = reminders
        self.recorder = recorder
    }
}

private final class ErrorRecorder: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var metadata: [[String: String]] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {}

    func recordError(_ error: Error, metadata: [String: String]) {
        self.metadata.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

private final class FakeDrafts: DraftRepository {
    // MARK: - Public Variables

    var deleteError: Error?
    var draftsPublisher: AnyPublisher<[TransactionDraft], Never> { Just([]).eraseToAnyPublisher() }

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func getDrafts() async throws -> [TransactionDraft] { [] }
    func getDraft(id: String) async throws -> TransactionDraft? { nil }
    func saveDraft(_ draft: TransactionDraft) async throws {}
    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool { false }
    func deleteDraft(id: String) async throws {}
    func deleteDrafts(recurringRuleId: String) async throws {}

    func deleteAllDrafts() async throws {
        if let deleteError { throw deleteError }
        log("deleteAllDrafts")
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}

private final class FakeRecurringRules: RecurringRuleRepository {
    // MARK: - Public Variables

    var deleteError: Error?
    var rulesPublisher: AnyPublisher<[RecurringRule], Never> { Just([]).eraseToAnyPublisher() }

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func getRules() async throws -> [RecurringRule] { [] }
    func getRule(id: String) async throws -> RecurringRule? { nil }
    func saveRule(_ rule: RecurringRule) async throws {}
    func deleteRule(id: String) async throws {}
    func addSkippedDay(_ day: CalendarDay, toRuleId id: String) async throws {}
    func deleteLeftoverPrivateCopies() async throws -> [String] { [] }

    func deleteAllPrivateRules() async throws {
        if let deleteError { throw deleteError }
        log("deleteAllPrivateRules")
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}

private final class FakeReminders: RecurringReminderRepository {
    // MARK: - Public Variables

    var deleteError: Error?
    var remindersPublisher: AnyPublisher<[RecurringReminder], Never> { Just([]).eraseToAnyPublisher() }

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func getReminders() async throws -> [RecurringReminder] { [] }
    func getReminder(ruleId: String) async throws -> RecurringReminder? { nil }
    func saveReminder(_ reminder: RecurringReminder) async throws {}
    func deleteReminder(ruleId: String) async throws {}

    func deleteAllReminders() async throws {
        if let deleteError { throw deleteError }
        log("deleteAllReminders")
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}
