import AccountsApi
import CoreDomain
import Foundation

final class MockGetAccountUseCase: GetAccountUseCase, @unchecked Sendable {
    var accountToReturn: Account?
    var error: Error?

    func execute(id: String) async throws -> Account? {
        if let error { throw error }
        return accountToReturn
    }
}
