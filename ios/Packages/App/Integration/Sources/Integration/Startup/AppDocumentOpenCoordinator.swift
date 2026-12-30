import AutomergeStoreApi
import CoreUtilities
import Foundation
import Observation
import SharedAccessApi
import StorageApi
import UIKit

/// Services `AppDocumentOpenCoordinator` needs, supplied by the composition root.
@MainActor
protocol AppDocumentOpenCoordinatorDeps {
    var automergeStore: any AutomergeStoreApi.AutomergeStore { get }
    var cloudSharing: CloudSharingConfigurable { get }
    var documentRecovery: DocumentRecovering { get }
    var forcedSituation: DocumentRecoverySituation? { get }
}

/// Owns opening the synced document: automatic retries, the time-limited launch open, automatic local
/// repair, and when the recovery screen is needed. Nothing moves until the user chooses (ADR 0033).
@MainActor
@Observable
final class AppDocumentOpenCoordinator: DocumentOpenCoordinating {
    typealias Deps = AppDocumentOpenCoordinatorDeps

    // MARK: - Public Variables

    private(set) var availability: DocumentAvailability = .closed
    private(set) var recoverySituation: DocumentRecoverySituation?

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Starts opening the document and observes app foregrounding. Returns without waiting for the
    /// open: the local store hydrates once the document is available.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        Logger.shared.info("[AppDocumentOpenCoordinator] start()")
        deps.documentRecovery.deleteExpiredSnapshots()

        // An app-lifetime singleton: the tasks end with the app.
        availabilityTask = Task { [weak self, cloudSharing = deps.cloudSharing] in
            for await availability in cloudSharing.documentAvailabilityUpdates() {
                self?.availability = availability
                self?.updateSituation()
            }
        }
        // Registered here, not in the task: a post right after `start()` must not be missed.
        let foregroundEvents = NotificationCenter.default.events(named: UIApplication.willEnterForegroundNotification)
        foregroundTask = Task { [weak self] in
            for await _ in foregroundEvents {
                self?.appDidEnterForeground()
            }
        }

        updateSituation()
        configure()
    }

    func retry() async -> Bool {
        configure()
        await configureTask?.value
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
        await deps.documentRecovery.recheckOpenDocument()
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var availabilityTask: Task<Void, Never>?
    private var foregroundTask: Task<Void, Never>?
    private var configureTask: Task<Void, Never>?
    private var isStarted = false
    private var localRepairFailed = false
    private var areAutomaticChecksPaused = false
}

// MARK: - Private Methods

private extension AppDocumentOpenCoordinator {
    /// Cancels a configure in progress and starts a new one once it has finished unwinding.
    func configure() {
        let previousTask = configureTask
        previousTask?.cancel()
        configureTask = Task { [weak self] in
            await previousTask?.value
            guard let self, !Task.isCancelled else { return }
            do {
                try await deps.automergeStore.configure()
                Logger.shared.info("[AppDocumentOpenCoordinator] configure succeeded")
            } catch {
                await handleOpenFailure(error)
            }
        }
    }

    func handleOpenFailure(_ error: Error) async {
        let reason = error as? DocumentOpenError ?? .readFailed(description: error.localizedDescription)
        Logger.shared.error("[AppDocumentOpenCoordinator] configure failed — \(reason)")
        guard reason != .cancelled, !deps.cloudSharing.hasSharedFileLink else {
            return
        }
        // Everything in a local file is also in the local store, so there is nothing to ask the user.
        do {
            try await deps.documentRecovery.repairLocalDocument()
            localRepairFailed = false
        } catch {
            Logger.shared.error("[AppDocumentOpenCoordinator] repairing the local file failed: \(error)")
            localRepairFailed = true
        }
        updateSituation()
    }

    func appDidEnterForeground() {
        guard !areAutomaticChecksPaused else { return }
        // The store's value: `availability` is filled by another task, which may not have run yet.
        switch deps.cloudSharing.documentAvailability {
        case .available:
            Task { await deps.documentRecovery.recheckOpenDocument() }
        case .unavailable(let reason) where reason != .cancelled:
            Logger.shared.info("[AppDocumentOpenCoordinator] foreground — retrying the open after \(reason)")
            configure()
        default:
            break
        }
    }

    /// While an open runs the situation stays as it was, so the screen doesn't flicker.
    func updateSituation() {
        if let forced = deps.forcedSituation {
            recoverySituation = forced
            return
        }
        switch availability {
        case .closed, .opening, .unavailable(.cancelled):
            break
        case .available:
            recoverySituation = nil
        case .unavailable:
            guard deps.cloudSharing.hasSharedFileLink || localRepairFailed else {
                recoverySituation = nil
                return
            }
            recoverySituation = .fileProblem
        }
    }
}
