import AccountsApi
import CoreDomain
import CoreUtilities
import FactoryKit
import StorageApi

extension Container {
    // MARK: - Use Cases

    public var getAccountsUseCase: Factory<GetAccountsUseCase> {
        self { GetAccountsUseCaseImpl(repository: self.accountRepository()) }
            .shared
    }

    public var getAccountUseCase: Factory<GetAccountUseCase> {
        self { GetAccountUseCaseImpl(repository: self.accountRepository()) }
            .shared
    }

    public var createAccountUseCase: Factory<CreateAccountUseCase> {
        self { CreateAccountUseCaseImpl(repository: self.accountRepository()) }
            .shared
    }

    public var observeAccountsUseCase: Factory<ObserveAccountsUseCase> {
        self { ObserveAccountsUseCaseImpl(repository: self.accountRepository()) }
            .shared
    }

    public var getDefaultAccountUseCase: Factory<GetDefaultAccountUseCase> {
        self {
            GetDefaultAccountUseCaseImpl(
                getAccountsUseCase: self.getAccountsUseCase(),
                userDefaultsStorage: self.userDefaultsStorage()
            )
        }
        .shared
    }

    public var deleteAccountUseCase: Factory<DeleteAccountUseCase> {
        self {
            DeleteAccountUseCaseImpl(
                transactionRepository: self.transactionRepository(),
                accountRepository: self.accountRepository()
            )
        }
        .shared
    }

    public var getTotalBalanceUseCase: Factory<GetTotalBalanceUseCase> {
        self { GetTotalBalanceUseCaseImpl(repository: self.accountRepository()) }
            .shared
    }
}
