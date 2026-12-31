import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi
import VoiceInput
import VoiceInputApi

/// The local draft store, in memory: the draft use cases below share it, so tests see one state.
@MainActor
final class InMemoryDraftStore {
    var drafts: [String: TransactionDraft] = [:]
    var readError: Error?
    var saveError: Error?
    private(set) var saveCount = 0

    func save(_ draft: TransactionDraft) throws {
        if let saveError { throw saveError }
        saveCount += 1
        drafts[draft.id] = draft
    }

    /// Like the real store: writes only while the stored draft still needs interpretation.
    func updateIfPending(_ draft: TransactionDraft) throws -> Bool {
        guard drafts[draft.id]?.needsInterpretation == true else { return false }
        try save(draft)
        return true
    }

    /// Adds a bare Siri draft, as the runner would.
    @discardableResult
    func addBareDraft(text: String = "5 coffee") throws -> TransactionDraft {
        let draft = try SiriVoiceRequest(text: text, overrides: VoiceEntryOverrides(), localeIdentifier: "en").bareDraft()
        drafts[draft.id] = draft
        return draft
    }
}

@MainActor
struct StoreGetDrafts: GetDraftsUseCase {
    let store: InMemoryDraftStore

    func execute() async throws -> [TransactionDraft] {
        if let error = store.readError { throw error }
        return store.drafts.values.sorted { $0.createdAt < $1.createdAt }
    }

    func execute(id: String) async throws -> TransactionDraft? {
        if let error = store.readError { throw error }
        return store.drafts[id]
    }
}

@MainActor
struct StoreSaveDraft: SaveDraftUseCase {
    let store: InMemoryDraftStore

    func execute(draft: TransactionDraft) async throws {
        try store.save(draft)
    }
}

@MainActor
struct StoreUpdatePendingDraft: UpdatePendingDraftUseCase {
    let store: InMemoryDraftStore

    func execute(draft: TransactionDraft) async throws -> Bool {
        try store.updateIfPending(draft)
    }
}

@MainActor
struct StoreDeleteDraft: DeleteDraftUseCase {
    let store: InMemoryDraftStore

    func execute(id: String) async throws {
        store.drafts[id] = nil
    }

    func execute(confirmedDraftId id: String) async throws {
        store.drafts[id] = nil
    }
}

/// Makes a draft like the real creator would, with a fixed summary.
@MainActor
final class StubVoiceDraftCreator: VoiceDraftCreating {
    var error: Error?
    /// Runs while "interpreting", e.g. the user deleting the draft meanwhile.
    var whileInterpreting: (() -> Void)?
    /// When set, interpreting waits until `release()`.
    var holds = false
    private(set) var madeIds: [String] = []
    static let summary = VoiceDraftSummary(amount: "$20.00", category: "Groceries", accounts: "Card")

    var waiterCount: Int { waiters.count }

    func release() {
        holds = false
        waiters.forEach { $0.resume() }
        waiters = []
    }

    func makeDraft(
        noteText: String,
        overrides: VoiceEntryOverrides,
        locale: Locale,
        id: String,
        now: Date
    ) async throws -> VoiceDraft {
        if holds {
            await withCheckedContinuation { waiters.append($0) }
        }
        whileInterpreting?()
        if let error { throw error }
        madeIds.append(id)
        let transaction = Transaction(id: id, type: .expense, fromAmount: 20, fromAccountId: "card", isDraft: true)
        return VoiceDraft(transaction: transaction, summary: Self.summary, parser: .regex)
    }

    private var waiters: [CheckedContinuation<Void, Never>] = []
}

/// `AnalyticsService` is `Sendable` with synchronous methods, so the recorded outcomes are guarded by
/// a lock instead of an actor.
final class OutcomeRecordingAnalytics: AnalyticsService, @unchecked Sendable {
    var outcomes: [String] { lock.withLock { recorded } }
    private var recorded: [String] = []
    private let lock = NSLock()

    func track(_ event: AnalyticsEvent) {
        guard let outcome = event.parameters["outcome"] else { return }
        lock.withLock { recorded.append(outcome) }
    }

    func recordError(_ error: Error, metadata: [String: String]) {}
    func setCollectionEnabled(_ enabled: Bool) {}
}

@MainActor
final class CountingBackgroundTasks: BackgroundTaskExtending {
    private(set) var begun = 0
    private(set) var ended = 0

    func begin(name: String) -> () -> Void {
        begun += 1
        return { [weak self] in self?.ended += 1 }
    }
}

@MainActor
struct StubProcessorDeps: SiriVoiceEntryProcessorDeps {
    let store: InMemoryDraftStore
    let voiceDraftCreator: any VoiceDraftCreating
    let draftNotifier: any DraftNotifying
    let analyticsService: any AnalyticsService

    var getDraftsUseCase: GetDraftsUseCase { StoreGetDrafts(store: store) }
    var updatePendingDraftUseCase: UpdatePendingDraftUseCase { StoreUpdatePendingDraft(store: store) }
    var deleteDraftUseCase: DeleteDraftUseCase { StoreDeleteDraft(store: store) }
}

@MainActor
struct StubRunnerDeps: SiriVoiceEntryRunnerDeps {
    let store: InMemoryDraftStore
    let siriVoiceEntryProcessor: SiriVoiceEntryProcessor
    let draftNotificationAuthorization: any NotificationAuthorizing
    let backgroundTaskExtender: any BackgroundTaskExtending
    let voiceRecognitionLocale = Locale(identifier: "en")

    var saveDraftUseCase: SaveDraftUseCase { StoreSaveDraft(store: store) }
}
