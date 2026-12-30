import CoreDomain
import Foundation

/// Returns the balance of all accounts, converted into `baseCurrency`.
public protocol GetTotalBalanceUseCase {
    func execute(baseCurrency: String) async throws -> Money
}
