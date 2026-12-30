import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// A space file provider whose shared file is a document in another app's storage.
///
/// Android's provider: the user picks or creates the document with the system picker (ADR 0086). The
/// device-local file stays with `localProvider`. Like every provider it moves bytes only (ADR 0073).
public final class DocumentSpaceFileProvider {
    // MARK: - Public Variables

    public var localFileURL: URL {
        localProvider.localFileURL
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - localProvider: the provider of the device-local file.
    ///   - workingCopyDirectory: where the copies of the shared documents are kept; used by nothing else.
    public convenience init(
        localProvider: SpaceFileProvider,
        access: DocumentAccess,
        workingCopyDirectory: URL,
        userDefaultsStorage: UserDefaultsStorageProtocol
    ) {
        self.init(
            localProvider: localProvider,
            access: access,
            workingCopyDirectory: workingCopyDirectory,
            userDefaultsStorage: userDefaultsStorage,
            timing: DocumentSpaceFile.Timing()
        )
    }

    init(
        localProvider: SpaceFileProvider,
        access: DocumentAccess,
        workingCopyDirectory: URL,
        userDefaultsStorage: UserDefaultsStorageProtocol,
        timing: DocumentSpaceFile.Timing
    ) {
        self.localProvider = localProvider
        self.access = access
        self.userDefaultsStorage = userDefaultsStorage
        self.timing = timing
        workingCopies = WorkingCopyStore(directory: workingCopyDirectory)
    }

    // MARK: - Public Methods

    /// Writes the open shared file soon when its appended changes are due to be folded into a compact file.
    ///
    /// Call it when the app is about to stop running for a while.
    public func compactOpenFile() {
        openFiles().first { $0.url == linkedFileURL }?.compactIfNeeded()
    }

    /// Reads the open shared file when it changed, so that the check that follows doesn't wait for its storage.
    ///
    /// Saves wait during a check, but not during this.
    public func readOpenFileAhead() async {
        await openFiles().first { $0.url == linkedFileURL }?.readAhead()
    }

    // MARK: - Private Variables

    private let localProvider: SpaceFileProvider
    private let access: DocumentAccess
    private let userDefaultsStorage: UserDefaultsStorageProtocol
    private let timing: DocumentSpaceFile.Timing
    private let workingCopies: WorkingCopyStore
    private let lock = NSLock()
    private var files: [WeakFile] = []
}

// MARK: - SpaceFileProvider

extension DocumentSpaceFileProvider: SpaceFileProvider {
    public var linkedFileURL: URL? {
        linkedAddress.flatMap(URL.init(string:))
    }

    public var hasLink: Bool {
        linkedAddress != nil
    }

    public func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        guard hasLink else {
            return try await localProvider.currentFile(initialContents: initialContents, onDownloading: onDownloading)
        }
        guard let url = linkedFileURL else { throw DocumentOpenError.sharedFileUnreachable }
        guard access.hasPersistedAccess(to: url) else { throw DocumentOpenError.accessDenied }
        return (makeFile(at: url), true)
    }

    public func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        guard !url.isFileURL else {
            return try await localProvider.existingFile(at: url, onDownloading: onDownloading)
        }
        return makeFile(at: url)
    }

    /// The system picker creates documents on Android, not the app in a folder.
    public func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        throw DocumentSpaceFileError.foldersNotSupported
    }

    public func linkFile(at url: URL) throws -> SpaceFile {
        try link(url)
        return makeFile(at: url)
    }

    public func link(_ url: URL) throws {
        try access.persistAccess(to: url)
        let previous = linkedFileURL
        userDefaultsStorage.set(url.absoluteString, forKey: .sharedDocumentAddress)
        if previous != url {
            userDefaultsStorage.remove(forKey: .sharedDocumentName)
        }
        if let previous, previous != url {
            // Changes the old document never got stay in its copy, for when the user opens it again.
            retire(previous) { [workingCopies] wasWritten in
                if wasWritten {
                    workingCopies.removeWritten(for: previous)
                }
            }
        }
    }

    /// Also removes what is kept for the document: its data has moved to the device-local file, or was erased.
    ///
    /// Other documents' copies stay. They can have changes that are nowhere else.
    public func unlink() {
        let previous = linkedFileURL
        userDefaultsStorage.remove(forKey: .sharedDocumentAddress)
        userDefaultsStorage.remove(forKey: .sharedDocumentName)
        if let previous {
            // An open document may still be written, which needs its copy: it goes once the document is closed.
            retire(previous) { [workingCopies] _ in workingCopies.removeAll(for: previous) }
        }
    }

    public func removeKeptChanges() {
        let openFiles = openFiles()
        workingCopies.removeAll(except: openFiles.map(\.url))
        for file in openFiles {
            let url = file.url
            file.afterClosing { [weak self, workingCopies] in
                // The user may have linked it again before it closed.
                guard self?.linkedFileURL != url else { return }
                workingCopies.removeAll(for: url)
            }
        }
    }

    public func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        try localProvider.replaceLocalFile(with: contents, keepingBackup: keepingBackup)
    }

    public func localFileContents() -> Data? {
        localProvider.localFileContents()
    }

    public func restoreLocalFile(_ contents: Data?) {
        localProvider.restoreLocalFile(contents)
    }

    public func writeTemporaryCopy(_ contents: Data) throws -> URL {
        try localProvider.writeTemporaryCopy(contents)
    }

    public func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        try localProvider.writeNewDocument(name: name, contents: contents)
    }

    public func openError(from error: Error) -> DocumentOpenError {
        switch error {
        case DocumentAccessError.notFound: .missing
        case DocumentAccessError.accessDenied: .accessDenied
        case DocumentAccessError.unavailable(let description): .readFailed(description: description)
        default: localProvider.openError(from: error)
        }
    }
}

// MARK: - Private Methods

private extension DocumentSpaceFileProvider {
    var linkedAddress: String? {
        userDefaultsStorage.value(forKey: .sharedDocumentAddress)
    }

    func makeFile(at url: URL) -> DocumentSpaceFile {
        let file = DocumentSpaceFile(url: url, access: access, workingCopies: workingCopies, timing: timing)
        lock.withLock {
            files.removeAll { $0.file == nil }
            files.append(WeakFile(file: file))
        }
        return file
    }

    func openFiles() -> [DocumentSpaceFile] {
        lock.withLock { files.compactMap(\.file) }.filter(\.isOpen)
    }

    /// Gives up the access to a document that is no longer linked, once it is closed: closing may still write.
    ///
    /// - Parameter cleanUp: called with whether the document is known to have every change.
    func retire(
        _ url: URL,
        cleanUp: @escaping (_ wasWritten: Bool) -> Void
    ) {
        let file = openFiles().first { $0.url == url }
        let finish = { [weak self, weak file, access] in
            // The user may have linked it again before it closed.
            guard let self, linkedFileURL != url else { return }
            access.releaseAccess(to: url)
            cleanUp(file.map { !$0.hasUnwrittenChanges && !$0.hasUnmergedCopy } ?? false)
        }
        if let file {
            file.afterClosing(finish)
        } else {
            finish()
        }
    }
}

private struct WeakFile {
    weak var file: DocumentSpaceFile?
}

/// Why a `DocumentSpaceFileProvider` call failed.
public enum DocumentSpaceFileError: Error, Equatable {
    /// The app has no access to folders, only to documents the user picked.
    case foldersNotSupported
}
