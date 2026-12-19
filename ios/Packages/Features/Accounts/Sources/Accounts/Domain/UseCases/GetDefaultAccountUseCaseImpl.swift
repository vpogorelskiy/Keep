import AccountsApi
import CoreDomain
import CoreUtilities
import Foundation

/// Returns the user's designated default account.
///
/// Falls back to the first account in the list if no default is stored,
/// and returns nil if the user has no accounts at all.
public final class GetDefaultAccountUseCaseImpl: GetDefaultAccountUseCase {

    // MARK: - Constructors

    public init(
        getAccountsUseCase: GetAccountsUseCase,
        userDefaultsStorage: UserDefaultsStorageProtocol
    ) {
        self.getAccountsUseCase = getAccountsUseCase
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - GetDefaultAccountUseCase

    public func execute() async throws -> Account? {
        let accounts = try await getAccountsUseCase.execute()

        guard !accounts.isEmpty else { return nil }

        if let defaultId = userDefaultsStorage.defaultAccountId,
           let match = accounts.first(where: { $0.id == defaultId }) {
            return match
        }

        return accounts.first
    }

    // MARK: - Private Variables

    private let getAccountsUseCase: GetAccountsUseCase
    private let userDefaultsStorage: UserDefaultsStorageProtocol
}
