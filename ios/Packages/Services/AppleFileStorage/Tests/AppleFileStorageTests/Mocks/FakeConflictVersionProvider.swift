@testable import AppleFileStorage
import Foundation

/// A conflict copy at a URL, resolved by `markResolved()`.
final class FakeConflictVersion: DocumentConflictVersion {
    // MARK: - Public Variables

    let url: URL
    private(set) var isResolved = false

    // MARK: - Constructors

    init(url: URL) {
        self.url = url
    }

    // MARK: - Public Methods

    func markResolved() {
        isResolved = true
    }
}

/// Conflict copies without iCloud.
final class FakeConflictVersionProvider: DocumentConflictVersionProviding {
    // MARK: - Public Variables

    var versions: [URL: [FakeConflictVersion]] = [:]
    private(set) var removedURLs: [URL] = []

    // MARK: - Public Methods

    func addVersion(
        of fileURL: URL,
        contents: Data,
        in directory: URL
    ) throws -> FakeConflictVersion {
        let versionURL = directory.appendingPathComponent("conflict-\(UUID().uuidString).keep")
        try contents.write(to: versionURL)
        let version = FakeConflictVersion(url: versionURL)
        versions[fileURL, default: []].append(version)
        return version
    }

    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion] {
        versions[fileURL] ?? []
    }

    func removeOtherVersions(of fileURL: URL) throws {
        removedURLs.append(fileURL)
        versions[fileURL] = nil
    }
}
