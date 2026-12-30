import Automerge
import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

// MARK: - DocumentContext

/// The complete in-memory state of the active document: an opened file and its document.
///
/// Only `AutomergeStoreImpl` owns a live `DocumentContext` at any given time.
/// Services that open or switch documents receive a context as input and return a replacement;
/// they never cache one between calls. This ensures a single source of truth for the document.
struct DocumentContext {
    // MARK: - Public Variables

    let session: DocumentSession
    let document: SpaceDocument

    var file: SpaceFile {
        session.file
    }

    var automergeDoc: Document {
        document.automerge
    }

    var fileURL: URL {
        session.file.url
    }
}

// MARK: - DocumentSession

/// The link between one `SpaceFile` and the document read from it.
///
/// It takes the file's bytes when the file opens and when another device's version arrives, merges
/// them, and supplies the bytes to write. The file holds it weakly as its delegate, so its
/// `DocumentContext` keeps it alive.
final class DocumentSession {
    // MARK: - Public Variables

    let file: SpaceFile
    let backgroundWrites = BackgroundWrites()

    /// The document, once the file has opened (or the one injected to merge the file into).
    var document: SpaceDocument? {
        lock.withLock { storedDocument }
    }

    /// The file's version as of the last open or write.
    var version: SpaceFileVersion? {
        get { lock.withLock { storedVersion } }
        set { lock.withLock { storedVersion = newValue } }
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - document: a document to merge the file into when it opens, instead of reading it alone.
    ///   - onExternalChange: called with what a merge of another version brought in.
    ///   - onNeedsWrite: called when the file asks for a write.
    ///   - onCopiesUnreadable: called when conflict copies couldn't be read or merged. They stay with the file.
    init(
        file: SpaceFile,
        document: SpaceDocument?,
        onExternalChange: @escaping (DocumentChanges) -> Void,
        onNeedsWrite: @escaping (DocumentSession) -> Void = { _ in },
        onCopiesUnreadable: @escaping (Error) -> Void = { _ in }
    ) {
        self.file = file
        self.storedDocument = document
        self.onExternalChange = onExternalChange
        self.onNeedsWrite = onNeedsWrite
        self.onCopiesUnreadable = onCopiesUnreadable
        file.delegate = self
    }

    // MARK: - Public Methods

    /// Merges the file's conflict copies into the document and marks it for writing over the current
    /// version. A copy that can't be read keeps every copy.
    /// - Parameter notify: call `onExternalChange` after a merge. Pass false while the owning store is
    ///   still opening the document; it publishes the change itself once it is ready.
    /// - Returns: true when the copies brought in something the document didn't have.
    @discardableResult
    func resolveConflictCopies(notify: Bool) -> Bool {
        guard let document else { return false }
        let headsBeforeMerge = document.automerge.heads()
        do {
            let copies = try file.conflictCopies()
            guard !copies.isEmpty else { return false }
            Logger.shared.info("DocumentSession: merging \(copies.count) conflict version(s) of '\(file.url.lastPathComponent)'")
            try document.mergeConflictCopies(copies)
            // Only discard the copies once every one of them merged.
            try file.discardConflictCopies(copies)
        } catch {
            Logger.shared.error("DocumentSession: failed to resolve conflict versions: \(error)")
            onCopiesUnreadable(error)
            return false
        }
        guard document.automerge.heads() != headsBeforeMerge else {
            Logger.shared.info("DocumentSession: the conflict versions of '\(file.url.lastPathComponent)' had nothing new")
            return false
        }
        file.setNeedsWrite()
        Logger.shared.info("DocumentSession: merged conflict versions of '\(file.url.lastPathComponent)'")
        if notify {
            onExternalChange(document.changes(since: headsBeforeMerge))
        }
        return true
    }

    /// Merges the changes this device kept for the file into the document, for a move away from the file.
    ///
    /// The file isn't written, and conflict copies of other devices stay with it.
    func mergeKeptCopies() {
        guard let document else { return }
        do {
            let copies = try file.conflictCopies().filter(\.requiresSharedHistory)
            guard !copies.isEmpty else { return }
            try document.mergeConflictCopies(copies)
            Logger.shared.info("DocumentSession: merged the kept changes of '\(file.url.lastPathComponent)'")
        } catch {
            Logger.shared.error("DocumentSession: failed to merge the kept changes: \(error)")
            onCopiesUnreadable(error)
        }
    }

    // MARK: - Private Variables

    private let onExternalChange: (DocumentChanges) -> Void
    private let onNeedsWrite: (DocumentSession) -> Void
    private let onCopiesUnreadable: (Error) -> Void
    private let lock = NSLock()
    private var storedDocument: SpaceDocument?
    private var storedVersion: SpaceFileVersion?
}

// MARK: - SpaceFileDelegate

extension DocumentSession: SpaceFileDelegate {
    func spaceFileDidOpen(with contents: Data) throws {
        Logger.shared.info("DocumentSession: '\(file.url.lastPathComponent)' opened with \(contents.count) bytes")
        if document != nil {
            // A document was injected: merge the file into it, as with another device's version.
            try mergeRemoteContents(contents)
            return
        }
        let opened = try SpaceDocument(contents: contents)
        lock.withLock { storedDocument = opened }
        Logger.shared.info("DocumentSession: loaded document from '\(file.url.lastPathComponent)'")
    }

    func spaceFileDidReceiveRemoteContents(_ contents: Data) throws {
        try mergeRemoteContents(contents)
    }

    func spaceFileDidDetectConflictCopies() {
        resolveConflictCopies(notify: true)
    }

    func spaceFileNeedsWrite() {
        onNeedsWrite(self)
    }

    func spaceFileContentsForWrite() throws -> Data {
        guard let document else { throw AutomergeStoreError.notConfigured }
        return document.contentsForWrite()
    }

    func spaceFileShouldCompactBeforeSuspending() -> Bool {
        guard let document, document.appendedChunkCount > 0 else { return false }
        document.requestCompaction()
        return true
    }
}

// MARK: - Private Methods

private extension DocumentSession {
    func mergeRemoteContents(_ contents: Data) throws {
        guard let document else {
            Logger.shared.error("DocumentSession: '\(file.url.lastPathComponent)' sent contents before it opened; ignored")
            return
        }
        let merge = try document.applyRemoteContents(contents)
        // A file that already has everything isn't written back: the other device would merge and write it
        // again, for nothing.
        if merge.remoteLacksChanges {
            file.setNeedsWrite()
        }
        guard let changes = merge.changes else { return }
        Logger.shared.info("DocumentSession: merged external changes into '\(file.url.lastPathComponent)'")
        onExternalChange(changes)
    }
}
