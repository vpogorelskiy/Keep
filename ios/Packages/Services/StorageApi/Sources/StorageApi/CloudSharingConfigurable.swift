import Foundation

/// Configures where the store file lives: locally or in a shared iCloud Drive file.
///
/// The UI picks the iCloud Drive location, a security-scoped URL, and the app hears when the shared file
/// changes externally.
public protocol CloudSharingConfigurable: AnyObject {
    /// The URL of the shared file, or `nil` when sharing is off.
    var sharingFileURL: URL? { get }

    /// Whether the app is linked to a shared file, even when that link no longer resolves.
    var hasSharedFileLink: Bool { get }

    /// Configures a shared file location and switches persistence to it.
    func configureSharedFile(folderURL: URL, fileName: String) async throws
    func configureSharedFile(destinationURL: URL) async throws

    /// Opens an existing shared file and replaces local data with its content.
    func openExistingSharedFile(url: URL) async throws

    /// Disables sharing and switches persistence back to the default local location.
    func disableSharing() async throws

    /// Moves the shared document to local storage.
    ///
    /// The shared file is copied to the local file, keeping a backup of the old local file, opened there,
    /// and only then unlinked.
    ///
    /// - Throws: ``DocumentOpenError`` when the shared file can't be read. Nothing changes then.
    func moveSharedDocumentToLocal() async throws

    /// Replaces the local file with a copy of the file at `url`.
    ///
    /// It waits for iCloud to download the file, opens the copy, and only then removes any link to a
    /// shared file. The copy doesn't sync, and the local store rebuilds from it.
    ///
    /// - Throws: ``DocumentOpenError``. On failure or cancellation the open document and the link stay as
    ///   they were, but the local file may already have been replaced. The previous one is kept as
    ///   `<name>.backup.keep`.
    func openCopyLocally(from url: URL) async throws

    /// Replaces the document with a new empty one stored at the default local location.
    ///
    /// Sharing is disabled.
    func resetToNewDocument() async throws

    /// Writes the current document to a temporary file and returns its URL.
    ///
    /// The file is the template when the user creates a new shared file in the document browser.
    func writeTemporaryDocumentCopy() throws -> URL
    
    func writeNewDocument(name: String) throws -> URL

    /// Streams each external file change merged into the open document, until the reading task is cancelled.
    ///
    /// The value names the entities it touched, or `.all` when the whole document must be re-read. Only
    /// changes merged after the call arrive, and none is dropped while the reader is busy.
    func externalChanges() -> AsyncStream<DocumentChanges>

    /// The open document's current version, or `nil` when no document is open.
    ///
    /// Read it before reading the document, and pass it to ``markReflected(_:)`` once the local store has
    /// applied that state.
    var documentVersion: Data? { get }

    /// What changed in the open document since the version last passed to ``markReflected(_:)``.
    ///
    /// It is `.all` when that version is unknown or isn't part of this document's history.
    func changesSinceLastReflected() -> DocumentChanges

    /// Records that the local store contains the document state at `version`.
    func markReflected(_ version: Data)

    /// Whether the document can be read and written right now.
    var documentAvailability: DocumentAvailability { get }

    /// Streams the current availability, then every change, until the reading task is cancelled.
    ///
    /// Each value differs from the one before it. A busy reader still gets every transition, in order
    /// (opening, then available), because hydration reacts to each.
    func documentAvailabilityUpdates() -> AsyncStream<DocumentAvailability>

    /// Re-checks the open shared file.
    ///
    /// When it is gone or unreadable the document is closed without writing to the file, and
    /// ``documentAvailability`` becomes `.unavailable`.
    func recheckOpenSharedFile() async

    /// Cancels an open in progress, which only a user-chosen open offers.
    ///
    /// The open then fails with ``DocumentOpenError/cancelled``, and the current data stays as it was.
    func cancelOpening()
}

