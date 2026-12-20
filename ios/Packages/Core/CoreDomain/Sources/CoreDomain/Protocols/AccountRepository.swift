#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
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

    /// Observes all accounts.
    var accountsPublisher: AnyPublisher<[Account], Never> { get }

    /// Returns total balance across all accounts (in base currency).
    func getTotalBalance(baseCurrency: String) async throws -> Money

    /// Re-reads storage and re-emits through accountsPublisher. Called after bulk data resets.
    func refresh() async
}

public extension AccountRepository {
    func refresh() async {}
}
