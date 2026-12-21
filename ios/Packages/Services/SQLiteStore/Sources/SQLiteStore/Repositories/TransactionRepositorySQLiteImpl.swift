import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// Transactions from the local store. Every filter runs in SQL (`TransactionFilter`), lists can be
/// read a page at a time with a matching summary (`TransactionQueries`), and writes go to the store,
/// then to the document, through `SyncWriteGate`.
public final class TransactionRepositorySQLiteImpl: TransactionRepository {
    // MARK: - Public Variables

    /// The newest transactions (at most 500), republished after every transaction change.
    public var transactionsPublisher: AnyPublisher<[Transaction], Never> {
        newest.publisher
    }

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

    /// The query's page, re-read whenever transactions change, delivered on the main queue.
    public func observePage(_ query: TransactionQuery) -> AnyPublisher<TransactionPage, Never> {
        observe { db in try TransactionQueries.page(query, in: db) }
    }

    public func observeSummary(
        predicates: [TransactionPredicate],
        relativeTo accountId: String?
    ) -> AnyPublisher<TransactionSummary, Never> {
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

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let now: @Sendable () -> Date
    private let newest: ObservedQuery<[Transaction]>

    // MARK: - Constants

    private enum Constants {
        static let publisherFetchLimit = 500
    }
}

// MARK: - Private Methods

private extension TransactionRepositorySQLiteImpl {
    @Sendable
    static func fetchNewest(_ db: Database) throws -> [Transaction] {
        try TransactionQueries.page(TransactionQuery(limit: Constants.publisherFetchLimit), in: db).transactions
    }

    func fetch(_ predicates: [TransactionPredicate]) async throws -> [Transaction] {
        try await store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: predicates), in: db).transactions
        }
    }

    /// Republishes, then writes what the store write changed to the document.
    func dispatch(_ mutation: TransactionMutation) async throws {
        await newest.reload()
        if mutation.saves.count == 1, let transaction = mutation.saves.first {
            try await automergeStorage.save(transaction, id: transaction.id)
        } else if !mutation.saves.isEmpty {
            for try await _ in automergeStorage.saveBatch(mutation.saves.map { ($0, $0.id) }) {}
        }
        try await automergeStorage.deleteBatch(ids: mutation.deletes, type: Transaction.self)
    }

    /// Tracks exactly what `fetch` reads (GRDB's ValueObservation).
    func observe<Value: Sendable>(_ fetch: @escaping @Sendable (Database) throws -> Value) -> AnyPublisher<Value, Never> {
        ValueObservation.tracking(fetch)
            .publisher(in: store.writer, scheduling: .async(onQueue: .main))
            .catch { error -> Empty<Value, Never> in
                Logger.shared.error("[TransactionRepository] observation failed: \(error)")
                return Empty()
            }
            .eraseToAnyPublisher()
    }
}
