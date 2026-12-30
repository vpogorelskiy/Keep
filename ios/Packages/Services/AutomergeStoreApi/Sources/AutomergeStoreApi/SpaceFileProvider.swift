import Foundation
import StorageApi

// TODO(KEEP-154): Replace the URLs with a provider-neutral location type for Google Drive.
/// The storage that holds the local space file and the linked shared file.
///
/// It hands out ``SpaceFile``s for the store to open (ADR 0073). Like ``SpaceFile``, a provider only
/// moves bytes. The store supplies every byte it writes and parses every byte it reads.
///
/// Linking remembers a shared file across launches: a security-scoped bookmark in iCloud, a file id
/// in Google Drive. Methods that link or unlink say so. The others never change the link.
public protocol SpaceFileProvider: AnyObject {
    /// The linked shared file, or `nil` when there is no link or it no longer resolves.
    var linkedFileURL: URL? { get }

    /// Whether a link is stored, even one that no longer resolves.
    var hasLink: Bool { get }

    /// The device-local file.
    var localFileURL: URL { get }

    /// Returns the file to open at launch: the linked shared file, or else the local file.
    ///
    /// A shared file is made ready to open (access and download, with `onDownloading` called first).
    /// A missing local file is created with `initialContents`. A shared file is never written.
    ///
    /// - Returns: The file, unopened, and whether it is the shared one.
    /// - Throws: ``DocumentOpenError``, `.sharedFileUnreachable` for a link that no longer resolves.
    func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool)

    /// Returns an existing file the user chose or the app received, ready to open.
    ///
    /// Gets access and downloads it, calling `onDownloading` first. Doesn't link it.
    ///
    /// - Throws: ``DocumentOpenError``, `.cancelled` when the task was cancelled.
    func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile

    /// Writes `contents` to a new file named after `fileName` in `folderURL` and links it.
    ///
    /// - Returns: The new file, unopened.
    func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile

    /// Links the file at `url`, which the system just created, and returns it unopened.
    func linkFile(at url: URL) throws -> SpaceFile

    /// Links the file at `url`, opened through ``existingFile(at:onDownloading:)``.
    func link(_ url: URL) throws

    /// Forgets the link. The shared file itself stays.
    func unlink()

    /// Removes the changes this device keeps for shared files, for when all data is erased.
    ///
    /// Best effort: a failure is logged. Does nothing for a provider that keeps none
    /// (``SpaceFile/keepChanges()``).
    func removeKeptChanges()

    /// Replaces the local file with `contents` and returns it, unopened.
    ///
    /// - Parameter keepingBackup: Whether to copy an existing local file to
    ///   `<name>.backup.<extension>` first.
    func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile

    /// Returns the local file's bytes, or `nil` when it can't be read.
    ///
    /// Used to undo ``replaceLocalFile(with:keepingBackup:)``.
    func localFileContents() -> Data?

    /// Puts back the bytes ``localFileContents()`` returned, or removes the local file for `nil`.
    ///
    /// Best effort: a failure is logged.
    func restoreLocalFile(_ contents: Data?)

    /// Writes `contents` to a temporary file with the default file name, for sharing out of the app.
    func writeTemporaryCopy(_ contents: Data) throws -> URL

    /// Writes `contents` to a temporary file named after `name`, for exporting a new space.
    func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL

    /// Maps an error from this provider to the reason shown to the user.
    func openError(from error: Error) -> DocumentOpenError
}

public extension SpaceFileProvider {
    func removeKeptChanges() {}
}
