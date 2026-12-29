import Analytics
import CoreDomain
import CoreUtilities
import Foundation
@testable import SharedAccess
import StorageApi
import TestSupport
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
            favorites: FakeFavorites(log: record),
            tags: FakeTags(log: record),
            recorder: ErrorRecorder()
        )
    }

    func testOpenCopy_SnapshotsBeforeReplacing_ThenDeletesTheOldSpacesLocalData() async throws {
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        // Rules go first, so a generator run between the deletes can't draft them again.
        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertTrue(deps.recorder.metadata.isEmpty)
    }

    func testOpenCopy_ForgetsTheOldSpacesRecentTags() async throws {
        deps.storage.set(["trip"], forKey: UserDefaultsKey.recentTags.rawValue)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(deps.storage.recentTags, [])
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

    func testOpenCopy_FailedOpen_KeepsTheLocalData() async {
        deps.sharing.openCopyError = NSError(domain: "icloud", code: 1)
        deps.storage.set(["trip"], forKey: UserDefaultsKey.recentTags.rawValue)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertEqual(log, ["snapshot"])
        XCTAssertEqual(deps.storage.recentTags, ["trip"])
    }

    func testOpenCopy_DraftDeleteFails_OpenStillSucceeds() async throws {
        deps.drafts.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "transaction", "operation": "delete"]])
    }

    func testOpenCopy_RuleDeleteFails_OpenStillSucceedsAndRemindersGo() async throws {
        deps.rules.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllReminders", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenCopy_ReminderDeleteFails_OpenStillSucceeds() async throws {
        deps.reminders.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenCopy_FavoriteAndTagDeletesFail_OpenStillSucceeds() async throws {
        deps.favorites.deleteError = NSError(domain: "store", code: 1)
        deps.tags.saveError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [
            ["layer": "local_store", "entity_type": "favorite", "operation": "delete"],
            ["layer": "local_store", "entity_type": "tag", "operation": "delete"]
        ])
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
    let favorites: FakeFavorites
    let tags: FakeTags
    let recorder: ErrorRecorder
    let storage = InMemoryUserDefaultsStorage()

    var cloudSharing: CloudSharingConfigurable { sharing }
    var documentRecovery: DocumentRecovering { recovery }
    var draftRepository: DraftRepository { drafts }
    var recurringRuleRepository: RecurringRuleRepository { rules }
    var recurringReminderRepository: RecurringReminderRepository { reminders }
    var favoriteRepository: FavoriteRepository { favorites }
    var tagRepository: TagRepository { tags }
    var userDefaultsStorage: UserDefaultsStorageProtocol { storage }
    var analytics: any AnalyticsService { recorder }

    // MARK: - Constructors

    init(
        sharing: FakeSharing,
        recovery: FakeRecovery,
        drafts: FakeDrafts,
        rules: FakeRecurringRules,
        reminders: FakeReminders,
        favorites: FakeFavorites,
        tags: FakeTags,
        recorder: ErrorRecorder
    ) {
        self.sharing = sharing
        self.recovery = recovery
        self.drafts = drafts
        self.rules = rules
        self.reminders = reminders
        self.favorites = favorites
        self.tags = tags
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
    func draftsUpdates() -> AsyncStream<[TransactionDraft]> { .just([]) }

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
    func rulesUpdates() -> AsyncStream<[RecurringRule]> { .just([]) }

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
    func remindersUpdates() -> AsyncStream<[RecurringReminder]> { .just([]) }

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

private final class FakeFavorites: FavoriteRepository {
    // MARK: - Public Variables

    var deleteError: Error?

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func getFavorites() async throws -> [Favorite] { [] }
    func getFavorite(id: String) async throws -> Favorite? { nil }
    func createFavorite(_ favorite: Favorite) async throws {}
    func updateFavorite(_ favorite: Favorite) async throws {}
    func deleteFavorite(id: String) async throws {}
    func favoritesUpdates() -> AsyncStream<[Favorite]> { .just([]) }

    func deleteAllFavorites() async throws {
        if let deleteError { throw deleteError }
        log("deleteAllFavorites")
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}

private final class FakeTags: TagRepository {
    // MARK: - Public Variables

    var saveError: Error?

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func getAllTags() async throws -> [String] { [] }
    func addTag(_ name: String) async throws {}
    func deleteTag(_ name: String) async throws {}
    func tagUsage() async throws -> [TagUsage] { [] }
    func tagUsageUpdates() -> AsyncStream<[TagUsage]> { .just([]) }
    func renameTag(_ name: String, to newName: String) async throws {}
    func removeTag(_ name: String) async throws {}

    func saveAll(_ tags: [String]) async throws {
        if let saveError { throw saveError }
        log("saveTags \(tags)")
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}

private final class InMemoryUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    // MARK: - Public Methods

    func value<T>(forKey key: String) -> T? {
        values[key] as? T
    }

    func set<T>(
        _ value: T?,
        forKey key: String
    ) {
        values[key] = value
    }

    func remove(forKey key: String) {
        values.removeValue(forKey: key)
    }

    // MARK: - Private Variables

    private var values: [String: Any] = [:]
}
