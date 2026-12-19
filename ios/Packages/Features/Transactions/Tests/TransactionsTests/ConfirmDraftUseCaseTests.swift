import Analytics
import Combine
import CoreDomain
import Foundation
@testable import Transactions
import TransactionsApi
import XCTest

/// Confirming a draft must be safe to repeat: the same id is never created twice (ADR 0037).
@MainActor
final class ConfirmDraftUseCaseTests: XCTestCase {
    private var getTransactions: MockGetTransactionsUseCase!
    private var createTransaction: MockCreateTransactionUseCase!
    private var updateTransaction: MockUpdateTransactionUseCase!
    private var drafts: RecordingDraftRepository!
    private var rules: FakeRecurringRuleRepository!
    private var recorder: RecurringAnalyticsRecorder!
    private var deps: Deps!
    private var sut: ConfirmDraftUseCaseImpl!

    override func setUp() async throws {
        getTransactions = MockGetTransactionsUseCase()
        createTransaction = MockCreateTransactionUseCase()
        updateTransaction = MockUpdateTransactionUseCase()
        drafts = RecordingDraftRepository()
        rules = FakeRecurringRuleRepository()
        recorder = RecurringAnalyticsRecorder()
        deps = Deps(
            getTransactionsUseCase: getTransactions,
            createTransactionUseCase: createTransaction,
            updateTransactionUseCase: updateTransaction,
            draftRepository: drafts,
            recurringRuleRepository: rules,
            analytics: recorder
        )
        sut = ConfirmDraftUseCaseImpl(deps: deps)
    }

    func testNewDraft_CreatesTheTransaction_ThenDeletesTheDraft() async throws {
        try await sut.execute(transaction: draft())

        XCTAssertEqual(createTransaction.createdTransactions.map(\.id), ["d1"])
        XCTAssertEqual(createTransaction.createdTransactions.first?.isDraft, false)
        XCTAssertTrue(updateTransaction.updatedTransactions.isEmpty)
        XCTAssertEqual(drafts.deletedIds, ["d1"])
    }

    func testTransactionAlreadyExists_UpdatesInsteadOfCreatingAgain() async throws {
        getTransactions.transactionsToReturn = [draft(amount: 10)]

        try await sut.execute(transaction: draft(amount: 12))

        XCTAssertTrue(createTransaction.createdTransactions.isEmpty, "a second create would count it twice")
        XCTAssertEqual(updateTransaction.updatedTransactions.map(\.fromAmount), [12])
        XCTAssertEqual(drafts.deletedIds, ["d1"])
    }

    func testDraftDeleteFails_ConfirmStillSucceeds() async throws {
        drafts.deleteError = NSError(domain: "store", code: 1)

        try await sut.execute(transaction: draft())

        XCTAssertEqual(createTransaction.createdTransactions.count, 1)
    }

    func testCreateFails_KeepsTheDraft() async {
        createTransaction.error = NSError(domain: "validation", code: 1)

        do {
            try await sut.execute(transaction: draft())
            XCTFail("expected the create to fail")
        } catch {}

        XCTAssertTrue(drafts.deletedIds.isEmpty)
    }

    // MARK: - An id deleted before

    func testRecurringDraftIdDeletedBefore_SavesUnderANewId_AndSkipsTheDay() async throws {
        let unwrappedDay = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        rules.rules = [RecurringRule.rent(id: "rule-1")]
        drafts.stored = ["d1": recurringDraft(ruleId: "rule-1", day: unwrappedDay)]
        deps.tombstones = ["d1"]

        try await sut.execute(transaction: draft())

        let saved = try XCTUnwrap(createTransaction.createdTransactions.first)
        XCTAssertNotEqual(saved.id, "d1", "the document would silently refuse the deleted id")
        XCTAssertFalse(saved.isDraft)
        XCTAssertEqual(saved.fromAmount, 5)
        XCTAssertEqual(rules.rules.first?.skippedDates, [unwrappedDay])
        XCTAssertEqual(drafts.deletedIds, ["d1"])
    }

    func testDraftIdNotDeleted_KeepsItsId_AndSkipsNothing() async throws {
        rules.rules = [RecurringRule.rent(id: "rule-1")]

        let id = try await sut.transactionId(confirmingDraftId: "d1")

        XCTAssertEqual(id, "d1")
        XCTAssertEqual(rules.rules.first?.skippedDates, [])
    }

    func testRecurringDraftIdDeletedBefore_CreateFails_LeavesTheDayUnskipped_AndTheDraft() async throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        rules.rules = [RecurringRule.rent(id: "rule-1")]
        drafts.stored = ["d1": recurringDraft(ruleId: "rule-1", day: day)]
        deps.tombstones = ["d1"]
        createTransaction.error = NSError(domain: "validation", code: 1)

        do {
            try await sut.execute(transaction: draft())
            XCTFail("expected the create to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "validation")
        }

        XCTAssertEqual(rules.rules.first?.skippedDates, [], "nothing is skipped before the save succeeds")
        XCTAssertTrue(drafts.deletedIds.isEmpty)
    }

