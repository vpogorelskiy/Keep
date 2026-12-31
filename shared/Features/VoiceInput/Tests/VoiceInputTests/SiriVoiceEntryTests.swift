import Assets
import CoreDomain
import CoreUtilities
import Foundation
import TestSupport
import VoiceInput
import VoiceInputApi
import XCTest

@MainActor
final class SiriVoiceEntryTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    private var store: InMemoryDraftStore!
    private var creator: StubVoiceDraftCreator!
    private var notifier: RecordingDraftNotifier!
    private var analytics: OutcomeRecordingAnalytics!
    private var backgroundTasks: CountingBackgroundTasks!

    override func setUp() async throws {
        store = InMemoryDraftStore()
        creator = StubVoiceDraftCreator()
        notifier = RecordingDraftNotifier()
        analytics = OutcomeRecordingAnalytics()
        backgroundTasks = CountingBackgroundTasks()
    }

    // MARK: - Runner: answered in time

    func testRun_savedInTime_readsDraftBack_notifiesAndCompletesTheDraft() async throws {
        let answer = await makeRunner().run(text: " 20 on groceries ", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .saved(StubVoiceDraftCreator.summary))
        XCTAssertTrue(answer.text.contains(StubVoiceDraftCreator.summary.text))
        let draft = try XCTUnwrap(store.drafts.values.first)
        XCTAssertEqual(store.drafts.count, 1)
        XCTAssertFalse(draft.needsInterpretation)
        XCTAssertEqual(draft.spokenText, "20 on groceries")
        XCTAssertEqual(creator.madeIds, [draft.id])
        XCTAssertEqual(notifier.saved.map(\.draftId), [draft.id])
        XCTAssertEqual(notifier.saved.map(\.spokenText), ["20 on groceries"])
        XCTAssertEqual(analytics.outcomes, ["siri"])
        XCTAssertEqual(backgroundTasks.ended, 1)
    }

    func testRun_savesBareDraftBeforeInterpreting() async throws {
        creator.holds = true
        let runner = makeRunner(answerBudget: .milliseconds(20))

        _ = await runner.run(text: "20 on groceries", overrides: VoiceEntryOverrides(transactionType: .income))

        let bare = try XCTUnwrap(store.drafts.values.first)
        XCTAssertTrue(bare.needsInterpretation)
        XCTAssertEqual(bare.transaction.type, .income)
        XCTAssertEqual(bare.transaction.notes, Strings.VoiceInput.siriNote("20 on groceries"))
        creator.release()
        await waitUntil { self.store.drafts.values.first?.needsInterpretation == false }
    }

    func testRun_nothingSaid_answersNotSaved_savesNothing() async {
        let answer = await makeRunner().run(text: "  ", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .notSaved(.failed))
        XCTAssertTrue(store.drafts.isEmpty)
    }

    func testRun_draftCantBeStored_answersNotSaved() async {
        store.saveError = CocoaError(.fileWriteNoPermission)

        let answer = await makeRunner().run(text: "20 on groceries", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .notSaved(.failed))
        XCTAssertTrue(creator.madeIds.isEmpty)
    }

    func testRun_noAccount_answersNoAccount_deletesDraftAndNotifies() async {
        creator.error = VoiceTransactionDraftCreator.Error.noDefaultAccount

        let answer = await makeRunner().run(text: "20 on groceries", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .notSaved(.noAccount))
        XCTAssertTrue(store.drafts.isEmpty)
        XCTAssertEqual(notifier.notSaved.map(\.spokenText), ["20 on groceries"])
        XCTAssertEqual(analytics.outcomes, ["siri_not_saved"])
    }

    // MARK: - Runner: over budget

    func testRun_overBudget_acceptsThenFinishesInBackground() async {
        creator.holds = true

        let answer = await makeRunner(answerBudget: .milliseconds(20)).run(text: "20 on groceries", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .accepted(willNotify: true))
        XCTAssertEqual(answer.text, Strings.VoiceInput.siriAcceptedNotify)
        XCTAssertEqual(backgroundTasks.ended, 0, "the background task stays open while saving continues")

        creator.release()
        await waitUntil { self.backgroundTasks.ended == 1 }
        XCTAssertEqual(store.drafts.values.map(\.needsInterpretation), [false])
        XCTAssertEqual(notifier.saved.count, 1)
    }

    func testRun_overBudget_notificationsOff_saysDraftWillAppearInApp() async {
        creator.holds = true
        notifier.currentPermission = .denied

        let answer = await makeRunner(answerBudget: .milliseconds(20)).run(text: "20 on groceries", overrides: VoiceEntryOverrides())

        XCTAssertEqual(answer, .accepted(willNotify: false))
        XCTAssertEqual(answer.text, Strings.VoiceInput.siriAcceptedOpenApp)
        creator.release()
        await waitUntil { self.backgroundTasks.ended == 1 }
        XCTAssertEqual(store.drafts.values.map(\.needsInterpretation), [false])
    }

    // MARK: - Processor: retries

    func testProcessPending_fillsInLeftoverDraftsOnce() async throws {
        let first = try store.addBareDraft(text: "5 coffee")
        let processor = makeProcessor()

        await processor.processPending()
        await processor.processPending()

        XCTAssertEqual(creator.madeIds, [first.id])
        XCTAssertEqual(analytics.outcomes, ["siri_retry"])
        XCTAssertEqual(store.drafts[first.id]?.needsInterpretation, false)
    }

    func testProcess_sameDraftTwiceAtOnce_interpretsOnce() async throws {
        creator.holds = true
        let draft = try store.addBareDraft()
        let processor = makeProcessor()

        async let first = processor.process(draftId: draft.id, trigger: .siri)
        async let second = processor.process(draftId: draft.id, trigger: .retry)
        // The second call joins the first one's attempt, so only one interprets.
        await waitUntil { self.creator.waiterCount == 1 }
        creator.release()
        let outcomes = await [first, second]

        XCTAssertEqual(outcomes, [.saved(StubVoiceDraftCreator.summary), .saved(StubVoiceDraftCreator.summary)])
        XCTAssertEqual(creator.madeIds, [draft.id])
        XCTAssertEqual(notifier.saved.count, 1)
    }

    func testProcess_draftDeletedWhileInterpreting_isNotBroughtBack() async throws {
        let draft = try store.addBareDraft()
        creator.whileInterpreting = { [store] in store?.drafts[draft.id] = nil }

        let outcome = await makeProcessor().process(draftId: draft.id, trigger: .retry)

        XCTAssertEqual(outcome, .handledByUser)
        XCTAssertNil(store.drafts[draft.id], "the user's delete wins")
        XCTAssertTrue(notifier.saved.isEmpty)
        XCTAssertTrue(analytics.outcomes.isEmpty)
    }

    func testProcess_draftDeletedBeforeGivingUp_isNotAnnounced() async throws {
        let draft = try store.addBareDraft()
        creator.error = VoiceTransactionDraftCreator.Error.noDefaultAccount
        creator.whileInterpreting = { [store] in store?.drafts[draft.id] = nil }

        let outcome = await makeProcessor().process(draftId: draft.id, trigger: .retry)

        XCTAssertEqual(outcome, .handledByUser)
        XCTAssertTrue(notifier.notSaved.isEmpty)
    }

    func testProcessPending_overlappingPasses_runOnce() async throws {
        creator.holds = true
        let draft = try store.addBareDraft()
        let processor = makeProcessor()

        async let first: Void = processor.processPending()
        async let second: Void = processor.processPending()
        await waitUntil { self.creator.waiterCount == 1 }
        creator.release()
        _ = await (first, second)

        XCTAssertEqual(creator.madeIds, [draft.id])
        XCTAssertEqual(notifier.saved.count, 1)
        XCTAssertEqual(analytics.outcomes, ["siri_retry"])
    }

    func testProcess_completedDraft_isLeftAlone() async throws {
        var draft = try store.addBareDraft()
        draft.pendingInterpretation = nil
        store.drafts[draft.id] = draft

        let outcome = await makeProcessor().process(draftId: draft.id, trigger: .retry)

        XCTAssertEqual(outcome, .alreadyFilledIn)
        XCTAssertTrue(creator.madeIds.isEmpty)
        XCTAssertTrue(notifier.saved.isEmpty)
    }

    func testProcess_deletedDraft_isLeftAlone() async {
        let outcome = await makeProcessor().process(draftId: "gone", trigger: .retry)

        XCTAssertEqual(outcome, .handledByUser)
        XCTAssertTrue(creator.madeIds.isEmpty)
    }

    func testProcess_unreadableRequest_keepsDraftAsIs() async throws {
        var draft = try store.addBareDraft()
        draft.pendingInterpretation = Data("not json".utf8)
        store.drafts[draft.id] = draft

        let outcome = await makeProcessor().process(draftId: draft.id, trigger: .retry)

        XCTAssertEqual(outcome, .keptAsIs)
        XCTAssertEqual(store.drafts[draft.id]?.needsInterpretation, false)
        XCTAssertEqual(store.drafts[draft.id]?.transaction.notes, draft.transaction.notes)
    }

    func testProcess_keepsFailing_givesUpAfterLimitAndNotifies() async throws {
        creator.error = CocoaError(.fileWriteUnknown)
        let draft = try store.addBareDraft()
        let processor = makeProcessor(maximumFailedAttempts: 2)

        let firstOutcome = await processor.process(draftId: draft.id, trigger: .retry)
        XCTAssertEqual(firstOutcome, .pending)
        let stored = try XCTUnwrap(store.drafts[draft.id]?.pendingInterpretation)
        XCTAssertEqual(try SiriVoiceRequest.decoded(from: stored).failedAttempts, 1)

        let secondOutcome = await processor.process(draftId: draft.id, trigger: .retry)
        XCTAssertEqual(secondOutcome, .notSaved(.failed))
        XCTAssertNil(store.drafts[draft.id])
        XCTAssertEqual(notifier.notSaved.map(\.failure), [.failed])
    }

    func testRun_earlyReturn_endsTheBackgroundTask() async {
        _ = await makeRunner().run(text: "  ", overrides: VoiceEntryOverrides())

        XCTAssertEqual(backgroundTasks.begun, 1)
        XCTAssertEqual(backgroundTasks.ended, 1)
    }

    func testRun_retryPassGotThereFirst_stillCountsAsSiri() async throws {
        creator.holds = true
        let processor = makeProcessor()
        let draft = try store.addBareDraft()

        async let retry = processor.process(draftId: draft.id, trigger: .retry)
        await waitUntil { self.creator.waiterCount == 1 }
        async let siri = processor.process(draftId: draft.id, trigger: .siri)
        await waitUntil { processor.siriDraftIds.contains(draft.id) }
        creator.release()
        _ = await (retry, siri)

        XCTAssertEqual(analytics.outcomes, ["siri"])
    }

    func testProcessPending_readFails_doesNothing() async throws {
        try store.addBareDraft()
        store.readError = CocoaError(.fileReadUnknown)

        await makeProcessor().processPending()

        XCTAssertTrue(creator.madeIds.isEmpty)
        XCTAssertEqual(store.drafts.count, 1)
    }

    func testProcessPending_skipsCompletedDrafts() async throws {
        var done = try store.addBareDraft(text: "done")
        done.pendingInterpretation = nil
        store.drafts[done.id] = done
        let pending = try store.addBareDraft(text: "pending")

        await makeProcessor().processPending()

        XCTAssertEqual(creator.madeIds, [pending.id])
    }

    func testDraftNotificationUserInfo_roundTrips() {
        let userInfo = DraftNotification.userInfo(draftId: "d1")

        XCTAssertEqual(DraftNotification.draftId(from: userInfo), "d1")
        XCTAssertNil(DraftNotification.draftId(from: ["other": "x"]))
    }

    // MARK: - Request

    func testBareDraft_carriesTheRequestAndTheSiriNote() throws {
        let request = SiriVoiceRequest(
            text: " 5 coffee ",
            overrides: VoiceEntryOverrides(amount: 5, transactionType: .expense),
            localeIdentifier: "ru"
        )

        let draft = try request.bareDraft(id: "d1", now: Date(timeIntervalSince1970: 1))

        XCTAssertEqual(draft.id, "d1")
        XCTAssertEqual(draft.spokenText, "5 coffee")
        XCTAssertEqual(draft.transaction.notes, Strings.VoiceInput.siriNote("5 coffee"))
        XCTAssertTrue(draft.transaction.isDraft)
        XCTAssertEqual(try SiriVoiceRequest.decoded(from: try XCTUnwrap(draft.pendingInterpretation)), request)
    }
}

// MARK: - Private Methods

private extension SiriVoiceEntryTests {
    func makeProcessor(maximumFailedAttempts: Int = 5) -> SiriVoiceEntryProcessor {
        SiriVoiceEntryProcessor(
            deps: StubProcessorDeps(
                store: store,
                voiceDraftCreator: creator,
                draftNotifier: notifier,
                analyticsService: analytics
            ),
            limits: .init(maximumFailedAttempts: maximumFailedAttempts)
        )
    }

    /// `creator.holds` stalls the processor: the saving that the answer budget races.
    func makeRunner(answerBudget: Duration = .seconds(5)) -> SiriVoiceEntryRunner {
        SiriVoiceEntryRunner(
            deps: StubRunnerDeps(
                store: store,
                siriVoiceEntryProcessor: makeProcessor(),
                draftNotificationAuthorization: notifier,
                backgroundTaskExtender: backgroundTasks
            ),
            answerBudget: answerBudget
        )
    }
}
