#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation
import Observation
import TagsApi
import TransactionsApi
import VoiceInputApi

/// Why the capture can't run. Each has its own message and way out.
public enum VoiceCaptureUnavailableReason: Equatable {
    case permissionDenied
    case recognizerUnavailable
    case audio
}

/// States a screenshot test can freeze the sheet in.
enum VoiceCapturePreset: String {
    case listening
    case understanding
    case noSpeech
    case cantRun
    case permissionDenied
}

@MainActor
public protocol VoiceCaptureViewModelDeps {
    var speechRecognizer: any SpeechRecognizing { get }
    var voiceInterpreter: any VoiceTransactionInterpreting { get }
    var voiceRecognitionLocale: Locale { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { get }
    var analyticsService: any AnalyticsService { get }
    var draftNotificationAuthorization: any NotificationAuthorizing { get }
}

/// One voice capture, from the sheet opening to the filled-in Add Transaction sheet.
@MainActor
@Observable
public final class VoiceCaptureViewModel {
    public typealias Deps = VoiceCaptureViewModelDeps

    /// How long a recording may run: `maximumTicks` of `tick` each.
    public struct RecordingLimits {
        public static let standard = RecordingLimits(tick: .seconds(1), maximumTicks: 60)

        let tick: Duration
        let maximumTicks: Int
    }

    public enum Phase: Equatable {
        /// Not recording yet: the sheet is opening, or permission prompts are up.
        case idle
        case recording
        /// Recording is over; Understanding shows only if this takes longer than a moment.
        case stopping
        case understanding
        /// Nothing was heard.
        case noSpeech
        case unavailable(VoiceCaptureUnavailableReason)
    }

    // MARK: - Public Variables

    public private(set) var phase: Phase = .idle
    public private(set) var transcript = ""
    public private(set) var elapsedSeconds = 0
    /// Recent microphone levels (0...1), newest last.
    public private(set) var levels: [Float] = Array(repeating: 0, count: Constants.levelCount)
    /// The action for the view to send; cleared with `consumeAction()`.
    public private(set) var action: VoiceInputActions?

    // MARK: - Constructors

    public init(
        deps: Deps,
        limits: RecordingLimits = .standard
    ) {
        self.deps = deps
        self.limits = limits
    }

    // MARK: - Public Methods

    public func consumeAction() {
        action = nil
    }

    /// The sheet appeared: start recording, asking for permissions first if needed.
    public func start() {
        guard phase == .idle, !hasStarted else { return }
        hasStarted = true
        if applyPresetIfNeeded() { return }
        begin()
    }

    /// The user finished speaking.
    public func done() {
        guard phase == .recording, !isFinished else { return }
        finishRecording()
    }

    /// Discards whatever is going on and leaves.
    public func cancel() {
        guard !isFinished else { return }
        discard()
        action = .close
    }

    /// Try again on a failure state.
    public func retry() {
        guard isShowingFailure, !isFinished else { return }
        stopTasks()
        phase = .idle
        begin()
    }

    /// Swiped away, or replaced by the next sheet. Nothing may keep listening.
    public func sheetDisappeared() {
        discard()
    }

    /// Nobody speaks to an app in the background.
    public func appLeftForeground() {
        cancel()
    }

    /// `appLeftForeground()` for each event, until the reading task is cancelled. For a platform on which a view can't
    /// notice that the app is left.
    func follow(leavingTheApp events: AsyncStream<Void>) async {
        for await _ in events {
            appLeftForeground()
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let limits: RecordingLimits
    /// The capture's recognizer, built when recording is first prepared and held for the rest of
    /// the view model's life.
    ///
    /// `deps` may build a new one on every read, and the recognizer that started recording must
    /// stay alive and be the one that finishes it. `nil` while nothing has started, so closing a
    /// sheet that never recorded builds no recognizer just to cancel it.
    @ObservationIgnored private var recognizer: (any SpeechRecognizing)?
    @ObservationIgnored private var hasStarted = false
    /// The capture is over and the sheet is leaving. Its content stays as it was, so it doesn't
    /// change on screen during the closing animation.
    @ObservationIgnored private var isFinished = false
    @ObservationIgnored private var permissionTask: Task<Void, Never>?
    @ObservationIgnored private var startTask: Task<Void, Never>?
    @ObservationIgnored private var eventsTask: Task<Void, Never>?
    @ObservationIgnored private var timerTask: Task<Void, Never>?
    @ObservationIgnored private var finishTask: Task<Void, Never>?
    @ObservationIgnored private var understandingRevealTask: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static let levelCount = 56
        static let understandingRevealDelay: Duration = .milliseconds(300)
        static let presetElapsedSeconds = 4
        static let presetWaveStep = 0.55
    }
}

// MARK: - Private Methods

private extension VoiceCaptureViewModel {
    /// The capture's recognizer, building it on the first read and keeping that one after.
    var speechRecognizer: any SpeechRecognizing {
        if let recognizer { return recognizer }
        let built = deps.speechRecognizer
        recognizer = built
        return built
    }

