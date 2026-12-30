import Foundation

/// Links the app to a shared file in `folderURL`, creating it as `fileName` when one is given.
public protocol ConfigureCloudSharingUseCase {
    func execute(folderURL: URL, fileName: String) async throws
    func execute(folderURL: URL) async throws
}

