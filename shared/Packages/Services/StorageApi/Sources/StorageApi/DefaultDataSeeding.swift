/// Adds the default categories and accounts to the space.
public protocol DefaultDataSeeding: AnyObject {
    /// Seeds the defaults, skipping those whose ids already exist. Defaults the user deleted earlier
    /// are restored.
    func seedDefaultData() async throws
}
