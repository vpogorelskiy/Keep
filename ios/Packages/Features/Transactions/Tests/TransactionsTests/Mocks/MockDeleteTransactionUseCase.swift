import Foundation
import TransactionsApi

@MainActor
final class MockDeleteTransactionUseCase: DeleteTransactionUseCase {
    var deletedIds: [String] = []
    var deletedGroupIds: [String] = []
    var error: Error?

    func execute(id: String) async throws {
        if let error { throw error }
        deletedIds.append(id)
    }

    func execute(groupId: String) async throws {
        if let error { throw error }
        deletedGroupIds.append(groupId)
    }
}
