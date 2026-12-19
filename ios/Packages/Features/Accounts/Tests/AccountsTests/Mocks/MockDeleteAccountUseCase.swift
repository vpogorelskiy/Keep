import AccountsApi
import Foundation

final class MockDeleteAccountUseCase: DeleteAccountUseCase, @unchecked Sendable {
    var executedAccountIds: [String] = []
    var error: Error?

    func execute(accountId: String) async throws {
        if let error {
            throw error
        }
        executedAccountIds.append(accountId)
    }
}
