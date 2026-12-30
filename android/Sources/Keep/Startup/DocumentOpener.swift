import AutomergeStoreApi
import CoreUtilities
import DocumentFileStorage
import FactoryKit
import Observation
import SharedAccessApi
import StorageApi
#if canImport(SkipFuse)
import SkipFuse
#endif

/// Opens the space file: at launch, and again when the app resumes after a failed open.
///
/// Android's counterpart of iOS's `AppDocumentOpenCoordinator` (ADR 0033). A local file that can't be read is
/// rebuilt from the local store. A shared one is never replaced without asking: ``recoverySituation`` is set until
/// it opens or the user chooses something else.
@MainActor
@Observable
final class DocumentOpener: DocumentOpenCoordinating {
    // MARK: - Public Variables

    private(set) var availability: DocumentAvailability = .closed
    /// Set while the space file can't be used and the user has to decide.
    private(set) var recoverySituation: DocumentRecoverySituation?

    // MARK: - Public Methods

    func start() {
        guard openTask == nil else { return }
        deps.documentRecovery.deleteExpiredSnapshots()
        let updates = deps.cloudSharing.documentAvailabilityUpdates()
        // The opener lives as long as the app, and the task with it.
        availabilityTask = Task { [weak self] in
            for await availability in updates {
                self?.availabilityChanged(to: availability)
            }
        }
        let statuses = deps.syncStatusUpdates()
        // Sharing or leaving a space changes the file while the document stays available. Both report a sync.
        syncStatusTask = Task { [weak self] in
            for await _ in statuses {
                self?.updateMonitor()
            }
        }
        open()
    }

    func appResumed() {
        isInForeground = true
        updateMonitor()
        // The system's pickers pause the app too, and it resumes when they close.
        guard !areAutomaticChecksPaused else { return }
        switch deps.cloudSharing.documentAvailability {
        case .available:
            Task { await recheckOpenDocument() }
        case .unavailable:
            open()
        case .closed, .opening:
            break
        }
    }

    func appPaused() {
        isInForeground = false
        updateMonitor()
    }

    func retry() async -> Bool {
        open()
        await openTask?.value
        return deps.cloudSharing.documentAvailability == .available
    }

    /// Cancels the open in progress, which only a file the user chose offers.
    func cancelOpen() {
        deps.cloudSharing.cancelOpening()
    }

    func setAutomaticChecksPaused(_ paused: Bool) {
        areAutomaticChecksPaused = paused
    }

    func recheckOpenDocument() async {
        // Saves wait for the check, so the slow part comes before it.
        await deps.spaceFileProvider.readOpenFileAhead()
        await deps.documentRecovery.recheckOpenDocument()
    }

    // MARK: - Private Variables

    @ObservationIgnored private var openTask: Task<Void, Never>?
    @ObservationIgnored private var availabilityTask: Task<Void, Never>?
    @ObservationIgnored private var syncStatusTask: Task<Void, Never>?
    /// The launch starts in the foreground.
    @ObservationIgnored private var isInForeground = true
    @ObservationIgnored private var localRepairFailed = false
    @ObservationIgnored private var areAutomaticChecksPaused = false
    @ObservationIgnored private lazy var monitor = SharedDocumentMonitor { [weak self] in
        await self?.recheckOpenDocument()
    }
    private var deps: ContainerDocumentOpenerDeps { ContainerDocumentOpenerDeps() }
}

// MARK: - Private Methods

private extension DocumentOpener {
    /// Starts an open after the one before it has finished.
    func open() {
        let previous = openTask
        openTask = Task { [deps] in
            await previous?.value
            do {
                try await deps.automergeStore.configure()
            } catch {
                CoreUtilities.Logger.shared.error("[DocumentOpener] opening the space file failed: \(error)")
                await repairLocalFile()
            }
        }
    }

    /// Everything in a local file is also in the local store, so there is nothing to ask the user. Repairing
    /// removes the link to a shared file, so one that is linked stays as it is.
    func repairLocalFile() async {
        guard !deps.cloudSharing.hasSharedFileLink else { return }
        do {
            try await deps.documentRecovery.repairLocalDocument()
            localRepairFailed = false
        } catch {
            CoreUtilities.Logger.shared.error("[DocumentOpener] repairing the space file failed: \(error)")
            localRepairFailed = true
        }
        updateRecovery(for: deps.cloudSharing.documentAvailability)
    }

    func availabilityChanged(to availability: DocumentAvailability) {
        self.availability = availability
        updateRecovery(for: availability)
        updateMonitor()
    }

    /// While an open runs the answer stays as it was, so the screen doesn't flicker.
    func updateRecovery(for availability: DocumentAvailability) {
        switch availability {
        case .closed, .opening, .unavailable(.cancelled):
            break
        case .available:
            recoverySituation = nil
        case .unavailable:
            recoverySituation = deps.cloudSharing.hasSharedFileLink || localRepairFailed ? .fileProblem : nil
        }
    }

    func updateMonitor() {
        guard isInForeground, deps.cloudSharing.documentAvailability == .available,
              let url = deps.cloudSharing.sharingFileURL else {
            monitor.stop()
            return
        }
        monitor.start(url: url)
    }
}

/// The opener's services.
@MainActor
private struct ContainerDocumentOpenerDeps {
    var automergeStore: any AutomergeStoreApi.AutomergeStore { Container.shared.automergeStoreImpl() }
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var spaceFileProvider: DocumentSpaceFileProvider { Container.shared.spaceFileProvider() }

    func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        Container.shared.syncableStorage().syncStatusUpdates()
    }
}
