import CoreUtilities
import Foundation
import VoiceInputApi

/// Records with Android's speech recognition until it is told to finish (ADR 0089).
///
/// Android ends a session at every pause. This starts the next one and joins the texts, so a pause in the middle of
/// a sentence doesn't end the recording.
@MainActor
public final class AndroidSpeechRecognizer: SpeechRecognizing {
    // MARK: - Public Variables

    /// Whether the app may record. Never `denied`.
    ///
    /// Android doesn't say whether a missing permission was refused or never asked for, and answers the request at once
    /// when it was refused for good.
    public var authorization: SpeechAuthorization {
        service.isMicrophoneAllowed ? .authorized : .notDetermined
    }

    // MARK: - Constructors

    public init(
        service: any SpeechService,
        timing: Timing = .standard
    ) {
        self.service = service
        self.timing = timing
    }

    // MARK: - Public Methods

    public func requestAuthorization() async -> SpeechAuthorization {
        await service.requestMicrophone() ? .authorized : .denied
    }

    public func start(locale: Locale) async throws -> AsyncStream<SpeechEvent> {
        tearDown()
        engines = service.engines
        guard !engines.isEmpty else {
            Logger.shared.error("[AndroidSpeechRecognizer] The phone has no speech recognition")
            throw SpeechFailure.recognizerUnavailable
        }
        languageTag = locale.identifier(.bcp47)
        let (stream, continuation) = AsyncStream.makeStream(
            of: SpeechEvent.self,
            bufferingPolicy: .bufferingNewest(Constants.eventBuffer)
        )
        self.continuation = continuation
        startSession()
        return stream
    }

    public func finish() async throws -> String {
        isFinishing = true
        // Done was tapped while a busy engine was about to be asked again.
        if retryTask != nil { finishError = .busy }
        retryTask?.cancel()
        retryTask = nil
        if isSessionRunning {
            service.stop()
            await waitForSessionEnd()
            // Cancelled meanwhile: there is nothing left to return or to tear down.
            guard isFinishing else { return "" }
        }
        let transcript = transcript
        let error = finishError
        tearDown()
        if let error {
            guard !transcript.isEmpty else {
                Logger.shared.error("[AndroidSpeechRecognizer] Recognition failed with nothing heard: \(error)")
                throw error.failure
            }
            Logger.shared.warning("[AndroidSpeechRecognizer] No final text, using what was heard: \(error)")
        }
        return transcript
    }

    public func cancel() {
        tearDown()
    }

    // MARK: - Private Variables

    private let service: any SpeechService
    private let timing: Timing
    private var engines: [SpeechEngine] = []
    private var languageTag = ""
    private var continuation: AsyncStream<SpeechEvent>.Continuation?
    private var meter = VoiceLevelMeter()
    /// Goes up with every session and when the recording ends, so events of an earlier session are told apart.
    private var sessionId = 0
    private var isSessionRunning = false
    private var isFinishing = false
    /// Why the last session failed once the recording was over. Silence isn't a failure.
    private var finishError: SpeechServiceError?
    /// The texts of the sessions that are over.
    private var finishedTexts: [String] = []
    private var partialText = ""
    private var silentSessions = 0
    private var busyRetries = 0
    private var retryTask: Task<Void, Never>?
    /// Runs until the session's first event.
    private var answerTimeout: Task<Void, Never>?
    private var sessionEndWaiter: CheckedContinuation<Void, Never>?
    private var sessionEndTimeout: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static let eventBuffer = 64
        /// Enough for a minute of silence, and an end for an engine that fails as soon as it starts.
        static let maximumSilentSessions = 30
        static let maximumBusyRetries = 5
    }
}

public extension AndroidSpeechRecognizer {
    /// How long the recognizer waits for the service.
    struct Timing {
        public static let standard = Timing(answer: .seconds(5), finalResult: .seconds(2), busyRetry: .milliseconds(200))

        /// For any sign of life of a started session. Android doesn't report an engine it can't connect to.
        let answer: Duration
        /// For the final text once the recording is over; then the last partial one is used.
        let finalResult: Duration
        /// Before a busy engine is asked again.
        let busyRetry: Duration

        public init(
            answer: Duration,
            finalResult: Duration,
            busyRetry: Duration
        ) {
            self.answer = answer
            self.finalResult = finalResult
            self.busyRetry = busyRetry
        }
    }
}

// MARK: - Private Methods

private extension AndroidSpeechRecognizer {
    var transcript: String {
        (finishedTexts + [partialText]).filter { !$0.isEmpty }.joined(separator: " ")
    }

