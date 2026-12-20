import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

// MARK: - Protocol

protocol DocumentFileAccessing {
    /// Makes the file at `url` ready to open without ever writing to it.
    ///
    /// - Starts security-scoped access for a shared file, kept while the returned value is alive.
    /// - When iCloud hasn't downloaded the file yet, starts the download, calls `onDownloading` and
    ///   waits until it finishes or the task is cancelled.
    ///
    /// - Throws: `DocumentOpenError`, with `.cancelled` when the task was cancelled.
    func prepare(
        url: URL,
        isShared: Bool,
        onDownloading: @escaping () -> Void
    ) async throws -> SecurityScopedAccess?

    /// Checks whether a file that is already open is gone or now View only.
    ///
    /// A file changed since `knownVersion` comes back with its bytes, for the store to check they still
    /// parse. A read that fails for another reason, or a file iCloud evicted, doesn't make the open
    /// document invalid and reports `.unchanged`. Never writes to the file.
    func checkOpenFile(at url: URL, knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck
}

// MARK: - Security-scoped access

/// Keeps security-scoped access to a URL until it is deallocated.
///
/// Starting access fails harmlessly for files the app can reach anyway, such as its sandbox or container.
final class SecurityScopedAccess {

    // MARK: - Constructors

    init(url: URL) {
        self.url = url
        isActive = url.startAccessingSecurityScopedResource()
    }

    deinit {
        if isActive {
            url.stopAccessingSecurityScopedResource()
        }
    }

    // MARK: - Private Variables

    private let url: URL
    private let isActive: Bool
}

// MARK: - Implementation

final class DocumentFileAccessor {

    // MARK: - Constructors

    /// - Parameter sharedPermission: The user's permission on a shared file as iCloud reports it, or
    ///   `nil` when the file isn't shared or iCloud hasn't said. Tests inject it.
    init(
        fileManager: FileManager = .default,
        sharedPermission: @escaping @Sendable (URL) -> URLUbiquitousSharedItemPermissions? = DocumentFileAccessor.sharedPermission(of:)
    ) {
        self.fileManager = fileManager
        self.sharedPermission = sharedPermission
    }

    // MARK: - Private Variables

    private let fileManager: FileManager
    private let sharedPermission: @Sendable (URL) -> URLUbiquitousSharedItemPermissions?

    private enum Constants {
        static let downloadPollInterval: Duration = .milliseconds(500)
    }
}

// MARK: - DocumentFileAccessing

extension DocumentFileAccessor: DocumentFileAccessing {
    func prepare(
        url: URL,
        isShared: Bool,
        onDownloading: @escaping () -> Void
    ) async throws -> SecurityScopedAccess? {
        let access = isShared ? SecurityScopedAccess(url: url) : nil
        var values = try downloadValues(of: url)

        guard values.isUbiquitousItem == true else {
            guard fileManager.fileExists(atPath: url.path) else { throw DocumentOpenError.missing }
            return access
        }
        // `.downloaded` is an older local copy: open it; the newer version merges in when it arrives.
        guard values.ubiquitousItemDownloadingStatus == .notDownloaded else { return access }

        Logger.shared.info("DocumentFileAccessor: '\(url.lastPathComponent)' isn't downloaded yet — waiting for iCloud")
        onDownloading()
        do {
            try fileManager.startDownloadingUbiquitousItem(at: url)
        } catch {
            throw Self.openError(from: error)
        }
        while values.ubiquitousItemDownloadingStatus == .notDownloaded {
            if let error = values.ubiquitousItemDownloadingError {
                Logger.shared.error("DocumentFileAccessor: iCloud download failed: \(error)")
                throw DocumentOpenError.downloadFailed(description: error.localizedDescription)
            }
            do {
                try await Task.sleep(for: Constants.downloadPollInterval)
            } catch {
                throw DocumentOpenError.cancelled
            }
            values = try downloadValues(of: url)
        }
        Logger.shared.info("DocumentFileAccessor: '\(url.lastPathComponent)' downloaded")
        return access
    }
}

// MARK: - Open file check

extension DocumentFileAccessor {
    func checkOpenFile(at url: URL, knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        let fileManager = fileManager
        let sharedPermission = sharedPermission
        return await Task.detached(priority: .utility) {
            let values: URLResourceValues
            do {
                values = try URL(fileURLWithPath: url.path).resourceValues(forKeys: [
                    .isUbiquitousItemKey,
                    .ubiquitousItemDownloadingStatusKey,
                    .contentModificationDateKey
                ])
            } catch {
                let reason = Self.openError(from: error)
                return reason == .missing ? .lost(.missing) : .unchanged
            }
            // The owner changed the share to View only: this device can't write it any more (ADR 0038).
            if sharedPermission(url) == .readOnly {
                Logger.shared.warning("DocumentFileAccessor: '\(url.lastPathComponent)' is now View only")
                return .lost(.accessDenied)
            }
            if values.isUbiquitousItem == true, values.ubiquitousItemDownloadingStatus == .notDownloaded {
                return .unchanged
            }
            guard fileManager.fileExists(atPath: url.path) else { return .lost(.missing) }
            let version = values.contentModificationDate.map(Self.version(of:))
            if let version, version == knownVersion {
                return .unchanged
            }
            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch {
                // A read that fails for another reason doesn't make the open document invalid.
                Logger.shared.warning("DocumentFileAccessor: re-check couldn't read '\(url.lastPathComponent)': \(error)")
                return .unchanged
            }
            return .changed(contents: data, version: version)
        }.value
    }
}

// MARK: - Internal Methods

extension DocumentFileAccessor {
    /// Returns the version of a file with this modification date.
    static func version(of modificationDate: Date) -> SpaceFileVersion {
        SpaceFileVersion(String(modificationDate.timeIntervalSinceReferenceDate))
    }

    /// Returns the user's permission on a shared iCloud file, read fresh rather than from a cached URL.
    @Sendable
    static func sharedPermission(of url: URL) -> URLUbiquitousSharedItemPermissions? {
        try? URL(fileURLWithPath: url.path)
            .resourceValues(forKeys: [.ubiquitousSharedItemCurrentUserPermissionsKey])
            .ubiquitousSharedItemCurrentUserPermissions
    }

    /// Maps a file-system error to the reason shown to the user.
    static func openError(from error: Error) -> DocumentOpenError {
        if let openError = error as? DocumentOpenError {
            return openError
        }
        if error is CancellationError {
            return .cancelled
        }
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain {
            switch nsError.code {
            case NSFileReadNoPermissionError, NSFileWriteNoPermissionError:
                return .accessDenied
            case NSFileReadNoSuchFileError, NSFileNoSuchFileError:
                return .missing
            default:
                break
            }
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
            return openError(from: underlying)
        }
        return .readFailed(description: nsError.localizedDescription)
    }
}

// MARK: - Private Methods

private extension DocumentFileAccessor {
    func downloadValues(of url: URL) throws -> URLResourceValues {
        // A fresh URL so the values aren't served from the previous poll's cache.
        let freshURL = URL(fileURLWithPath: url.path)
        do {
            return try freshURL.resourceValues(forKeys: [
                .isUbiquitousItemKey,
                .ubiquitousItemDownloadingStatusKey,
                .ubiquitousItemDownloadingErrorKey
            ])
        } catch {
            throw Self.openError(from: error)
        }
    }
}
