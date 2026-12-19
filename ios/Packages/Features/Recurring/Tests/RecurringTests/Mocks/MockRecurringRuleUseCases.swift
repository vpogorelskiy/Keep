import AccountsApi
import Analytics
import CategoriesApi
import Combine
import CoreDomain
import Foundation
import RecurringApi
@testable import Recurring

// Fakes for the Recurring list and form view models.

final class MockObserveRecurringRulesUseCase: ObserveRecurringRulesUseCase, @unchecked Sendable {
    let subject = CurrentValueSubject<RecurringRuleList, Never>(.empty)

    func execute() -> AnyPublisher<RecurringRuleList, Never> {
        subject.eraseToAnyPublisher()
    }
}

final class MockDeleteRecurringRuleUseCase: DeleteRecurringRuleUseCase, @unchecked Sendable {
    var error: Error?
    private(set) var deletedIds: [String] = []

    func execute(id: String) async throws {
        if let error { throw error }
        deletedIds.append(id)
    }
}

final class MockSaveRecurringRuleUseCase: SaveRecurringRuleUseCase, @unchecked Sendable {
    var error: Error?
    private(set) var savedRules: [RecurringRule] = []

    func execute(rule: RecurringRule) async throws -> RecurringRule {
        if let error { throw error }
        savedRules.append(rule)
        return rule
    }
}

final class MockGetRecurringReminderUseCase: GetRecurringReminderUseCase, @unchecked Sendable {
    var reminder: RecurringReminder?
    var error: Error?

    func execute(ruleId: String) async throws -> RecurringReminder? {
        if let error { throw error }
        return reminder
    }
}

final class MockSaveRecurringReminderUseCase: SaveRecurringReminderUseCase, @unchecked Sendable {
    var error: Error?
    private(set) var savedReminders: [RecurringReminder] = []

    func execute(reminder: RecurringReminder) async throws {
        if let error { throw error }
        savedReminders.append(reminder)
    }
}

@MainActor
final class TestRecurringRulesDeps: RecurringRulesViewModelDeps {
    let observe = MockObserveRecurringRulesUseCase()
    let delete = MockDeleteRecurringRuleUseCase()
    let accounts = MockObserveAccountsUseCase()
    let categories = MockObserveCategoriesUseCase()
    let recorder = RecurringAnalyticsRecorder()
    let feedbackChannel = RecurringRulesFeedback()

    nonisolated var observeRecurringRulesUseCase: ObserveRecurringRulesUseCase { MainActor.assumeIsolated { observe } }
    nonisolated var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { MainActor.assumeIsolated { delete } }
    nonisolated var observeAccountsUseCase: ObserveAccountsUseCase { MainActor.assumeIsolated { accounts } }
    nonisolated var observeCategoriesUseCase: ObserveCategoriesUseCase { MainActor.assumeIsolated { categories } }
    nonisolated var analytics: any AnalyticsService { MainActor.assumeIsolated { recorder } }
    nonisolated var feedback: RecurringRulesFeedback { MainActor.assumeIsolated { feedbackChannel } }
}

@MainActor
final class TestRecurringRuleFormDeps: RecurringRuleFormViewModelDeps {
    let getRules = MockGetRecurringRulesUseCase()
    let save = MockSaveRecurringRuleUseCase()
    let delete = MockDeleteRecurringRuleUseCase()
    let getReminder = MockGetRecurringReminderUseCase()
    let saveReminder = MockSaveRecurringReminderUseCase()
    let accounts = MockObserveAccountsUseCase()
    let categories = MockObserveCategoriesUseCase()
    let runner = FakeRecurringOccurrencesRunner()
    let reminders = FakeRemindersScheduling()
    let recorder = RecurringAnalyticsRecorder()
    let feedbackChannel = RecurringRulesFeedback()
    var preferredAccount: String?

    nonisolated var getRecurringRulesUseCase: GetRecurringRulesUseCase { MainActor.assumeIsolated { getRules } }
    nonisolated var saveRecurringRuleUseCase: SaveRecurringRuleUseCase { MainActor.assumeIsolated { save } }
    nonisolated var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { MainActor.assumeIsolated { delete } }
    nonisolated var getRecurringReminderUseCase: GetRecurringReminderUseCase { MainActor.assumeIsolated { getReminder } }
    nonisolated var saveRecurringReminderUseCase: SaveRecurringReminderUseCase {
        MainActor.assumeIsolated { saveReminder }
    }
    nonisolated var observeAccountsUseCase: ObserveAccountsUseCase { MainActor.assumeIsolated { accounts } }
    nonisolated var observeCategoriesUseCase: ObserveCategoriesUseCase { MainActor.assumeIsolated { categories } }
    nonisolated var recurringOccurrences: any RecurringOccurrencesRunning { MainActor.assumeIsolated { runner } }
    nonisolated var recurringReminders: any RecurringRemindersScheduling { MainActor.assumeIsolated { reminders } }
    nonisolated var analytics: any AnalyticsService { MainActor.assumeIsolated { recorder } }
    nonisolated var feedback: RecurringRulesFeedback { MainActor.assumeIsolated { feedbackChannel } }
    nonisolated var preferredAccountId: String? { MainActor.assumeIsolated { preferredAccount } }
}

/// Fixed day and locale for the Recurring list and form tests: 17 Nov 2026, 12:00 UTC, en_GB.
enum RecurringUITestClock {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    static let locale = Locale(identifier: "en_GB")

    static var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 12)) ?? Date()
    }

    static func day(
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) -> CalendarDay {
        CalendarDay(year: year, month: month, day: day) ?? CalendarDay(now, in: calendar)
    }
}
