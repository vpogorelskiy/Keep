import Foundation

/// Recurring rules of both scopes (`RecurringRule.Scope`).
///
/// Private rules are kept only on this device and written whenever asked. Shared rules are also in
/// the synced document, so their writes need an open document like other synced entities (they fail
/// with `DocumentUnavailableError` without one). A rule keeps its id when it changes scope, so its
/// occurrence ids, drafts and reminder settings stay attached to it.
public protocol RecurringRuleRepository {
    /// Every rule, private and shared, in the order they were created.
    func getRules() async throws -> [RecurringRule]
    func getRule(id: String) async throws -> RecurringRule?
    /// Inserts the rule, or replaces the one with the same id, in its `scope`. A rule stored in the
    /// other scope (its Create as changed) moves, keeping its id: private → shared writes it to the
    /// document; shared → private deletes it from the document, so other devices drop it.
    /// - Throws: `RecurringRuleValidationError` for a rule that breaks its invariants.
    func saveRule(_ rule: RecurringRule) async throws
    /// Deletes the rule in either scope; a shared one is deleted from the document too. Its drafts
    /// and reminder settings are the caller's to remove.
    func deleteRule(id: String) async throws
    /// Adds `day` to the rule's skipped days (a deleted draft), so it is never generated again.
    ///
    /// Does nothing when the rule is gone or already skips the day.
    func addSkippedDay(
        _ day: CalendarDay,
        toRuleId id: String
    ) async throws
    /// Deletes every private rule: "Erase all data", or another space file or a space copy was
    /// opened (`OpenSharedFileUseCaseImpl`, `OpenSpaceCopyUseCaseImpl`).
    func deleteAllPrivateRules() async throws
    /// Deletes the private copy of every rule that is also shared.
    ///
    /// A move between scopes interrupted halfway leaves the rule in both, and the shared copy wins.
    /// - Returns: the ids whose private copy was removed.
    @discardableResult
    func deleteLeftoverPrivateCopies() async throws -> [String]
    /// Follows every rule, as `getRules()` returns them, then the new list after each change.
    ///
    /// Changes from other devices arrive too. Each call starts its own stream, which ends when the task
    /// reading it is cancelled. A slow reader gets the latest list and misses the ones in between.
    func rulesUpdates() -> AsyncStream<[RecurringRule]>
}
