import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import TestSupport
@testable import Recurring

// Fakes for the Repeat parts of the transaction form and the Repeat sheet.

@MainActor
final class FakeRecurringOccurrencesRunner: RecurringOccurrencesRunning {
    private(set) var runNowCount = 0
    var report = RecurringOccurrencesReport()
    /// Runs during the generator run, such as creating the occurrence.
    var onRun: (() -> Void)?

    func runCompletions() -> AsyncStream<RecurringOccurrencesReport> { .finished() }

    func start() {}

    func runNow() async -> RecurringOccurrencesReport {
        runNowCount += 1
        onRun?()
        return report
    }
}

@MainActor
final class FakeRemindersScheduling: RecurringRemindersScheduling {
    /// What `permission()` reports.
    var currentPermission: RecurringReminderPermission = .notDetermined
    /// What the user answers to the system prompt.
    var answer: RecurringReminderPermission = .allowed
    private(set) var requestCount = 0
    /// Sends what `permissionUpdates()` streams.
    let permissionReads = EventBroadcast<RecurringReminderPermission>()

    func start() {}

    func rescheduleNow() async {}

    func permission() async -> RecurringReminderPermission {
        currentPermission
    }

    func permissionUpdates() -> AsyncStream<RecurringReminderPermission> {
        permissionReads.events()
    }

    func requestPermission() async -> RecurringReminderPermission {
        requestCount += 1
        currentPermission = answer
        return answer
    }
}

@MainActor
final class MockSaveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase {
    struct Call {
        let transaction: Transaction
        let settings: RepeatSettings
        let origin: RepeatOrigin
    }

    enum Outcome {
        case saved
        case ruleFailed
        case reminderFailed
    }

    var outcome: Outcome = .saved
    var transactionError: Error?
    /// The id the saved transaction gets (Add and Copy: the occurrence id); nil keeps the form's.
    var savedId: String?
    private(set) var calls: [Call] = []

    nonisolated func execute(
        transaction: Transaction,
        repeat settings: RepeatSettings,
        origin: RepeatOrigin
    ) async throws -> SaveTransactionWithRepeatResult {
        try await MainActor.run {
            try record(transaction: transaction, settings: settings, origin: origin)
        }
    }
}

// MARK: - Private Methods

private extension MockSaveTransactionWithRepeatUseCase {
    func record(
        transaction: Transaction,
        settings: RepeatSettings,
        origin: RepeatOrigin
    ) throws -> SaveTransactionWithRepeatResult {
        calls.append(Call(transaction: transaction, settings: settings, origin: origin))
        if let transactionError { throw transactionError }
        let saved = savedId.map { transaction.withId($0) } ?? transaction
        let rule = RecurringRule(
            scope: .private,
            type: .expense,
            amount: saved.fromAmount,
            accountId: saved.fromAccountId,
            categoryId: saved.categoryId ?? "cat-1",
            description: saved.description ?? "",
            frequency: settings.frequency,
            startDate: CalendarDay(saved.date, in: .current)
        )
        let repeatOutcome: RepeatSaveOutcome = switch outcome {
        case .saved: .saved(rule)
        case .ruleFailed: .ruleFailed(MockRepeatError.failed)
        case .reminderFailed: .reminderFailed(rule: rule, error: MockRepeatError.failed)
        }
        return SaveTransactionWithRepeatResult(transaction: saved, repeatOutcome: repeatOutcome)
    }
}

final class MockGetRecurringRulesUseCase: GetRecurringRulesUseCase {
    var rules: [RecurringRule] = []
    var error: Error?

    func execute() async throws -> RecurringRuleList {
        if let error { throw error }
        let items = rules.map { RecurringRuleListItem(rule: $0, status: .active, nextOccurrence: nil) }
        return RecurringRuleList(active: items, ended: [])
    }

    func execute(id: String) async throws -> RecurringRule? {
        if let error { throw error }
        return rules.first { $0.id == id }
    }
}

enum MockRepeatError: Error {
    case failed
}
