import CoreDomain
import Foundation

/// Returns a single account by id.
public protocol GetAccountUseCase {
    func execute(id: String) async throws -> Account?
}
