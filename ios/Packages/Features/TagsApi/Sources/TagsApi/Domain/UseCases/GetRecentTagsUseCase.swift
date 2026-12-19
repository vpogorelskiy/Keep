/// Returns the tags the user used recently.
public protocol GetRecentTagsUseCase {
    /// Returns the most recently used tags, most-recent first.
    func execute() -> [String]
}