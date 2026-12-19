import CoreDomain
import Foundation

/// Creates a new account.
public protocol CreateAccountUseCase {
    func execute(account: Account) async throws
}
