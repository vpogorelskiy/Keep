import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import SharedAccess
import StorageApi
import TestSupport

/// What opening a file or a copy uses, each recording into one log.
@MainActor
final class ReplaceDataTestDeps: @preconcurrency OpenSharedFileUseCaseImplDeps, @preconcurrency OpenSpaceCopyUseCaseImplDeps {
    // MARK: - Public Variables

    let sharing: FakeSharing
    let recovery: FakeRecovery
    let drafts: FakeDrafts
    let rules: FakeRecurringRules
    let reminders: FakeReminders
    let favorites: FakeFavorites
    let tags: FakeTags
    let recorder = ErrorRecorder()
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

    init(log: @escaping (String) -> Void) {
        sharing = FakeSharing(log: log)
        recovery = FakeRecovery(log: log)
        drafts = FakeDrafts(log: log)
        rules = FakeRecurringRules(log: log)
        reminders = FakeReminders(log: log)
        favorites = FakeFavorites(log: log)
        tags = FakeTags(log: log)
    }
}

final class ErrorRecorder: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var metadata: [[String: String]] = []
    private(set) var events: [AnalyticsEvent] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        self.metadata.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

final class FakeDrafts: DraftRepository {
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

final class FakeRecurringRules: RecurringRuleRepository {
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

final class FakeReminders: RecurringReminderRepository {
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

final class FakeFavorites: FavoriteRepository {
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

final class FakeTags: TagRepository {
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

final class InMemoryUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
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
