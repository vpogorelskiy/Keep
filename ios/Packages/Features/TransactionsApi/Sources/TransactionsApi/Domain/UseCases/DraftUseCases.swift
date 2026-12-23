import CoreDomain
import Foundation

/// Reads the drafts waiting for review: Siri saves them, the user confirms or deletes them.
///
/// Drafts are local-only and stored apart from transactions (ADR 0037).
public protocol GetDraftsUseCase {
    /// Returns every draft, oldest first.
    func execute() async throws -> [TransactionDraft]

    /// Returns the draft with `id`, or `nil` when there is none.
    func execute(id: String) async throws -> TransactionDraft?
}

/// Saves drafts.
public protocol SaveDraftUseCase {
    /// Inserts `draft`, or replaces the one with the same id.
    func execute(draft: TransactionDraft) async throws
}

/// Fills in a draft that still waits for interpretation.
public protocol UpdatePendingDraftUseCase {
    /// Replaces the draft only while it still waits for interpretation.
    ///
    /// - Returns: `false`, with nothing written, when the user deleted or confirmed the draft in the
    ///   meantime, or it was already filled in.
    func execute(draft: TransactionDraft) async throws -> Bool
}

/// Deletes drafts.
public protocol DeleteDraftUseCase {
    /// Deletes the draft without saving a transaction.
    ///
    /// Deleting the draft of a recurring rule is a skip: its day is added to the rule's skipped days
    /// first, synced for a shared rule, so the draft isn't generated again. When that fails the draft
    /// stays and the error is thrown.
    func execute(id: String) async throws

    /// Removes a draft whose content was already saved another way, such as a split confirmed from it.
    ///
    /// Nothing is skipped and no skip is reported: the saved transaction, under the occurrence id,
    /// keeps the generator from making the draft again.
    func execute(confirmedDraftId id: String) async throws
}

/// Follows the drafts.
public protocol ObserveDraftsUseCase {
    /// Streams every draft: the stored ones first, then all of them again after each change.
    ///
    /// Nothing arrives before the first read, so the first value may take a moment. Each call starts its own
    /// stream, which ends when the task reading it is cancelled.
    func execute() -> AsyncStream<[TransactionDraft]>
}

/// Turns drafts into transactions.
public protocol ConfirmDraftUseCase {
    /// Confirms a draft by saving it as a transaction.
    ///
    /// The transaction is validated and saved, and the draft with the same id is deleted. Calling this
    /// again with the same transaction updates it instead of creating a duplicate, which would count
    /// it twice in the balance. Once the transaction is saved, a failed draft delete is only logged:
    /// the confirm succeeded, and the leftover draft can be confirmed or deleted again safely.
    ///
    /// The transaction keeps the draft's id, a recurring draft's occurrence id, unless that id was
    /// deleted before: see ``transactionId(confirmingDraftId:)``.
    func execute(transaction: Transaction) async throws

    /// Returns the id a transaction confirmed from the draft `id` is saved under.
    ///
    /// That is the draft's own id, or a fresh one when the document deleted that id before, such as a
    /// recurring occurrence confirmed and then deleted on another device: the document silently
    /// refuses writes to a deleted id. This changes nothing. A split confirmed from a draft calls it;
    /// ``execute(transaction:)`` uses it itself.
    func transactionId(confirmingDraftId id: String) async throws -> String

    /// Records that the transaction, or split group, confirmed from the draft `draftId` is saved.
    ///
    /// Call it once the save succeeded, before the draft is deleted. When the transaction was saved
    /// under a fresh id (see ``transactionId(confirmingDraftId:)``), the draft's day is skipped on its
    /// rule, so the generator doesn't draft it again. A failed skip is only logged: the tombstone
    /// already stops the generator.
    func recordConfirmation(
        ofDraftId draftId: String,
        savedAs transactionId: String
    ) async
}

/// Keeps the app icon's badge equal to the number of drafts waiting for review (ADR 0069).
///
/// It counts every draft, whatever the Transactions list's filters show, and follows every change: a
/// draft saved by Siri or Apple Pay in a background launch, a confirm, a delete, and "delete all"
/// after Erase all data or another space file.
///
/// It is started from `AppLaunchTasks.run()`, also in a background launch for an App Intent.
@MainActor
public protocol DraftBadgeUpdating: AnyObject {
    /// Sets the badge from the stored drafts and follows every change. Later calls do nothing.
    func start()
}
