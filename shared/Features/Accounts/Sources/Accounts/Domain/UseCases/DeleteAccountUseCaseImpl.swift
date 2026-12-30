import AccountsApi
import CoreDomain
import Foundation

public struct DeleteAccountUseCaseImpl: DeleteAccountUseCase {
    private let transactionRepository: TransactionRepository
    private let accountRepository: AccountRepository

    public init(
        transactionRepository: TransactionRepository,
        accountRepository: AccountRepository
    ) {
        self.transactionRepository = transactionRepository
        self.accountRepository = accountRepository
    }

    /// Deletes the account's transactions, then the account. This order is deliberate: if the
    /// account delete fails, only transactions the user asked to delete are gone and deleting again
    /// finishes the job. The reverse order could leave transactions without an account, still counted
    /// in reports and no longer reachable to delete.
    public func execute(accountId: String) async throws {
        let transactions = try await transactionRepository.getTransactions(accountId: accountId)
        if !transactions.isEmpty {
            try await transactionRepository.performBatch(transactions.map { .delete(id: $0.id) })
        }
        try await accountRepository.deleteAccount(id: accountId)
    }
}
