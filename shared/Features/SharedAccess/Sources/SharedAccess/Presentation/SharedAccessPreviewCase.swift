import Foundation
import StorageApi

/// Fixed iCloud facts for UI tests and screenshots (`--ui-shared-access-case`), so every sheet and
/// screen state shows without real iCloud files. Names match the Penpot page "Shared Access".
public enum SharedAccessPreviewCase: String, CaseIterable, Sendable {
    case join
    case joinNoOwner
    case useOnThisIPhone
    case useThisFile
    case switchSpace
    case openCopy
    case openCopySharingOn
    case viewOnlyShare
    case downloading
    case couldntOpen
    case updateRequired
    case activeOwner
    case activeParticipant
    case activeOffline
    case activeNotShared

    // MARK: - Public Variables

    /// The file the app pretends was opened from outside, or nil for the Shared access screen states.
    public var incomingFileURL: URL? {
        switch self {
        case .activeOwner, .activeParticipant, .activeOffline, .activeNotShared: nil
        case .switchSpace: Self.url(Constants.tripName)
        default: Self.url(Constants.familyName)
        }
    }

    public var localData: LocalDataImpact {
        self == .useOnThisIPhone ? LocalDataImpact(transactions: 38, accounts: 2) : LocalDataImpact(transactions: 124, accounts: 6)
    }

    /// The sync status the Shared access screen shows instead of the live one.
    public func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        AsyncStream { $0.yield(self == .activeParticipant ? .syncing : .synced) }
    }

    /// The network status the Shared access screen shows instead of the live one.
    public func isOnlineUpdates() -> AsyncStream<Bool> {
        AsyncStream { $0.yield(self != .activeOffline) }
    }

    public var inspector: SpaceFileInspecting {
        PreviewSpaceFileInspector(previewCase: self)
    }

    // MARK: - Constants

    fileprivate enum Constants {
        static let familyName = "Family space"
        static let tripName = "Trip to Lisbon"
        static let ownerGivenName = "Alex"
        static let otherOwnerGivenName = "Sam"
        static let lastChangeOffset: TimeInterval = -2 * 60 * 60
    }
}

// MARK: - Private Methods

private extension SharedAccessPreviewCase {
    static func url(_ name: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(name)
            .appendingPathExtension(AutomergeDocumentFileNaming.fileExtension)
    }
}

// MARK: - Preview inspector

/// Answers with the facts of a `SharedAccessPreviewCase`. Downloading never finishes.
private final class PreviewSpaceFileInspector: SpaceFileInspecting, @unchecked Sendable {
    // MARK: - Constructors

    init(previewCase: SharedAccessPreviewCase) {
        self.previewCase = previewCase
    }

    // MARK: - Public Methods

    func inspect(
        url: URL,
        onDownloading: @escaping @Sendable (String) -> Void
    ) async throws -> SpaceFileFacts {
        if previewCase == .downloading {
            onDownloading(url.deletingPathExtension().lastPathComponent)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
            }
            throw DocumentOpenError.cancelled
        }
        return incomingFacts(url: url)
    }

    func linkedFileFacts() async -> SpaceFileFacts? {
        let names = SharedAccessPreviewCase.Constants.self
        switch previewCase {
        case .switchSpace, .openCopySharingOn:
            return facts(name: names.familyName, isShared: true, role: .participant, owner: names.otherOwnerGivenName)
        case .activeOwner:
            return facts(name: names.familyName, isShared: true, role: .owner, owner: nil)
        case .activeNotShared:
            return facts(name: names.familyName, isInICloud: true, isShared: false, role: nil, owner: nil)
        case .activeParticipant, .activeOffline:
            return facts(name: names.familyName, isShared: true, role: .participant, owner: names.ownerGivenName)
        default:
            return nil
        }
    }

    // MARK: - Private Variables

    private let previewCase: SharedAccessPreviewCase
}

private extension PreviewSpaceFileInspector {
    func incomingFacts(url: URL) -> SpaceFileFacts {
        let names = SharedAccessPreviewCase.Constants.self
        let name = url.deletingPathExtension().lastPathComponent
        switch previewCase {
        case .join:
            return facts(name: name, url: url, isShared: true, role: .participant, owner: names.ownerGivenName)
        case .joinNoOwner:
            return facts(name: name, url: url, isShared: true, role: .participant, owner: nil)
        case .useOnThisIPhone:
            return facts(name: name, url: url, isShared: true, role: .owner, owner: nil)
        case .useThisFile:
            return facts(name: name, url: url, isInICloud: true, isShared: false, role: nil, owner: nil)
        case .switchSpace:
            return facts(name: name, url: url, isShared: true, role: .participant, owner: names.otherOwnerGivenName)
        case .viewOnlyShare:
            return facts(name: name, url: url, isShared: true, role: .participant, owner: names.ownerGivenName, permission: .viewOnly)
        case .couldntOpen:
            return facts(name: name, url: url, isShared: false, role: nil, owner: nil, content: .unreadable)
        case .updateRequired:
            return facts(name: name, url: url, isShared: false, role: nil, owner: nil, content: .newerFormat)
        default:
            return facts(name: name, url: url, isShared: false, role: nil, owner: nil)
        }
    }

    func facts(
        name: String,
        url: URL? = nil,
        isInICloud: Bool? = nil,
        isShared: Bool,
        role: SharedFileRole?,
        owner: String?,
        permission: SharedFilePermission? = nil,
        content: SpaceFileContent = .readable
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: url ?? FileManager.default.temporaryDirectory.appendingPathComponent(name),
            spaceName: name,
            isActiveFile: url == nil,
            isInICloud: isInICloud ?? isShared,
            isShared: isShared,
            role: role,
            ownerName: owner.map { PersonNameComponents(givenName: $0) },
            permission: permission ?? (isShared ? .canEdit : nil),
            modificationDate: Date().addingTimeInterval(SharedAccessPreviewCase.Constants.lastChangeOffset),
            content: content
        )
    }
}
