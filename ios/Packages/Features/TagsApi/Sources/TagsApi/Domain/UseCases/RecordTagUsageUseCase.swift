/// Records that the user used tags.
public protocol RecordTagUsageUseCase {
    /// Records usage of the given tags (normalized, `TagName`), moving them to the front of the
    /// recent-tags ordering.
    func execute(tags: [String])
}
