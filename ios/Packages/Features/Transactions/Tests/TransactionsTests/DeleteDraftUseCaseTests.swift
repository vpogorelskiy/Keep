import Analytics
import CoreDomain
import Foundation
@testable import Transactions
import TransactionsApi
import XCTest

/// Deleting a recurring draft is a skip; other drafts are deleted as before.
@MainActor
final class DeleteDraftUseCaseTests: XCTestCase {
    private var deps: RecurringTestDeps!
    private var sut: DeleteDraftUseCaseImpl!
    private let today = CalendarDay.day(2026, 11, 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = RecurringTestDeps()
        sut = DeleteDraftUseCaseImpl(deps: deps)
    }

    /// The skipped day isn't drafted again: the generator skips `skippedDates` (RecurringTests,
    /// `RecurringOccurrencesRunnerTests`).
    func testRecurringDraft_addsTheSkipThenDeletes() async throws {
        let rule = RecurringRule.rent(generateFrom: today)
        deps.rules.rules = [rule]
        let draft = recurringDraft(of: rule)
        deps.drafts.drafts = [draft]

        try await sut.execute(id: draft.id)

        XCTAssertEqual(deps.rules.rules.first?.skippedDates, [today])
        XCTAssertEqual(deps.drafts.deletedIds, [draft.id])
        XCTAssertEqual(deps.recorder.events.last, .recurringDraftSkipped)
    }

    func testRecurringDraft_skipFails_keepsTheDraftAndThrows() async {
        // A shared rule's draft: its automatic transaction wasn't valid, so it fell back to a draft.
        let rule = RecurringRule.rent(generateFrom: today, addAutomatically: true)
        deps.rules.rules = [rule]
        deps.drafts.drafts = [recurringDraft(of: rule)]
        deps.rules.skipError = NSError(domain: "document", code: 1)

        do {
            try await sut.execute(id: rule.occurrenceId(on: today))
            XCTFail("expected the skip to fail")
        } catch {}

        XCTAssertTrue(deps.drafts.deletedIds.isEmpty, "a draft deleted without its skip would come back")
        XCTAssertEqual(deps.recorder.errors.count, 1, "a failed skip is tracked")
        XCTAssertFalse(deps.recorder.events.contains(.recurringDraftSkipped))
    }

    func testRecurringDraftOfAGoneRule_isJustDeleted() async throws {
        let rule = RecurringRule.rent()
        deps.drafts.drafts = [recurringDraft(of: rule)]

        try await sut.execute(id: rule.occurrenceId(on: today))

        XCTAssertEqual(deps.drafts.deletedIds, [rule.occurrenceId(on: today)])
    }

    /// The split is saved under the draft's id (its parent), like a plain confirm, so the generator
    /// doesn't draft the day again (RecurringTests, `RecurringOccurrencesRunnerTests`).
    func testRecurringDraftConfirmedAsASplit_isRemovedWithoutASkipOrTheSkipEvent() async throws {
        let rule = RecurringRule.rent(generateFrom: today)
        deps.rules.rules = [rule]
        let draft = recurringDraft(of: rule)
        deps.drafts.drafts = [draft]

        try await sut.execute(confirmedDraftId: draft.id)

        XCTAssertEqual(deps.drafts.deletedIds, [draft.id])
        XCTAssertEqual(deps.rules.rules.first?.skippedDates, [], "a confirmed occurrence isn't a skip")
        XCTAssertFalse(deps.recorder.events.contains(.recurringDraftSkipped))
    }

    func testSiriDraft_isDeletedWithoutTouchingRules() async throws {
        deps.rules.rules = [.rent()]
        deps.drafts.drafts = [TransactionDraft(
            transaction: Transaction(id: "siri", type: .expense, fromAmount: 5, fromAccountId: "acc-1"),
            spokenText: "coffee"
        )]

        try await sut.execute(id: "siri")

        XCTAssertEqual(deps.drafts.deletedIds, ["siri"])
        XCTAssertEqual(deps.rules.rules.first?.skippedDates, [])
        XCTAssertTrue(deps.recorder.events.isEmpty)
    }
}

// MARK: - Private Methods

private extension DeleteDraftUseCaseTests {
    /// The draft the generator makes for `rule`'s occurrence today: the occurrence id, the rule's payment.
    func recurringDraft(of rule: RecurringRule) -> TransactionDraft {
        TransactionDraft(
            transaction: Transaction(
                id: rule.occurrenceId(on: today),
                type: .expense,
                fromAmount: 900,
                fromAccountId: rule.accountId ?? "",
                categoryId: rule.categoryId,
                isDraft: true
            ),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: rule.id, occurrenceDay: today)
        )
    }
}