    var isShowingFailure: Bool {
        switch phase {
        case .noSpeech, .unavailable:
            return true
        default:
            return false
        }
    }

    /// Stops everything without leaving; counts as cancelled only if something was under way.
    func discard() {
        guard !isFinished else { return }
        isFinished = true
        switch phase {
        case .recording, .stopping, .understanding:
            deps.analyticsService.track(.voiceInputFinished(outcome: .cancelled))
        case .idle, .noSpeech, .unavailable:
            break
        }
        recognizer?.cancel()
        stopTasks()
        finishTask?.cancel()
        finishTask = nil
    }

    func begin() {
        switch speechRecognizer.authorization {
        case .authorized:
            startRecording()
        case .denied, .restricted:
            showPermissionDenied()
        case .notDetermined:
            requestPermissions()
        }
    }

    func requestPermissions() {
        permissionTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.speechRecognizer.requestAuthorization()
            // The prompt can outlive the sheet, and the microphone must not start without it.
            guard !Task.isCancelled, self.phase == .idle else { return }
            if result == .authorized {
                self.startRecording()
            } else {
                self.showPermissionDenied()
            }
        }
    }

    func startRecording() {
        transcript = ""
        elapsedSeconds = 0
        levels = Array(repeating: 0, count: Constants.levelCount)
        startTask = Task { [weak self] in
            await self?.beginCapture()
        }
    }

    func beginCapture() async {
        do {
            let events = try await speechRecognizer.start(locale: deps.voiceRecognitionLocale)
            guard !Task.isCancelled else {
                speechRecognizer.cancel()
                return
            }
            phase = .recording
            eventsTask = Task { [weak self] in
                for await event in events {
                    self?.handle(event)
                }
            }
            startTimer()
        } catch is CancellationError {
            Logger.shared.info("[VoiceCaptureViewModel] Starting recording cancelled")
            return
        } catch {
            guard !Task.isCancelled else {
                Logger.shared.info("[VoiceCaptureViewModel] Starting recording cancelled: \(error)")
                return
            }
            showUnavailable(for: error as? SpeechFailure ?? .recognizerUnavailable)
        }
    }

    func handle(_ event: SpeechEvent) {
        guard phase == .recording else { return }
        switch event {
        case .transcript(let text):
            transcript = text
        case .level(let level):
            levels.removeFirst()
            levels.append(level)
        case .failed(let failure):
            handle(failure)
        }
    }

    /// Words already heard aren't thrown away: they go on to be understood.
    func handle(_ failure: SpeechFailure) {
        guard transcript.isEmpty else {
            Logger.shared.warning("[VoiceCaptureViewModel] Recognition stopped after some words: \(failure)")
            finishRecording()
            return
        }
        speechRecognizer.cancel()
        showUnavailable(for: failure)
    }

    func showUnavailable(for failure: SpeechFailure) {
        Logger.shared.error("[VoiceCaptureViewModel] Can't recognize speech: \(failure)")
        deps.analyticsService.trackError(layer: .presentation, error: failure)
        showUnavailable(unavailableReason(for: failure))
    }

    func unavailableReason(for failure: SpeechFailure) -> VoiceCaptureUnavailableReason {
        switch failure {
        case .audio:
            return .audio
        case .recognizerUnavailable, .recognition:
            return .recognizerUnavailable
        }
    }

    /// The user's decision, so it is tracked as an outcome and not as an error.
    func showPermissionDenied() {
        Logger.shared.warning("[VoiceCaptureViewModel] No permission to record")
        showUnavailable(.permissionDenied)
    }

    func showUnavailable(_ reason: VoiceCaptureUnavailableReason) {
        stopTasks()
        deps.analyticsService.track(.voiceInputFinished(outcome: .unavailable))
        phase = .unavailable(reason)
    }

