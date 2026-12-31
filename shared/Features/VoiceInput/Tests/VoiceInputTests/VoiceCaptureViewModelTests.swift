import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation
import Observation
import TagsApi
import TestSupport
@testable import VoiceInput
import VoiceInputApi
import XCTest

@MainActor
final class VoiceCaptureViewModelTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    // MARK: - Starting

    func testStart_records() async {
        let sut = makeSUT()

        await startAndWait(sut)

        XCTAssertEqual(sut.phase, .recording)
        XCTAssertEqual(speech.startCount, 1)
    }

    func testStart_twice_recordsOnce() async {
        let sut = makeSUT()

        await startAndWait(sut)
        await startAndWait(sut)

        XCTAssertEqual(speech.startCount, 1)
    }

    func testFirstUse_asksPermission_thenRecords() async {
        speech.authorization = .notDetermined
        speech.authorizationAfterRequest = .authorized
        let sut = makeSUT()

        await startAndWait(sut)

        await waitUntil { sut.phase == .recording }
        XCTAssertEqual(speech.requestCount, 1)
    }

    func testFirstUse_permissionRefused_showsPermissionState() async {
        speech.authorization = .notDetermined
        speech.authorizationAfterRequest = .denied
        let sut = makeSUT()

        await startAndWait(sut)

        await waitUntil { sut.phase == .unavailable(.permissionDenied) }
        XCTAssertEqual(speech.startCount, 0)
    }

    // MARK: - Done

    func testDone_opensPrefilledSheet() async {
        let sut = makeSUT(finalTranscript: "Coffee 4.50")
        await startAndWait(sut)

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.fromAmount, Amount(string: "4.50"))
        XCTAssertEqual(prefill.categoryId, "coffee")
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 4.50"))
        XCTAssertEqual(analytics.outcomes, [.sheet])
    }

    func testDone_asksForNotificationPermissionBeforeOpeningSheet() async {
        let notifier = RecordingDraftNotifier()
        speech.finalTranscript = "Coffee 5"
        var deps = StubDeps(speechRecognizer: speech, voiceInterpreter: RegexVoiceInterpreter(), analyticsService: analytics)
        deps.draftNotificationAuthorization = notifier
        let sut = VoiceCaptureViewModel(deps: deps)
        await startAndWait(sut)

        sut.done()

        _ = await openedPrefill(sut)
        XCTAssertEqual(notifier.fullRequests, 1)
    }

    func testNothingHeard_doesntAskForNotificationPermission() async {
        let notifier = RecordingDraftNotifier()
        var deps = StubDeps(speechRecognizer: speech, voiceInterpreter: RegexVoiceInterpreter(), analyticsService: analytics)
        deps.draftNotificationAuthorization = notifier
        let sut = VoiceCaptureViewModel(deps: deps)
        await startAndWait(sut)

        sut.done()

        await waitUntil { sut.phase == .noSpeech }
        XCTAssertEqual(notifier.fullRequests, 0)
    }

    func testDone_finalTranscriptEmpty_usesLastPartial() async {
        let sut = makeSUT(finalTranscript: "")
        await startAndWait(sut)
        speech.send(.transcript("Coffee 5"))
        await waitUntil { sut.transcript == "Coffee 5" }

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
    }

    func testDone_nothingHeard_showsDidntCatchThat() async {
        let sut = makeSUT(finalTranscript: "   ")
        await startAndWait(sut)

        sut.done()

        await waitUntil { sut.phase == .noSpeech }
        XCTAssertNil(sut.action)
        XCTAssertEqual(analytics.outcomes, [.noSpeech])
        XCTAssertEqual(analytics.failures, [])
    }

    func testDone_recognitionFailedWithNothingHeard_showsUnavailable() async {
        speech.finishError = .recognizerUnavailable
        let sut = makeSUT()
        await startAndWait(sut)

        sut.done()

        await waitUntil { sut.phase == .unavailable(.recognizerUnavailable) }
        XCTAssertEqual(analytics.outcomes, [.unavailable])
        XCTAssertEqual(analytics.failures, [.recognizerUnavailable])
        XCTAssertNil(sut.action)
    }

    func testDone_recognitionFailedAfterWords_keepsThem() async {
        speech.finishError = .recognition
        let sut = makeSUT()
        await startAndWait(sut)
        speech.send(.transcript("Coffee 5"))
        await waitUntil { sut.transcript == "Coffee 5" }

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
        XCTAssertEqual(analytics.failures, [])
    }

    func testTranscriptWithNothingRecognised_stillOpensSheet() async {
        let sut = makeSUT(finalTranscript: "hello there")
        await startAndWait(sut)

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("hello there"))
        XCTAssertNil(prefill.fromAmount)
    }

    /// The app's container builds a new recognizer on every read. Recording has to stay on the first.
    func testWholeCapture_usesOneRecognizer_evenIfDepsBuildANewOneEachTime() async {
        let deps = NewRecognizerOnEveryReadDeps(analyticsService: analytics)
        let sut = VoiceCaptureViewModel(deps: deps)
        await startAndWait(sut)

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
        XCTAssertEqual(deps.built.count, 1)
        XCTAssertEqual(deps.built.first?.startCount, 1)
        XCTAssertEqual(deps.built.first?.finishCount, 1)
    }

    // MARK: - Recognizer lifetime

    /// SwiftUI rebuilds the container view on every host re-render and keeps only the first view
    /// model; the ones the discarded builds make must stay cheap and build no recognizer.
    func testCreatedAndDiscarded_makesNoRecognizer() {
        let deps = NewRecognizerOnEveryReadDeps(analyticsService: analytics)

        _ = VoiceCaptureViewModel(deps: deps)

        XCTAssertTrue(deps.built.isEmpty)
    }

    /// Closing a sheet that never started recording must not build a recognizer just to cancel it.
    func testSheetDisappearedBeforeStart_makesNoRecognizer() {
        let deps = NewRecognizerOnEveryReadDeps(analyticsService: analytics)
        let sut = VoiceCaptureViewModel(deps: deps)

        sut.sheetDisappeared()

        XCTAssertTrue(deps.built.isEmpty)
    }

    // MARK: - Cancel

    func testCancelWhileRecording_discardsAndCloses() async {
        let sut = makeSUT()
        await startAndWait(sut)

        sut.cancel()

        XCTAssertEqual(sut.action, .close)
        XCTAssertEqual(speech.cancelCount, 1)
        XCTAssertEqual(speech.finishCount, 0)
        XCTAssertEqual(analytics.outcomes, [.cancelled])
    }

    func testSheetSwipedAway_stopsMicrophone() async {
        let sut = makeSUT()
        await startAndWait(sut)

        sut.sheetDisappeared()

        XCTAssertEqual(speech.cancelCount, 1)
        XCTAssertEqual(analytics.outcomes, [.cancelled])
    }

    func testSheetReplacedByResult_doesntCountAsCancelled() async {
        let sut = makeSUT(finalTranscript: "Coffee 5")
        await startAndWait(sut)
        sut.done()
        _ = await openedPrefill(sut)

        sut.sheetDisappeared()

        XCTAssertEqual(analytics.outcomes, [.sheet])
    }

    func testLeavingApp_discardsAndCloses() async {
        let sut = makeSUT()
        await startAndWait(sut)

        sut.appLeftForeground()

        XCTAssertEqual(sut.action, .close)
        XCTAssertEqual(speech.cancelCount, 1)
    }

    func testEventForLeavingApp_stopsTheRecordingAndCloses() async {
        let sut = makeSUT()
        await startAndWait(sut)
        let (events, continuation) = AsyncStream.makeStream(of: Void.self)
        let following = Task { await sut.follow(leavingTheApp: events) }

        continuation.yield()
        continuation.finish()
        await following.value

        XCTAssertEqual(sut.action, .close)
        XCTAssertEqual(speech.cancelCount, 1)
    }

    func testCancelOnFailureState_closesWithoutCountingAsCancelled() async {
        speech.startError = SpeechFailure.audio
        let sut = makeSUT()
        await startAndWait(sut)

        sut.cancel()

        XCTAssertEqual(sut.action, .close)
        XCTAssertEqual(analytics.outcomes, [.unavailable])
    }

    // MARK: - Understanding

    func testSlowUnderstanding_showsState_thenSheet() async {
        let interpreter = ControlledInterpreter()
        let sut = makeSUT(finalTranscript: "Coffee", interpreter: interpreter)
        await startAndWait(sut)

        sut.done()
        XCTAssertEqual(sut.phase, .stopping)
        await waitUntil(timeout: 2) { sut.phase == .understanding }

        interpreter.finish()
        _ = await openedPrefill(sut)
    }

    func testFastUnderstanding_neverShowsState() async {
        let sut = makeSUT(finalTranscript: "Coffee")
        let left = PhaseLog()
        recordLeftPhases(of: sut, in: left)
        await startAndWait(sut)

        sut.done()
        _ = await openedPrefill(sut)

        XCTAssertFalse(left.phases.isEmpty)
        XCTAssertFalse(left.phases.contains(.understanding))
        XCTAssertNotEqual(sut.phase, .understanding)
    }

    func testCancelWhileUnderstanding_opensNothing() async {
        let interpreter = ControlledInterpreter()
        let sut = makeSUT(finalTranscript: "Coffee", interpreter: interpreter)
        await startAndWait(sut)
        sut.done()
        await waitUntil { interpreter.isWaiting }

        sut.cancel()
        sut.consumeAction()
        interpreter.finish()
        // Nothing to wait for: give any stray task a moment, then check it changed nothing.
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertNil(sut.action)
    }

    func testCancelWhileStarting_neverRecords() async {
        speech.holdsStart = true
        let sut = makeSUT()
        sut.start()
        await waitUntil { self.speech.isStarting }

        sut.cancel()
        speech.releaseStart()
        // Nothing to wait for: give any stray task a moment, then check it changed nothing.
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(sut.action, .close)
    }

    func testCancelWhilePermissionPrompt_neverRecords() async {
        speech.authorization = .notDetermined
        speech.authorizationAfterRequest = .authorized
        speech.holdsAuthorization = true
        let sut = makeSUT()
        sut.start()
        await waitUntil { self.speech.isRequestingAuthorization }

        sut.cancel()
        speech.releaseAuthorization()
        // Nothing to wait for: give any stray task a moment, then check it changed nothing.
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(speech.startCount, 0)
    }

    func testClosing_leavesContentOnScreen() async {
        let sut = makeSUT()
        await startAndWait(sut)
        speech.send(.transcript("Coffee"))
        await waitUntil { sut.transcript == "Coffee" }

        sut.cancel()

        XCTAssertEqual(sut.phase, .recording)
        XCTAssertEqual(sut.transcript, "Coffee")
    }

    func testAfterClosing_nothingFurtherHappens() async {
        let sut = makeSUT()
        await startAndWait(sut)
        sut.cancel()
        sut.consumeAction()

        sut.done()
        sut.cancel()

        XCTAssertEqual(speech.finishCount, 0)
        XCTAssertNil(sut.action)
        XCTAssertEqual(analytics.outcomes, [.cancelled])
    }

    // MARK: - Recording limit

    func testRecordingLimit_finishesByItself() async {
        speech.finalTranscript = "Coffee 5"
        let sut = VoiceCaptureViewModel(
            deps: StubDeps(speechRecognizer: speech, voiceInterpreter: RegexVoiceInterpreter(), analyticsService: analytics),
            limits: .init(tick: .milliseconds(5), maximumTicks: 3)
        )
        sut.start()

        let prefill = await openedPrefill(sut)

        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
        XCTAssertEqual(speech.finishCount, 1)
    }

    func testElapsedTime_counts() async {
        let sut = VoiceCaptureViewModel(
            deps: StubDeps(speechRecognizer: speech, voiceInterpreter: RegexVoiceInterpreter(), analyticsService: analytics),
            limits: .init(tick: .milliseconds(5), maximumTicks: 1000)
        )
        sut.start()

        await waitUntil { sut.elapsedSeconds >= 2 }
    }

    // MARK: - Loading the user's data

    func testDataFailsToLoad_transcriptStillReachesSheet() async {
        speech.finalTranscript = "Coffee 5"
        let sut = VoiceCaptureViewModel(deps: FailingDataDeps(speechRecognizer: speech, analyticsService: analytics))
        await startAndWait(sut)

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
        XCTAssertNil(prefill.categoryId)
        XCTAssertNil(prefill.fromAccountId)
        XCTAssertEqual(prefill.tags, [])
        // Accounts, categories and the default account.
        XCTAssertEqual(analytics.errorLayers, ["presentation", "presentation", "presentation"])
    }

    func testNoAccountNamed_usesDefaultAccountWithoutOutliningIt() async {
        let sut = makeSUT(finalTranscript: "Coffee 5")
        await startAndWait(sut)

        sut.done()

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.fromAccountId, "card")
        guard case .voice(let filled) = prefill.source else {
            XCTFail("Expected a voice prefill")
            return
        }
        XCTAssertFalse(filled.contains(.account))
    }

    func testDoneIgnoredWhenNotRecording() {
        let sut = makeSUT()

        sut.done()

        XCTAssertEqual(sut.phase, .idle)
        XCTAssertEqual(speech.finishCount, 0)
    }

    // MARK: - Can't run

    func testPermissionDenied_showsPermissionState_noRecording() async {
        speech.authorization = .denied
        let sut = makeSUT()

        await startAndWait(sut)

        XCTAssertEqual(sut.phase, .unavailable(.permissionDenied))
        XCTAssertEqual(speech.startCount, 0)
        XCTAssertEqual(analytics.outcomes, [.unavailable])
        XCTAssertEqual(analytics.failures, [])
    }

    func testRecognizerCantStart_showsUnavailable() async {
        speech.startError = SpeechFailure.recognizerUnavailable
        let sut = makeSUT()

        await startAndWait(sut)

        XCTAssertEqual(sut.phase, .unavailable(.recognizerUnavailable))
        XCTAssertEqual(analytics.outcomes, [.unavailable])
        XCTAssertEqual(analytics.failures, [.recognizerUnavailable])
        XCTAssertEqual(analytics.errorLayers, ["presentation"])
    }

    func testStartCancelled_tracksNothing() async {
        speech.startError = CancellationError()
        let sut = makeSUT()

        sut.start()

        await waitUntil { self.speech.startAttempts == 1 }
        // Nothing to wait for: give a wrong state time to appear, then check it didn't.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(sut.phase, .idle)
        XCTAssertEqual(analytics.outcomes, [])
        XCTAssertEqual(analytics.errorLayers, [])
    }

    func testMicrophoneBusy_showsAudioState() async {
        speech.startError = SpeechFailure.audio
        let sut = makeSUT()

        await startAndWait(sut)

        XCTAssertEqual(sut.phase, .unavailable(.audio))
        XCTAssertEqual(analytics.failures, [.audio])
    }

    func testRecognitionFailsBeforeAnyWords_showsUnavailable() async {
        let sut = makeSUT()
        await startAndWait(sut)

        speech.send(.failed(.recognition))

        await waitUntil { sut.phase == .unavailable(.recognizerUnavailable) }
        XCTAssertEqual(analytics.outcomes, [.unavailable])
        XCTAssertEqual(analytics.failures, [.recognition])
    }

    func testRecognitionFailsAfterWords_keepsThem() async {
        let sut = makeSUT(finalTranscript: "")
        await startAndWait(sut)
        speech.send(.transcript("Coffee 5"))
        await waitUntil { sut.transcript == "Coffee 5" }

        speech.send(.failed(.recognition))

        let prefill = await openedPrefill(sut)
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 5"))
    }

    func testRetry_recordsAgain() async {
        speech.startError = SpeechFailure.audio
        let sut = makeSUT()
        await startAndWait(sut)
        speech.startError = nil

        sut.retry()

        await waitUntil { sut.phase == .recording }
    }

    // MARK: - Levels

    func testLevels_keepFixedLength_newestLast() async {
        let sut = makeSUT()
        let count = sut.levels.count
        await startAndWait(sut)

        speech.send(.level(0.7))

        await waitUntil { sut.levels.last == 0.7 }
        XCTAssertEqual(sut.levels.count, count)
    }

    // MARK: - Observation

    /// The sheet renders `phase` in its body; a change has to invalidate whoever reads it.
    func testPhaseChange_invalidatesAReader() async {
        let sut = makeSUT()
        let readerInvalidated = expectation(description: "a view reading the phase re-renders")
        withObservationTracking {
            _ = sut.phase
        } onChange: {
            readerInvalidated.fulfill()
        }

        await startAndWait(sut)

        await fulfillment(of: [readerInvalidated], timeout: 2)
    }

    // MARK: - Private Variables

    private let speech = MockSpeechRecognizer()
    private let analytics = RecordingAnalytics()
}

