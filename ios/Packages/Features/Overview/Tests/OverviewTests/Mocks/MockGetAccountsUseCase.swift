import CoreDomain
import Foundation
import AccountsApi

final class MockGetAccountsUseCase: GetAccountsUseCase {
    var accountsToReturn: [Account] = []

    func execute() async throws -> [Account] {
        accountsToReturn
    }
}
