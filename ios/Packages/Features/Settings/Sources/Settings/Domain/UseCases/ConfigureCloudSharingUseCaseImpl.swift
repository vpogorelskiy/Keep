import Foundation
import SettingsApi
import StorageApi

public final class ConfigureCloudSharingUseCaseImpl: ConfigureCloudSharingUseCase {
    // MARK: - Constructors

    public init(cloudSharing: CloudSharingConfigurable) {
        self.cloudSharing = cloudSharing
    }

    // MARK: - Public Methods

    public func execute(folderURL: URL, fileName: String) async throws {
        try await cloudSharing.configureSharedFile(folderURL: folderURL, fileName: fileName)
    }
    
    public func execute(folderURL: URL) async throws {
        try await cloudSharing.configureSharedFile(destinationURL: folderURL)
    }

    // MARK: - Private Variables

    private let cloudSharing: CloudSharingConfigurable
}