// MARK: - Private Methods

private extension VoiceCaptureViewModelTests {
    func makeSUT(
        finalTranscript: String = "",
        interpreter: any VoiceTransactionInterpreting = RegexVoiceInterpreter()
    ) -> VoiceCaptureViewModel {
        speech.finalTranscript = finalTranscript
        return VoiceCaptureViewModel(deps: StubDeps(
            speechRecognizer: speech,
            voiceInterpreter: interpreter,
            analyticsService: analytics
        ))
    }

    func startAndWait(_ sut: VoiceCaptureViewModel) async {
        sut.start()
        await waitUntil { sut.phase != .idle }
    }

    func openedPrefill(_ sut: VoiceCaptureViewModel) async -> AddTransactionPrefill {
        await waitUntil(timeout: 2) { sut.action != nil }
        guard case .openTransaction(let prefill) = sut.action else {
            XCTFail("No sheet opened")
            return AddTransactionPrefill()
        }
        return prefill
    }

    /// Records each phase as it is replaced: observation reports a change before the new value is set, so
    /// the phase `sut` ends in is not in the log.
    func recordLeftPhases(
        of sut: VoiceCaptureViewModel,
        in log: PhaseLog
    ) {
        withObservationTracking {
            _ = sut.phase
        } onChange: { [weak self, weak sut] in
            MainActor.assumeIsolated {
                guard let self, let sut else { return }
                log.phases.append(sut.phase)
                self.recordLeftPhases(of: sut, in: log)
            }
        }
    }
}

