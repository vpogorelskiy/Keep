import AutomergeStoreApi
import Foundation
import StorageApi

/// A `SpaceFileProvider` over plain files, without UIDocument or iCloud: reads and writes the bytes
/// with `Data`. For tests of the store's document handling; the Apple provider has its own tests
/// (AppleFileStorageTests) and is tested with the store in IntegrationTests.
final class PlainFileSpaceFileProvider: SpaceFileProvider {
    // MARK: - Public Variables

    let localFileURL: URL
    /// The files handed out, newest last.
    private(set) var files: [PlainSpaceFile] = []
    /// Conflict copies the next file handed out reports.
    var conflictCopiesOfNextFile: [Data] = []
    /// Makes the files ``replaceLocalFile(with:keepingBackup:)`` returns fail to open.
    var failsOpeningReplacedFiles = false
    private(set) var removedKeptChanges = 0

    var linkedFileURL: URL? {
        linkedURL
    }

    var hasLink: Bool {
        linkedURL != nil
    }

    // MARK: - Constructors

    init(localFileURL: URL) {
        self.localFileURL = localFileURL
    }

    // MARK: - Public Methods

    func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        if let linkedURL {
            return (makeFile(at: linkedURL), true)
        }
        if !FileManager.default.fileExists(atPath: localFileURL.path) {
            try initialContents.write(to: localFileURL, options: .atomic)
        }
        return (makeFile(at: localFileURL), false)
    }

    func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        guard FileManager.default.fileExists(atPath: url.path) else { throw DocumentOpenError.missing }
        return makeFile(at: url)
    }

    func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        let url = folderURL.appendingPathComponent(AutomergeDocumentFileNaming.sanitizedDocumentFileName(preferred: fileName))
        try contents.write(to: url, options: .atomic)
        linkedURL = url
        return makeFile(at: url)
    }

    func linkFile(at url: URL) throws -> SpaceFile {
        linkedURL = url
        return makeFile(at: url)
    }

    func link(_ url: URL) throws {
        linkedURL = url
    }

    func unlink() {
        linkedURL = nil
    }

    func removeKeptChanges() {
        removedKeptChanges += 1
    }

    func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        try contents.write(to: localFileURL, options: .atomic)
        let file = makeFile(at: localFileURL)
        file.failsOpening = failsOpeningReplacedFiles
        return file
    }

    func localFileContents() -> Data? {
        try? Data(contentsOf: localFileURL)
    }

    func restoreLocalFile(_ contents: Data?) {
        if let contents {
            try? contents.write(to: localFileURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: localFileURL)
        }
    }

    func writeTemporaryCopy(_ contents: Data) throws -> URL {
        let url = localFileURL.deletingLastPathComponent().appendingPathComponent("copy-\(UUID().uuidString).keep")
        try contents.write(to: url)
        return url
    }

    func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        let url = localFileURL.deletingLastPathComponent().appendingPathComponent("\(name).keep")
        try contents.write(to: url)
        return url
    }

    func openError(from error: Error) -> DocumentOpenError {
        if let error = error as? DocumentOpenError {
            return error
        }
        if error is CancellationError {
            return .cancelled
        }
        return .readFailed(description: String(describing: error))
    }

    // MARK: - Private Variables

    private var linkedURL: URL?
}

// MARK: - Private Methods

private extension PlainFileSpaceFileProvider {
    func makeFile(at url: URL) -> PlainSpaceFile {
        let file = PlainSpaceFile(url: url)
        file.conflictCopyContents = conflictCopiesOfNextFile
        conflictCopiesOfNextFile = []
        files.append(file)
        return file
    }
}

// MARK: - PlainSpaceFile

/// A space file read and written with `Data`. Writes pending changes when closed, like UIDocument.
final class PlainSpaceFile: SpaceFile {
    // MARK: - Public Variables

    let url: URL
    weak var delegate: SpaceFileDelegate?
    /// Conflict copies it reports until they are discarded.
    var conflictCopyContents: [Data] = []
    private(set) var discardedConflictCopies = 0
    private(set) var needsWrite = false
    var failsOpening = false
    private(set) var isClosedDiscardingChanges = false

    // MARK: - Constructors

    init(url: URL) {
        self.url = url
    }

    // MARK: - Public Methods

    func open() async throws -> SpaceFileVersion? {
        try Task.checkCancellation()
        guard !failsOpening else { throw DocumentOpenError.readFailed(description: "Simulated open failure") }
        guard FileManager.default.fileExists(atPath: url.path) else { throw DocumentOpenError.missing }
        try delegate?.spaceFileDidOpen(with: Data(contentsOf: url))
        return nil
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        try writeNow()
        return .written(nil)
    }

    func setNeedsWrite() {
        needsWrite = true
    }

    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        conflictCopyContents.enumerated().map { SpaceFileConflictCopy(id: "\($0.offset)", contents: $0.element) }
    }

    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        discardedConflictCopies += copies.count
        conflictCopyContents = []
    }

    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        .unchanged
    }

    func close() async {
        guard needsWrite else { return }
        try? writeNow()
    }

    func closeDiscardingChanges() async {
        needsWrite = false
        isClosedDiscardingChanges = true
    }
}

// MARK: - Private Methods

private extension PlainSpaceFile {
    func writeNow() throws {
        guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
        try delegate.spaceFileContentsForWrite().write(to: url, options: .atomic)
        needsWrite = false
    }
}
