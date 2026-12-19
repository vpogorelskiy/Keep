import Analytics
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi
import VoiceInputApi

/// Makes a draft from a sentence; `VoiceTransactionDraftCreator` (this package), wired in Integration.
public protocol VoiceDraftCreating {
    func makeDraft(
        noteText: String,
        overrides: VoiceEntryOverrides,
        locale: Locale,
        id: String,
        now: Date
    ) async throws -> VoiceDraft
}

extension VoiceTransactionDraftCreator: VoiceDraftCreating {}

/// What became of a Siri entry.
public enum VoiceEntryOutcome: Equatable {
    case saved(VoiceDraftSummary)
    /// An earlier attempt had filled the draft in.
    case alreadyFilledIn
    /// The user confirmed or deleted the draft while it was waiting.
    case handledByUser
    /// Its request couldn't be read: it stays as a plain draft with what was said as its note.
    case keptAsIs
    /// It won't be saved; the user was notified and the draft deleted.
    case notSaved(VoiceEntryFailure)
    /// The draft stays as it is and is tried again on the next launch or return to the app.
    case pending
}

/// Why a Siri entry isn't saved. Siri's answer and the notification both say `message`.
public enum VoiceEntryFailure: Equatable {
    case noAccount
    /// Nothing was said, the draft couldn't be stored, or interpreting kept failing.
    case failed

    public var message: String {
        switch self {
        case .noAccount:
            Strings.VoiceInput.noDefaultAccount
        case .failed:
            Strings.VoiceInput.siriNotSaved
        }
    }
}

/// Who started processing an entry, for analytics.
public enum VoiceEntryTrigger: Equatable {
    /// The Siri run that saved it (answered in time or finished in the background).
    case siri
    /// A later launch or return to the app.
    case retry
}

@MainActor
public protocol SiriVoiceEntryProcessorDeps {
    var getDraftsUseCase: GetDraftsUseCase { get }
    var updatePendingDraftUseCase: UpdatePendingDraftUseCase { get }
    var deleteDraftUseCase: DeleteDraftUseCase { get }
    var voiceDraftCreator: any VoiceDraftCreating { get }
    var draftNotifier: any DraftNotifying { get }
    var analyticsService: any AnalyticsService { get }
}

/// Fills in Siri drafts that still need interpretation (ADR 0036, 0037). The Siri run and a launch
/// retry asking for the same draft share one attempt, so it can't be announced twice, and only one
/// retry pass runs at a time. Every write is conditional (`UpdatePendingDraftUseCase`): if the user
/// confirmed or deleted the draft while it was being interpreted, nothing is written or announced.
@MainActor
public final class SiriVoiceEntryProcessor {
    public typealias Deps = SiriVoiceEntryProcessorDeps

    // MARK: - Public Variables

    /// Drafts a Siri run asked for while they were being processed, for analytics (`.siri` vs `.siriRetry`).
    public private(set) var siriDraftIds: Set<String> = []

    /// After how many failed interpretations of one draft to give up (giving up happens on that
    /// failure: 5 means 4 retries).
    public struct Limits {
        public static let standard = Limits(maximumFailedAttempts: 5)

        let maximumFailedAttempts: Int

        public init(maximumFailedAttempts: Int) {
            self.maximumFailedAttempts = maximumFailedAttempts
        }
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        limits: Limits = .standard
    ) {
        self.deps = deps
        self.limits = limits
    }

    // MARK: - Public Methods

    public func process(
        draftId: String,
        trigger: VoiceEntryTrigger
    ) async -> VoiceEntryOutcome {
        // Counted as a Siri entry even when a retry pass got to it first.
        if trigger == .siri { siriDraftIds.insert(draftId) }
        if let running = inFlight[draftId] {
            return await running.value
        }
        let task = Task {
            let outcome = await self.attempt(draftId: draftId)
            self.inFlight[draftId] = nil
            self.siriDraftIds.remove(draftId)
            return outcome
        }
        inFlight[draftId] = task
        return await task.value
    }

    /// Every draft that still needs interpretation, oldest first. A pass already running is joined
    /// instead of starting a second one.
    public func processPending() async {
        if let pendingPass {
            await pendingPass.value
            return
        }
        let pass = Task {
            await self.runPendingPass()
            self.pendingPass = nil
        }
        pendingPass = pass
        await pass.value
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let limits: Limits
    private var inFlight: [String: Task<VoiceEntryOutcome, Never>] = [:]
    private var pendingPass: Task<Void, Never>?
}

// MARK: - Private Methods

private extension SiriVoiceEntryProcessor {
    func runPendingPass() async {
        let pending: [TransactionDraft]
        do {
            pending = try await deps.getDraftsUseCase.execute().filter(\.needsInterpretation)
        } catch {
            Logger.shared.error("[SiriVoiceEntry] Retry pass can't read drafts; trying again next time: \(error)")
            return
        }
        guard !pending.isEmpty else { return }
        Logger.shared.info("[SiriVoiceEntry] Retry pass: \(pending.count) draft(s) to fill in")
        for draft in pending {
            _ = await process(draftId: draft.id, trigger: .retry)
        }
    }