@MainActor
private final class PhaseLog {
    var phases: [VoiceCaptureViewModel.Phase] = []
}

// MARK: - Mocks

@MainActor
private final class MockSpeechRecognizer: SpeechRecognizing {
    var authorization: SpeechAuthorization = .authorized
    var authorizationAfterRequest: SpeechAuthorization = .authorized
    var startError: Error?
    var finishError: SpeechFailure?
    var startAttempts = 0
    var finalTranscript = ""
    var startCount = 0
    var finishCount = 0
    var cancelCount = 0
    var requestCount = 0
    var holdsStart = false
    var holdsAuthorization = false

    var isRequestingAuthorization: Bool {
        authorizationWaiter != nil
    }

    var isStarting: Bool {
        startWaiter != nil
    }

    private var continuation: AsyncStream<SpeechEvent>.Continuation?
    private var startWaiter: CheckedContinuation<Void, Never>?
    private var authorizationWaiter: CheckedContinuation<Void, Never>?

    func requestAuthorization() async -> SpeechAuthorization {
        requestCount += 1
        if holdsAuthorization {
            await withCheckedContinuation { authorizationWaiter = $0 }
        }
        authorization = authorizationAfterRequest
        return authorization
    }

    func start(locale: Locale) async throws -> AsyncStream<SpeechEvent> {
        startAttempts += 1
        if holdsStart {
            await withCheckedContinuation { startWaiter = $0 }
        }
        if let startError { throw startError }
        startCount += 1
        let (stream, continuation) = AsyncStream.makeStream(of: SpeechEvent.self)
        self.continuation = continuation
        return stream
    }

