import AVFoundation
import CoreUtilities
import Foundation
import Speech
import VoiceInputApi

/// `SFSpeechRecognizer` on the microphone. Recognition stays on the device where the language
/// supports it and uses Apple's servers otherwise; works on every iOS 17+ device.
@MainActor
final class SpeechRecognizerService: SpeechRecognizing {
    // MARK: - Public Variables

    var authorization: SpeechAuthorization {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let microphone = AVAudioApplication.shared.recordPermission
        if speech == .restricted { return .restricted }
        if speech == .denied || microphone == .denied { return .denied }
        if speech == .notDetermined || microphone == .undetermined { return .notDetermined }
        return .authorized
    }

    /// The languages this iOS version can recognize.
    static var supportedLocales: [Locale] {
        Array(SFSpeechRecognizer.supportedLocales())
    }

    // MARK: - Constructors

    init() {}

    // MARK: - Public Methods

    func requestAuthorization() async -> SpeechAuthorization {
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                SFSpeechRecognizer.requestAuthorization { _ in continuation.resume() }
            }
        }
        if SFSpeechRecognizer.authorizationStatus() == .authorized,
           AVAudioApplication.shared.recordPermission == .undetermined {
            _ = await AVAudioApplication.requestRecordPermission()
        }
        return authorization
    }

    func start(locale: Locale) async throws -> AsyncStream<SpeechEvent> {
        tearDown()
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            throw SpeechFailure.recognizerUnavailable
        }

        startGeneration += 1
        let generation = startGeneration
        try await activateSession()
        guard generation == startGeneration else {
            deactivateSession()
            throw CancellationError()
        }

        let request = makeRequest(for: recognizer)
        let (stream, continuation) = AsyncStream.makeStream(
            of: SpeechEvent.self,
            bufferingPolicy: .bufferingNewest(Constants.eventBuffer)
        )
        try startEngine(request: request, continuation: continuation)

        self.request = request
        self.continuation = continuation
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.handle(result: result, error: error)
                }
            }
        }
        observeInterruptions()
        return stream
    }

    func finish() async -> String {
        isFinishing = true
        stopAudio()
        if recognitionTask != nil, !hasFinalResult {
            await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
                finalResultWaiter = waiter
                finalResultTimeout = Task { [weak self] in
                    try? await Task.sleep(for: Constants.finalResultTimeout)
                    guard !Task.isCancelled else { return }
                    self?.resumeFinalResultWaiter()
                }
            }
        }
        let transcript = lastTranscript
        tearDown()
        return transcript
    }

    func cancel() {
        startGeneration += 1
        tearDown()
    }

    // MARK: - Private Variables

    /// `AVAudioSession` activation can block for a while, so it stays off the main thread. One queue
    /// keeps activating and deactivating in order when a capture restarts right away.
    private static let sessionQueue = DispatchQueue(label: "voiceInput.audioSession", qos: .userInitiated)

    private let audioEngine = AVAudioEngine()
    /// Goes up when a start is superseded, so an activation still in flight knows to back out.
    private var startGeneration = 0
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var continuation: AsyncStream<SpeechEvent>.Continuation?
    private var finalResultWaiter: CheckedContinuation<Void, Never>?
    private var finalResultTimeout: Task<Void, Never>?
    private var interruptionObserver: NSObjectProtocol?
    private var lastTranscript = ""
    private var hasFinalResult = false
    private var isFinishing = false

    // MARK: - Constants

    private enum Constants {
        static let tapBufferSize: AVAudioFrameCount = 1024
        static let eventBuffer = 64
        /// Taps deliver 100 ms or more at a time whatever size is requested, so each buffer is split
        /// into several levels. This sets how fast the waveform scrolls.
        static let levelsPerSecond: Double = 20
        /// How long `finish()` waits for the recognizer's final result before using the last partial one.
        static let finalResultTimeout: Duration = .seconds(1)
        static let assistantErrorDomain = "kAFAssistantErrorDomain"
        static let localRecognitionErrorDomain = "kLSRErrorDomain"
        static let noSpeechCode = 1110
        static let cancelledCodes: Set<Int> = [203, 216, 301]
    }
}

// MARK: - Private Methods

