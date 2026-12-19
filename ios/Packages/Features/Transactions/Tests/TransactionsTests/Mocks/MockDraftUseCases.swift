import Combine
import CoreDomain
import Foundation
import TransactionsApi

/// Local drafts in memory, shared by the draft use case mocks below. Publishes like the real
/// repository after a confirm or delete.
@MainActor
final class MockDraftStore {
    var drafts: [Transaction] = []
    var loadError: Error?
    var confirmError: Error?
    var deleteError: Error?
    /// The ids `ConfirmDraftUseCase.transactionId(confirmingDraftId:)` gives drafts whose id was
    /// deleted before; other drafts keep their own.
    var replacementIds: [String: String] = [:]
    var transactionIdError: Error?
    private(set) var confirmed: [Transaction] = []
    /// `recordConfirmation` calls: (draft id, saved transaction id).
    private(set) var recordedConfirmations: [(draftId: String, transactionId: String)] = []
    private(set) var deletedIds: [String] = []
    /// Drafts removed after being saved another way (a split), not discarded.
    private(set) var deletedConfirmedIds: [String] = []
    let changes = PassthroughSubject<[TransactionDraft], Never>()

    /// Recurring drafts: the rule and day by draft id.
    var recurrences: [String: RecurrenceReference] = [:]
    /// Siri drafts' spoken text by draft id; the note stands in for the others.
    var spokenTexts: [String: String] = [:]
    /// Siri drafts still waiting for interpretation.
    var pendingInterpretationIds: Set<String> = []
    /// Apple Pay drafts: the card's name by draft id.
    var walletCards: [String: String] = [:]
    /// Apple Pay drafts: the merchant as Wallet sent it, by draft id.
    var walletMerchants: [String: String] = [:]

    var transactionDrafts: [TransactionDraft] {
        drafts.map {
            TransactionDraft(
                transaction: $0,
                spokenText: spokenTexts[$0.id] ?? $0.notes ?? "",
                pendingInterpretation: pendingInterpretationIds.contains($0.id) ? Data() : nil,
                recurrence: recurrences[$0.id],
                walletMerchant: walletMerchants[$0.id],
                walletCard: walletCards[$0.id]
            )
        }
    }

    func confirm(_ transaction: Transaction) {
        confirmed.append(transaction)
        drafts.removeAll { $0.id == transaction.id }
        changes.send(transactionDrafts)
    }

    func recordConfirmation(
        draftId: String,
        transactionId: String
    ) {
        recordedConfirmations.append((draftId, transactionId))
    }

    func delete(id: String) {
        deletedIds.append(id)
        drafts.removeAll { $0.id == id }
        changes.send(transactionDrafts)
    }

    func deleteConfirmed(id: String) {
        deletedConfirmedIds.append(id)
        drafts.removeAll { $0.id == id }
        changes.send(transactionDrafts)
    }
}

struct MockGetDraftsUseCase: GetDraftsUseCase {
    let store: MockDraftStore

    func execute() async throws -> [TransactionDraft] {
        if let error = await store.loadError { throw error }
        return await store.transactionDrafts
    }
    func execute(id: String) async throws -> TransactionDraft? {
        await store.transactionDrafts.first { $0.id == id }
    }
}

struct MockConfirmDraftUseCase: ConfirmDraftUseCase {
    let store: MockDraftStore

    func execute(transaction: Transaction) async throws {
        if let error = await store.confirmError { throw error }
        await store.confirm(transaction)
    }

    func transactionId(confirmingDraftId id: String) async throws -> String {
        if let error = await store.transactionIdError { throw error }
        return await store.replacementIds[id] ?? id
    }

    func recordConfirmation(
        ofDraftId draftId: String,
        savedAs transactionId: String
    ) async {
        await store.recordConfirmation(draftId: draftId, transactionId: transactionId)
    }
}

struct MockDeleteDraftUseCase: DeleteDraftUseCase {
    let store: MockDraftStore

    func execute(id: String) async throws {
        if let error = await store.deleteError { throw error }
        await store.delete(id: id)
    }

    func execute(confirmedDraftId id: String) async throws {
        if let error = await store.deleteError { throw error }
        await store.deleteConfirmed(id: id)
    }
}

struct MockObserveDraftsUseCase: ObserveDraftsUseCase {
    let store: MockDraftStore

    func execute() -> AnyPublisher<[TransactionDraft], Never> {
        MainActor.assumeIsolated { store.changes.eraseToAnyPublisher() }
    }
}
