import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// The space file provider of the Apple platforms.
///
/// It serves the sandbox file and a shared file in iCloud Drive, or any file the user picked in Files,
/// linked through a security-scoped bookmark. Files open through `UIDocument`
/// (``UIDocumentSpaceFile``). It moves bytes only and never reads the document format (ADR 0073).
public final class AppleSpaceFileProvider {
    // MARK: - Public Variables

    let bookmarks: BookmarkStoring
    let fileAccessor: DocumentFileAccessing

    // MARK: - Constructors

    public convenience init() {
        self.init(fileURLOverride: nil)
    }

    /// - Parameter fileURLOverride: tests: the local file, also opened at launch instead of a linked one.
    init(
        fileURLOverride: URL?,
        bookmarks: BookmarkStoring = BookmarkStore(),
        documentFileManager: DocumentFileManaging = DocumentFileManager(),
        fileAccessor: DocumentFileAccessing = DocumentFileAccessor(),
        conflictVersions: DocumentConflictVersionProviding = FileVersionConflictProvider()
    ) {
        self.fileURLOverride = fileURLOverride
        self.bookmarks = bookmarks
        self.documentFileManager = documentFileManager
        self.fileAccessor = fileAccessor
        self.conflictVersions = conflictVersions
    }

    // MARK: - Private Variables

    private let fileURLOverride: URL?
    private let documentFileManager: DocumentFileManaging
    private let conflictVersions: DocumentConflictVersionProviding
}

// MARK: - SpaceFileProvider

extension AppleSpaceFileProvider: SpaceFileProvider {
    public var linkedFileURL: URL? {
        bookmarks.resolveSharedFileURL()
    }

    public var hasLink: Bool {
        bookmarks.hasBookmark
    }

    public var localFileURL: URL {
        fileURLOverride ?? documentFileManager.defaultLocalFileURL()
    }

    public func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        let resolvedSharedURL = bookmarks.resolveSharedFileURL()
        Logger.shared.info("[AppleSpaceFileProvider] resolved shared URL: \(resolvedSharedURL?.lastPathComponent ?? "none")")
        if resolvedSharedURL == nil, bookmarks.hasBookmark {
            // Opening the sandbox file instead would show stale data and stop syncing silently.
            Logger.shared.error("[AppleSpaceFileProvider] sharing bookmark doesn't resolve — not falling back to the local file")
            throw DocumentOpenError.sharedFileUnreachable
        }
        let url = fileURLOverride ?? resolvedSharedURL ?? documentFileManager.defaultLocalFileURL()
        let isShared = fileURLOverride == nil && resolvedSharedURL != nil
        if !isShared {
            documentFileManager.ensureFileExists(at: url, initialData: initialContents)
        }
        let access = try await fileAccessor.prepare(url: url, isShared: isShared, onDownloading: onDownloading)
        return (makeFile(at: url, scopedAccess: access), isShared)
    }

    public func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        let access = try await fileAccessor.prepare(url: url, isShared: true, onDownloading: onDownloading)
        return makeFile(at: url, scopedAccess: access)
    }

    public func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        let sanitizedFileName = AutomergeDocumentFileNaming.sanitizedDocumentFileName(preferred: fileName)
        let destinationURL = folderURL.appendingPathComponent(sanitizedFileName, isDirectory: false)

        // The write and the bookmark need the folder's security scope, which ends with this call.
        let accessStarted = folderURL.startAccessingSecurityScopedResource()
        defer { if accessStarted { folderURL.stopAccessingSecurityScopedResource() } }

        try contents.write(to: destinationURL, options: .atomic)
        try bookmarks.saveBookmark(for: destinationURL)
        return makeFile(at: destinationURL, scopedAccess: SecurityScopedAccess(url: destinationURL))
    }

    public func linkFile(at url: URL) throws -> SpaceFile {
        // Scope opened only to create the bookmark; UIDocument manages its own coordination.
        let accessStarted = url.startAccessingSecurityScopedResource()
        defer { if accessStarted { url.stopAccessingSecurityScopedResource() } }
        try bookmarks.saveBookmark(for: url)
        return makeFile(at: url, scopedAccess: SecurityScopedAccess(url: url))
    }

    public func link(_ url: URL) throws {
        try bookmarks.saveBookmark(for: url)
    }

    public func unlink() {
        bookmarks.clearBookmark()
    }

    public func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        let url = localFileURL
        if keepingBackup {
            try documentFileManager.replaceKeepingBackup(at: url, with: contents)
        } else {
            try contents.write(to: url, options: .atomic)
        }
        return makeFile(at: url, scopedAccess: nil)
    }

    public func localFileContents() -> Data? {
        let url = localFileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            return try Data(contentsOf: url)
        } catch {
            Logger.shared.warning("[AppleSpaceFileProvider] can't read the local file '\(url.lastPathComponent)': \(error)")
            return nil
        }
    }

    public func restoreLocalFile(_ contents: Data?) {
        let url = localFileURL
        do {
            if let contents {
                try contents.write(to: url, options: .atomic)
            } else if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        } catch {
            Logger.shared.error("[AppleSpaceFileProvider] restoring the local file '\(url.lastPathComponent)' failed: \(error)")
        }
    }

    public func writeTemporaryCopy(_ contents: Data) throws -> URL {
        try documentFileManager.writeTemporaryDocumentCopy(data: contents)
    }

    public func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        try documentFileManager.writeNewDocument(name: name, data: contents)
    }

    public func openError(from error: Error) -> DocumentOpenError {
        DocumentFileAccessor.openError(from: error)
    }
}

// MARK: - Private Methods

private extension AppleSpaceFileProvider {
    func makeFile(
        at url: URL,
        scopedAccess: SecurityScopedAccess?
    ) -> SpaceFile {
        UIDocumentSpaceFile(
            url: url,
            scopedAccess: scopedAccess,
            conflictVersions: conflictVersions,
            fileAccessor: fileAccessor
        )
    }
}
