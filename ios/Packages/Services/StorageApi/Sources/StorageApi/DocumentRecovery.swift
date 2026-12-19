import Foundation

/// Receives the entities of a document being rebuilt.
public protocol RebuildDocumentWriting: AnyObject {
    func add<T: Codable>(_ items: [(entity: T, id: String)]) throws
}

/// The document side of a rebuild: writes new document files and switches to them. The shared file
/// the app was linked to is never written.
public protocol DocumentRebuilding: AnyObject {
    /// Writes a new document with what `populate` adds and returns its bytes.
    func makeRebuiltDocument(_ populate: @escaping (RebuildDocumentWriting) throws -> Void) async throws -> Data

    /// Replaces the local file (keeping a backup of it), opens it, and only then removes the link to
    /// a shared file. When this fails the local file and the link are as they were.
    func adoptRebuiltDocumentLocally(_ data: Data) async throws

    /// Writes `data` to a temporary file, ready to be placed in iCloud Drive.
    func writeRebuiltDocumentToTemporaryFile(_ data: Data) throws -> URL

    /// Opens a rebuilt file the user placed at `url` and links the app to it.
    func adoptRebuiltSharedFile(at url: URL) async throws

    /// Saves a snapshot of the open document. Returns false when no document is open.
    func saveSnapshotOfOpenDocument() throws -> Bool

    /// Saves `data` as a snapshot.
    func saveSnapshot(_ data: Data) throws

    func deleteExpiredSnapshots()
    func deleteAllSnapshots()
}

/// Gets the app back to a valid document when the current one can't be used, and protects the data
/// a destructive action would replace.
@MainActor
public protocol DocumentRecovering: AnyObject {
    /// Rebuilds the local file from the local store after it couldn't be opened.
    func repairLocalDocument() async throws

    /// Copies the readable shared file to local storage, after a snapshot.
    func moveToLocalStorage() async throws

    /// Rebuilds a local file from the local store when the shared file can't be read, after a snapshot.
    func useLocalStorageFromThisDevice() async throws

    /// Rebuilds a document from the local store into a temporary file for the user to place in iCloud Drive.
    func prepareNewSharedFile() async throws -> URL

    /// Opens the file placed from `prepareNewSharedFile()` and links the app to it.
    func adoptNewSharedFile(at url: URL) async throws

    /// Saves the current data before it is replaced: the open document, or a rebuild from the local store
    /// when no document can be read.
    func snapshotCurrentData() async throws

    func deleteExpiredSnapshots()
    func deleteAllSnapshots()

    /// Re-checks the open shared file while no repository write runs, and refuses writes at once
    /// when it is gone or unreadable.
    func recheckOpenDocument() async
}
