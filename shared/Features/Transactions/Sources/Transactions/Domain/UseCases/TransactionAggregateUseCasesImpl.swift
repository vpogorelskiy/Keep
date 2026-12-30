import CoreDomain
import Foundation
import TransactionsApi

public struct GetTransactionSummaryUseCaseImpl: GetTransactionSummaryUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(predicates: [TransactionPredicate], relativeTo accountId: String?) async throws -> TransactionSummary {
        try await repository.getTransactionSummary(predicates: predicates, relativeTo: accountId)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}

public struct GetCategoryTotalsUseCaseImpl: GetCategoryTotalsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(predicates: [TransactionPredicate]) async throws -> [CategoryTotals] {
        try await repository.getCategoryTotals(predicates: predicates)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}

public struct GetAccountBalancesUseCaseImpl: GetAccountBalancesUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(asOf date: Date) async throws -> [String: Amount] {
        try await repository.getAccountBalances(asOf: date)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}

public struct GetTransactionDateBoundsUseCaseImpl: GetTransactionDateBoundsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(predicates: [TransactionPredicate]) async throws -> DateInterval? {
        try await repository.getTransactionDateBounds(predicates: predicates)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
