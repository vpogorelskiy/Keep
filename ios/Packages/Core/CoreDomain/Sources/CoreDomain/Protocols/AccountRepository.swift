import Foundation

/// Reads and writes accounts.
public protocol AccountRepository {
    /// Returns all accounts.
    func getAccounts() async throws -> [Account]

    /// Returns account by ID.
    func getAccount(id: String) async throws -> Account?

    /// Creates a new account.
    func createAccount(_ account: Account) async throws

    /// Atomically insert multiple accounts (single local store transaction, single Automerge flush).
    func createAccounts(_ accounts: [Account]) async throws

    /// Updates an existing account.
    func updateAccount(_ account: Account) async throws

    /// Deletes an account.
    func deleteAccount(id: String) async throws

    /// Follows every account: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func accountsUpdates() -> AsyncStream<[Account]>

    /// Returns total balance across all accounts (in base currency).
    func getTotalBalance(baseCurrency: String) async throws -> Money

    /// Re-reads storage and hands the result to every reader of ``accountsUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension AccountRepository {
    func refresh() async {}
}
