import AccountsApi
import CoreDomain
import CurrenciesApi
import Foundation

@MainActor
public protocol PinAccountCurrenciesUseCaseImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
}

@MainActor
public final class PinAccountCurrenciesUseCaseImpl: PinAccountCurrenciesUseCase {
    public typealias Deps = PinAccountCurrenciesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func start() {
        guard observation == nil else { return }
        let preferencesStore = deps.currencyPreferencesStore
        let accountsUpdates = deps.observeAccountsUseCase.execute()
        observation = Task {
            for await accounts in accountsUpdates {
                preferencesStore.pinAccountCurrencies(accounts)
            }
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// Runs for the life of the app: the use case is a singleton started at launch.
    private var observation: Task<Void, Never>?
}
