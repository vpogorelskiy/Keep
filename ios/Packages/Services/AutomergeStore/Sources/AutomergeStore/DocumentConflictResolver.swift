import Automerge
import CoreUtilities
import Foundation

// MARK: - Protocols

/// A conflicting copy of the document file that the file system kept alongside the current one.
protocol DocumentConflictVersion {
    var url: URL { get }

    func markResolved()
}

/// Lists and discards the conflicting copies of a file.
protocol DocumentConflictVersionProviding {
    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion]
    func removeOtherVersions(of fileURL: URL) throws
}

protocol DocumentConflictResolving {
    /// Merges every unresolved conflict copy of `fileURL` into `document` and discards the copies.
    ///
    /// - Returns: `true` when at least one copy was merged.
    func resolveConflicts(of fileURL: URL, into document: Document) throws -> Bool
}

// MARK: - Implementation

/// Resolves iCloud file conflicts for the Automerge document.
///
/// When two devices save the shared file while offline, iCloud keeps one version as the current
/// file and the other as an unresolved `NSFileVersion`. Because both are Automerge documents,
/// merging every conflict copy into the live document recovers all changes from all devices.
final class DocumentConflictResolver {

    // MARK: - Constructors

    init(versionProvider: DocumentConflictVersionProviding = FileVersionConflictProvider()) {
        self.versionProvider = versionProvider
    }

    // MARK: - Private Variables

    private let versionProvider: DocumentConflictVersionProviding
}

// MARK: - DocumentConflictResolving

extension DocumentConflictResolver: DocumentConflictResolving {
    func resolveConflicts(of fileURL: URL, into document: Document) throws -> Bool {
        let versions = versionProvider.unresolvedVersions(of: fileURL)
        guard !versions.isEmpty else { return false }

        Logger.shared.info("DocumentConflictResolver: merging \(versions.count) conflict version(s) of '\(fileURL.lastPathComponent)'")
        for version in versions {
            let data = try Data(contentsOf: version.url)
            let incoming = try Document(data)
            try document.merge(other: incoming)
        }

        // A copy that failed to merge must survive for the next attempt, so none is discarded before all merged.
        try versionProvider.removeOtherVersions(of: fileURL)
        versions.forEach { $0.markResolved() }
        return true
    }
}

// MARK: - FileVersionConflictProvider

struct FileVersionConflictProvider: DocumentConflictVersionProviding {
    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion] {
        NSFileVersion.unresolvedConflictVersionsOfItem(at: fileURL)?.map(FileVersionConflict.init) ?? []
    }

    func removeOtherVersions(of fileURL: URL) throws {
        try NSFileVersion.removeOtherVersionsOfItem(at: fileURL)
    }
}

private struct FileVersionConflict: DocumentConflictVersion {
    let version: NSFileVersion

    var url: URL { version.url }

    func markResolved() {
        version.isResolved = true
    }
}
