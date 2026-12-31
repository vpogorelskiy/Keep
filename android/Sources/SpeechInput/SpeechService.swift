/// Android's speech recognition, one short session at a time.
///
/// The app implements it over `android.speech.SpeechRecognizer`; ``AndroidSpeechRecognizer`` makes a whole recording
/// of its sessions.
@MainActor
public protocol SpeechService: AnyObject {
    var isMicrophoneAllowed: Bool { get }

    /// The engines this phone has, the preferred one first. Empty when it can't recognize speech at all.
    var engines: [SpeechEngine] { get }

    /// Shows the system's permission prompt and returns whether the app may record.
    ///
    /// Android answers at once, without a prompt, when the user refused for good.
    func requestMicrophone() async -> Bool

    /// Starts a session, ending the one before it.
    ///
    /// - Parameters:
    ///   - languageTag: The spoken language as a BCP-47 tag.
    ///   - onEvent: Called in order, until ``SpeechServiceEvent/result(_:)`` or ``SpeechServiceEvent/failed(_:)``.
    /// - Throws: ``SpeechServiceError`` when the session can't start.
    func startSession(
        languageTag: String,
        engine: SpeechEngine,
        onEvent: @escaping @MainActor (SpeechServiceEvent) -> Void
    ) throws

    /// Stops recording; the session still reports its result.
    func stop()

    /// Ends the session without a result and lets go of the microphone.
    func cancel()
}

public enum SpeechEngine: Equatable, Sendable {
    /// Speech never leaves the phone.
    case onDevice
    /// The speech service the user chose for the phone, which may send speech to its servers.
    case systemService
}

public enum SpeechServiceEvent: Equatable, Sendable {
    /// The engine listens.
    case ready
    /// Loudness in decibels, on a scale of the service's own.
    case loudness(Float)
    /// The session's whole text so far.
    case partial(String)
    /// The session's final text. The session is over.
    case result(String)
    /// The session is over without a final text.
    case failed(SpeechServiceError)
}

/// Why a session ended without a text, or couldn't start.
public enum SpeechServiceError: Error, Equatable, Sendable {
    /// Nobody spoke, or nothing could be made of it.
    case nothingRecognized
    /// The engine doesn't know the language, or hasn't downloaded it.
    case languageUnavailable
    /// The engine doesn't react to being started.
    case notAnswering
    /// The engine still works on another session.
    case busy
    /// The microphone can't be used, or not by this app.
    case microphone
    /// The engine needs the network and can't reach its servers.
    case network
    /// Another `SpeechRecognizer` error code, or -1 when the call itself failed.
    case other(code: Int)

    // MARK: - Constructors

    /// The meaning of a `SpeechRecognizer.ERROR_*` code.
    public init(code: Int) {
        switch code {
        case 1, 2, 4: self = .network
        case 3, 9: self = .microphone
        case 6, 7: self = .nothingRecognized
        case 8: self = .busy
        case 12, 13: self = .languageUnavailable
        default: self = .other(code: code)
        }
    }
}
