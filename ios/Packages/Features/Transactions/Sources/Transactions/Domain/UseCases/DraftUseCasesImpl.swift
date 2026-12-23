import Analytics
import CombineCompat
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

public struct GetDraftsUseCaseImpl: GetDraftsUseCase {
    // MARK: - Constructors

    public init(repository: DraftRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [TransactionDraft] {
        try await repository.getDrafts()
    }

    public func execute(id: String) async throws -> TransactionDraft? {
        try await repository.getDraft(id: id)
    }

    // MARK: - Private Variables

    private let repository: DraftRepository
}

public struct SaveDraftUseCaseImpl: SaveDraftUseCase {
    // MARK: - Constructors

    public init(repository: DraftRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(draft: TransactionDraft) async throws {
        try await repository.saveDraft(draft)
    }

    // MARK: - Private Variables

    private let repository: DraftRepository
}

public protocol DeleteDraftUseCaseImplDeps {
    var draftRepository: DraftRepository { get }
    var recurringRuleRepository: RecurringRuleRepository { get }
    var analytics: any AnalyticsService { get }
}

public struct DeleteDraftUseCaseImpl: DeleteDraftUseCase {
    public typealias Deps = DeleteDraftUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(id: String) async throws {
        guard let recurrence = try await deps.draftRepository.getDraft(id: id)?.recurrence else {
            try await deps.draftRepository.deleteDraft(id: id)
            return
        }
        // Skip first: a draft deleted without its skip would be generated again on the next run.
        do {
            try await deps.recurringRuleRepository.addSkippedDay(recurrence.occurrenceDay, toRuleId: recurrence.ruleId)
        } catch is CancellationError {
            Logger.shared.info("[DeleteDraft] Cancelled before skipping \(recurrence.occurrenceDay) of rule \(recurrence.ruleId); draft \(id) stays")
            throw CancellationError()
        } catch {
            Logger.shared.error("[DeleteDraft] Can't skip \(recurrence.occurrenceDay) of rule \(recurrence.ruleId); draft \(id) stays: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .write)
            throw error
        }
        try await deps.draftRepository.deleteDraft(id: id)
        deps.analytics.track(.recurringDraftSkipped)
    }

    public func execute(confirmedDraftId id: String) async throws {
        try await deps.draftRepository.deleteDraft(id: id)
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Private Methods

private extension ConfirmDraftUseCaseImpl {
    /// Records the skip of a recurring draft's day, so the generator doesn't draft it again.
    ///
    /// That matters even without the tombstone, for a private rule's day on a device that never opens
    /// this document. The confirm goes on when this fails, because the tombstone already stops the
    /// generator here.
    func skipOccurrence(ofDraftId id: String) async {
        do {
            guard let recurrence = try await deps.draftRepository.getDraft(id: id)?.recurrence else { return }
            try await deps.recurringRuleRepository.addSkippedDay(recurrence.occurrenceDay, toRuleId: recurrence.ruleId)
            Logger.shared.info("[ConfirmDraft] Skipped \(recurrence.occurrenceDay) of rule \(recurrence.ruleId)")
        } catch is CancellationError {
            Logger.shared.info("[ConfirmDraft] Cancelled before skipping the day of draft \(id); the tombstone keeps it from being drafted")
        } catch {
            Logger.shared.error("[ConfirmDraft] Can't skip the day of draft \(id): \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .write)
        }
    }
}

public struct ObserveDraftsUseCaseImpl: ObserveDraftsUseCase {
    // MARK: - Constructors

    public init(repository: DraftRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[TransactionDraft], Never> {
        // TODO(KEEP-134): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.draftsUpdates() }
    }

    // MARK: - Private Variables

    private let repository: DraftRepository
}

public struct UpdatePendingDraftUseCaseImpl: UpdatePendingDraftUseCase {
    // MARK: - Constructors

    public init(repository: DraftRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(draft: TransactionDraft) async throws -> Bool {
        try await repository.updatePendingDraft(draft)
    }

    // MARK: - Private Variables

    private let repository: DraftRepository
}

public protocol ConfirmDraftUseCaseImplDeps {
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var createTransactionUseCase: CreateTransactionUseCase { get }
    var updateTransactionUseCase: UpdateTransactionUseCase { get }
    var draftRepository: DraftRepository { get }
    var recurringRuleRepository: RecurringRuleRepository { get }
    var analytics: any AnalyticsService { get }
    func isTransactionDeleted(id: String) async throws -> Bool
}

public struct ConfirmDraftUseCaseImpl: ConfirmDraftUseCase {
    public typealias Deps = ConfirmDraftUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(transaction: Transaction) async throws {
        var confirmed = transaction
        confirmed.isDraft = false
        let existing = try await deps.getTransactionsUseCase.execute(ids: [transaction.id])
        if existing.isEmpty {
            let id = try await transactionId(confirmingDraftId: transaction.id)
            try await deps.createTransactionUseCase.execute(transaction: confirmed.withId(id))
            await recordConfirmation(ofDraftId: transaction.id, savedAs: id)
        } else {
            try await deps.updateTransactionUseCase.execute(transaction: confirmed)
        }
        do {
            try await deps.draftRepository.deleteDraft(id: transaction.id)
        } catch {
            Logger.shared.error("[ConfirmDraft] Saved, but can't delete draft \(transaction.id): \(error)")
        }
    }

    public func transactionId(confirmingDraftId id: String) async throws -> String {
        guard try await deps.isTransactionDeleted(id: id) else { return id }
        let newId = UUID().uuidString
        Logger.shared.info("[ConfirmDraft] Draft id \(id) was deleted before (confirmed and deleted elsewhere): saving under \(newId)")
        return newId
    }

    public func recordConfirmation(
        ofDraftId draftId: String,
        savedAs transactionId: String
    ) async {
        guard transactionId != draftId else { return }
        await skipOccurrence(ofDraftId: draftId)
    }

    // MARK: - Private Variables

    private let deps: Deps
}
