import AccountsApi
import Assets
import CoreDomain
import Foundation

/// Use case for creating a new account.
public struct CreateAccountUseCaseImpl: CreateAccountUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(account: Account) async throws {
        guard !account.name.isEmpty else {
            throw AccountError.invalidName
        }

        guard account.initialBalance >= 0 else {
            throw AccountError.invalidBalance
        }

        try await repository.createAccount(account)
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
