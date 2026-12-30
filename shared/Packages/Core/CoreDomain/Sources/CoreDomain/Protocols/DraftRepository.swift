import Foundation

/// Drafts waiting for review (`TransactionDraft`).
///
/// Drafts are local-only, like favorites: kept in the local store on this device, never written to the
/// shared document, and untouched by hydration and rebuilds (ADR 0037).
public protocol DraftRepository {
    /// Every draft, oldest first.
    func getDrafts() async throws -> [TransactionDraft]
    func getDraft(id: String) async throws -> TransactionDraft?
    /// Inserts the draft, or replaces the one with the same id.
    func saveDraft(_ draft: TransactionDraft) async throws
    /// Replaces the draft only while it still waits for interpretation (`needsInterpretation`).
    ///
    /// Returns `false`, writing nothing, when it was deleted, confirmed or already filled in, so slow
    /// background work can't bring back a draft the user has dealt with.
    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool
    func deleteDraft(id: String) async throws
    /// Deletes the drafts of a recurring rule (`TransactionDraft.recurrence`): the rule was deleted,
    /// or made private on another device.
    func deleteDrafts(recurringRuleId: String) async throws
    /// Deletes every draft: "Erase all data", or another space file was opened.
    func deleteAllDrafts() async throws
    /// Follows every draft: the stored ones first, then the new list after each change.
    ///
    /// The first value is read from the store, never an empty placeholder. Each call starts its own
    /// stream, which ends when the task reading it is cancelled. A slow reader gets the latest list and
    /// misses the ones in between.
    func draftsUpdates() -> AsyncStream<[TransactionDraft]>
}
