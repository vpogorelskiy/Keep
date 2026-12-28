import Analytics
import AutomergeStoreApi
import Foundation
import StorageApi

/// A conditional-write space file held in memory, like a Google Drive file with an ETag: a write
/// applies only when the caller expects the current version, otherwise it returns `.versionMismatch`
/// with the remote bytes.
final class ConditionalSpaceFile: SpaceFile {
    // MARK: - Public Variables

    let url: URL
    weak var delegate: SpaceFileDelegate?
    /// The remote file's bytes and version.
    private(set) var remoteContents: Data
    private(set) var remoteVersion = 1
    /// Successful writes, and writes refused as `.versionMismatch`.
    private(set) var writeCount = 0
    private(set) var mismatchCount = 0
    /// Runs before each write: e.g. another device writing the remote file in between.
    var beforeWrite: (() -> Void)?
    /// Makes `write` throw.
    var failsWrites = false
    /// Whether it keeps what it couldn't write, like Android's shared file.
    var keepsFailedWrites = false
    private(set) var hasUnwrittenChanges = false

    // MARK: - Constructors

    init(
        url: URL,
        contents: Data
    ) {
        self.url = url
        remoteContents = contents
    }

    // MARK: - Public Methods

    /// Another device wrote the file.
    func writeRemotely(_ contents: Data) {
        remoteContents = contents
        remoteVersion += 1
    }

    func open() async throws -> SpaceFileVersion? {
        try delegate?.spaceFileDidOpen(with: remoteContents)
        return version(remoteVersion)
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        beforeWrite?()
        hasUnwrittenChanges = keepsFailedWrites
        if failsWrites {
            throw DocumentOpenError.readFailed(description: "Simulated write failure")
        }
        guard version == self.version(remoteVersion) else {
            mismatchCount += 1
            return .versionMismatch(contents: remoteContents, version: self.version(remoteVersion))
        }
        guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
        remoteContents = try delegate.spaceFileContentsForWrite()
        remoteVersion += 1
        writeCount += 1
        hasUnwrittenChanges = false
        return .written(self.version(remoteVersion))
    }

    func setNeedsWrite() {}

    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        []
    }

    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {}

    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        .unchanged
    }

    func close() async {}

    func closeDiscardingChanges() async {}
}

// MARK: - Private Methods

private extension ConditionalSpaceFile {
    func version(_ number: Int) -> SpaceFileVersion {
        SpaceFileVersion("etag-\(number)")
    }
}

// MARK: - SingleFileProvider

/// Hands out one given file as the current file.
final class SingleFileProvider: SpaceFileProvider {
    // MARK: - Public Variables

    let file: SpaceFile
    let linkedFileURL: URL? = nil
    let hasLink = false

    var localFileURL: URL {
        file.url
    }

    // MARK: - Constructors

    init(file: SpaceFile) {
        self.file = file
    }

    // MARK: - Public Methods

    func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        (file, true)
    }

    func existingFile(at url: URL, onDownloading: @escaping () -> Void) async throws -> SpaceFile {
        throw DocumentOpenError.missing
    }

    func createLinkedFile(in folderURL: URL, fileName: String, contents: Data) throws -> SpaceFile {
        throw DocumentOpenError.accessDenied
    }

    func linkFile(at url: URL) throws -> SpaceFile {
        throw DocumentOpenError.accessDenied
    }

    func link(_ url: URL) throws {}

    func unlink() {}

    func replaceLocalFile(with contents: Data, keepingBackup: Bool) throws -> SpaceFile {
        throw DocumentOpenError.accessDenied
    }

    func localFileContents() -> Data? {
        nil
    }

    func restoreLocalFile(_ contents: Data?) {}

    func writeTemporaryCopy(_ contents: Data) throws -> URL {
        throw DocumentOpenError.accessDenied
    }

    func writeNewDocument(name: String, contents: Data) throws -> URL {
        throw DocumentOpenError.accessDenied
    }

    func openError(from error: Error) -> DocumentOpenError {
        error as? DocumentOpenError ?? .readFailed(description: String(describing: error))
    }
}

// MARK: - SpyAnalyticsService

/// Records the errors the store tracks.
final class SpyAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    var recordedErrorMetadata: [[String: String]] {
        lock.withLock { metadata }
    }

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {}

    func recordError(_ error: Error, metadata: [String: String]) {
        lock.withLock { self.metadata.append(metadata) }
    }

    func setCollectionEnabled(_ enabled: Bool) {}

    // MARK: - Private Variables

    private let lock = NSLock()
    private var metadata: [[String: String]] = []
}
