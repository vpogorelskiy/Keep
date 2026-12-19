#if DEBUG
import AccountsApi
import CoreDomain
import Foundation

public final class MockGetAccountsUseCase: GetAccountsUseCase {
    public var accounts: [Account]
    public var error: Error?

    public init(accounts: [Account] = [], error: Error? = nil) {
        self.accounts = accounts
        self.error = error
    }

    public func execute() async throws -> [Account] {
        if let error { throw error }
        return accounts
    }
}
#endif