    func startSession() {
        guard let engine = engines.first else { return }
        sessionId += 1
        let id = sessionId
        isSessionRunning = true
        waitForAnswer()
        do {
            try service.startSession(languageTag: languageTag, engine: engine) { [weak self] event in
                guard let self, id == self.sessionId else { return }
                self.handle(event)
            }
        } catch {
            handle(.failed(error as? SpeechServiceError ?? .other(code: -1)))
        }
    }

    func handle(_ event: SpeechServiceEvent) {
        answerTimeout?.cancel()
        answerTimeout = nil
        switch event {
        case .ready:
            break
        case .loudness(let decibels):
            busyRetries = 0
            continuation?.yield(.level(meter.level(forDecibels: decibels)))
        case .partial(let text):
            // Some services send an empty text between words, which must not wipe what was heard.
            guard !text.isEmpty else { return }
            silentSessions = 0
            busyRetries = 0
            partialText = text
            continuation?.yield(.transcript(transcript))
        case .result(let text):
            endSession(finalText: text)
            continueRecording()
        case .failed(let error):
            endSession(finalText: "")
            handle(error)
        }
    }

    /// Keeps the session's words: the final text, or the last partial one without it.
    func endSession(finalText: String) {
        isSessionRunning = false
        let text = finalText.isEmpty ? partialText : finalText
        partialText = ""
        if text.isEmpty {
            silentSessions += 1
        } else {
            silentSessions = 0
            busyRetries = 0
            finishedTexts.append(text)
            continuation?.yield(.transcript(transcript))
        }
    }

    func handle(_ error: SpeechServiceError) {
        guard !isFinishing else {
            if error != .nothingRecognized { finishError = error }
            resumeSessionEndWaiter()
            return
        }
        switch error {
        case .nothingRecognized:
            continueRecording()
        case .languageUnavailable where engines.count > 1, .notAnswering where engines.count > 1:
            Logger.shared.warning(
                "[AndroidSpeechRecognizer] \(engines[0]) can't recognize \(languageTag): \(error); trying \(engines[1])"
            )
            engines.removeFirst()
            startSession()
        case .busy where busyRetries < Constants.maximumBusyRetries:
            busyRetries += 1
            retryAfterDelay()
        default:
            fail(error)
        }
    }

    func continueRecording() {
        guard !isFinishing else {
            resumeSessionEndWaiter()
            return
        }
        guard silentSessions < Constants.maximumSilentSessions else {
            fail(.nothingRecognized)
            return
        }
        startSession()
    }

    func waitForAnswer() {
        answerTimeout?.cancel()
        answerTimeout = Task { [weak self, timing] in
            try? await Task.sleep(for: timing.answer)
            guard !Task.isCancelled else { return }
            self?.handle(.failed(.notAnswering))
        }
    }

    func retryAfterDelay() {
        retryTask = Task { [weak self, timing] in
            try? await Task.sleep(for: timing.busyRetry)
            guard !Task.isCancelled else { return }
            self?.retryTask = nil
            self?.startSession()
        }
    }

    func fail(_ error: SpeechServiceError) {
        Logger.shared.error("[AndroidSpeechRecognizer] Recognition failed: \(error)")
        sessionId += 1
        service.cancel()
        continuation?.yield(.failed(error.failure))
    }

    func waitForSessionEnd() async {
        await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
            sessionEndWaiter = waiter
            sessionEndTimeout = Task { [weak self, timing] in
                try? await Task.sleep(for: timing.finalResult)
                guard !Task.isCancelled else { return }
                Logger.shared.info("[AndroidSpeechRecognizer] No final text in time; using what was heard")
                self?.resumeSessionEndWaiter()
            }
        }
    }

    func resumeSessionEndWaiter() {
        sessionEndTimeout?.cancel()
        sessionEndTimeout = nil
        sessionEndWaiter?.resume()
        sessionEndWaiter = nil
    }

    func tearDown() {
        sessionId += 1
        if continuation != nil {
            service.cancel()
        }
        continuation?.finish()
        continuation = nil
        answerTimeout?.cancel()
        answerTimeout = nil
        retryTask?.cancel()
        retryTask = nil
        resumeSessionEndWaiter()
        isSessionRunning = false
        isFinishing = false
        finishError = nil
        finishedTexts = []
        partialText = ""
        silentSessions = 0
        busyRetries = 0
        meter = VoiceLevelMeter()
    }
}

private extension SpeechServiceError {
    var failure: SpeechFailure {
        switch self {
        case .languageUnavailable, .notAnswering, .network: .recognizerUnavailable
        case .busy, .microphone: .audio
        case .nothingRecognized, .other: .recognition
        }
    }
}
