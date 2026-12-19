import Foundation

/// Deletes an account after removing all transactions that reference it (primary or transfer counterparty).
public protocol DeleteAccountUseCase {
    func execute(accountId: String) async throws
}
