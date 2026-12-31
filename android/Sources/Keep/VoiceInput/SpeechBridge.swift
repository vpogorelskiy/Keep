#if SKIP
import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import Foundation
import SwiftUI

/// Android's `SpeechRecognizer` and the microphone permission, called from native Swift by `AndroidSpeechService`.
///
/// Call it on the main thread, as `SpeechRecognizer` demands; its callbacks arrive there too.
public final class SpeechBridge: @unchecked Sendable {
    public init() {}

    public func isMicrophoneAllowed() -> Bool {
        ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    public func isOnDeviceAvailable() -> Bool {
        Build.VERSION.SDK_INT >= 31 && SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
    }

    public func isServiceAvailable() -> Bool {
        SpeechRecognizer.isRecognitionAvailable(context)
    }

    /// Asks for the microphone. Returns why it couldn't, or nil when `onResult` will be called.
    public func requestMicrophone(onResult: @escaping (Bool) -> Void) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return "The app has no activity" }
        do {
            let key = "keep.microphone.\(java.util.UUID.randomUUID())"
            let launcher = activity.activityResultRegistry.register(key, ActivityResultContracts.RequestPermission()) { isGranted in
                unregister?()
                unregister = nil
                onResult(isGranted)
            }
            unregister = { launcher.unregister() }
            launcher.launch(Manifest.permission.RECORD_AUDIO)
            return nil
        } catch {
            unregister?()
            unregister = nil
            return reason(error)
        }
    }

    /// Starts listening. Returns why it couldn't, or nil when it runs.
    ///
    /// The session ends with one `onResult` or `onError`, whose code is one of `SpeechRecognizer.ERROR_…`.
    public func start(
        _ languageTag: String,
        onDevice: Bool,
        onReady: @escaping () -> Void,
        onLoudness: @escaping (Float) -> Void,
        onPartial: @escaping (String) -> Void,
        onResult: @escaping (String) -> Void,
        onError: @escaping (Int) -> Void
    ) -> String? {
        do {
            if recognizer == nil || isOnDevice != onDevice {
                cancel()
                recognizer = onDevice
                    ? SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
                    : SpeechRecognizer.createSpeechRecognizer(context)
                isOnDevice = onDevice
            }
            recognizer?.setRecognitionListener(SessionListener(
                ready: onReady,
                loudness: onLoudness,
                partial: onPartial,
                result: onResult,
                error: onError
            ))
            let intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageTag)
            intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            recognizer?.startListening(intent)
            return nil
        } catch {
            return reason(error)
        }
    }

    /// Stops recording; the result still arrives.
    public func stop() {
        recognizer?.stopListening()
    }

    /// Ends the session and frees the microphone and the service.
    public func cancel() {
        recognizer?.destroy()
        recognizer = nil
    }

    private var recognizer: SpeechRecognizer?
    private var isOnDevice = false
    private var unregister: (() -> Void)?

    private var context: android.content.Context {
        ProcessInfo.processInfo.androidContext.applicationContext
    }

    private func reason(_ error: Error) -> String {
        (error as? ErrorException)?.cause?.toString() ?? "\(error)"
    }
}

private final class SessionListener: RecognitionListener {
    private let ready: () -> Void
    private let loudness: (Float) -> Void
    private let partial: (String) -> Void
    private let result: (String) -> Void
    private let error: (Int) -> Void

    init(
        ready: @escaping () -> Void,
        loudness: @escaping (Float) -> Void,
        partial: @escaping (String) -> Void,
        result: @escaping (String) -> Void,
        error: @escaping (Int) -> Void
    ) {
        self.ready = ready
        self.loudness = loudness
        self.partial = partial
        self.result = result
        self.error = error
    }

    override func onBeginningOfSpeech() {}
    override func onBufferReceived(buffer: kotlin.ByteArray?) {}
    override func onEndOfSpeech() {}
    override func onEvent(eventType: Int, params: Bundle?) {}

    override func onReadyForSpeech(params: Bundle?) {
        ready()
    }

    override func onRmsChanged(rmsdB: Float) {
        loudness(rmsdB)
    }

    override func onPartialResults(partialResults: Bundle?) {
        partial(text(partialResults))
    }

    override func onResults(results: Bundle?) {
        result(text(results))
    }

    override func onError(error: Int) {
        self.error(error)
    }

    private func text(_ results: Bundle?) -> String {
        guard let texts = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION), texts.size > 0 else { return "" }
        return texts[0]
    }
}
#endif
