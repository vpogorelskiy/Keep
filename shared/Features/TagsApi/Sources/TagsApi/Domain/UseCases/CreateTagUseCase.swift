/// Keeps a new tag (normalized, `TagName`) on this device until a transaction uses it.
public protocol CreateTagUseCase {
    func execute(name: String) async throws
}
