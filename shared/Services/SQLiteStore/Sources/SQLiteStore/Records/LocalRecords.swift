import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// A row of the local-only `tag` table: a tag created on this device that no transaction may use yet.
struct TagRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "tag"

    var name: String
    var createdAt: Int64

    enum Columns {
        static let name = Column("name")
        static let createdAt = Column("createdAt")
    }
}

// MARK: - FetchableRecord

extension TagRecord: FetchableRecord {
    init(row: Row) throws {
        name = row[Columns.name]
        createdAt = row[Columns.createdAt]
    }
}

// MARK: - PersistableRecord

extension TagRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.name] = name
        container[Columns.createdAt] = createdAt
    }
}

/// A row of the local-only `draft` table (ADR 0037). The transaction is a `DraftTransactionSnapshot`
/// in JSON, lenient to later `Transaction` changes. A recurring rule's draft also has the rule's id
/// and the occurrence's day; both are NULL for a Siri draft. An Apple Pay draft has the Wallet
/// merchant and card (v3), NULL for the others.
struct DraftRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "draft"

    var id: String
    var transactionData: Data
    var spokenText: String
    var pendingInterpretation: Data?
    var createdAt: Int64
    var recurringRuleId: String?
    /// `yyyy-MM-dd`.
    var occurrenceDay: String?
    /// Apple Pay drafts only (v3); NULL for the others.
    var walletMerchant: String?
    var walletCard: String?

    enum Columns {
        static let id = Column("id")
        static let transactionData = Column("transactionData")
        static let spokenText = Column("spokenText")
        static let pendingInterpretation = Column("pendingInterpretation")
        static let createdAt = Column("createdAt")
        static let recurringRuleId = Column("recurringRuleId")
        static let occurrenceDay = Column("occurrenceDay")
        static let walletMerchant = Column("walletMerchant")
        static let walletCard = Column("walletCard")
    }

    /// A row with only one of the recurrence columns, or a day that doesn't parse.
    struct UnreadableRecurrence: Error, Equatable {
        let ruleId: String?
        let day: String?
    }

    // MARK: - Public Methods

    static func from(_ draft: TransactionDraft) throws -> DraftRecord {
        DraftRecord(
            id: draft.id,
            transactionData: try JSONEncoder().encode(DraftTransactionSnapshot(draft.transaction)),
            spokenText: draft.spokenText,
            pendingInterpretation: draft.pendingInterpretation,
            createdAt: StoredValue.milliseconds(draft.createdAt),
            recurringRuleId: draft.recurrence?.ruleId,
            occurrenceDay: draft.recurrence?.occurrenceDay.stringValue,
            walletMerchant: draft.walletMerchant,
            walletCard: draft.walletCard
        )
    }

    func toDomain() throws -> TransactionDraft {
        let created = StoredValue.date(milliseconds: createdAt)
        let snapshot = try JSONDecoder().decode(DraftTransactionSnapshot.self, from: transactionData)
        return TransactionDraft(
            transaction: snapshot.transaction(fallbackDate: created),
            spokenText: spokenText,
            pendingInterpretation: pendingInterpretation,
            recurrence: try recurrence(),
            walletMerchant: walletMerchant,
            walletCard: walletCard,
            createdAt: created
        )
    }

    /// - Throws: `UnreadableRecurrence` for a half-set reference or a bad day.
    func recurrence() throws -> RecurrenceReference? {
        switch (recurringRuleId, occurrenceDay) {
        case (nil, nil):
            return nil
        case let (ruleId?, dayString?):
            guard let day = CalendarDay(string: dayString) else {
                throw UnreadableRecurrence(ruleId: ruleId, day: dayString)
            }
            return RecurrenceReference(ruleId: ruleId, occurrenceDay: day)
        default:
            throw UnreadableRecurrence(ruleId: recurringRuleId, day: occurrenceDay)
        }
    }
}

// MARK: - FetchableRecord

extension DraftRecord: FetchableRecord {
    init(row: Row) throws {
        id = row[Columns.id]
        transactionData = row[Columns.transactionData]
        spokenText = row[Columns.spokenText]
        pendingInterpretation = row[Columns.pendingInterpretation]
        createdAt = row[Columns.createdAt]
        recurringRuleId = row[Columns.recurringRuleId]
        occurrenceDay = row[Columns.occurrenceDay]
        walletMerchant = row[Columns.walletMerchant]
        walletCard = row[Columns.walletCard]
    }
}

// MARK: - PersistableRecord

extension DraftRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.id] = id
        container[Columns.transactionData] = transactionData
        container[Columns.spokenText] = spokenText
        container[Columns.pendingInterpretation] = pendingInterpretation
        container[Columns.createdAt] = createdAt
        container[Columns.recurringRuleId] = recurringRuleId
        container[Columns.occurrenceDay] = occurrenceDay
        container[Columns.walletMerchant] = walletMerchant
        container[Columns.walletCard] = walletCard
    }
}

/// A row of the local-only `recurring_reminder` table: this device's reminder settings for a rule.
struct RecurringReminderRecord: Equatable {
    // MARK: - Public Variables

    static let databaseTableName = "recurring_reminder"

    var ruleId: String
    var isEnabled: Bool
    var timeMinutes: Int

    enum Columns {
        static let ruleId = Column("ruleId")
        static let isEnabled = Column("isEnabled")
        static let timeMinutes = Column("timeMinutes")
    }

    // MARK: - Public Methods

    static func from(_ reminder: RecurringReminder) -> RecurringReminderRecord {
        RecurringReminderRecord(ruleId: reminder.ruleId, isEnabled: reminder.isEnabled, timeMinutes: reminder.timeOfDayMinutes)
    }

    /// A time outside 0:00...23:59 (a damaged row) is clamped by `RecurringReminder` and logged.
    func toDomain() -> RecurringReminder {
        if !RecurringReminder.validTimeOfDayMinutes.contains(timeMinutes) {
            Logger.shared.warning("[RecurringReminderRecord] Reminder of rule \(ruleId) has time \(timeMinutes) minutes, outside a day; clamped")
        }
        return RecurringReminder(ruleId: ruleId, isEnabled: isEnabled, timeOfDayMinutes: timeMinutes)
    }
}

// MARK: - FetchableRecord

extension RecurringReminderRecord: FetchableRecord {
    init(row: Row) throws {
        ruleId = row[Columns.ruleId]
        isEnabled = row[Columns.isEnabled]
        timeMinutes = row[Columns.timeMinutes]
    }
}

// MARK: - PersistableRecord

extension RecurringReminderRecord: PersistableRecord {
    func encode(to container: inout PersistenceContainer) throws {
        container[Columns.ruleId] = ruleId
        container[Columns.isEnabled] = isEnabled
        container[Columns.timeMinutes] = timeMinutes
    }
}
