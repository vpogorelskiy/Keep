import AccountsApi
import Combine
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
        guard cancellable == nil else { return }
        let preferencesStore = deps.currencyPreferencesStore
        cancellable = deps.observeAccountsUseCase.execute()
            .sink { preferencesStore.pinAccountCurrencies($0) }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var cancellable: AnyCancellable?
}
