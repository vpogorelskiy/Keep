import CoreUtilities
import Foundation
import StorageApi

// MARK: - File resources

/// What the file system and iCloud report for one file.
struct FileResourceSnapshot {
    var isUbiquitous = false
    var isShared = false
    var role: SharedFileRole?
    var ownerName: PersonNameComponents?
    var permission: SharedFilePermission?
    var modificationDate: Date?
    /// `fileResourceIdentifier`: equal for two URLs of the same file while the system runs.
    var identifier: AnyHashable?
}

/// Reads file resource values and content. Never writes.
protocol FileResourceReading {
    func snapshot(of url: URL) throws -> FileResourceSnapshot
    /// The file's bytes, read through file coordination.
    func contents(of url: URL) throws -> Data
}

struct FileResourceReader: FileResourceReading {
    func snapshot(of url: URL) throws -> FileResourceSnapshot {
        // A fresh URL so the values aren't served from an earlier read's cache.
        let values = try URL(fileURLWithPath: url.path).resourceValues(forKeys: [
            .isUbiquitousItemKey,
            .ubiquitousItemIsSharedKey,
            .ubiquitousSharedItemCurrentUserRoleKey,
            .ubiquitousSharedItemOwnerNameComponentsKey,
            .ubiquitousSharedItemCurrentUserPermissionsKey,
            .contentModificationDateKey,
            .fileResourceIdentifierKey
        ])
        var snapshot = FileResourceSnapshot()
        snapshot.isUbiquitous = values.isUbiquitousItem == true
        snapshot.isShared = values.ubiquitousItemIsShared == true
        switch values.ubiquitousSharedItemCurrentUserRole {
        case .owner?: snapshot.role = .owner
        case .participant?: snapshot.role = .participant
        default: snapshot.role = nil
        }
        snapshot.ownerName = values.ubiquitousSharedItemOwnerNameComponents
        switch values.ubiquitousSharedItemCurrentUserPermissions {
        case .readWrite?: snapshot.permission = .canEdit
        case .readOnly?: snapshot.permission = .viewOnly
        default: snapshot.permission = nil
        }
        snapshot.modificationDate = values.contentModificationDate
        snapshot.identifier = (values.fileResourceIdentifier as? NSObject).map(AnyHashable.init)
        return snapshot
    }

    func contents(of url: URL) throws -> Data {
        var coordinationError: NSError?
        var result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [.withoutChanges], error: &coordinationError) { readURL in
            result = Result { try Data(contentsOf: readURL) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }
}

// MARK: - Implementation

/// Reads what iCloud and a space file say about it.
///
/// The incoming-file sheets and the Shared access screen show the result. It downloads the file when
/// needed and never writes to it. Whether the bytes are a readable space document is up to
/// `contentCheck`, the store's format check, because this package doesn't read the format.
public final class SpaceFileInspector {
    // MARK: - Constructors

    /// - Parameters:
    ///   - fileProvider: the provider whose linked file counts as the active one.
    ///   - contentCheck: whether a file's bytes are a space document this app can read.
    public convenience init(
        fileProvider: AppleSpaceFileProvider,
        contentCheck: @escaping @Sendable (Data) -> SpaceFileContent
    ) {
        self.init(
            bookmarks: fileProvider.bookmarks,
            fileAccessor: fileProvider.fileAccessor,
            contentCheck: contentCheck
        )
    }

    init(
        bookmarks: BookmarkStoring,
        fileAccessor: DocumentFileAccessing,
        resources: FileResourceReading = FileResourceReader(),
        contentCheck: @escaping @Sendable (Data) -> SpaceFileContent
    ) {
        self.bookmarks = bookmarks
        self.fileAccessor = fileAccessor
        self.resources = resources
        self.contentCheck = contentCheck
    }

    // MARK: - Private Variables

