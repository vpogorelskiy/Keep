import Foundation

// MARK: - Protocols

/// A conflicting copy of the document file that the file system kept alongside the current one.
protocol DocumentConflictVersion {
    var url: URL { get }

    func markResolved()
}

/// Lists and discards the conflicting copies of a file. Abstracted so tests can supply
/// conflict copies without iCloud.
protocol DocumentConflictVersionProviding {
    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion]
    func removeOtherVersions(of fileURL: URL) throws
}

// MARK: - FileVersionConflictProvider

/// `NSFileVersion`-backed provider used in production.
///
/// When two devices save the shared file while offline, iCloud keeps one version as the current
/// file and the other as an unresolved `NSFileVersion`. The store merges every copy into the live
/// document (both are Automerge documents, so nothing is lost) and then the copies are removed.
struct FileVersionConflictProvider: DocumentConflictVersionProviding {
    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion] {
        NSFileVersion.unresolvedConflictVersionsOfItem(at: fileURL)?.map(FileVersionConflict.init) ?? []
    }

    func removeOtherVersions(of fileURL: URL) throws {
        try NSFileVersion.removeOtherVersionsOfItem(at: fileURL)
    }
}

// MARK: - FileVersionConflict

private struct FileVersionConflict: DocumentConflictVersion {
    let version: NSFileVersion

    var url: URL { version.url }

    func markResolved() {
        version.isResolved = true
    }
}
