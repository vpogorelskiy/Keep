import CoreDomain
import Foundation
import TransactionsApi

public struct UpdateTransactionUseCaseImpl: UpdateTransactionUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(transaction: Transaction) async throws {
        try TransactionValidation.validateNonDraft(transaction)
        try await repository.updateTransaction(transaction)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
