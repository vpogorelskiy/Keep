import Analytics
import Assets
import CoreUtilities
import Foundation
import Observation
#if canImport(SkipFuse)
import SkipFuse
#endif
import SettingsApi
import SharedAccessApi
import StorageApi

/// What the sync line of the status card says.
public enum SharedAccessSyncLine: Equatable {
    case synced(at: Date?)
    case syncing
    case offline
    /// The latest changes are only on this device: writing the space's file failed, and the app tries again.
    case notWritten
}

/// The linked shared space, as the status card shows it.
public struct SharedAccessStatus: Equatable {
    public let spaceName: String
    public let fileURL: URL
    /// iCloud's role, `.owner` when iCloud reports none (an unshared file in your own iCloud Drive). `nil` for a
    /// picked file: its storage reports no roles.
    public let role: SharedFileRole?
    /// The owner's name as iCloud reports it; nil for the owner.
    public let ownerName: PersonNameComponents?
    // iCloud's "is shared" isn't shown in 1.0: it was read only when the screen appeared and iCloud sets
    // it seconds after Invite People, so it went stale.
    // TODO(KEEP-188): Show it again, kept live.
}

/// Services `SharedAccessViewModel` needs, supplied by the composition root.
@MainActor
public protocol SharedAccessViewModelDeps {
    var storage: SharedSpaceStorage { get }
    var spaceFileInspector: SpaceFileInspecting { get }
    var cloudSharing: CloudSharingConfigurable { get }
    var documentRecovery: DocumentRecovering { get }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { get }
    /// Streams the sync status: the current one first, then it after every change.
    func syncStatusUpdates() -> AsyncStream<SyncStatus>
    var analytics: any AnalyticsService { get }
    /// Streams whether the device is online: the current value first, then it after every change.
    func isOnlineUpdates() -> AsyncStream<Bool>
    /// The app's own iCloud Drive folder, where Share Space creates the file; nil when iCloud Drive is off.
    /// Asked only with ``SharedSpaceStorage/iCloudDrive``.
    func iCloudFolderURL() async -> URL?
    /// A `.keep` file the user picked with Join a Shared Space…: it goes through the same
    /// classification as a file opened from outside the app.
    func openIncomingFile(_ url: URL)
}

/// Settings › Shared access: set up sharing, see its status, invite people, leave.
@MainActor
@Observable
public final class SharedAccessViewModel {
    public typealias Deps = SharedAccessViewModelDeps

    // MARK: - Public Variables

    /// nil while not set up.
    public private(set) var status: SharedAccessStatus?
    public private(set) var syncLine: SharedAccessSyncLine = .synced(at: nil)
    public private(set) var isWorking = false
    public var isSharing = false
    public var isShowingShareSpace = false
    public var isConfirmingStop = false
    public var isPickingFile = false
    /// The file name Share Space would replace, waiting for the user to confirm.
    public var fileToReplace: String?
    /// A new space file waiting for the system "save to a location" picker (Choose Another Location).
    public var exportFileURL: URL?
    public var error: SharedAccessError?

    public var storage: SharedSpaceStorage { deps.storage }

    /// Whether the Share Space sheet waits for an action.
    ///
    /// A picked file is written while `exportFileURL` is still set: the picker closes first, and the storage can
    /// take many seconds.
    public var isBusy: Bool {
        isWorking || (storage == .pickedFile && exportFileURL != nil)
    }

    /// Name for a new shared space: prefilled in the Share Space sheet, its placeholder, and the name used when
    /// the field is left empty. One English name in every language, so a space shared between people with
    /// different languages has the same file name everywhere.
    public var defaultFileName: String { Constants.defaultFileName }

    /// Opens the linked file in the Files app (Show in Files), where the owner manages or stops sharing.
    public var filesAppURL: URL? {
        guard let path = status?.fileURL.path else { return nil }
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return URL(string: Constants.filesScheme + encoded)
    }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Loads the status and follows sync, the network and the linked document, until the calling
    /// task is cancelled. The screen calls it from `.task`.
    public func start() async {
        refresh()
        async let syncFollowed: Void = followSyncStatus()
        async let networkFollowed: Void = followConnectivity()
        async let availabilityFollowed: Void = followDocumentAvailability()
        _ = await (syncFollowed, networkFollowed, availabilityFollowed)
    }

