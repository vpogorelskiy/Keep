import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockSaveGroupTransactionUseCase: SaveGroupTransactionUseCase {
    struct Call {
        let groupId: String
        let parts: [Transaction]
        let isEditing: Bool
    }

    var calls: [Call] = []
    var error: Error?

    nonisolated func execute(
        groupId: String,
        parts: [Transaction],
        isEditing: Bool
    ) async throws {
        let error = await MainActor.run { self.error }
        if let error { throw error }
        await MainActor.run {
            calls.append(Call(groupId: groupId, parts: parts, isEditing: isEditing))
        }
    }
}
