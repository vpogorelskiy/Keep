import AutomergeStoreApi
import CoreUtilities
import FactoryKit
import StorageApi

/// Opens the space file: at launch, and again when the app resumes after a failed open.
///
/// It is the part of iOS's `AppDocumentOpenCoordinator` a local file needs: a file that can't be read is
/// rebuilt from the local store (ADR 0033). Android has no recovery screen yet, so when that fails too the
/// error is logged, the local store is still shown and `SyncWriteGate` refuses writes.
@MainActor
final class DocumentOpener {
    // MARK: - Public Methods

    func start() {
        guard openTask == nil else { return }
        deps.documentRecovery.deleteExpiredSnapshots()
        open()
    }

    func appResumed() {
        switch deps.cloudSharing.documentAvailability {
        case .available:
            Task { await deps.documentRecovery.recheckOpenDocument() }
        case .unavailable:
            open()
        case .closed, .opening:
            break
        }
    }

    // MARK: - Private Variables

    private var openTask: Task<Void, Never>?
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
                Logger.shared.error("[DocumentOpener] opening the space file failed: \(error)")
                do {
                    try await deps.documentRecovery.repairLocalDocument()
                } catch {
                    Logger.shared.error("[DocumentOpener] repairing the space file failed: \(error)")
                }
            }
        }
    }
}

/// The opener's services.
@MainActor
private struct ContainerDocumentOpenerDeps {
    var automergeStore: any AutomergeStoreApi.AutomergeStore { Container.shared.automergeStoreImpl() }
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
}
