import CoreDomain
import Foundation
import TransactionsApi

public struct SaveGroupTransactionUseCaseImpl: SaveGroupTransactionUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(
        groupId: String,
        parts: [Transaction],
        isEditing: Bool
    ) async throws {
        let parts = parts.map { part in
            var part = part
            part.groupId = groupId
            return part
        }
        for part in parts {
            try TransactionValidation.validateNonDraft(part)
        }

        guard isEditing else {
            try await repository.performBatch(parts.map { .create($0) })
            return
        }

        // Stable parts are updated in place rather than deleted and recreated: a write to a deleted
        // (tombstoned) id would be refused by the document.
        let storedPartIds = Set(try await repository.getTransactions(predicates: [.groupId(groupId)]).map(\.id))
        let newIds = Set(parts.map(\.id))
        var operations: [TransactionBatchOperation] = storedPartIds.subtracting(newIds).sorted().map { .delete(id: $0) }
        operations += parts.map { storedPartIds.contains($0.id) ? .update($0) : .create($0) }
        try await repository.performBatch(operations)
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
