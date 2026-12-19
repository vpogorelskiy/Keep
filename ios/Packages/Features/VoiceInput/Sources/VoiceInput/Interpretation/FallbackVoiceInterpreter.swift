import CoreUtilities
import Foundation

/// The language model when it can run, the regex parser otherwise.
///
/// On devices and languages it doesn't support, when it fails and when it takes too long.
public struct FallbackVoiceInterpreter: VoiceTransactionInterpreting {
    // MARK: - Constructors

    public init(
        languageModel: (any VoiceLanguageModelInterpreting)?,
        timeout: Duration = .seconds(8)
    ) {
        self.languageModel = languageModel
        self.timeout = timeout
    }

    // MARK: - Public Methods

    public func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async -> VoiceTransactionInterpretation {
        guard let languageModel, languageModel.isAvailable(for: context.locale) else {
            return regex.interpret(transcript, context: context, parser: .regex)
        }
        switch await race(languageModel, transcript: transcript, context: context) {
        case .finished(let interpretation):
            return interpretation
        case .failed:
            return regex.interpret(transcript, context: context, parser: .regex)
        case .timedOut:
            return regex.interpret(transcript, context: context, parser: .regexTimeout)
        }
    }

    // MARK: - Private Variables

    private let languageModel: (any VoiceLanguageModelInterpreting)?
    private let timeout: Duration
    private let regex = RegexVoiceInterpreter()
}

// MARK: - Private Types

private enum RaceOutcome {
    case finished(VoiceTransactionInterpretation)
    case failed
    case timedOut
}

// MARK: - Private Methods

private extension FallbackVoiceInterpreter {
    /// Unstructured on purpose: a task group would wait for a model that ignores cancellation.
    func race(
        _ languageModel: any VoiceLanguageModelInterpreting,
        transcript: String,
        context: VoiceInterpretationContext
    ) async -> RaceOutcome {
        let (outcomes, continuation) = AsyncStream.makeStream(of: RaceOutcome.self)
        let modelTask = Task {
            do {
                let interpretation = try await languageModel.interpret(transcript, context: context)
                continuation.yield(.finished(interpretation))
            } catch {
                Logger.shared.error("Voice input: language model failed: \(error.localizedDescription)")
                continuation.yield(.failed)
            }
        }
        let timeoutTask = Task { [timeout] in
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            continuation.yield(.timedOut)
        }
        var iterator = outcomes.makeAsyncIterator()
        let first = await iterator.next() ?? .failed
        modelTask.cancel()
        timeoutTask.cancel()
        continuation.finish()
        return first
    }
}
