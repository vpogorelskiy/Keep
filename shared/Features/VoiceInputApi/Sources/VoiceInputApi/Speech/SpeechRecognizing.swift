import Foundation

public enum SpeechAuthorization: Equatable, Sendable {
    case authorized
    case notDetermined
    case denied
    case restricted
}

/// Why speech recognition can't run or stopped. "Nothing was said" is not a failure.
public enum SpeechFailure: Error, Equatable, Sendable {
    case recognizerUnavailable
    case audio
    case recognition
}

public enum SpeechEvent: Equatable, Sendable {
    /// The whole transcript so far.
    case transcript(String)
    /// Microphone level, 0...1.
    case level(Float)
    case failed(SpeechFailure)
}

/// Microphone capture plus speech-to-text.
@MainActor
public protocol SpeechRecognizing: AnyObject {
    var authorization: SpeechAuthorization { get }

    /// Shows the system permission prompts that are still pending.
    func requestAuthorization() async -> SpeechAuthorization
    /// Starts recording; events arrive until `finish()` or `cancel()`. Throws `CancellationError` if
    /// `cancel()` is called before recording has started.
    func start(locale: Locale) async throws -> AsyncStream<SpeechEvent>
    /// Stops recording and returns the final transcript (empty if nothing was heard).
    ///
    /// Throws `SpeechFailure` when recognition failed and there are no words to return.
    func finish() async throws -> String
    /// Stops recording and drops the transcript.
    func cancel()
}
