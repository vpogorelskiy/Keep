import Assets
import CoreDomain
import Foundation
import TransactionsApi

public struct CreateTransactionUseCaseImpl: CreateTransactionUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(transaction: Transaction) async throws {
        try TransactionValidation.validateNonDraft(transaction)

        try await repository.createTransaction(transaction)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}

// MARK: - LocalizedError

extension TransactionError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidAmount:
            return Strings.Transactions.errorAmountMustBeGreaterThanZero
        case .invalidAccount:
            return Strings.Transactions.errorAccountRequired
        case .invalidDestinationAccount:
            return Strings.Transactions.errorDestinationAccountRequired
        }
    }
}