    func finish() async throws -> String {
        finishCount += 1
        if let finishError { throw finishError }
        return finalTranscript
    }

    func cancel() {
        cancelCount += 1
    }

    func releaseAuthorization() {
        authorizationWaiter?.resume()
        authorizationWaiter = nil
    }

    func releaseStart() {
        startWaiter?.resume()
        startWaiter = nil
    }

    func send(_ event: SpeechEvent) {
        continuation?.yield(event)
    }
}

/// Doesn't answer until told to.
private final class ControlledInterpreter: VoiceTransactionInterpreting, @unchecked Sendable {
    private let lock = NSLock()
    private var waiter: CheckedContinuation<Void, Never>?

    var isWaiting: Bool {
        lock.withLock { waiter != nil }
    }

    func finish() {
        let current = lock.withLock {
            let current = waiter
            waiter = nil
            return current
        }
        current?.resume()
    }

    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async -> VoiceTransactionInterpretation {
        await withCheckedContinuation { continuation in
            lock.withLock { waiter = continuation }
        }
        return RegexVoiceInterpreter().interpret(transcript, context: context, parser: .regex)
    }
}

private final class RecordingAnalytics: AnalyticsService, @unchecked Sendable {
    private(set) var outcomes: [AnalyticsVoiceOutcome] = []
    private(set) var failures: [SpeechFailure] = []
    /// The layer each error was tracked with.
    private(set) var errorLayers: [String?] = []

