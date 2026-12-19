import AccountsApi
import CoreDomain
import Foundation

final class MockGetAccountsUseCase: GetAccountsUseCase, @unchecked Sendable {
    var accountsToReturn: [Account] = []
    var error: Error?

    func execute() async throws -> [Account] {
        if let error { throw error }
        return accountsToReturn
    }
}
