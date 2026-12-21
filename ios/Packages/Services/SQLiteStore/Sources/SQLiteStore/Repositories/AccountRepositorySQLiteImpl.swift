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

/// Accounts from the local store, with their transactions balance computed from the transactions
/// (`TransactionQueries.balances`) instead of a stored column. Writes go to the store, then to the
/// document, through `SyncWriteGate`.
public final class AccountRepositorySQLiteImpl: AccountRepository {
    // MARK: - Public Variables

    /// Republished when accounts change, and when transactions do (balances).
    public var accountsPublisher: AnyPublisher<[Account], Never> {
        accounts.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        analytics: any AnalyticsService,
        writeGate: SyncWriteGate = SyncWriteGate()
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.analytics = analytics
        self.writeGate = writeGate
        accounts = ObservedQuery(
            store: store,
            initial: [],
            tables: [AccountRecord.databaseTableName, TransactionRecord.databaseTableName],
            fetch: Self.fetchAccounts
        )
    }

    // MARK: - Public Methods

    public func getAccounts() async throws -> [Account] {
        try await store.writer.read(Self.fetchAccounts)
    }

    public func getAccount(id: String) async throws -> Account? {
        try await store.writer.read { db in
            guard let record = try AccountRecord.fetchOne(db, key: id) else { return nil }
            let balance = try TransactionQueries.balances(in: db)[id] ?? .zero
            return record.toDomain(transactionsBalance: balance)
        }
    }

    public func createAccount(_ account: Account) async throws {
        try await writeGate.write {
            try await store.writer.write { db in try AccountRecord.from(account).upsert(db) }
            await accounts.reload()
            try await automergeStorage.save(account, id: account.id)
            Logger.shared.info("Created account: \(account.name)")
            analytics.track(.entityCreated(.account))
        }
    }

    public func createAccounts(_ newAccounts: [Account]) async throws {
        try await writeGate.write {
            guard !newAccounts.isEmpty else { return }
            try await store.writer.write { db in
                for account in newAccounts {
                    try AccountRecord.from(account).upsert(db)
                }
            }
            await accounts.reload()
            for try await _ in automergeStorage.saveBatch(newAccounts.map { ($0, $0.id) }) {}
            Logger.shared.info("Batch created \(newAccounts.count) accounts")
        }
    }

    public func updateAccount(_ account: Account) async throws {
        try await writeGate.write {
            try await store.writer.write { db in try AccountRecord.from(account).upsert(db) }
            await accounts.reload()
            try await automergeStorage.save(account, id: account.id)
            Logger.shared.info("Updated account: \(account.name)")
            analytics.track(.entityUpdated(.account))
        }
    }

    public func deleteAccount(id: String) async throws {
        try await writeGate.write {
            _ = try await store.writer.write { db in try AccountRecord.deleteOne(db, key: id) }
            await accounts.reload()
            try await automergeStorage.delete(id: id, type: Account.self)
            Logger.shared.info("Deleted account: \(id)")
            analytics.track(.entityDeleted(.account))
        }
    }

    public func getTotalBalance(baseCurrency: String) async throws -> Money {
        let total = try await getAccounts().filter(\.isIncludedInTotal).reduce(.zero) { $0 + $1.totalBalance }
        return Money(amount: total, currencyCode: baseCurrency)
    }

    public func refresh() async {
        await accounts.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let accounts: ObservedQuery<[Account]>
}

// MARK: - Private Methods

private extension AccountRepositorySQLiteImpl {
    /// In the order they were added.
    @Sendable
    static func fetchAccounts(_ db: Database) throws -> [Account] {
        let balances = try TransactionQueries.balances(in: db)
        return try AccountRecord.order(sql: "rowid").fetchAll(db).map { record in
            record.toDomain(transactionsBalance: balances[record.id] ?? .zero)
        }
    }
}