    func testTransactionId_ChangesNothing_RecordConfirmationSkipsTheDay() async throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        rules.rules = [RecurringRule.rent(id: "rule-1")]
        drafts.stored = ["d1": recurringDraft(ruleId: "rule-1", day: day)]
        deps.tombstones = ["d1"]

        let id = try await sut.transactionId(confirmingDraftId: "d1")
        XCTAssertNotEqual(id, "d1")
        XCTAssertEqual(rules.rules.first?.skippedDates, [], "looking up the id skips nothing")

        await sut.recordConfirmation(ofDraftId: "d1", savedAs: id)
        XCTAssertEqual(rules.rules.first?.skippedDates, [day])
    }

    func testRecordConfirmation_UnderTheDraftsOwnId_SkipsNothing() async throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        rules.rules = [RecurringRule.rent(id: "rule-1")]
        drafts.stored = ["d1": recurringDraft(ruleId: "rule-1", day: day)]

        await sut.recordConfirmation(ofDraftId: "d1", savedAs: "d1")

        XCTAssertEqual(rules.rules.first?.skippedDates, [])
    }

    func testSiriDraftIdDeletedBefore_GetsANewId_WithoutASkip() async throws {
        drafts.stored = ["d1": TransactionDraft(transaction: draft(), spokenText: "coffee")]
        deps.tombstones = ["d1"]

        let id = try await sut.transactionId(confirmingDraftId: "d1")

        XCTAssertNotEqual(id, "d1")
        XCTAssertTrue(recorder.errors.isEmpty)
    }

    func testSkipFails_StillConfirmsUnderTheNewId_AndTracksIt() async throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        rules.rules = [RecurringRule.rent(id: "rule-1")]
        rules.skipError = NSError(domain: "store", code: 2)
        drafts.stored = ["d1": recurringDraft(ruleId: "rule-1", day: day)]
        deps.tombstones = ["d1"]

        try await sut.execute(transaction: draft())

        XCTAssertNotEqual(createTransaction.createdTransactions.first?.id, "d1")
        XCTAssertEqual(recorder.errors.count, 1)
    }

    func testTombstoneCheckFails_Throws_AndKeepsTheDraft() async {
        deps.deletedCheckError = NSError(domain: "document", code: 1)

        do {
            try await sut.execute(transaction: draft())
            XCTFail("expected the check to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }

        XCTAssertTrue(createTransaction.createdTransactions.isEmpty)
        XCTAssertTrue(drafts.deletedIds.isEmpty)
    }
}

// MARK: - Private Methods

private extension ConfirmDraftUseCaseTests {
    func draft(amount: Amount = 5) -> Transaction {
        Transaction(id: "d1", type: .expense, fromAmount: amount, fromAccountId: "card", isDraft: true)
    }

    func recurringDraft(
        ruleId: String,
        day: CalendarDay
    ) -> TransactionDraft {
        TransactionDraft(
            transaction: draft(),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: ruleId, occurrenceDay: day)
        )
    }
}

// MARK: - Fakes

private final class Deps: ConfirmDraftUseCaseImplDeps {
    let getTransactionsUseCase: GetTransactionsUseCase
    let createTransactionUseCase: CreateTransactionUseCase
    let updateTransactionUseCase: UpdateTransactionUseCase
    let draftRepository: DraftRepository
    let recurringRuleRepository: RecurringRuleRepository
    let analytics: any AnalyticsService
    /// Ids deleted in the document.
    var tombstones: Set<String> = []
    var deletedCheckError: Error?

    init(
        getTransactionsUseCase: GetTransactionsUseCase,
        createTransactionUseCase: CreateTransactionUseCase,
        updateTransactionUseCase: UpdateTransactionUseCase,
        draftRepository: DraftRepository,
        recurringRuleRepository: RecurringRuleRepository,
        analytics: any AnalyticsService
    ) {
        self.getTransactionsUseCase = getTransactionsUseCase
        self.createTransactionUseCase = createTransactionUseCase
        self.updateTransactionUseCase = updateTransactionUseCase
        self.draftRepository = draftRepository
        self.recurringRuleRepository = recurringRuleRepository
        self.analytics = analytics
    }

    func isTransactionDeleted(id: String) async throws -> Bool {
        if let deletedCheckError { throw deletedCheckError }
        return tombstones.contains(id)
    }
}

private final class RecordingDraftRepository: DraftRepository {
    var deleteError: Error?
    var stored: [String: TransactionDraft] = [:]
    private(set) var deletedIds: [String] = []

    var draftsPublisher: AnyPublisher<[TransactionDraft], Never> { Just([]).eraseToAnyPublisher() }
    func getDrafts() async throws -> [TransactionDraft] { Array(stored.values) }
    func getDraft(id: String) async throws -> TransactionDraft? { stored[id] }
    func saveDraft(_ draft: TransactionDraft) async throws {}
    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool { false }
    func deleteAllDrafts() async throws {}
    func deleteDrafts(recurringRuleId: String) async throws {}

    func deleteDraft(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
    }
}
