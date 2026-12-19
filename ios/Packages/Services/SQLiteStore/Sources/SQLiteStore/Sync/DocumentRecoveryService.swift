import CoreDomain
import CoreUtilities
import Foundation
import StorageApi

@MainActor
public protocol DocumentRecoveryServiceDeps {
    var store: LocalStore { get }
    var documentRebuilding: DocumentRebuilding { get }
    var cloudSharing: CloudSharingConfigurable { get }
    var writeGate: SyncWriteGate { get }
}

/// The rebuild step and snapshots.
///
/// When the document can't be used, this writes a new one from the local store, which holds everything
/// this device has (ADR 0033).
@MainActor
public final class DocumentRecoveryService {
    public typealias Deps = DocumentRecoveryServiceDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - DocumentRecovering

extension DocumentRecoveryService: DocumentRecovering {
    public func repairLocalDocument() async throws {
        Logger.shared.info("[DocumentRecovery] rebuilding the local file from the local store")
        try await deps.documentRebuilding.adoptRebuiltDocumentLocally(try await rebuiltDocument())
    }

    public func moveToLocalStorage() async throws {
        try await snapshotCurrentData()
        try await deps.cloudSharing.moveSharedDocumentToLocal()
    }

    public func useLocalStorageFromThisDevice() async throws {
        let data = try await rebuiltDocument()
        try deps.documentRebuilding.saveSnapshot(data)
        try await deps.documentRebuilding.adoptRebuiltDocumentLocally(data)
    }

    public func prepareNewSharedFile() async throws -> URL {
        try deps.documentRebuilding.writeRebuiltDocumentToTemporaryFile(try await rebuiltDocument())
    }

    public func adoptNewSharedFile(at url: URL) async throws {
        try await deps.documentRebuilding.adoptRebuiltSharedFile(at: url)
    }

    public func snapshotCurrentData() async throws {
        guard try !deps.documentRebuilding.saveSnapshotOfOpenDocument() else { return }
        try deps.documentRebuilding.saveSnapshot(try await rebuiltDocument())
    }

    public func deleteExpiredSnapshots() {
        deps.documentRebuilding.deleteExpiredSnapshots()
    }

    public func deleteAllSnapshots() {
        deps.documentRebuilding.deleteAllSnapshots()
    }

    public func recheckOpenDocument() async {
        await deps.writeGate.recheckOpenSharedFile(deps.cloudSharing)
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryService {
    /// Returns a new document with every synced entity the store holds, read while no write can run.
    ///
    /// Shared recurring rules go back in; private ones stay on this device. The budget plan's lines and
    /// the merchant categories go back in.
    func rebuiltDocument() async throws -> Data {
        try await deps.writeGate.exclusively {
            let snapshot = try await deps.store.writer.read { db in
                (
                    transactions: try TransactionRecord.fetchAll(db).map { $0.toDomain() },
                    categories: try CategoryRecord.fetchAll(db).map { $0.toDomain() },
                    accounts: try AccountRecord.fetchAll(db).map { $0.toDomain() },
                    recurringRules: try RecurringRuleRecord.fetchRules(db, table: .shared),
                    budgetLines: try BudgetLineRecord.fetchLines(db),
                    merchantCategories: try MerchantCategoryRecord.fetchMappings(db)
                )
            }
            return try await deps.documentRebuilding.makeRebuiltDocument { writer in
                try writer.add(snapshot.transactions.map { (entity: $0, id: $0.id) })
                try writer.add(snapshot.categories.map { (entity: $0, id: $0.id) })
                try writer.add(snapshot.accounts.map { (entity: $0, id: $0.id) })
                try writer.add(snapshot.recurringRules.map { (entity: $0, id: $0.id) })
                try writer.add(snapshot.budgetLines.map { (entity: $0, id: $0.id) })
                try writer.add(snapshot.merchantCategories.map { (entity: $0, id: $0.id) })
            }
        }
    }
}
