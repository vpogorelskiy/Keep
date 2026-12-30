import Foundation

/// Replaces the data on this device with a copy of a space file that won't sync.
public protocol OpenSpaceCopyUseCase {
    func execute(url: URL) async throws
}
