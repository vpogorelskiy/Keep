/// Renames a tag on every transaction, favorite, draft and in the recent tags. Tags are never merged:
/// a name another tag already has is refused.
public protocol RenameTagUseCase {
    /// Renaming to the same name (after normalization) does nothing.
    /// - Throws: `TagNameError.empty` when nothing is left of `newName` after normalization, or
    ///   `TagNameError.alreadyExists` when another tag has that name; then nothing has changed. Or the
    ///   store or document error: the recent tags are unchanged, but a document write that fails after
    ///   the store write leaves favorites, drafts and the unused tag renamed while transactions get the
    ///   old name back (ADR 0040). The rename can be retried.
    func execute(
        tag: String,
        to newName: String
    ) async throws
}
