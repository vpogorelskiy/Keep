import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

public struct DeleteTransactionUseCaseImpl: DeleteTransactionUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(id: String) async throws {
        try await repository.deleteTransaction(id: id)
    }

    public func execute(groupId: String) async throws {
        let partIds = try await repository.getTransactions(predicates: [.groupId(groupId)]).map(\.id)
        guard !partIds.isEmpty else {
            Logger.shared.info("[DeleteTransaction] Split \(groupId) has no parts left; nothing to delete")
            return
        }
        try await repository.performBatch(partIds.sorted().map { .delete(id: $0) })
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
