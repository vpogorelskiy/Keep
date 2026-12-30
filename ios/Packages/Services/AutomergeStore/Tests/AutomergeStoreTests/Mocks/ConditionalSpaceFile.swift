import Analytics
import AutomergeStoreApi
import Foundation
import StorageApi
import TestSupport

/// A conditional-write space file held in memory, like a Google Drive file with an ETag: a write
/// applies only when the caller expects the current version, otherwise it returns `.versionMismatch`
/// with the remote bytes.
///
/// The store writes a file that keeps its changes in the background, so the state is behind a lock.
final class ConditionalSpaceFile: SpaceFile, @unchecked Sendable {
    // MARK: - Public Variables

    let url: URL
    weak var delegate: SpaceFileDelegate?
    /// The remote file's bytes.
    var remoteContents: Data { locked { $0.remoteContents } }
    /// Successful writes, and writes refused as `.versionMismatch`.
    var writeCount: Int { locked { $0.writeCount } }
    var mismatchCount: Int { locked { $0.mismatchCount } }
    var hasUnwrittenChanges: Bool { locked { $0.hasUnwrittenChanges } }
    /// Runs before each write: e.g. another device writing the remote file in between.
    var beforeWrite: (() -> Void)?
    /// Holds writes back until it opens.
    var writeGate: AsyncGate?

    /// Makes `write` throw.
    var failsWrites: Bool {
        get { locked { $0.failsWrites } }
        set { locked { $0.failsWrites = newValue } }
    }

    /// Whether it keeps the changes on this device before they are written, like Android's shared file.
    var keepsChanges: Bool {
        get { locked { $0.keepsChanges } }
        set { locked { $0.keepsChanges = newValue } }
    }

    /// Makes `keepChanges` throw.
    var failsKeeping: Bool {
        get { locked { $0.failsKeeping } }
        set { locked { $0.failsKeeping = newValue } }
    }

    // MARK: - Constructors

    init(
        url: URL,
        contents: Data
    ) {
        self.url = url
        state = State(remoteContents: contents)
    }

    // MARK: - Public Methods

    /// Another device wrote the file.
    func writeRemotely(_ contents: Data) {
        locked { $0.setRemote(contents) }
    }

    func open() async throws -> SpaceFileVersion? {
        let (contents, version) = locked { ($0.remoteContents, $0.version) }
        try delegate?.spaceFileDidOpen(with: contents)
        return version
    }

    func keepChanges() throws -> Bool {
        try locked { state in
            if state.failsKeeping {
                throw DocumentOpenError.readFailed(description: "Simulated full disk")
            }
            state.hasUnwrittenChanges = state.keepsChanges
            return state.keepsChanges
        }
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        await writeGate?.wait()
        beforeWrite?()
        if failsWrites {
            throw DocumentOpenError.readFailed(description: "Simulated write failure")
        }
        guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
        let contents = try delegate.spaceFileContentsForWrite()
        return locked { state in
            guard version == state.version else {
                state.mismatchCount += 1
                return .versionMismatch(contents: state.remoteContents, version: state.version)
            }
            state.setRemote(contents)
            state.writeCount += 1
            state.hasUnwrittenChanges = false
            return .written(state.version)
        }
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

    // MARK: - Private Variables

    fileprivate struct State {
        var remoteContents: Data
        var remoteVersion = 1
        var writeCount = 0
        var mismatchCount = 0
        var failsWrites = false
        var keepsChanges = false
        var failsKeeping = false
        var hasUnwrittenChanges = false

        var version: SpaceFileVersion { SpaceFileVersion("etag-\(remoteVersion)") }

        mutating func setRemote(_ contents: Data) {
            remoteContents = contents
            remoteVersion += 1
        }
    }

    private let lock = NSLock()
    private var state: State
}

// MARK: - Private Methods

private extension ConditionalSpaceFile {
    func locked<T>(_ body: (inout State) throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body(&state)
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
