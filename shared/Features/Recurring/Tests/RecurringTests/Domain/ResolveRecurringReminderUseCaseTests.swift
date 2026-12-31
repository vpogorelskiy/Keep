import Analytics
import CoreDomain
import Foundation
import RecurringApi
import StorageApi
import TestSupport
import TransactionsApi
import XCTest
@testable import Recurring

/// What a tapped reminder opens, the same on both platforms.
@MainActor
final class ResolveRecurringReminderUseCaseTests: XCTestCase {
    private var deps: ResolveReminderTestDeps!
    private var sut: ResolveRecurringReminderUseCaseImpl!
    private let rule = RecurringRule.rent()
    private let day = CalendarDay.day(2026, 11, 16)

    private var reference: RecurrenceReference { RecurrenceReference(ruleId: rule.id, occurrenceDay: day) }
    private var occurrenceId: String { rule.occurrenceId(on: day) }

    override func setUp() async throws {
        try await super.setUp()
        deps = ResolveReminderTestDeps()
        deps.rules.rules = [rule]
        sut = ResolveRecurringReminderUseCaseImpl(deps: deps)
    }

    func testRunsTheGenerator_thenOpensTheDraftItMade() async {
        // The occurrence is created by the run the tap starts (a cold launch).
        deps.occurrences.onRun = { self.deps.drafts.ids = [self.occurrenceId] }

        let target = await sut.execute(reference: reference)

        XCTAssertEqual(target, .draft(id: occurrenceId))
        XCTAssertEqual(deps.occurrences.runNowCount, 1)
    }

    func testWithoutADraft_opensTheTransaction() async {
        deps.transactions.ids = [occurrenceId]

        let target = await sut.execute(reference: reference)

        XCTAssertEqual(target, .transaction(id: occurrenceId))
    }

    func testSkippedOccurrenceOrDeletedRule_isUnavailable_andNoError() async {
        let skipped = await sut.execute(reference: reference)
        let gone = await sut.execute(reference: RecurrenceReference(ruleId: "gone", occurrenceDay: day))

        XCTAssertEqual(skipped, .unavailable)
        XCTAssertEqual(gone, .unavailable)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testReadFailure_isUnavailable_andTracked() async {
        deps.rules.error = MockRepeatError.failed

        let target = await sut.execute(reference: reference)

        XCTAssertEqual(target, .unavailable)
        XCTAssertEqual(deps.recorder.errorMetadata.count, 1)
        XCTAssertEqual(deps.recorder.errorMetadata.first?["layer"], "domain")
        XCTAssertEqual(deps.recorder.errorMetadata.first?["entity_type"], "transaction")
        XCTAssertEqual(deps.recorder.errorMetadata.first?["operation"], "read")
    }

    func testCancelledRead_opensNothing_andTracksNoError() async {
        deps.rules.error = CancellationError()

        let target = await sut.execute(reference: reference)

        XCTAssertNil(target, "a cancelled tap shows no \"Couldn't open\" toast")
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testCancelledDuringTheRun_opensNothing() async {
        deps.drafts.ids = [occurrenceId]
        let sut: ResolveRecurringReminderUseCaseImpl = sut
        let reference = reference
        let resolving = Task { await sut.execute(reference: reference) }
        deps.occurrences.onRun = { resolving.cancel() }

        let target = await resolving.value

        XCTAssertNil(target)
    }

    func testUnavailableSpace_opensNothing_andDoesNotRunTheGenerator() async {
        deps.drafts.ids = [occurrenceId]
        deps.documentAvailability = .unavailable(.sharedFileUnreachable)

        let target = await sut.execute(reference: reference)

        XCTAssertNil(target)
        XCTAssertEqual(deps.occurrences.runNowCount, 0)
    }

    func testSpaceTurnsOutUnavailableDuringTheRun_opensNothing() async {
        deps.drafts.ids = [occurrenceId]
        // The run waited for the open, which failed.
        deps.occurrences.onRun = { self.deps.documentAvailability = .unavailable(.timedOut) }

        let target = await sut.execute(reference: reference)

        XCTAssertNil(target)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }
}

// MARK: - Fakes

@MainActor
private final class ResolveReminderTestDeps: ResolveRecurringReminderUseCaseImplDeps {
    let occurrences = FakeRecurringOccurrencesRunner()
    let rules = MockGetRecurringRulesUseCase()
    let drafts = StubGetDrafts()
    let transactions = StubGetTransactions()
    let recorder = RecurringAnalyticsRecorder()
    var documentAvailability: DocumentAvailability = .available

    var recurringOccurrences: any RecurringOccurrencesRunning { occurrences }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { rules }
    var getDraftsUseCase: GetDraftsUseCase { drafts }
    var getTransactionsUseCase: GetTransactionsUseCase { transactions }
    var analytics: any AnalyticsService { recorder }
}

private final class StubGetDrafts: GetDraftsUseCase {
    var ids: Set<String> = []

    func execute() async throws -> [TransactionDraft] { [] }

    func execute(id: String) async throws -> TransactionDraft? {
        guard ids.contains(id) else { return nil }
        let transaction = Transaction(id: id, type: .expense, fromAmount: 0, fromAccountId: "acc-1", isDraft: true)
        return TransactionDraft(transaction: transaction, spokenText: "")
    }
}

private final class StubGetTransactions: GetTransactionsUseCase {
    var ids: Set<String> = []

    func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] { [] }

    func execute(ids: [String]) async throws -> [Transaction] {
        ids.filter(self.ids.contains).map { Transaction(id: $0, type: .expense, fromAmount: 1, fromAccountId: "acc-1") }
    }
}