    func track(_ event: AnalyticsEvent) {
        guard event.name == "voice_input_finished",
              let raw = event.parameters["outcome"],
              let outcome = AnalyticsVoiceOutcome(rawValue: raw) else { return }
        outcomes.append(outcome)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        errorLayers.append(metadata["layer"])
        if let failure = error as? SpeechFailure { failures.append(failure) }
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

@MainActor
private struct StubDeps: VoiceCaptureViewModelDeps {
    let speechRecognizer: any SpeechRecognizing
    let voiceInterpreter: any VoiceTransactionInterpreting
    let analyticsService: any AnalyticsService
    let voiceRecognitionLocale = Locale(identifier: "en")
    let getAccountsUseCase: GetAccountsUseCase = StubAccounts()
    let getCategoriesUseCase: GetCategoriesUseCase = StubCategories()
    let getTagsUseCase: GetTagsUseCase = StubTags()
    let getDefaultAccountUseCase: GetDefaultAccountUseCase = StubDefaultAccount()
    var draftNotificationAuthorization: any NotificationAuthorizing = SilentDraftNotifier()
}

@MainActor
private final class NewRecognizerOnEveryReadDeps: VoiceCaptureViewModelDeps {
    private(set) var built: [MockSpeechRecognizer] = []

    var speechRecognizer: any SpeechRecognizing {
        let recognizer = MockSpeechRecognizer()
        recognizer.finalTranscript = "Coffee 5"
        built.append(recognizer)
        return recognizer
    }

    let voiceInterpreter: any VoiceTransactionInterpreting = RegexVoiceInterpreter()
    let analyticsService: any AnalyticsService
    let voiceRecognitionLocale = Locale(identifier: "en")
    let getAccountsUseCase: GetAccountsUseCase = StubAccounts()
    let getCategoriesUseCase: GetCategoriesUseCase = StubCategories()
    let getTagsUseCase: GetTagsUseCase = StubTags()
    let getDefaultAccountUseCase: GetDefaultAccountUseCase = StubDefaultAccount()
    var draftNotificationAuthorization: any NotificationAuthorizing = SilentDraftNotifier()

    init(analyticsService: any AnalyticsService) {
        self.analyticsService = analyticsService
    }
}

private struct LoadFailure: Error {}

@MainActor
private struct FailingDataDeps: VoiceCaptureViewModelDeps {
    let speechRecognizer: any SpeechRecognizing
    let voiceInterpreter: any VoiceTransactionInterpreting = RegexVoiceInterpreter()
    let analyticsService: any AnalyticsService
    let voiceRecognitionLocale = Locale(identifier: "en")
    let getAccountsUseCase: GetAccountsUseCase = FailingAccounts()
    let getCategoriesUseCase: GetCategoriesUseCase = FailingCategories()
    let getTagsUseCase: GetTagsUseCase = FailingTags()
    let getDefaultAccountUseCase: GetDefaultAccountUseCase = FailingDefaultAccount()
    var draftNotificationAuthorization: any NotificationAuthorizing = SilentDraftNotifier()
}

private struct FailingAccounts: GetAccountsUseCase {
    func execute() async throws -> [Account] { throw LoadFailure() }
}

private struct FailingCategories: GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] { throw LoadFailure() }
}

private struct FailingTags: GetTagsUseCase {
    func execute() async throws -> [TagUsage] { throw LoadFailure() }
}

private struct FailingDefaultAccount: GetDefaultAccountUseCase {
    func execute() async throws -> Account? { throw LoadFailure() }
}

private struct StubAccounts: GetAccountsUseCase {
    func execute() async throws -> [Account] {
        [Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")]
    }
}

private struct StubCategories: GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] {
        [SpendingCategory(id: "coffee", name: "Coffee", type: .expense)]
    }
}

private struct StubTags: GetTagsUseCase {
    func execute() async throws -> [TagUsage] { [TagUsage(name: "work", count: 1)] }
}

private struct StubDefaultAccount: GetDefaultAccountUseCase {
    func execute() async throws -> Account? {
        Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
    }
}
