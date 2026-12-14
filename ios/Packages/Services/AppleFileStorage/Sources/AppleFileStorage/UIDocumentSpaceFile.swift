import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// A space file opened through `UIDocument` (`KeepDocument`): the sandbox file, an iCloud Drive file,
/// or any file the user picked in Files. The coordinated-write provider of `SpaceFile`: writes always
/// succeed against the current file, and concurrent offline saves come back as `NSFileVersion`
/// conflict copies.
///
/// `UIDocument`'s open, save and close run on the main actor: they use `NSFileCoordinator`, which
/// stalls off the main thread.
final class UIDocumentSpaceFile {
    // MARK: - Public Variables

    let url: URL

    // MARK: - Constructors

    /// - Parameter scopedAccess: security-scoped access to a shared file, kept until the file is
    ///   released after closing.
    init(
        url: URL,
        scopedAccess: SecurityScopedAccess?,
        conflictVersions: DocumentConflictVersionProviding,
        fileAccessor: DocumentFileAccessing
    ) {
        self.url = url
        self.scopedAccess = scopedAccess
        self.conflictVersions = conflictVersions
        self.fileAccessor = fileAccessor
        document = KeepDocument(fileURL: url)
    }

    // MARK: - Private Variables

    private let document: KeepDocument
    private let scopedAccess: SecurityScopedAccess?
    private let conflictVersions: DocumentConflictVersionProviding
    private let fileAccessor: DocumentFileAccessing
    private let lock = NSLock()
    /// The versions behind the copies `conflictCopies()` returned last, by copy id.
    private var listedVersions: [String: DocumentConflictVersion] = [:]
}

// MARK: - SpaceFile

extension UIDocumentSpaceFile: SpaceFile {
    var delegate: SpaceFileDelegate? {
        get { document.spaceFileDelegate }
        set { document.spaceFileDelegate = newValue }
    }

    func open() async throws -> SpaceFileVersion? {
        Logger.shared.info("UIDocumentSpaceFile: opening '\(url.lastPathComponent)' (exists: \(FileManager.default.fileExists(atPath: url.path)), size: \(fileSizeString()))")
        let success = try await openCancellably()
        Logger.shared.info("UIDocumentSpaceFile: UIDocument.open completed — success: \(success), loaded: \(document.hasLoaded)")
        guard success, document.hasLoaded else {
            Logger.shared.error("UIDocumentSpaceFile: open failed at '\(url.lastPathComponent)' (success: \(success), error: \(String(describing: document.lastError)))")
            throw Self.openError(from: document.lastError)
        }
        return await currentVersion()
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        // Coordinated writes always apply to the current file: `version` doesn't matter here.
        let success = await save()
        guard success else { throw KeepDocumentError.saveFailed }
        return .written(await currentVersion())
    }

    func setNeedsWrite() {
        if Thread.isMainThread {
            document.updateChangeCount(.done)
        } else {
            // updateChangeCount must be called on the main thread.
            DispatchQueue.main.async { [document] in
                document.updateChangeCount(.done)
            }
        }
    }

    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        let versions = conflictVersions.unresolvedVersions(of: url)
        var listed: [String: DocumentConflictVersion] = [:]
        let copies = try versions.map { version in
            let id = version.url.absoluteString
            listed[id] = version
            return SpaceFileConflictCopy(id: id, contents: try Data(contentsOf: version.url))
        }
        lock.withLock { listedVersions = listed }
        return copies
    }

    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        try conflictVersions.removeOtherVersions(of: url)
        let listed = lock.withLock { listedVersions }
        copies.compactMap { listed[$0.id] }.forEach { $0.markResolved() }
    }

    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        await fileAccessor.checkOpenFile(at: url, knownVersion: knownVersion)
    }

    func close() async {
        await closeDocument()
    }

    func closeDiscardingChanges() async {
        await discardChanges()
        // A document that failed to reload has closed itself, and closing it again never completes.
        guard !(await isClosed()) else { return }
        await closeDocument()
    }
}

// MARK: - Internal Methods

extension UIDocumentSpaceFile {
    /// Maps the error that made `UIDocument.open` fail to the reason shown to the user. A delegate's
    /// `DocumentOpenError` (unreadable bytes) passes through.
    static func openError(from error: Error?) -> DocumentOpenError {
        switch error {
        case KeepDocumentError.invalidData?:
            return .unreadable(description: "not a data file")
        case let error?:
            return DocumentFileAccessor.openError(from: error)
        case nil:
            return .readFailed(description: "UIDocument.open failed without an error")
        }
    }
}

// MARK: - Private Methods

private extension UIDocumentSpaceFile {
    /// Opens the document, returning at once when the task is cancelled.
    ///
    /// `UIDocument.open` can't be cancelled, and its coordinated read may wait a long time for iCloud.
    /// On cancellation this throws `DocumentOpenError.cancelled`. The document is closed when its open
    /// finishes.
    @MainActor
    func openCancellably() async throws -> Bool {
        let race = OpenRace()
        let document = document
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
                guard race.start(continuation) else { return }
                document.open { success in
                    Logger.shared.info("UIDocumentSpaceFile: UIDocument.open completion handler fired — result: \(success)")
                    if !race.finish(returning: success), success {
                        document.close(completionHandler: nil)
                    }
                }
            }
        } onCancel: {
            race.cancel()
        }
    }

    @MainActor
    func save() async -> Bool {
        await withCheckedContinuation { continuation in
            document.save(to: url, for: .forOverwriting) { continuation.resume(returning: $0) }
        }
    }

    @MainActor
    func closeDocument() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            // The completion keeps `self`, and with it the security-scoped access, alive until the
            // close (which saves pending changes) has finished.
            document.close { _ in
                _ = self
                continuation.resume()
            }
        }
    }

    @MainActor
    func discardChanges() {
        document.updateChangeCount(.cleared)
    }

    @MainActor
    func isClosed() -> Bool {
        document.documentState.contains(.closed)
    }

    @MainActor
    func currentVersion() -> SpaceFileVersion? {
        document.fileModificationDate.map(DocumentFileAccessor.version(of:))
    }

    func fileSizeString() -> String {
        guard let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int else {
            return "unknown"
        }
        return "\(size)B"
    }
}

// MARK: - OpenRace

/// Resumes an open's continuation exactly once: with the open's result, or with `.cancelled` when the
/// task is cancelled first.
private final class OpenRace: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Bool, Error>?
    private var isDone = false

    /// Returns false (after resuming with `.cancelled`) when the task was already cancelled.
    func start(_ continuation: CheckedContinuation<Bool, Error>) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else {
            continuation.resume(throwing: DocumentOpenError.cancelled)
            return false
        }
        self.continuation = continuation
        return true
    }

    /// Returns false when the open was cancelled before it finished.
    func finish(returning success: Bool) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else { return false }
        isDone = true
        continuation?.resume(returning: success)
        continuation = nil
        return true
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else { return }
        isDone = true
        continuation?.resume(throwing: DocumentOpenError.cancelled)
        continuation = nil
    }
}
