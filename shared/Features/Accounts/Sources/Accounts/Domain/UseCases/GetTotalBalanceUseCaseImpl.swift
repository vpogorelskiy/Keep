import AccountsApi
import CoreDomain
import Foundation

public struct GetTotalBalanceUseCaseImpl: GetTotalBalanceUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(baseCurrency: String) async throws -> Money {
        try await repository.getTotalBalance(baseCurrency: baseCurrency)
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
