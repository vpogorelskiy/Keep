import SpeechInput

/// A speech service whose sessions say what the test sends.
@MainActor
final class FakeSpeechService: SpeechService {
    // MARK: - Public Variables

    var isMicrophoneAllowed = true
    var isMicrophoneGrantedOnRequest = false
    var engines: [SpeechEngine] = [.systemService]
    /// Thrown by the next `startSession`, once.
    var startError: SpeechServiceError?
    /// Sent right after every start.
    var immediateEvent: SpeechServiceEvent?
    /// Sent when the recording is stopped.
    var eventOnStop: SpeechServiceEvent?

    private(set) var startedEngines: [SpeechEngine] = []
    private(set) var languageTags: [String] = []
    private(set) var stopCount = 0
    private(set) var cancelCount = 0

    // MARK: - Public Methods

    func requestMicrophone() async -> Bool {
        isMicrophoneGrantedOnRequest
    }

    func startSession(
        languageTag: String,
        engine: SpeechEngine,
        onEvent: @escaping @MainActor (SpeechServiceEvent) -> Void
    ) throws {
        startedEngines.append(engine)
        languageTags.append(languageTag)
        sessions.append(onEvent)
        if let startError {
            self.startError = nil
            throw startError
        }
        if let immediateEvent {
            Task { @MainActor in onEvent(immediateEvent) }
        }
    }

    func stop() {
        stopCount += 1
        if let eventOnStop { send(eventOnStop) }
    }

    func cancel() {
        cancelCount += 1
    }

    /// - Parameter session: The session that reports it, counted from 0; the newest one without it.
    func send(
        _ event: SpeechServiceEvent,
        fromSession session: Int? = nil
    ) {
        sessions[session ?? sessions.count - 1](event)
    }

    // MARK: - Private Variables

    private var sessions: [@MainActor (SpeechServiceEvent) -> Void] = []
}
