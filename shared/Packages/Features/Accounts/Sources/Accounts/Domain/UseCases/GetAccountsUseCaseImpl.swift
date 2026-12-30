import AccountsApi
import CoreDomain
import Foundation

/// Use case for fetching all accounts.
public struct GetAccountsUseCaseImpl: GetAccountsUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [Account] {
        try await repository.getAccounts()
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
