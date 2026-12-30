import CoreDomain
import Foundation

/// Returns the user's default account.
///
/// That is the explicitly designated default account, falling back to the first account in the list, or `nil`
/// if the user has no accounts.
public protocol GetDefaultAccountUseCase {
    func execute() async throws -> Account?
}
