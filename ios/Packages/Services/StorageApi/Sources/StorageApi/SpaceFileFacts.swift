import Foundation

/// The current user's role in a shared iCloud Drive file, as iCloud reports it.
public enum SharedFileRole: Equatable, Sendable {
    case owner
    case participant
}

/// What the current user may do with a shared iCloud Drive file, as iCloud reports it.
public enum SharedFilePermission: Equatable, Sendable {
    case canEdit
    case viewOnly
}

/// Whether the app can read a space file's content.
public enum SpaceFileContent: Equatable, Sendable {
    case readable
    /// The bytes aren't a space document (corrupt, or not a Keep file).
    case unreadable
    /// Written by a newer app version: its format version is higher than this app supports.
    case newerFormat
}

/// What a space file and its storage say about it, read without opening it as the store and without writing to it.
///
/// Owner and role come from iCloud only, and can be `nil` until iCloud has synced the file's details. A document
/// the user picked in another app's storage (Android) never has them, and always counts as shared: the app can't
/// know who else uses it.
public struct SpaceFileFacts: Equatable, Sendable {
    // MARK: - Public Variables

    public let url: URL
    /// The file name without its extension, shown as the space's name.
    public let spaceName: String
    /// The file is the one the app is linked to.
    public let isActiveFile: Bool
    public let isInICloud: Bool
    public let isShared: Bool
    public let role: SharedFileRole?
    public let ownerName: PersonNameComponents?
    public let permission: SharedFilePermission?
    public let modificationDate: Date?
    public let content: SpaceFileContent

    // MARK: - Constructors

    public init(
        url: URL,
        spaceName: String,
        isActiveFile: Bool,
        isInICloud: Bool,
        isShared: Bool,
        role: SharedFileRole?,
        ownerName: PersonNameComponents?,
        permission: SharedFilePermission?,
        modificationDate: Date?,
        content: SpaceFileContent
    ) {
        self.url = url
        self.spaceName = spaceName
        self.isActiveFile = isActiveFile
        self.isInICloud = isInICloud
        self.isShared = isShared
        self.role = role
        self.ownerName = ownerName
        self.permission = permission
        self.modificationDate = modificationDate
        self.content = content
    }
}

/// Reads `SpaceFileFacts` for a file handed to the app or for the linked shared file.
public protocol SpaceFileInspecting: AnyObject {
    /// Reads what the file's storage reports and checks the content, downloading the file when needed.
    ///
    /// Never writes to the file.
    ///
    /// - Parameter onDownloading: Called with the space's name when the file has to be downloaded first.
    /// - Throws: ``DocumentOpenError`` when the file can't be reached (`.cancelled` when the download
    ///   was cancelled), or `CancellationError` when the task was cancelled after it. Content the app
    ///   can't read isn't an error: it is reported in `content`.
    func inspect(
        url: URL,
        onDownloading: @escaping @Sendable (_ spaceName: String) -> Void
    ) async throws -> SpaceFileFacts

    /// What its storage reports for the linked shared file, or `nil` when the app isn't linked to one or the
    /// link doesn't resolve.
    ///
    /// When the details can't be read, the facts still name the linked file, with no role or owner. Doesn't
    /// download the file or read its content: `content` is always `.readable`.
    func linkedFileFacts() async -> SpaceFileFacts?
}
