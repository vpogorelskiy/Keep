import Foundation
import StorageApi

// MARK: - SpaceFile

/// One opened space file in a storage provider.
///
/// The file holds the bytes of the synced document, nothing more, and a provider never parses or
/// merges them. The store owns the Automerge document. It gets the file's contents through
/// ``SpaceFileDelegate`` when the file opens and whenever another device's version arrives, merges
/// them, and hands back the bytes to write. Every provider (iCloud Drive, Google Drive, Android's
/// Storage Access Framework) stays independent of the file format (ADR 0073).
///
/// Providers follow one of two write models, and this protocol fits both.
///
/// - **Conditional write** (Google Drive, a SAF document with a version). The provider keeps the
///   version token it last read or wrote (Drive's ETag), and ``write(expecting:)`` sends it along
///   (`If-Match`). When the remote file changed in between (HTTP 412), the provider downloads it and
///   returns ``SpaceFileWriteResult/versionMismatch(contents:version:)``. The store merges those bytes
///   and writes again with the new version. Remote changes arrive by polling or push, through
///   ``SpaceFileDelegate/spaceFileDidReceiveRemoteContents(_:)``. Such a provider has no conflict
///   copies of other devices. It can keep this device's last contents and offer them as one when the file
///   opens, so changes that never reached the file aren't lost (``hasUnwrittenChanges``, ADR 0086).
/// - **Coordinated write** (iCloud Drive through `UIDocument`). Writes go through file coordination
///   and always succeed against the current file, so the expected version is ignored. When two
///   devices saved offline, iCloud keeps the losing version as a conflict copy. The provider then
///   calls ``SpaceFileDelegate/spaceFileDidDetectConflictCopies()``, and the store merges
///   ``conflictCopies()`` and calls ``discardConflictCopies(_:)``.
///
/// A file is opened at most once and closed once. Methods that touch the file system or the network
/// are `async`. Providers that need the main thread (`UIDocument`) hop there themselves.
public protocol SpaceFile: AnyObject {
    // TODO(KEEP-154): Replace the URL with a provider-neutral location for Google Drive.
    /// The file's location.
    var url: URL { get }

    /// The receiver of the file's contents, which also supplies the bytes to write.
    ///
    /// Held weakly. Set it before ``open()``.
    var delegate: SpaceFileDelegate? { get set }

    /// Whether this device keeps changes that aren't in the provider's file yet.
    ///
    /// They survive a restart and are written later, so a ``write(expecting:)`` that failed lost nothing of them.
    /// Always `false` for a provider that keeps none.
    var hasUnwrittenChanges: Bool { get }

    /// Reads the file and hands its bytes to the delegate.
    ///
    /// Calls ``SpaceFileDelegate/spaceFileDidOpen(with:)`` once before returning. Never writes to the
    /// file. Cancelling the calling task cancels the open.
    ///
    /// - Returns: The version of the bytes read, or `nil` when the provider has no versions.
    /// - Throws: ``DocumentOpenError``, `.cancelled` when the task was cancelled, or the error the
    ///   delegate threw.
    func open() async throws -> SpaceFileVersion?

    /// Keeps the bytes ``SpaceFileDelegate/spaceFileContentsForWrite()`` returns on this device, without waiting for
    /// the provider.
    ///
    /// The caller can go on once this returned `true`, and writes the file with ``write(expecting:)`` later.
    ///
    /// - Returns: `false` when the provider keeps nothing, so only a write saves the changes.
    /// - Throws: An error when the changes couldn't be kept.
    func keepChanges() throws -> Bool

    /// Writes the bytes ``SpaceFileDelegate/spaceFileContentsForWrite()`` returns.
    ///
    /// - Parameter version: The version the caller last saw. A conditional-write provider writes only
    ///   when the remote file still has it. A coordinated-write provider ignores it.
    /// - Throws: An error when the write failed. The file is unchanged then, unless the provider has no atomic
    ///   writes: it may then hold only the start of the bytes, and the provider tells that apart from a damaged
    ///   file the next time it reads it.
    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult

    /// Schedules a write of a document that changed without a ``write(expecting:)`` call.
    ///
    /// A merge changes the document this way. `UIDocument` writes it on autosave. A conditional-write provider
    /// asks for the write with ``SpaceFileDelegate/spaceFileNeedsWrite()``. Callable from any thread.
    func setNeedsWrite()