private extension SpeechRecognizerService {
    func activateSession() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Self.sessionQueue.async {
                let session = AVAudioSession.sharedInstance()
                do {
                    try session.setCategory(.record, mode: .measurement, options: .duckOthers)
                    // Off by default: iOS would mute the hold haptic once the microphone is active.
                    try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
                    try session.setActive(true, options: .notifyOthersOnDeactivation)
                    continuation.resume()
                } catch {
                    Logger.shared.error("Voice input: audio session failed: \(error.localizedDescription)")
                    continuation.resume(throwing: SpeechFailure.audio)
                }
            }
        }
    }

    func startEngine(
        request: SFSpeechAudioBufferRecognitionRequest,
        continuation: AsyncStream<SpeechEvent>.Continuation
    ) throws {
        let inputNode = audioEngine.inputNode
        let format = inputNode.inputFormat(forBus: 0)
        guard format.sampleRate > 0 else {
            deactivateSession()
            continuation.finish()
            throw SpeechFailure.audio
        }
        inputNode.installTap(
            onBus: 0,
            bufferSize: Constants.tapBufferSize,
            format: format,
            block: Self.makeTapBlock(request: request, continuation: continuation)
        )
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            Logger.shared.error("Voice input: audio engine failed: \(error.localizedDescription)")
            inputNode.removeTap(onBus: 0)
            deactivateSession()
            continuation.finish()
            throw SpeechFailure.audio
        }
    }

    func makeRequest(for recognizer: SFSpeechRecognizer) -> SFSpeechAudioBufferRecognitionRequest {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        return request
    }

    /// Runs on the audio thread, so it must not touch the service.
    nonisolated static func makeTapBlock(
        request: SFSpeechAudioBufferRecognitionRequest,
        continuation: AsyncStream<SpeechEvent>.Continuation
    ) -> AVAudioNodeTapBlock {
        var meter = VoiceLevelMeter()
        return { buffer, _ in
            request.append(buffer)
            guard let channel = buffer.floatChannelData?[0] else { return }
            let samples = UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength))
            let windowFrames = Int(buffer.format.sampleRate / Constants.levelsPerSecond)
            for rms in VoiceLevelMeter.windowRMS(samples, windowFrames: windowFrames) {
                continuation.yield(.level(meter.level(forRMS: rms)))
            }
        }
    }

    func handle(result: SFSpeechRecognitionResult?, error: Error?) {
        guard recognitionTask != nil else { return }
        if let result {
            lastTranscript = result.bestTranscription.formattedString
            continuation?.yield(.transcript(lastTranscript))
            if result.isFinal {
                hasFinalResult = true
                resumeFinalResultWaiter()
            }
        }
        guard let error else { return }
        hasFinalResult = true
        resumeFinalResultWaiter()
        guard !isFinishing, !isExpected(error as NSError) else { return }
        Logger.shared.error("Voice input: recognition failed: \(error.localizedDescription)")
        stopAudio()
        continuation?.yield(.failed(.recognition))
    }

    /// Silence and our own cancellation also arrive as errors.
    func isExpected(_ error: NSError) -> Bool {
        guard error.domain == Constants.assistantErrorDomain
                || error.domain == Constants.localRecognitionErrorDomain else { return false }
        return error.code == Constants.noSpeechCode || Constants.cancelledCodes.contains(error.code)
    }

    func resumeFinalResultWaiter() {
        finalResultTimeout?.cancel()
        finalResultTimeout = nil
        finalResultWaiter?.resume()
        finalResultWaiter = nil
    }

    func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard rawType == AVAudioSession.InterruptionType.began.rawValue else { return }
            MainActor.assumeIsolated {
                self?.stopAudio()
                self?.continuation?.yield(.failed(.audio))
            }
        }
    }

    func stopAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
    }

    func deactivateSession() {
        Self.sessionQueue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func tearDown() {
        let wasActive = recognitionTask != nil || request != nil
        if wasActive {
            stopAudio()
            deactivateSession()
        }
        recognitionTask?.cancel()
        recognitionTask = nil
        request = nil
        continuation?.finish()
        continuation = nil
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        interruptionObserver = nil
        resumeFinalResultWaiter()
        lastTranscript = ""
        hasFinalResult = false
        isFinishing = false
    }
}