    public func refresh() {
        Task { await reloadStatus() }
    }

    /// Share Space: creates the file in the app's iCloud Drive folder; the share sheet opens once
    /// the Share Space sheet has closed. When a file with that name is already there, the user is asked
    /// first (`fileToReplace`); `replacingExisting` is their confirmation.
    public func shareSpace(name: String, replacingExisting: Bool = false) {
        run {
            guard let folder = await self.deps.iCloudFolderURL() else { throw SharedAccessError.iCloudDriveOff }
            let fileName = self.fileName(for: name)
            if !replacingExisting, Self.fileExists(named: fileName, in: folder) {
                self.fileToReplace = URL(fileURLWithPath: fileName).deletingPathExtension().lastPathComponent
                return
            }
            self.fileToReplace = nil
            try await self.deps.configureCloudSharingUseCase.execute(folderURL: folder, fileName: fileName)
            self.deps.analytics.track(.sharedSpaceCreated(location: .appFolder))
            await self.reloadStatus()
            self.sharesWhenSheetCloses = true
            self.isShowingShareSpace = false
        }
    }

    /// Choose Another Location: writes the space to a new file for the system picker to place.
    public func chooseAnotherLocation(name: String) {
        run {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            self.exportFileURL = try self.deps.cloudSharing.writeNewDocument(
                name: trimmed.isEmpty ? self.defaultFileName : trimmed
            )
        }
    }

    /// The system picker placed the new file at `url`: the app switches to it.
    public func adoptExportedFile(_ url: URL) {
        exportFileURL = nil
        run {
            do {
                try await self.deps.configureCloudSharingUseCase.execute(folderURL: url)
            } catch let error where error is CancellationError || error as? DocumentOpenError == .cancelled {
                // `run` logs it.
                throw error
            } catch where self.storage == .pickedFile {
                CoreUtilities.Logger.shared.error("SharedAccessViewModel: using the new file failed: \(error)")
                self.deps.analytics.trackError(layer: .presentation, error: error, operation: .open)
                throw SharedAccessError.fileNotSaved
            }
            self.deps.analytics.track(.sharedSpaceCreated(location: .otherFolder))
            await self.reloadStatus()
            // People are invited to a picked file in the app that stores it.
            self.sharesWhenSheetCloses = self.storage == .iCloudDrive
            self.isShowingShareSpace = false
        }
    }

    /// The new file couldn't be saved to the location the user chose.
    public func exportFailed(_ error: Error) {
        CoreUtilities.Logger.shared.error("SharedAccessViewModel: saving the new file failed: \(error)")
        deps.analytics.trackError(layer: .presentation, error: error, operation: .save)
        exportFileURL = nil
        self.error = .fileNotSaved
    }

    /// The Share Space sheet closed: open the share sheet when a space was just shared.
    public func shareSpaceSheetDidClose() {
        guard sharesWhenSheetCloses else { return }
        sharesWhenSheetCloses = false
        isSharing = true
    }

    /// Join a Shared Space…: opens the picker without a starting folder, so it opens where the person
    /// last was. A space someone shared lives in the owner's iCloud Drive and shows under the picker's
    /// Shared tab (or Recents), not in the app's folder; iOS has no API to open the picker on that tab.
    public func joinSpace() {
        isPickingFile = true
    }

    /// Join a Shared Space…: the picked file goes through the incoming-file sheets.
    public func openPickedFile(_ url: URL) {
        deps.openIncomingFile(url)
    }

