import Analytics
import Combine
import CoreDomain
import Foundation
import RecurringApi
import StorageApi
import TransactionsApi
@testable import Transactions

// In-memory stand-ins for the tests of recurring drafts: skip on delete, confirm. The
// generator's and rule use cases' fakes are in RecurringTests.

/// Rules of both scopes, like `RecurringRuleRepositorySQLiteImpl` without the document.
final class FakeRecurringRuleRepository: RecurringRuleRepository {
    var rules: [RecurringRule] = []
    var saveError: Error?
    var deleteError: Error?
    var skipError: Error?
    var readError: Error?
    /// Runs after `getRules` took its snapshot: stands in for work another task does meanwhile.
    var afterRead: (() -> Void)?
    /// Ids reported as left in both tables by an interrupted move.
    var leftoverPrivateCopies: [String] = []
    private(set) var savedRules: [RecurringRule] = []
    private(set) var deletedIds: [String] = []
    let subject = CurrentValueSubject<[RecurringRule], Never>([])

    var rulesPublisher: AnyPublisher<[RecurringRule], Never> { subject.eraseToAnyPublisher() }

    func getRules() async throws -> [RecurringRule] {
        if let readError { throw readError }
        let snapshot = rules
        afterRead?()
        return snapshot
    }
    func getRule(id: String) async throws -> RecurringRule? { rules.first { $0.id == id } }

    func saveRule(_ rule: RecurringRule) async throws {
        if let saveError { throw saveError }
        try rule.validate()
        savedRules.append(rule)
        rules.removeAll { $0.id == rule.id }
        rules.append(rule)
    }

    func deleteRule(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
        rules.removeAll { $0.id == id }
    }

    func addSkippedDay(
        _ day: CalendarDay,
        toRuleId id: String
    ) async throws {
        if let skipError { throw skipError }
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        rules[index].skippedDates.insert(day)
    }

    func deleteAllPrivateRules() async throws {
        rules.removeAll { $0.scope == .private }
    }

    func deleteLeftoverPrivateCopies() async throws -> [String] {
        let removed = leftoverPrivateCopies
        leftoverPrivateCopies = []
        return removed
    }
}

final class FakeDraftRepository: DraftRepository {
    var drafts: [TransactionDraft] = []
    var saveError: Error?
    var deleteError: Error?
    var deleteByRuleError: Error?
    /// Runs after `getDrafts` took its snapshot: stands in for work another task does meanwhile.
    var afterRead: (() -> Void)?
    private(set) var savedDrafts: [TransactionDraft] = []
    private(set) var deletedIds: [String] = []
    private(set) var deletedRuleIds: [String] = []

    var draftsPublisher: AnyPublisher<[TransactionDraft], Never> { Just(drafts).eraseToAnyPublisher() }

    func getDrafts() async throws -> [TransactionDraft] {
        let snapshot = drafts
        afterRead?()
        return snapshot
    }
    func getDraft(id: String) async throws -> TransactionDraft? { drafts.first { $0.id == id } }

    func saveDraft(_ draft: TransactionDraft) async throws {
        if let saveError { throw saveError }
        // Yield like a real store write, so overlapping runs would interleave here.
        await Task.yield()
        savedDrafts.append(draft)
        drafts.removeAll { $0.id == draft.id }
        drafts.append(draft)
    }

    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool { false }

    func deleteDraft(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
        drafts.removeAll { $0.id == id }
    }

    func deleteDrafts(recurringRuleId: String) async throws {
        if let deleteByRuleError { throw deleteByRuleError }
        deletedRuleIds.append(recurringRuleId)
        drafts.removeAll { $0.recurrence?.ruleId == recurringRuleId }
    }

    func deleteAllDrafts() async throws {
        drafts = []
    }
}

final class RecurringAnalyticsRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var events: [AnalyticsEvent] = []
    private(set) var errors: [Error] = []
    /// The metadata of each recorded error (layer, entity_type, operation), in order.
    private(set) var errorMetadata: [[String: String]] = []

    var eventNames: [String] { events.map(\.name) }

    func track(_ event: AnalyticsEvent) { events.append(event) }
    func recordError(_ error: Error, metadata: [String: String]) {
        errors.append(error)
        errorMetadata.append(metadata)
    }
    func setCollectionEnabled(_ enabled: Bool) {}
}

/// The dependencies of `DeleteDraftUseCaseImpl`, backed by the fakes above. The recurring use cases'
/// own fakes are in RecurringTests.
final class RecurringTestDeps: DeleteDraftUseCaseImplDeps {
    let rules = FakeRecurringRuleRepository()
    let drafts = FakeDraftRepository()
    let recorder = RecurringAnalyticsRecorder()

    var recurringRuleRepository: RecurringRuleRepository { rules }
    var draftRepository: DraftRepository { drafts }
    var analytics: any AnalyticsService { recorder }
}

extension CalendarDay {
    static func day(
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) -> CalendarDay {
        guard let value = CalendarDay(year: year, month: month, day: day) else {
            preconditionFailure("not a day: \(year)-\(month)-\(day)")
        }
        return value
    }
}

extension RecurringRule {
    /// A monthly rent rule: 900.00 from acc-1 in cat-1, from 16 Jan 2026. `scope` defaults to the one
    /// Create as gives: shared for `addAutomatically`, else private.
    static func rent(
        id: String = "rule-1",
        scope: RecurringRule.Scope? = nil,
        accountId: String? = "acc-1",
        categoryId: String = "cat-1",
        amount: Amount? = Amount(rawValue: 9_000_000),
        frequency: RecurrenceFrequency = .monthly,
        startDate: CalendarDay = .day(2026, 1, 16),
        endDate: CalendarDay? = nil,
        generateFrom: CalendarDay? = nil,
        addAutomatically: Bool = false,
        skippedDates: Set<CalendarDay> = []
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope ?? RecurringRuleScopePolicy.scope(addAutomatically: addAutomatically),
            type: .expense,
            amount: amount,
            accountId: accountId,
            categoryId: categoryId,
            description: "Rent",
            tags: ["home"],
            createdBy: "Ben",
            frequency: frequency,
            startDate: startDate,
            endDate: endDate,
            generateFrom: generateFrom,
            addAutomatically: addAutomatically,
            skippedDates: skippedDates,
            createdAt: Date(timeIntervalSince1970: 1_768_557_600),
            updatedAt: Date(timeIntervalSince1970: 1_768_557_600)
        )
    }
}
