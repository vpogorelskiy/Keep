import Foundation

/// Access to documents of other apps' storage, addressed by URL.
///
/// Android implements it with the Storage Access Framework, where the address is a `content://` URI.
/// Nothing here is atomic or conditional: ``DocumentSpaceFile`` adds what is missing (ADR 0085).
/// Cancelling the calling task makes the `async` methods return without waiting for the other app.
public protocol DocumentAccess: AnyObject, Sendable {
    /// - Throws: ``DocumentAccessError``.
    func metadata(of url: URL) async throws -> DocumentMetadata

    /// - Throws: ``DocumentAccessError``.
    func read(_ url: URL) async throws -> Data

    /// Replaces the document's contents.
    ///
    /// A write that fails or is interrupted can leave the start of `contents` behind.
    ///
    /// - Throws: ``DocumentAccessError``.
    func write(
        _ contents: Data,
        to url: URL
    ) async throws

    /// Whether the app may still read and write the document after a restart.
    func hasPersistedAccess(to url: URL) -> Bool

    /// Keeps the access the user gave by picking the document, across restarts.
    ///
    /// - Throws: ``DocumentAccessError/accessDenied`` when the document can't be written.
    func persistAccess(to url: URL) throws

    /// Gives up the access ``persistAccess(to:)`` kept.
    func releaseAccess(to url: URL)
}

/// What a document's provider reports about it.
public struct DocumentMetadata: Equatable, Sendable {
    // MARK: - Public Variables

    public let name: String?
    /// `nil` when the provider doesn't say.
    public let modificationDate: Date?
    /// The size in bytes, `nil` when the provider doesn't say.
    public let size: Int?
    public let isWritable: Bool

    // MARK: - Constructors

    public init(
        name: String?,
        modificationDate: Date?,
        size: Int?,
        isWritable: Bool
    ) {
        self.name = name
        self.modificationDate = modificationDate
        self.size = size
        self.isWritable = isWritable
    }
}

/// Why a document couldn't be reached.
public enum DocumentAccessError: Error, Equatable, Sendable {
    /// The document was deleted or moved.
    case notFound
    /// The user or the system took the access back.
    case accessDenied
    /// The document's app can't serve it now, for example without a network. Often temporary.
    case unavailable(description: String)
}
