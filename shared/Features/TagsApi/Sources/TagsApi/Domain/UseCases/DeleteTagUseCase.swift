/// Removes a tag from every transaction, favorite, draft, the unused tags and the recent tags.
public protocol DeleteTagUseCase {
    /// - Throws: the store or document error; then the recent tags are unchanged.
    func execute(tag: String) async throws
}
