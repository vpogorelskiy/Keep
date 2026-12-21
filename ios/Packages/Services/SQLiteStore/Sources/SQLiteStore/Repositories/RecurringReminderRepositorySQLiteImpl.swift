#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// Reminder settings per recurring rule, kept on this device only in the `recurring_reminder` table.
///
/// There is no `SyncWriteGate`: they are never in the document and rebuilds keep them.
public final class RecurringReminderRepositorySQLiteImpl: RecurringReminderRepository {
    // MARK: - Public Variables

    public var remindersPublisher: AnyPublisher<[RecurringReminder], Never> {
        reminders.publisher
    }

    // MARK: - Constructors

    public init(store: LocalStore) {
        self.store = store
        reminders = ObservedQuery(
            store: store,
            initial: [],
            tables: [RecurringReminderRecord.databaseTableName],
            fetch: Self.fetchReminders
        )
    }

    // MARK: - Public Methods

    public func getReminders() async throws -> [RecurringReminder] {
        try await store.writer.read(Self.fetchReminders)
    }

    public func getReminder(ruleId: String) async throws -> RecurringReminder? {
        try await store.writer.read { db in try RecurringReminderRecord.fetchOne(db, key: ruleId)?.toDomain() }
    }

    public func saveReminder(_ reminder: RecurringReminder) async throws {
        try await store.writer.write { db in try RecurringReminderRecord.from(reminder).upsert(db) }
        await reminders.reload()
    }

    public func deleteReminder(ruleId: String) async throws {
        _ = try await store.writer.write { db in try RecurringReminderRecord.deleteOne(db, key: ruleId) }
        await reminders.reload()
    }

    public func deleteAllReminders() async throws {
        let deleted = try await store.writer.write { db in try RecurringReminderRecord.deleteAll(db) }
        await reminders.reload()
        Logger.shared.info("[RecurringReminderRepository] Deleted \(deleted) reminder settings")
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let reminders: ObservedQuery<[RecurringReminder]>
}

// MARK: - Private Methods

private extension RecurringReminderRepositorySQLiteImpl {
    /// By rule id.
    @Sendable
    static func fetchReminders(_ db: Database) throws -> [RecurringReminder] {
        try RecurringReminderRecord.order(RecurringReminderRecord.Columns.ruleId).fetchAll(db).map { $0.toDomain() }
    }
}
