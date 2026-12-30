import AutomergeStoreApi
import CoreUtilities
import Foundation
#if canImport(SkipFuse)
import SkipFuse // `URL.applicationSupportDirectory` is the app's own storage on Android.
#endif
import StorageApi

/// A space file provider over one file in the app's own storage.
///
/// It is Android's provider until a shared file can be picked (ADR 0084): there is nothing to link, so
/// the linking methods fail. Like every provider it moves bytes only (ADR 0073).
public final class LocalSpaceFileProvider {
    // MARK: - Public Variables

    public let localFileURL: URL

    // MARK: - Constructors

    /// - Parameters:
    ///   - directory: where the space file lives; created when the file is first opened.
    ///   - temporaryDirectory: where copies for sharing out of the app are written.
    public init(
        directory: URL = .applicationSupportDirectory,
        temporaryDirectory: URL = FileManager.default.temporaryDirectory
    ) {
        localFileURL = directory.appendingPathComponent(
            AutomergeDocumentFileNaming.defaultDocumentFileName,
            isDirectory: false
        )
        self.temporaryDirectory = temporaryDirectory
    }

    // MARK: - Public Methods

    /// Writes the open file now when its appended changes are due to be folded into a compact file.
    ///
    /// Call it when the app is about to stop running for a while.
    public func compactOpenFile() {
        openFile?.compactIfNeeded()
    }

    // MARK: - Private Variables

    private let temporaryDirectory: URL
    private weak var openFile: LocalSpaceFile?
}

// MARK: - SpaceFileProvider

extension LocalSpaceFileProvider: SpaceFileProvider {
    public var linkedFileURL: URL? {
        nil
    }

    public var hasLink: Bool {
        false
    }

    public func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        if !FileManager.default.fileExists(atPath: localFileURL.path) {
            Logger.shared.info("[LocalSpaceFileProvider] creating the space file")
            try write(initialContents, to: localFileURL)
        }
        return (makeFile(at: localFileURL), false)
    }

    public func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        guard FileManager.default.fileExists(atPath: url.path) else { throw DocumentOpenError.missing }
        return makeFile(at: url)
    }

    public func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        throw LocalSpaceFileError.linkingNotSupported
    }

    public func linkFile(at url: URL) throws -> SpaceFile {
        throw LocalSpaceFileError.linkingNotSupported
    }

    public func link(_ url: URL) throws {
        throw LocalSpaceFileError.linkingNotSupported
    }

    public func unlink() {}

    public func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        if keepingBackup, FileManager.default.fileExists(atPath: localFileURL.path) {
            try write(Data(contentsOf: localFileURL), to: backupFileURL)
        }
        try write(contents, to: localFileURL)
        return makeFile(at: localFileURL)
    }

    public func localFileContents() -> Data? {
        guard FileManager.default.fileExists(atPath: localFileURL.path) else { return nil }
        do {
            return try Data(contentsOf: localFileURL)
        } catch {
            Logger.shared.warning("[LocalSpaceFileProvider] can't read the space file: \(error)")
            return nil
        }
    }

    public func restoreLocalFile(_ contents: Data?) {
        do {
            if let contents {
                try write(contents, to: localFileURL)
            } else if FileManager.default.fileExists(atPath: localFileURL.path) {
                try FileManager.default.removeItem(at: localFileURL)
            }
        } catch {
            Logger.shared.error("[LocalSpaceFileProvider] restoring the space file failed: \(error)")
        }
    }

    public func writeTemporaryCopy(_ contents: Data) throws -> URL {
        let url = temporaryDirectory.appendingPathComponent(AutomergeDocumentFileNaming.defaultDocumentFileName)
        try write(contents, to: url)
        return url
    }

    public func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        let url = temporaryDirectory.appendingPathComponent(
            AutomergeDocumentFileNaming.sanitizedDocumentFileName(preferred: name)
        )
        try write(contents, to: url)
        return url
    }

    public func openError(from error: Error) -> DocumentOpenError {
        if let error = error as? DocumentOpenError {
            return error
        }
        if error is CancellationError {
            return .cancelled
        }
        return .readFailed(description: String(describing: error))
    }
}

// MARK: - Private Methods

private extension LocalSpaceFileProvider {
    var backupFileURL: URL {
        localFileURL
            .deletingPathExtension()
            .appendingPathExtension("backup")
            .appendingPathExtension(AutomergeDocumentFileNaming.fileExtension)
    }

    func makeFile(at url: URL) -> LocalSpaceFile {
        let file = LocalSpaceFile(url: url)
        openFile = file
        return file
    }

    func write(
        _ contents: Data,
        to url: URL
    ) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: url, options: .atomic)
    }
}

/// Why a `LocalSpaceFileProvider` call failed.
public enum LocalSpaceFileError: Error, Equatable {
    /// Linking a shared file needs a provider that reaches shared storage.
    case linkingNotSupported
}