    func startTimer() {
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: self?.limits.tick ?? .zero)
                guard !Task.isCancelled, let self else { return }
                self.elapsedSeconds += 1
                if self.elapsedSeconds >= self.limits.maximumTicks {
                    self.finishRecording()
                    return
                }
            }
        }
    }

    func finishRecording() {
        guard phase == .recording else { return }
        timerTask?.cancel()
        phase = .stopping

        understandingRevealTask = Task { [weak self] in
            try? await Task.sleep(for: Constants.understandingRevealDelay)
            guard !Task.isCancelled, let self, self.phase == .stopping else { return }
            self.phase = .understanding
        }
        finishTask = Task { [weak self] in
            await self?.understandFinishedRecording()
        }
    }

    func understandFinishedRecording() async {
        guard let spoken = await finishedTranscript() else { return }
        transcript = spoken

        let context = await loadContext()
        let interpretation = await deps.voiceInterpreter.interpret(spoken, context: context)
        let defaultAccount = await loaded("the default account") {
            try await deps.getDefaultAccountUseCase.execute()
        }.flatMap { $0 }
        guard !Task.isCancelled else { return }

        deps.analyticsService.track(.voiceInputFinished(outcome: .sheet, parser: interpretation.parser))
        // The first voice entry is when notifications start to matter: Siri drafts announce
        // themselves with one. Asked once; the system remembers the answer (ADR 0036).
        await deps.draftNotificationAuthorization.requestFullPermissionIfNeeded()
        guard !Task.isCancelled else { return }
        let prefill = AddTransactionPrefill(interpretation: interpretation, defaultAccountId: defaultAccount?.id)
        isFinished = true
        stopTasks()
        finishTask = nil
        action = .openTransaction(prefill: prefill)
    }

    /// The words that were heard, or nil once the sheet shows why there are none.
    func finishedTranscript() async -> String? {
        var finalTranscript = ""
        var failure: SpeechFailure?
        do {
            finalTranscript = try await speechRecognizer.finish().trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            failure = error as? SpeechFailure ?? .recognition
        }
        guard !Task.isCancelled else { return nil }
        let spoken = finalTranscript.isEmpty ? transcript : finalTranscript
        if let failure {
            guard !spoken.isEmpty else {
                showUnavailable(for: failure)
                return nil
            }
            Logger.shared.warning("[VoiceCaptureViewModel] No final transcript, using what was heard: \(failure)")
        }
        guard !spoken.isEmpty else {
            stopTasks()
            Logger.shared.info("[VoiceCaptureViewModel] Nothing was recognized")
            deps.analyticsService.track(.voiceInputFinished(outcome: .noSpeech))
            phase = .noSpeech
            return nil
        }
        return spoken
    }

    /// A failure to load only means less gets matched; the transcript still reaches the sheet.
    func loadContext() async -> VoiceInterpretationContext {
        let accounts = await loaded("accounts") { try await deps.getAccountsUseCase.execute() } ?? []
        let categories = await loaded("categories") { try await deps.getCategoriesUseCase.execute() } ?? []
        let tags = await deps.getTagsUseCase.namesForMatching()
        return VoiceInterpretationContext(
            accounts: accounts,
            categories: categories,
            tags: tags,
            locale: deps.voiceRecognitionLocale
        )
    }

    /// What `load` returns, or nil when it fails.
    func loaded<Value>(
        _ name: String,
        _ load: @MainActor () async throws -> Value
    ) async -> Value? {
        do {
            return try await load()
        } catch is CancellationError {
            Logger.shared.info("[VoiceCaptureViewModel] Loading \(name) cancelled")
            return nil
        } catch {
            Logger.shared.error("[VoiceCaptureViewModel] Can't load \(name), going on without: \(error)")
            deps.analyticsService.trackError(layer: .presentation, error: error)
            return nil
        }
    }

    func stopTasks() {
        permissionTask?.cancel()
        permissionTask = nil
        startTask?.cancel()
        startTask = nil
        eventsTask?.cancel()
        eventsTask = nil
        timerTask?.cancel()
        timerTask = nil
        understandingRevealTask?.cancel()
        understandingRevealTask = nil
    }

    /// Returns whether a screenshot test froze the sheet in a state.
    func applyPresetIfNeeded() -> Bool {
        guard let script = VoiceUITestScript.current, let preset = script.preset else { return false }
        transcript = script.transcript
        elapsedSeconds = Constants.presetElapsedSeconds
        levels = (0..<Constants.levelCount).map { index in
            Float(abs(sin(Double(index) * Constants.presetWaveStep)))
        }
        switch preset {
        case .listening:
            phase = .recording
        case .understanding:
            phase = .understanding
        case .noSpeech:
            phase = .noSpeech
        case .cantRun:
            phase = .unavailable(.recognizerUnavailable)
        case .permissionDenied:
            phase = .unavailable(.permissionDenied)
        }
        return true
    }
}
