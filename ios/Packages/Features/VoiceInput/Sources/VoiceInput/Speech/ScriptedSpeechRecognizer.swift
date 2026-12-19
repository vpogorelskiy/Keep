import CoreUI
import Foundation

/// What a UI test launch asked the voice feature to do (`AppLaunchArguments`).
struct VoiceUITestScript {
    // MARK: - Public Variables

    /// The script of this launch; nil in normal launches.
    static let current = VoiceUITestScript(arguments: CommandLine.arguments)

    let transcript: String
    let isUnavailable: Bool
    let preset: VoiceCapturePreset?

    // MARK: - Constructors

    init?(arguments: [String]) {
        guard let transcript = Self.value(after: AppLaunchArguments.voiceTranscript, in: arguments) else {
            return nil
        }
        self.transcript = transcript
        isUnavailable = arguments.contains(AppLaunchArguments.voiceUnavailable)
        preset = Self.value(after: AppLaunchArguments.voicePreset, in: arguments).flatMap(VoiceCapturePreset.init)
    }
}

// MARK: - Private Methods

private extension VoiceUITestScript {
    static func value(after argument: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }
}

/// Stands in for the microphone in UI tests: "hears" the scripted transcript right away.
@MainActor
final class ScriptedSpeechRecognizer: SpeechRecognizing {
    // MARK: - Public Variables

    let authorization: SpeechAuthorization = .authorized

    // MARK: - Constructors

    init(script: VoiceUITestScript) {
        self.script = script
    }

    // MARK: - Public Methods

    func requestAuthorization() async -> SpeechAuthorization {
        authorization
    }

    func start(locale: Locale) async throws -> AsyncStream<SpeechEvent> {
        guard !script.isUnavailable else { throw SpeechFailure.recognizerUnavailable }
        let (stream, continuation) = AsyncStream.makeStream(of: SpeechEvent.self)
        if !script.transcript.isEmpty {
            continuation.yield(.transcript(script.transcript))
        }
        self.continuation = continuation
        return stream
    }

    /// Only the instance that started "hears" anything, like the real recognizer.
    func finish() async -> String {
        guard let continuation else { return "" }
        continuation.finish()
        self.continuation = nil
        return script.transcript
    }

    func cancel() {
        continuation?.finish()
        continuation = nil
    }

    // MARK: - Private Variables

    private let script: VoiceUITestScript
    private var continuation: AsyncStream<SpeechEvent>.Continuation?
}
