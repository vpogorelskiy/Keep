import CoreUtilities
import Foundation
import StorageApi

/// Reads what another app's storage says about a space document.
///
/// Android's counterpart of the iCloud inspector. The storage reports no owner and no role, so those stay `nil`,
/// and every document counts as shared. Whether the bytes are a readable space document is up to `contentCheck`,
/// the store's format check, because this package doesn't read the format.
public final class DocumentSpaceFileInspector: @unchecked Sendable {
    // MARK: - Constructors

    /// - Parameters:
    ///   - fileProvider: the provider whose linked document counts as the active one.
    ///   - contentCheck: whether a document's bytes are a space document this app can read.
    public convenience init(
        fileProvider: DocumentSpaceFileProvider,
        access: DocumentAccess,
        userDefaultsStorage: UserDefaultsStorageProtocol,
        contentCheck: @escaping @Sendable (Data) -> SpaceFileContent
    ) {
        self.init(
            fileProvider: fileProvider,
            access: access,
            userDefaultsStorage: userDefaultsStorage,
            downloadNoticeDelay: .seconds(1),
            contentCheck: contentCheck
        )
    }

    init(
        fileProvider: DocumentSpaceFileProvider,
        access: DocumentAccess,
        userDefaultsStorage: UserDefaultsStorageProtocol,
        downloadNoticeDelay: Duration,
        contentCheck: @escaping @Sendable (Data) -> SpaceFileContent
    ) {
        self.fileProvider = fileProvider
        self.access = access
        self.userDefaultsStorage = userDefaultsStorage
        self.downloadNoticeDelay = downloadNoticeDelay
        self.contentCheck = contentCheck
    }

    // MARK: - Private Variables

    private let fileProvider: DocumentSpaceFileProvider
    private let access: DocumentAccess
    private let userDefaultsStorage: UserDefaultsStorageProtocol
    /// The storage doesn't say whether it has to download, so a read that takes this long counts as a download.
    private let downloadNoticeDelay: Duration
    private let contentCheck: @Sendable (Data) -> SpaceFileContent
}

// MARK: - SpaceFileInspecting

extension DocumentSpaceFileInspector: SpaceFileInspecting {
    public func inspect(
        url: URL,
        onDownloading: @escaping @Sendable (String) -> Void
    ) async throws -> SpaceFileFacts {
        do {
            let metadata = try await access.metadata(of: url)
            let name = spaceName(of: url, reported: metadata.name)
            let contents = try await read(url) { onDownloading(name) }
            try Task.checkCancellation()
            let contentCheck = contentCheck
            let content = await Task.detached(priority: .userInitiated) { contentCheck(contents) }.value
            return facts(url: url, name: name, metadata: metadata, content: content)
        } catch let error as CancellationError {
            throw error
        } catch {
            throw fileProvider.openError(from: error)
        }
    }

    public func linkedFileFacts() async -> SpaceFileFacts? {
        guard let url = fileProvider.linkedFileURL else { return nil }
        do {
            let metadata = try await access.metadata(of: url)
            let name = spaceName(of: url, reported: metadata.name)
            // The user may have switched to another document meanwhile.
            if fileProvider.linkedFileURL == url {
                userDefaultsStorage.set(name, forKey: .sharedDocumentName)
            }
            return facts(url: url, name: name, metadata: metadata, content: .readable)
        } catch {
            // Still linked: name the document as it was last known rather than reporting "not linked".
            Logger.shared.warning("[DocumentSpaceFileInspector] can't read the linked document's details: \(error)")
            return facts(url: url, name: spaceName(of: url, reported: nil), metadata: nil, content: .readable)
        }
    }
}

// MARK: - Private Methods

private extension DocumentSpaceFileInspector {
    /// Reads the document and calls `onSlowRead` when that takes longer than ``downloadNoticeDelay``.
    func read(
        _ url: URL,
        onSlowRead: @escaping @Sendable () -> Void
    ) async throws -> Data {
        let delay = downloadNoticeDelay
        let notice = Task {
            do {
                try await Task.sleep(for: delay)
            } catch {
                // The read finished first.
                return
            }
            onSlowRead()
        }
        defer { notice.cancel() }
        return try await access.read(url)
    }

    /// The document's name without the extension. A `content://` address holds none, so an unreported name is the
    /// last known one of the linked document, or the default file name.
    func spaceName(
        of url: URL,
        reported: String?
    ) -> String {
        if let reported, !reported.isEmpty {
            let suffix = ".\(AutomergeDocumentFileNaming.fileExtension)"
            return reported.count > suffix.count && reported.hasSuffix(suffix) ? String(reported.dropLast(suffix.count)) : reported
        }
        let known: String? = fileProvider.linkedFileURL == url ? userDefaultsStorage.value(forKey: .sharedDocumentName) : nil
        return known ?? AutomergeDocumentFileNaming.defaultBaseFileName
    }

    func facts(
        url: URL,
        name: String,
        metadata: DocumentMetadata?,
        content: SpaceFileContent
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: url,
            spaceName: name,
            isActiveFile: fileProvider.linkedFileURL == url,
            isInICloud: false,
            isShared: true,
            role: nil,
            ownerName: nil,
            permission: metadata.map { $0.isWritable ? .canEdit : .viewOnly },
            modificationDate: metadata?.modificationDate,
            content: content
        )
    }
}
