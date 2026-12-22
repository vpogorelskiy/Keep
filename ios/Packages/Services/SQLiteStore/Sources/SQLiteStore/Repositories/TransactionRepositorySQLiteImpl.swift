import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// Transactions from the local store. Every filter runs in SQL (`TransactionFilter`), lists can be
/// read a page at a time with a matching summary (`TransactionQueries`), and writes go to the store,
/// then to the document, through `SyncWriteGate`.
public final class TransactionRepositorySQLiteImpl: TransactionRepository {
    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        analytics: any AnalyticsService,
        writeGate: SyncWriteGate = SyncWriteGate(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.analytics = analytics
        self.writeGate = writeGate
        self.now = now
        newest = ObservedQuery(
            store: store,
            initial: [],
            tables: [TransactionRecord.databaseTableName],
            fetch: Self.fetchNewest
        )
    }

    // MARK: - Public Methods

    /// The newest transactions (at most 500), again after every transaction change.
    public func transactionsUpdates() -> AsyncStream<[Transaction]> {
        newest.updates()
    }

    public func getTransactions() async throws -> [Transaction] {
        try await store.writer.read(Self.fetchNewest)
    }

    public func getTransaction(id: String) async throws -> Transaction? {
        try await store.writer.read { db in try TransactionWrites.fetch(id, in: db) }
    }

    public func getTransactions(ids: [String]) async throws -> [Transaction] {
        guard !ids.isEmpty else { return [] }
        return try await store.writer.read { db in
            try TransactionRecord.fetchAll(db, keys: ids)
                .map { $0.toDomain() }
                .sorted { $0.date != $1.date ? $0.date > $1.date : $0.id > $1.id }
        }
    }

    public func getTransactions(accountId: String) async throws -> [Transaction] {
        try await fetch([.accountId(accountId)])
    }

    public func getTransactions(categoryId: String) async throws -> [Transaction] {
        try await fetch([.categoryId(categoryId)])
    }

    public func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] {
        try await fetch([.dateInRange(from: startDate, to: endDate)])
    }

    public func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        try await fetch(predicates)
    }

    public func countTransactions() async throws -> Int {
        try await store.writer.read { db in try TransactionQueries.count([], in: db) }
    }

    public func searchTransactions(query: String) async throws -> [Transaction] {
        try await fetch([.text(query)])
    }

    public func getTransactionPage(_ query: TransactionQuery) async throws -> TransactionPage {
        try await store.writer.read { db in try TransactionQueries.page(query, in: db) }
    }

    public func getTransactionSummary(
        predicates: [TransactionPredicate],
        relativeTo accountId: String?
    ) async throws -> TransactionSummary {
        try await store.writer.read { db in
            try TransactionQueries.summary(predicates, relativeTo: accountId, in: db)
        }
    }

    public func getCategoryTotals(predicates: [TransactionPredicate]) async throws -> [CategoryTotals] {
        try await store.writer.read { db in try TransactionQueries.categoryTotals(predicates, in: db) }
    }

    public func getTransactionDateBounds(predicates: [TransactionPredicate]) async throws -> DateInterval? {
        try await store.writer.read { db in try TransactionQueries.dateBounds(predicates, in: db) }
    }

    /// Each account's transactions balance at `date` (end of that instant), for history charts.
    public func getAccountBalances(asOf date: Date) async throws -> [String: Amount] {
        try await store.writer.read { db in try TransactionQueries.balances(asOf: date, in: db) }
    }

    /// The query's page, re-read whenever transactions change.
    public func pageUpdates(_ query: TransactionQuery) -> AsyncStream<TransactionPage> {
        observe { db in try TransactionQueries.page(query, in: db) }
    }

    public func summaryUpdates(
        predicates: [TransactionPredicate],
        relativeTo accountId: String?
    ) -> AsyncStream<TransactionSummary> {
        observe { db in
            try TransactionQueries.summary(predicates, relativeTo: accountId, in: db)
        }
    }

    public func createTransaction(_ transaction: Transaction) async throws {
        try await writeGate.write {
            let mutation = try await store.writer.write { db in try TransactionWrites.create(transaction, in: db) }
            try await dispatch(mutation)
        }
    }

    public func updateTransaction(_ transaction: Transaction) async throws {
        let now = now()
        try await writeGate.write {
            let mutation = try await store.writer.write { db in try TransactionWrites.update(transaction, now: now, in: db) }
            try await dispatch(mutation)
            analytics.track(.entityUpdated(.transaction))
        }
    }

    public func deleteTransaction(id: String) async throws {
        try await writeGate.write {
            let mutation = try await store.writer.write { db in try TransactionWrites.delete(id: id, in: db) }
            try await dispatch(mutation)
            analytics.track(.entityDeleted(.transaction))
        }
    }

    public func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {
        let now = now()
        try await writeGate.write {
            let mutation = try await store.writer.write { db in
                try TransactionWrites.batch(operations, now: now, in: db) { index in
                    onProgress?(index + 1, 0)
                }
            }
            await newest.reload()
            let created = operations.count
            for try await index in automergeStorage.saveBatch(mutation.saves.map { ($0, $0.id) }) {
                onProgress?(created, index + 1)
            }
            try await automergeStorage.deleteBatch(ids: mutation.deletes, type: Transaction.self)
        }
    }

    public func refresh() async {
        await newest.reload()
    }

    /// Streams what `fetch` reads, again whenever it changes (GRDB's ValueObservation).
    ///
    /// The stream ends when its reader is cancelled, and when the observation fails: that is logged and
    /// tracked, and the reader keeps what it has. Internal so tests can make an observation fail.
    func observe<Value: Sendable>(_ fetch: @escaping @Sendable (Database) throws -> Value) -> AsyncStream<Value> {
        let values = ValueObservation.tracking(fetch).values(in: store.writer)
        let analytics = analytics
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let reading = Task {
                do {
                    for try await value in values {
                        continuation.yield(value)
                    }
                } catch is CancellationError {
                    // The reader went away: nothing failed.
                    Logger.shared.info("[TransactionRepository] observation cancelled")
                } catch {
                    Logger.shared.error("[TransactionRepository] observation failed: \(error)")
                    analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .read)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in reading.cancel() }
        }
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let now: @Sendable () -> Date
    private let newest: ObservedQuery<[Transaction]>

    // MARK: - Constants

    private enum Constants {
        static let streamFetchLimit = 500
    }
}

// MARK: - Private Methods

private extension TransactionRepositorySQLiteImpl {
    @Sendable
    static func fetchNewest(_ db: Database) throws -> [Transaction] {
        try TransactionQueries.page(TransactionQuery(limit: Constants.streamFetchLimit), in: db).transactions
    }

    func fetch(_ predicates: [TransactionPredicate]) async throws -> [Transaction] {
        try await store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: predicates), in: db).transactions
        }
    }

    /// Reloads the stream, then writes what the store write changed to the document.
    func dispatch(_ mutation: TransactionMutation) async throws {
        await newest.reload()
        if mutation.saves.count == 1, let transaction = mutation.saves.first {
            try await automergeStorage.save(transaction, id: transaction.id)
        } else if !mutation.saves.isEmpty {
            for try await _ in automergeStorage.saveBatch(mutation.saves.map { ($0, $0.id) }) {}
        }
        try await automergeStorage.deleteBatch(ids: mutation.deletes, type: Transaction.self)
    }
}
