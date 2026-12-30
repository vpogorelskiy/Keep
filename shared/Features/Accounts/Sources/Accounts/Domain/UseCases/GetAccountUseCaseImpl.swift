import AccountsApi
import CoreDomain
import Foundation

/// Use case for fetching a single account by ID.
public struct GetAccountUseCaseImpl: GetAccountUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(id: String) async throws -> Account? {
        try await repository.getAccount(id: id)
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
