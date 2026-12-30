import AccountsApi
import CoreDomain
import Foundation

final class MockGetAccountsUseCase: GetAccountsUseCase {
    var accounts: [Account] = []
    var error: Error?

    func execute() async throws -> [Account] {
        if let error = error { throw error }
        return accounts
    }
}