    /// Returns the other versions of the file kept after concurrent offline saves, with their bytes.
    ///
    /// For iCloud these are the unresolved `NSFileVersion`s. A provider without conflict copies
    /// returns an empty array.
    ///
    /// - Throws: An error when a copy can't be read. Nothing is discarded then.
    func conflictCopies() throws -> [SpaceFileConflictCopy]

    /// Removes the conflict copies once every one of them was merged.
    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws

    /// Checks whether a file that is already open is gone, unusable or changed.
    ///
    /// A file changed since `knownVersion` comes back with its bytes, for the store to check they
    /// still parse. Never writes.
    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck

    /// Closes the file, writing pending changes first.
    func close() async

    /// Closes the file without writing.
    ///
    /// For a file that is gone or broken, where a write on close would recreate or overwrite it.
    func closeDiscardingChanges() async
}

public extension SpaceFile {
    var hasUnwrittenChanges: Bool { false }

    func keepChanges() throws -> Bool { false }
}

// MARK: - SpaceFileDelegate

/// The store that owns the document behind a ``SpaceFile``.
///
/// Calls may come from any thread. A `UIDocument` delivers contents on its file-access queue.
public protocol SpaceFileDelegate: AnyObject {
    /// Reads the file's bytes when it opens.
    ///
    /// - Throws: An error that fails the open, usually a ``DocumentOpenError``.
    func spaceFileDidOpen(with contents: Data) throws

    /// Merges another device's version of the file.
    ///
    /// The delegate calls ``SpaceFile/setNeedsWrite()`` when the merged document differs from what was
    /// read.
    ///
    /// - Throws: An error when the bytes aren't a readable document.
    func spaceFileDidReceiveRemoteContents(_ contents: Data) throws

    /// Merges the conflict copies the provider found while the file is open.
    ///
    /// The delegate reads them through ``SpaceFile/conflictCopies()``.
    func spaceFileDidDetectConflictCopies()

    /// Asks the store to write the document now, through ``SpaceFile/write(expecting:)``.
    ///
    /// Returns at once. Only a conditional-write provider calls it: the store then merges and retries when the
    /// file changed in between.
    func spaceFileNeedsWrite()

    /// Returns the bytes to write now.
    func spaceFileContentsForWrite() throws -> Data

    /// Returns whether the next write folds appended changes into a compact file.
    ///
    /// Called when the app is about to stop running for a while. When it returns `true`, the provider
    /// writes now.
    func spaceFileShouldCompactBeforeSuspending() -> Bool
}

// MARK: - Values

/// A provider's version of the file's bytes.
///
/// A modification date for iCloud, an ETag for Google Drive. Opaque to the store.
public struct SpaceFileVersion: Hashable, Sendable {
    // MARK: - Public Variables

    public let rawValue: String

    // MARK: - Constructors

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }
}

/// The result of `SpaceFile.write(expecting:)`.
public enum SpaceFileWriteResult: Equatable, Sendable {
    /// Written. Carries the new version, nil when the provider has none.
    case written(SpaceFileVersion?)
    /// A conditional write found a newer remote file and wrote nothing. Carries that file's bytes and
    /// version: merge them and write again.
    case versionMismatch(contents: Data, version: SpaceFileVersion?)
}

/// A version of the file kept next to the current one after concurrent offline saves.
public struct SpaceFileConflictCopy: Sendable {
    // MARK: - Public Variables

    /// Identifies the copy within its provider.
    public let id: String
    public let contents: Data
    /// Whether to merge the copy only when it shares history with the file.
    ///
    /// Set for a copy this device kept itself: the file may have been replaced with another space since.
    public let requiresSharedHistory: Bool

    // MARK: - Constructors

    public init(
        id: String,
        contents: Data,
        requiresSharedHistory: Bool = false
    ) {
        self.id = id
        self.contents = contents
        self.requiresSharedHistory = requiresSharedHistory
    }
}

/// The result of `SpaceFile.recheck(knownVersion:)`.
public enum SpaceFileRecheck: Equatable, Sendable {
    /// Nothing to act on.
    ///
    /// The file is unchanged since the known version, not downloaded, or not readable right now for a
    /// reason that doesn't make the open document invalid.
    case unchanged
    /// The file changed, and the store checks that `contents` still parse.
    case changed(contents: Data, version: SpaceFileVersion?)
    /// The file can no longer be used (deleted, or now View only).
    case lost(DocumentOpenError)
}
