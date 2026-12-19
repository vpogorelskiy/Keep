#if ALLOW_IAP_BYPASS
import Combine
import CoreDomain
import CoreUtilities
import Foundation
import StorageApi

/// Services the Data Store Inspector needs; the DevTools container supplies them (StorageApi keys).
@MainActor
protocol DevDataStoreInspectorDeps {
    var syncableStorage: SyncableStorageProtocol { get }
    var documentDiagnostics: DocumentDiagnosticsProviding { get }
    var localStoreDiagnostics: LocalStoreDiagnosticsProviding { get }
}

/// The Data Store Inspector's view model (Settings → Developer): read-only facts and
/// per-store content checksums of the synced document and the local SQLite store. Each store has
/// its own checksum; there is no cross-store comparison — the sums are read per device, per store.
@MainActor
final class DevDataStoreInspector: ObservableObject {
    typealias Deps = DevDataStoreInspectorDeps

    struct DocumentFacts: Equatable {
        let fileURL: URL
        let fileSizeBytes: Int?
        let formatVersion: Int64
        let collections: [CollectionFacts]
        let checksumHex: String
    }

    struct CollectionFacts: Equatable, Identifiable {
        let collection: DocumentCollection
        let liveCount: Int
        let tombstoneCount: Int
        let checksumHex: String

        var id: String { collection.rawValue }
    }

    enum DocumentSection: Equatable {
        case loading
        case unavailable
        case failed(String)
        case ready(DocumentFacts)
    }

    enum LocalStoreSection: Equatable {
        case loading
        case failed(String)
        case ready(LocalStoreDiagnostics)
    }

    // MARK: - Public Variables

    @Published private(set) var documentSection: DocumentSection = .loading
    @Published private(set) var localStoreSection: LocalStoreSection = .loading
    @Published private(set) var isComputing = false

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Refreshes in a task; a newer refresh replaces an older one.
    func refresh() {
        refreshTask?.cancel()
        refreshTask = Task { await refreshNow() }
    }

    /// Gathers the facts; `refresh()` runs this in a task, tests await it directly.
    func refreshNow() async {
        isComputing = true
        await refreshLocalStoreSection()
        await refreshDocumentSection()
        isComputing = false
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var refreshTask: Task<Void, Never>?
}

// MARK: - Private Methods

private extension DevDataStoreInspector {
    func refreshLocalStoreSection() async {
        do {
            let diagnostics = try await deps.localStoreDiagnostics.localStoreDiagnostics()
            guard !Task.isCancelled else { return }
            localStoreSection = .ready(diagnostics)
        } catch is CancellationError {
            // A newer refresh publishes the state; this one leaves what is shown.
            Logger.shared.info("[DevDataStoreInspector] local store refresh cancelled")
        } catch {
            guard !Task.isCancelled else { return }
            Logger.shared.error("[DevDataStoreInspector] local store diagnostics failed: \(error)")
            localStoreSection = .failed(String(describing: error))
        }
    }

    func refreshDocumentSection() async {
        do {
            guard let diagnostics = try deps.documentDiagnostics.documentDiagnostics() else {
                documentSection = .unavailable
                return
            }
            let collections = try await collectionFacts()
            guard !Task.isCancelled else { return }
            documentSection = .ready(DocumentFacts(
                fileURL: diagnostics.fileURL,
                fileSizeBytes: diagnostics.fileSizeBytes,
                formatVersion: diagnostics.formatVersion,
                collections: collections,
                checksumHex: StoreContentChecksum.documentChecksum(
                    perCollection: collections.map { ($0.collection, $0.checksumHex) }
                )
            ))
        } catch is CancellationError {
            // A newer refresh publishes the state; this one leaves what is shown.
            Logger.shared.info("[DevDataStoreInspector] document refresh cancelled")
        } catch {
            guard !Task.isCancelled else { return }
            Logger.shared.error("[DevDataStoreInspector] document diagnostics failed: \(error)")
            documentSection = .failed(String(describing: error))
        }
    }

    /// How the checksums are computed.
    ///
    /// Each collection's live ids are counted from the collection map, so an entity too broken to decode is
    /// counted but absent from the checksum: the disagreement is itself a finding. The entities for the checksum
    /// come through the normal read path, and the tombstones are folded into the checksum.
    func collectionFacts() async throws -> [CollectionFacts] {
        var facts: [CollectionFacts] = []
        for collection in DocumentCollection.allCases {
            let liveIds = try deps.documentDiagnostics.liveEntityIds(collection: collection)
            let tombstones = try deps.documentDiagnostics.tombstoneIds(collection: collection)
            facts.append(CollectionFacts(
                collection: collection,
                liveCount: liveIds.count,
                tombstoneCount: tombstones.count,
                checksumHex: try await collectionChecksum(collection, tombstones: tombstones)
            ))
        }
        return facts
    }

    func collectionChecksum(
        _ collection: DocumentCollection,
        tombstones: Set<String>
    ) async throws -> String {
        let storage = deps.syncableStorage
        switch collection {
        case .account:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: Account.self), tombstones: tombstones)
        case .budgetLine:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: BudgetLine.self), tombstones: tombstones)
        case .spendingCategory:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: SpendingCategory.self), tombstones: tombstones)
        case .transaction:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: Transaction.self), tombstones: tombstones)
        case .recurringRule:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: RecurringRule.self), tombstones: tombstones)
        case .merchantCategory:
            return try checksumHex(collection, entities: try await storage.fetchAll(type: MerchantCategory.self), tombstones: tombstones)
        }
    }

    func checksumHex<T: Codable & Identifiable>(
        _ collection: DocumentCollection,
        entities: [T],
        tombstones: Set<String>
    ) throws -> String where T.ID == String {
        try StoreContentChecksum.collectionChecksum(
            collection: collection,
            entities: entities,
            tombstoneIds: tombstones
        )
    }
}
#endif