    func attempt(draftId: String) async -> VoiceEntryOutcome {
        let draft: TransactionDraft
        do {
            guard let found = try await deps.getDraftsUseCase.execute(id: draftId) else { return .handledByUser }
            guard found.needsInterpretation else { return .alreadyFilledIn }
            draft = found
        } catch {
            // Reading failed, so nothing is known about the draft: try again later.
            Logger.shared.error("[SiriVoiceEntry] Can't read draft \(draftId): \(error)")
            return .pending
        }
        let request: SiriVoiceRequest
        do {
            request = try SiriVoiceRequest.decoded(from: draft.pendingInterpretation ?? Data())
        } catch {
            Logger.shared.error("[SiriVoiceEntry] Draft \(draftId) has an unreadable request (\(error)); keeping it as is")
            return await keepAsIs(draft)
        }
        return await interpret(draft, request: request)
    }

    func interpret(
        _ draft: TransactionDraft,
        request: SiriVoiceRequest
    ) async -> VoiceEntryOutcome {
        do {
            let made = try await deps.voiceDraftCreator.makeDraft(
                noteText: request.text,
                overrides: request.overrides,
                locale: Locale(identifier: request.localeIdentifier),
                id: draft.id,
                now: draft.createdAt
            )
            var completed = draft
            completed.replaceTransaction(made.transaction)
            completed.pendingInterpretation = nil
            guard try await deps.updatePendingDraftUseCase.execute(draft: completed) else { return .handledByUser }
            deps.analyticsService.track(.voiceInputFinished(
                outcome: siriDraftIds.contains(draft.id) ? .siri : .siriRetry,
                parser: made.parser
            ))
            await deps.draftNotifier.postDraftSaved(made.summary, spokenText: draft.spokenText, draftId: draft.id)
            return .saved(made.summary)
        } catch VoiceTransactionDraftCreator.Error.noDefaultAccount {
            return await giveUp(draft, failure: .noAccount)
        } catch {
            Logger.shared.error("[SiriVoiceEntry] Interpreting draft \(draft.id) failed: \(error)")
            return await recordFailedAttempt(draft, request: request)
        }
    }

    func recordFailedAttempt(
        _ draft: TransactionDraft,
        request: SiriVoiceRequest
    ) async -> VoiceEntryOutcome {
        var updatedRequest = request
        updatedRequest.failedAttempts += 1
        guard updatedRequest.failedAttempts < limits.maximumFailedAttempts else {
            return await giveUp(draft, failure: .failed)
        }
        do {
            var updated = draft
            updated.pendingInterpretation = try updatedRequest.encoded()
            return try await deps.updatePendingDraftUseCase.execute(draft: updated) ? .pending : .handledByUser
        } catch {
            // Without a stored count the limit would never apply: give up now.
            Logger.shared.error("[SiriVoiceEntry] Can't store the failed attempt: \(error)")
            return await giveUp(draft, failure: .failed)
        }
    }

    /// Stops interpreting and leaves the draft as it is for the user to finish. If even that can't
    /// be stored, it stays pending and is tried again.
    func keepAsIs(_ draft: TransactionDraft) async -> VoiceEntryOutcome {
        var kept = draft
        kept.pendingInterpretation = nil
        do {
            return try await deps.updatePendingDraftUseCase.execute(draft: kept) ? .keptAsIs : .handledByUser
        } catch {
            Logger.shared.error("[SiriVoiceEntry] Can't stop interpreting draft \(draft.id): \(error)")
            return .pending
        }
    }

    func giveUp(
        _ draft: TransactionDraft,
        failure: VoiceEntryFailure
    ) async -> VoiceEntryOutcome {
        // The user may have confirmed or deleted it meanwhile: then there is nothing to give up.
        guard (try? await deps.getDraftsUseCase.execute(id: draft.id))?.needsInterpretation == true else {
            return .handledByUser
        }
        do {
            try await deps.deleteDraftUseCase.execute(id: draft.id)
        } catch {
            // Keep it as a plain draft instead, so later passes don't announce it again.
            Logger.shared.error("[SiriVoiceEntry] Can't delete draft \(draft.id): \(error); keeping it as is")
            _ = await keepAsIs(draft)
        }
        deps.analyticsService.track(.voiceInputFinished(outcome: .siriNotSaved))
        await deps.draftNotifier.postNotSaved(failure, spokenText: draft.spokenText)
        return .notSaved(failure)
    }
}
