import Assets
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi
import VoiceInputApi

/// What Siri says at the end of a voice entry.
public enum SiriVoiceAnswer: Equatable {
    /// Saved in time.
    ///
    /// The summary is `nil` when there is nothing new to read back (filled in earlier, handled by the user
    /// meanwhile, or kept as a plain draft).
    case saved(VoiceDraftSummary?)
    case notSaved(VoiceEntryFailure)
    /// The draft is stored and still being filled in.
    ///
    /// `willNotify`: a notification will tell the user the result.
    case accepted(willNotify: Bool)

    public var text: String {
        switch self {
        case .saved(let summary):
            guard let summary, !summary.text.isEmpty else { return Strings.VoiceInput.siriDraftSaved }
            return Strings.VoiceInput.siriDraftSaved(summary: summary.text)
        case .notSaved(let failure):
            return failure.message
        case .accepted(willNotify: true):
            return Strings.VoiceInput.siriAcceptedNotify
        case .accepted(willNotify: false):
            return Strings.VoiceInput.siriAcceptedOpenApp
        }
    }
}

@MainActor
public protocol SiriVoiceEntryRunnerDeps {
    var saveDraftUseCase: SaveDraftUseCase { get }
    var siriVoiceEntryProcessor: SiriVoiceEntryProcessor { get }
    var draftNotificationAuthorization: any NotificationAuthorizing { get }
    var backgroundTaskExtender: any BackgroundTaskExtending { get }
    var voiceRecognitionLocale: Locale { get }
}

/// One Siri voice entry (ADR 0036, 0037): saves the text as a bare local draft, then
/// gives filling it in `answerBudget` to finish. In time, Siri reads the draft back; otherwise Siri says
/// it's accepted and the work goes on in the background, or on the next launch if the app is suspended.
@MainActor
public final class SiriVoiceEntryRunner {
    public typealias Deps = SiriVoiceEntryRunnerDeps

    // MARK: - Public Variables

    /// How long Siri waits for the draft before answering "accepted". Apple doesn't document
    /// Siri's own limit for an intent (about 10 s is reported); tune this on a device.
    public static let standardAnswerBudget: Duration = .milliseconds(2500)

    // MARK: - Constructors

    public init(
        deps: Deps,
        answerBudget: Duration = SiriVoiceEntryRunner.standardAnswerBudget
    ) {
        self.deps = deps
        self.answerBudget = answerBudget
    }

    // MARK: - Public Methods

    public func run(
        text: String,
        overrides: VoiceEntryOverrides
    ) async -> SiriVoiceAnswer {
        // Started first, so a suspension during the save can't cut the run short.
        let endBackgroundTask = deps.backgroundTaskExtender.begin(name: Constants.backgroundTaskName)
        guard let draft = await saveBareDraft(text: text, overrides: overrides) else {
            endBackgroundTask()
            return .notSaved(.failed)
        }

        let processor = deps.siriVoiceEntryProcessor
        let saving = Task {
            let outcome = await processor.process(draftId: draft.id, trigger: .siri)
            endBackgroundTask()
            return outcome
        }

        guard let outcome = await firstResult(of: saving, within: answerBudget) else {
            return await accepted()
        }
        return await answer(for: outcome)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let answerBudget: Duration

    // MARK: - Constants

    private enum Constants {
        static let backgroundTaskName = "SiriVoiceEntry"
    }
}

// MARK: - Private Methods

private extension SiriVoiceEntryRunner {
    /// The draft that keeps what was said through a suspension.
    ///
    /// `nil` when there is nothing to keep or it can't be stored, so nothing is promised.
    func saveBareDraft(
        text: String,
        overrides: VoiceEntryOverrides
    ) async -> TransactionDraft? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            Logger.shared.info("[SiriVoiceEntry] Nothing was said; nothing to save")
            return nil
        }
        let request = SiriVoiceRequest(
            text: text,
            overrides: overrides,
            localeIdentifier: deps.voiceRecognitionLocale.identifier
        )
        do {
            let draft = try request.bareDraft()
            try await deps.saveDraftUseCase.execute(draft: draft)
            return draft
        } catch {
            Logger.shared.error("[SiriVoiceEntry] Can't store the bare draft: \(error)")
            return nil
        }
    }

    func answer(for outcome: VoiceEntryOutcome) async -> SiriVoiceAnswer {
        switch outcome {
        case .saved(let summary):
            return .saved(summary)
        case .alreadyFilledIn, .handledByUser, .keptAsIs:
            return .saved(nil)
        case .notSaved(let failure):
            return .notSaved(failure)
        case .pending:
            return await accepted()
        }
    }

    func accepted() async -> SiriVoiceAnswer {
        .accepted(willNotify: await deps.draftNotificationAuthorization.permission().canDeliver)
    }

    /// The task's result, or `nil` if `limit` passes first. The task keeps running either way.
    func firstResult(
        of task: Task<VoiceEntryOutcome, Never>,
        within limit: Duration
    ) async -> VoiceEntryOutcome? {
        let (results, continuation) = AsyncStream.makeStream(of: VoiceEntryOutcome?.self)
        let waiter = Task {
            continuation.yield(await task.value)
        }
        let timer = Task {
            try? await Task.sleep(for: limit)
            guard !Task.isCancelled else { return }
            continuation.yield(nil)
        }
        var iterator = results.makeAsyncIterator()
        let first = await iterator.next().flatMap { $0 }
        waiter.cancel()
        timer.cancel()
        continuation.finish()
        return first
    }
}
