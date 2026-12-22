import CoreDomain
import Foundation
@testable import SQLiteStore
import TestSupport
import XCTest

/// Reminder settings are this device's own, per rule id.
@MainActor
final class RecurringReminderRepositorySQLiteImplTests: XCTestCase {
    private var sut: RecurringReminderRepositorySQLiteImpl!

    override func setUp() async throws {
        sut = RecurringReminderRepositorySQLiteImpl(store: try LocalStore.inMemory())
    }

    func testSave_thenRead_andReplace() async throws {
        let reminder = RecurringReminder(ruleId: "r1", isEnabled: true)
        try await sut.saveReminder(reminder)

        let stored = try await sut.getReminder(ruleId: "r1")
        XCTAssertEqual(stored, reminder)
        XCTAssertEqual(stored?.timeOfDayMinutes, 540, "9:00 by default")

        try await sut.saveReminder(RecurringReminder(ruleId: "r1", isEnabled: false, timeOfDayMinutes: 1_200))
        let replaced = try await sut.getReminders()
        XCTAssertEqual(replaced, [RecurringReminder(ruleId: "r1", isEnabled: false, timeOfDayMinutes: 1_200)])
    }

    func testDelete_andDeleteAll() async throws {
        try await sut.saveReminder(RecurringReminder(ruleId: "b", isEnabled: true))
        try await sut.saveReminder(RecurringReminder(ruleId: "a", isEnabled: true))

        try await sut.deleteReminder(ruleId: "b")
        let afterDelete = try await sut.getReminders().map(\.ruleId)
        let missing = try await sut.getReminder(ruleId: "b")
        XCTAssertEqual(afterDelete, ["a"])
        XCTAssertNil(missing)

        try await sut.deleteAllReminders()
        let afterDeleteAll = try await sut.getReminders()
        XCTAssertTrue(afterDeleteAll.isEmpty)
    }

    func testPublisher_emitsAfterChanges() async throws {
        var received: [[String]] = []
        let subscription = sut.remindersPublisher.sink { received.append($0.map(\.ruleId)) }
        defer { subscription.cancel() }

        try await sut.saveReminder(RecurringReminder(ruleId: "b", isEnabled: true))
        try await sut.saveReminder(RecurringReminder(ruleId: "a", isEnabled: false))

        await waitUntil { received.last == ["a", "b"] }
    }
}
