import Foundation

/// Tags: the ones top-level transactions use, plus the ones created on this device that nothing uses
/// yet. The list is derived; there is no tag entity in the shared document (ADR 0040).
public protocol TagRepository {
    /// Every tag name, used or not, sorted.
    func getAllTags() async throws -> [String]
    /// Keeps a new tag (normalized, `TagName`) on this device until a transaction uses it.
    func addTag(_ name: String) async throws
    /// Replaces this device's list of unused tags; tags transactions use aren't affected.
    func saveAll(_ tags: [String]) async throws
    /// Forgets an unused tag of this device; transactions keep their tags (see `removeTag`).
    func deleteTag(_ name: String) async throws

    /// Every tag with the number of top-level transactions using it (0 for unused local tags).
    func tagUsage() async throws -> [TagUsage]
    /// Follows ``tagUsage()``: the current list first, then the new one when transactions or tags change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func tagUsageUpdates() -> AsyncStream<[TagUsage]>
    /// Renames the tag on every transaction, favorite, draft and recurring rule that has it, in one
    /// write; onto an existing tag it merges. `newName` is normalized; throws `TagNameError.empty` if
    /// nothing is left.
    func renameTag(_ name: String, to newName: String) async throws
    /// Removes the tag from every transaction, favorite, draft and recurring rule that has it and from
    /// the unused tags, in one write.
    func removeTag(_ name: String) async throws
}
