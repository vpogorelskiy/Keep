import CoreUtilities
import Foundation
import SpeechInput

/// `SpeechService` over Android's `SpeechRecognizer`.
@MainActor
final class AndroidSpeechService: SpeechService {
    // MARK: - Public Variables

    var isMicrophoneAllowed: Bool {
        bridge.isMicrophoneAllowed()
    }

    var engines: [SpeechEngine] {
        var engines: [SpeechEngine] = []
        if bridge.isOnDeviceAvailable() { engines.append(.onDevice) }
        if bridge.isServiceAvailable() { engines.append(.systemService) }
        return engines
    }

    // MARK: - Public Methods

    func requestMicrophone() async -> Bool {
        await withCheckedContinuation { continuation in
            let failure = bridge.requestMicrophone { continuation.resume(returning: $0) }
            if let failure {
                Logger.shared.error("[AndroidSpeechService] Can't ask for the microphone: \(failure)")
                continuation.resume(returning: false)
            }
        }
    }

    func startSession(
        languageTag: String,
        engine: SpeechEngine,
        onEvent: @escaping @MainActor (SpeechServiceEvent) -> Void
    ) throws {
        // The callbacks come on the main thread, but outside Swift's main actor; its tasks keep their order.
        let send: (SpeechServiceEvent) -> Void = { event in
            Task { @MainActor in onEvent(event) }
        }
        let failure = bridge.start(
            languageTag,
            onDevice: engine == .onDevice,
            onReady: { send(.ready) },
            onLoudness: { send(.loudness($0)) },
            onPartial: { send(.partial($0)) },
            onResult: { send(.result($0)) },
            onError: { send(.failed(SpeechServiceError(code: $0))) }
        )
        if let failure {
            Logger.shared.error("[AndroidSpeechService] Listening didn't start: \(failure)")
            throw SpeechServiceError.other(code: -1)
        }
    }

    func stop() {
        bridge.stop()
    }

    func cancel() {
        bridge.cancel()
    }

    // MARK: - Private Variables

    private let bridge = SpeechBridge()
}
