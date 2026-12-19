/// Unlinks the shared file and goes back to local storage.
public protocol DisableCloudSharingUseCase {
    func execute() async throws
}

