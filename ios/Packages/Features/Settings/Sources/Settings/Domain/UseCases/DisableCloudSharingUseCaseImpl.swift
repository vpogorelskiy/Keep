import SettingsApi
import StorageApi

public final class DisableCloudSharingUseCaseImpl: DisableCloudSharingUseCase {
    // MARK: - Constructors

    public init(cloudSharing: CloudSharingConfigurable) {
        self.cloudSharing = cloudSharing
    }

    // MARK: - Public Methods

    public func execute() async throws {
        try await cloudSharing.disableSharing()
    }

    // MARK: - Private Variables

    private let cloudSharing: CloudSharingConfigurable
}

