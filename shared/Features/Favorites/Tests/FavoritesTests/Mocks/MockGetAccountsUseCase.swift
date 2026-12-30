import CoreDomain
import Foundation

protocol GetAccountsUseCaseProtocol {
    func execute() async throws -> [Account]
}

class MockGetAccountsUseCase: GetAccountsUseCaseProtocol {
    var accountsToReturn: [Account] = []
    var shouldThrowError = false

    func execute() async throws -> [Account] {
        if shouldThrowError { throw TestError.generic }
        return accountsToReturn
    }
}
