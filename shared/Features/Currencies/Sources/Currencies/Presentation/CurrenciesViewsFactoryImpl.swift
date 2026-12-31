import AccountsApi
import CoreUtilities
import CurrenciesApi
import FactoryKit
import SwiftUI

/// Cross-feature services the Currencies screens need; Integration supplies them.
public protocol CurrenciesViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
}

/// Supplies the Currencies view models' Deps from this module's container plus the factory's deps.
@MainActor
private struct ContainerCurrenciesViewModelDeps: CurrenciesViewModelDeps, CurrencyDetailsViewModelDeps {
    let getAccountsUseCase: GetAccountsUseCase

    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { Container.shared.observeCurrenciesUseCase() }
    var currenciesStore: CurrenciesStoreProtocol { Container.shared.currenciesStore() }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { Container.shared.currencyPreferencesStore() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { Container.shared.setDefaultCurrencyUseCase() }
}

public final class CurrenciesViewsFactoryImpl: CurrenciesViewsFactory {
    public typealias Deps = CurrenciesViewsFactoryImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - CurrenciesViewsFactory

    public func buildCurrenciesListView() -> AnyView {
        buildList(mode: .manage)
    }

    public func buildCurrencyPickerView(purpose: CurrencyPickerPurpose) -> AnyView {
        buildList(mode: .picker(purpose))
    }

    public func buildCurrencyDetailsView(currency: Currency) -> AnyView {
        let viewModel = MainActor.assumeIsolated {
            CurrencyDetailsViewModel(deps: ContainerCurrenciesViewModelDeps(getAccountsUseCase: deps.getAccountsUseCase), currency: currency)
        }
        return AnyView(CurrencyDetailsScreen(viewModel: viewModel))
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Private Methods

private extension CurrenciesViewsFactoryImpl {
    func buildList(mode: CurrenciesListMode) -> AnyView {
        let viewModel = MainActor.assumeIsolated {
            CurrenciesViewModel(deps: ContainerCurrenciesViewModelDeps(getAccountsUseCase: deps.getAccountsUseCase), mode: mode)
        }
        return AnyView(CurrenciesScreen(viewModel: viewModel))
    }
}
