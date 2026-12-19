import Foundation

/// Opens an existing shared file and replaces the local data with it.
public protocol OpenSharedFileUseCase {
    func execute(url: URL) async throws
}