    /// Leave Shared Space (owner or participant), after the confirmation: this iPhone switches to its
    /// own copy and the file stays in iCloud unchanged. The app can't end other people's access: the
    /// owner stops sharing in Files.
    public func stopUsingSharedSpace() {
        guard !isWorking else {
            CoreUtilities.Logger.shared.info("SharedAccessViewModel: Stop / Leave ignored, another action is running")
            return
        }
        let role = status.map(\.analyticsRole) ?? .unknown
        isConfirmingStop = false
        run {
            try await self.deps.documentRecovery.moveToLocalStorage()
            self.deps.analytics.track(.sharedSpaceLeft(role: role))
            self.status = nil
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var isOnline = true
    private var syncStatus = SyncStatus.idle
    private var lastSync: Date?
    private var sharesWhenSheetCloses = false

    // MARK: - Constants

    private enum Constants {
        static let filesScheme = "shareddocuments://"
        static let defaultFileName = "Budget"
    }
}

/// Why a Shared access action failed.
public enum SharedAccessError: Error, Equatable {
    case iCloudDriveOff
    /// The new space file couldn't be saved where the user picked.
    case fileNotSaved
    case failed(String)
}

extension SharedAccessError {
    /// The alert text.
    var message: String {
        switch self {
        case .iCloudDriveOff: Strings.SharedAccess.iCloudDriveOff
        case .fileNotSaved: Strings.SharedAccess.PickedFile.notSaved
        case .failed(let description): description
        }
    }
}

private extension SharedAccessStatus {
    var analyticsRole: AnalyticsSharedSpaceRole {
        switch role {
        case .owner?: .owner
        case .participant?: .participant
        case nil: .unknown
        }
    }
}

// MARK: - Private Methods

private extension SharedAccessViewModel {
    func followSyncStatus() async {
        for await syncStatus in deps.syncStatusUpdates() {
            syncDidChange(syncStatus)
        }
    }

    func followConnectivity() async {
        for await isOnline in deps.isOnlineUpdates() {
            networkDidChange(isOnline: isOnline)
        }
    }

    /// A change of the linked document's availability means it moved or was replaced: reload.
    func followDocumentAvailability() async {
        for await _ in deps.cloudSharing.documentAvailabilityUpdates() {
            refresh()
        }
    }

    func run(_ work: @escaping () async throws -> Void) {
        guard !isWorking else {
            CoreUtilities.Logger.shared.info("SharedAccessViewModel: an action is already running")
            return
        }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await work()
            } catch DocumentOpenError.cancelled {
                CoreUtilities.Logger.shared.info("SharedAccessViewModel: cancelled")
            } catch is CancellationError {
                CoreUtilities.Logger.shared.info("SharedAccessViewModel: cancelled")
            } catch let error as SharedAccessError {
                self.error = error
            } catch {
                CoreUtilities.Logger.shared.error("SharedAccessViewModel: action failed: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error)
                self.error = .failed((error as? DocumentOpenError)?.alertMessage ?? error.localizedDescription)
            }
        }
    }

    func reloadStatus() async {
        guard let facts = await deps.spaceFileInspector.linkedFileFacts() else {
            status = nil
            return
        }
        status = SharedAccessStatus(
            spaceName: facts.spaceName,
            fileURL: facts.url,
            role: facts.role ?? (storage == .iCloudDrive ? .owner : nil),
            ownerName: facts.role == .participant ? facts.ownerName : nil
        )
    }

    func syncDidChange(_ syncStatus: SyncStatus) {
        if syncStatus == .synced { lastSync = Date() }
        self.syncStatus = syncStatus
        updateSyncLine()
    }

    func networkDidChange(isOnline: Bool) {
        self.isOnline = isOnline
        updateSyncLine()
    }

    func updateSyncLine() {
        guard isOnline else {
            syncLine = .offline
            return
        }
        switch syncStatus {
        case .syncing: syncLine = .syncing
        case .error: syncLine = .notWritten
        case .idle, .synced: syncLine = .synced(at: lastSync)
        }
    }

    func fileName(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return AutomergeDocumentFileNaming.sanitizedDocumentFileName(preferred: trimmed.isEmpty ? defaultFileName : trimmed)
    }

    /// Also finds a file iCloud hasn't downloaded to this device (`.<name>.icloud` placeholder).
    static func fileExists(named fileName: String, in folder: URL) -> Bool {
        let fileManager = FileManager.default
        return fileManager.fileExists(atPath: folder.appendingPathComponent(fileName).path)
            || fileManager.fileExists(atPath: folder.appendingPathComponent(".\(fileName).icloud").path)
    }
}