    private let bookmarks: BookmarkStoring
    private let fileAccessor: DocumentFileAccessing
    private let resources: FileResourceReading
    private let contentCheck: @Sendable (Data) -> SpaceFileContent
}

// MARK: - SpaceFileInspecting

extension SpaceFileInspector: SpaceFileInspecting {
    public func inspect(
        url: URL,
        onDownloading: @escaping @Sendable (String) -> Void
    ) async throws -> SpaceFileFacts {
        let access = SecurityScopedAccess(url: url)
        defer { withExtendedLifetime(access) {} }
        _ = try await fileAccessor.prepare(url: url, isShared: false) { onDownloading(Self.spaceName(of: url)) }
        try Task.checkCancellation()

        let resources = resources
        let contentCheck = contentCheck
        let (snapshot, content) = try await Task.detached(priority: .userInitiated) {
            do {
                let snapshot = try resources.snapshot(of: url)
                let data = try resources.contents(of: url)
                return (snapshot, contentCheck(data))
            } catch {
                throw DocumentFileAccessor.openError(from: error)
            }
        }.value
        let isActive = isLinkedFile(url, snapshot: snapshot)
        Logger.shared.info("SpaceFileInspector: '\(url.lastPathComponent)' iCloud: \(snapshot.isUbiquitous), shared: \(snapshot.isShared), role: \(String(describing: snapshot.role)), permission: \(String(describing: snapshot.permission)), content: \(content), active: \(isActive)")
        return Self.facts(url: url, snapshot: snapshot, content: content, isActiveFile: isActive)
    }

    public func linkedFileFacts() async -> SpaceFileFacts? {
        guard let url = bookmarks.resolveSharedFileURL() else { return nil }
        let resources = resources
        let snapshot = await Task.detached(priority: .utility) { () -> FileResourceSnapshot in
            let access = SecurityScopedAccess(url: url)
            defer { withExtendedLifetime(access) {} }
            do {
                return try resources.snapshot(of: url)
            } catch {
                // Still linked: report the file without iCloud's details rather than "not linked".
                Logger.shared.warning("SpaceFileInspector: can't read iCloud's details of the linked file '\(url.lastPathComponent)': \(error)")
                return FileResourceSnapshot()
            }
        }.value
        return Self.facts(url: url, snapshot: snapshot, content: .readable, isActiveFile: true)
    }
}

// MARK: - Internal Methods

extension SpaceFileInspector {
    static func facts(
        url: URL,
        snapshot: FileResourceSnapshot,
        content: SpaceFileContent,
        isActiveFile: Bool
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: url,
            spaceName: spaceName(of: url),
            isActiveFile: isActiveFile,
            isInICloud: snapshot.isUbiquitous,
            isShared: snapshot.isShared,
            role: snapshot.role,
            ownerName: snapshot.ownerName,
            permission: snapshot.permission,
            modificationDate: snapshot.modificationDate,
            content: content
        )
    }
}

// MARK: - Private Methods

private extension SpaceFileInspector {
    /// Whether `url` is the file the app is linked to.
    ///
    /// It is when the resolved path is the same, or the file identifier is: a link and a Files URL can
    /// reach one file by different paths.
    func isLinkedFile(_ url: URL, snapshot: FileResourceSnapshot) -> Bool {
        guard let linked = bookmarks.resolveSharedFileURL() else { return false }
        if Self.normalizedPath(url) == Self.normalizedPath(linked) { return true }
        guard let identifier = snapshot.identifier else { return false }
        let access = SecurityScopedAccess(url: linked)
        defer { withExtendedLifetime(access) {} }
        do {
            return try resources.snapshot(of: linked).identifier == identifier
        } catch {
            Logger.shared.warning("SpaceFileInspector: can't compare with the linked file: \(error)")
            return false
        }
    }

    static func spaceName(of url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    static func normalizedPath(_ url: URL) -> String {
        url.standardizedFileURL.resolvingSymlinksInPath().path
    }
}
