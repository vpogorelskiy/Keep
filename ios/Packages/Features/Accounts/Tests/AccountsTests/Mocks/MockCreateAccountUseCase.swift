import AccountsApi
import CoreDomain
import Foundation

final class MockCreateAccountUseCase: CreateAccountUseCase, @unchecked Sendable {
    var lastAccount: Account?
    var error: Error?

    func execute(account: Account) async throws {
        if let error { throw error }
        lastAccount = account
    }
}
