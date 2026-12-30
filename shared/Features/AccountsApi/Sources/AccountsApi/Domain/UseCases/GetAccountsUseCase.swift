import CoreDomain
import Foundation

/// Returns every account.
public protocol GetAccountsUseCase {
    func execute() async throws -> [Account]
}
